extends SceneTree
## Izolowany, odtwarzalny pomiar kosztu burstu kontra amortyzacja.
## Baseline celowo tworzy/frees DebrisBlock tylko w tym benchmarku.
## Nie interpretuj pojedynczego shape_set_data jako pomiaru budowy BVH Jolta.

const Debris = preload("res://scripts/economy/debris_block.gd")
const Pool = preload("res://scripts/economy/debris_pool.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const WAVE_SIZE := 120
# Godot publikuje TIME_PHYSICS_PROCESS jako maksimum minionej sekundy.
# Dwie pełne sekundy pustej fizyki usuwają peak poprzedniego scenariusza.
const MONITOR_PURGE_FRAMES := 130
const MONITOR_CAPTURE_FRAMES := 70
var _checks := 0
var _failures := 0
var _probe: PhysicsProbe
var _metrics: Dictionary = {}


class ResourceHost extends Node3D:
	# Use the production logical allocator without adding unrelated game systems
	# to this isolated pooling measurement.
	var registry = preload("res://scripts/system/entity_registry.gd").new()
	func reserve_resource_id(restored_id: int = 0) -> int:
		if restored_id > 0:
			registry.reserve_id(restored_id)
			return restored_id
		return registry.allocate_id()

class PhysicsProbe extends Node:
	signal finished
	var action: Callable
	var result: Dictionary = {}

	func _physics_process(_delta: float) -> void:
		if not action.is_valid():
			return
		var request := action
		action = Callable()
		var started := Time.get_ticks_usec()
		var payload: Dictionary = request.call()
		result = {"callback_usec": Time.get_ticks_usec() - started,
			"physics_process_usec": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000000.0,
			"physics_frame": Engine.get_physics_frames(), "payload": payload}
		finished.emit()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_probe = PhysicsProbe.new()
	root.add_child(_probe)
	_metrics = {
		"godot": Engine.get_version_info().string,
		"physics_engine": ProjectSettings.get_setting("physics/3d/physics_engine"),
		"separate_physics_thread": ProjectSettings.get_setting("physics/3d/run_on_separate_thread", false),
		"physics_ticks_per_second": Engine.physics_ticks_per_second,
		"max_fps": Engine.max_fps,
		"headless": DisplayServer.get_name() == "headless",
		"notes": [
			"Isolated synthetic workload, not FPS nor a complete game benchmark.",
			"Godot TIME_PHYSICS_PROCESS publishes the preceding one-second peak, not fresh per-frame timings. Samples repeat that cached value.",
			"Physics stages purge 130 idle ticks (>2s) and capture 70 post-event ticks (>1s) so previous-stage peaks do not contaminate comparisons.",
			"Pooling shifts allocation to loading; queued drops intentionally add activation latency.",
			"Direct RID still builds the same Jolt BVH; measured upload, physics-callback query and later physics samples.",
			"Navigation mutations run on the main thread in idle slices; actual A* route searches stay synchronous."
		]
	}
	_check(_metrics.separate_physics_thread, "benchmark uses separate-thread physics configuration")
	# Zasoby i Jolt inicjalizujemy przed mierzonym burstem.
	Catalog.resource_mesh(Catalog.BlockType.STONE)
	Catalog.resource_shape(Catalog.BlockType.STONE)
	await _sample_physics(6)
	_metrics.debris = await _benchmark_debris()
	_metrics.collision = await _benchmark_collision()
	_metrics.navigation = await _benchmark_navigation()
	_metrics.checks = _checks
	_metrics.failures = _failures
	var output := FileAccess.open("res://output/extreme-performance-metrics.json", FileAccess.WRITE)
	if output == null:
		_check(false, "metrics output opens")
	else:
		output.store_string(JSON.stringify(_metrics, "\t"))
		output.close()
		print("METRICS: res://output/extreme-performance-metrics.json")
	if _failures == 0:
		print("PASS: extreme performance benchmark (%d correctness checks)." % _checks)
	else:
		printerr("FAIL: extreme performance benchmark: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _sample(action: Callable = Callable()) -> Dictionary:
	_probe.action = action if action.is_valid() else func(): return {}
	await _probe.finished
	var result := _probe.result.duplicate(true)
	# Wszystkie następne alokacje/podmiany wykonujemy już poza physics callback.
	await process_frame
	return result


func _sample_physics(frame_count: int) -> Dictionary:
	var values: Array[float] = []
	for frame in range(frame_count):
		var record := await _sample()
		values.append(float(record.physics_process_usec))
	return _statistics(values)


func _purged_idle_monitor() -> Dictionary:
	var purge := await _sample_physics(MONITOR_PURGE_FRAMES)
	# Początek purge jeszcze zawiera poprzedni opublikowany szczyt.
	var values: Array[float] = []
	values.assign((purge.raw_usec as Array).slice(-10))
	return _statistics(values)


func _statistics(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {"samples": 0, "max_usec": 0, "mean_usec": 0, "min_usec": 0}
	var sum := 0.0
	var maximum := 0.0
	var minimum := INF
	for value in values:
		sum += value
		maximum = maxf(maximum, value)
		minimum = minf(minimum, value)
	return {"samples": values.size(), "max_usec": maximum,
		"mean_usec": sum / values.size(), "min_usec": minimum, "raw_usec": values}


func _air_position(index: int) -> Vector3:
	# Nie dotykają się: nie benchmarkujemy przypadkowo wielkiej wybuchającej sterty.
	return Vector3((index % 12) * 3, 50 + (index / 12) * 3, 0)


func _benchmark_debris() -> Dictionary:
	var world := ResourceHost.new()
	root.add_child(world)
	var active := Node3D.new()
	world.add_child(active)
	var baseline_idle := await _purged_idle_monitor()
	var started := Time.get_ticks_usec()
	for index in range(WAVE_SIZE):
		var body := Debris.new()
		body.configure(Catalog.resource_mesh(Catalog.BlockType.STONE), Catalog.resource_shape(Catalog.BlockType.STONE))
		body.configure_resource(null, world, Catalog.BlockType.STONE)
		body.position = _air_position(index)
		active.add_child(body)
	var allocation_usec := Time.get_ticks_usec() - started
	_check(active.get_child_count() == WAVE_SIZE, "baseline wave creates all expected airborne bodies")
	var baseline_physics := await _sample_physics(MONITOR_CAPTURE_FRAMES)
	for body in active.get_children():
		body.free()
	await _sample_physics(6)
	var pool := Pool.new()
	world.add_child(pool)
	pool.set_process(false)
	started = Time.get_ticks_usec()
	pool.configure(world, active, null, 300)
	var prewarm_usec := Time.get_ticks_usec() - started
	pool.set_process(false)
	var original_ids: Array[int] = []
	for body in pool._all:
		original_ids.append(body.get_instance_id())
	original_ids.sort()
	var pool_idle := await _purged_idle_monitor()
	started = Time.get_ticks_usec()
	for index in range(WAVE_SIZE):
		pool.request_spawn(Catalog.BlockType.STONE, _air_position(index))
	var enqueue_usec := Time.get_ticks_usec() - started
	var latency_started := Time.get_ticks_usec()
	_check(pool.active_count() <= 8 and pool.active_count() + pool.pending_count() == WAVE_SIZE,
		"pool enqueue respects its first-frame budget without losing any resource")
	var slice_costs: Array[float] = []
	var physics_costs: Array[float] = []
	var activation_counts: Array[int] = []
	var frames := 0
	var activation_limit_ok := true
	while pool.pending_count() > 0 and frames < 100:
		var sample := await _sample()
		physics_costs.append(float(sample.physics_process_usec))
		var count_before := pool.active_count()
		started = Time.get_ticks_usec()
		pool._process(1.0 / 60.0)
		var cost := Time.get_ticks_usec() - started
		var activation_count := pool.active_count() - count_before
		slice_costs.append(float(cost))
		activation_counts.append(activation_count)
		activation_limit_ok = activation_limit_ok and activation_count <= 8
		frames += 1
	var activation_latency_usec := Time.get_ticks_usec() - latency_started
	_check(pool.pending_count() == 0 and pool.active_count() == WAVE_SIZE and frames < 100,
		"queued pool wave eventually activates all resources")
	_check(activation_limit_ok, "no measured physics-frame activation slice exceeds eight bodies")
	var current_ids: Array[int] = []
	for body in pool._all:
		current_ids.append(body.get_instance_id())
	current_ids.sort()
	_check(original_ids == current_ids and current_ids.size() == 300,
		"activation wave preserves all 300 prewarmed body IDs")
	var resource_ids: Dictionary = {}
	for body: DebrisBlock in pool._all:
		if body.pool_active:
			_check(body.resource_id > 0 and not resource_ids.has(body.resource_id), "active drop has a unique production logical ID")
			resource_ids[body.resource_id] = true
	_check(resource_ids.size() == WAVE_SIZE, "all original requests retain distinct drop identities")
	var pool_physics_after := await _sample_physics(MONITOR_CAPTURE_FRAMES)
	pool.reset()
	_check(pool.available_count() == 300 and pool.active_count() == 0 and pool.pending_count() == 0,
		"reset recovers every body without freeing pooled nodes")
	var result := {"wave_size": WAVE_SIZE, "pool_capacity": 300, "budget_per_physics_frame": 8,
		"old_wave_allocation_usec": allocation_usec, "pool_loading_prewarm_usec": prewarm_usec,
		"pool_request_enqueue_usec_including_first_8_activations": enqueue_usec,
		"pool_activation_slice_usec": _statistics(slice_costs),
		"pool_activation_frames": frames, "pool_activation_counts": activation_counts,
		"pool_all_activated_latency_usec": activation_latency_usec,
		"baseline_idle_physics_usec": baseline_idle, "old_wave_physics_usec": baseline_physics,
		"prewarmed_idle_physics_usec": pool_idle, "pool_activation_physics_usec": _statistics(physics_costs),
		"pool_post_activation_monitor_window_usec": pool_physics_after, "stable_created_body_ids": original_ids == current_ids}
	print("BENCH DEBRIS: old120 burst %.3f ms; prewarm300 %.3f ms; request wave %.3f ms; max8 activation slice %.3f ms; activation latency %.1f ms (%d frames)." % [
		allocation_usec / 1000.0, prewarm_usec / 1000.0, enqueue_usec / 1000.0,
		result.pool_activation_slice_usec.max_usec / 1000.0, activation_latency_usec / 1000.0, frames])
	world.free()
	await _sample_physics(6)
	return result


func _checker_faces() -> PackedVector3Array:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedVector3Array()
	for x in range(16):
		for y in range(16):
			for z in range(16):
				if (x + y + z) % 2 != 0:
					continue
				var center := Vector3(x, y, z) + Vector3.ONE * 0.5
				for index in indices:
					faces.append(vertices[index] + center)
	return faces


func _benchmark_collision() -> Dictionary:
	var faces := _checker_faces()
	var world := Node3D.new()
	root.add_child(world)
	var rounds: Array[Dictionary] = []
	for round_index in range(3):
		# Naprzemienna kolejność ogranicza premię dla rozgrzanego alokatora/BVH.
		var modes := [false, true] if round_index % 2 == 0 else [true, false]
		for direct: bool in modes:
			rounds.append(await _collision_round(world, faces, direct, round_index))
	world.free()
	await _sample_physics(4)
	return {"triangles": faces.size() / 3, "rounds": rounds,
		"interpretation": "RID removes node/resource bookkeeping; upload/flush/query and Jolt BVH are still main/server work, not moved to a worker."}


func _collision_round(world: Node3D, faces: PackedVector3Array, direct: bool, round_index: int) -> Dictionary:
	var idle := await _purged_idle_monitor()
	var body_rid := RID()
	var shape_rid := RID()
	var node: StaticBody3D
	var started := Time.get_ticks_usec()
	if direct:
		shape_rid = PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(shape_rid, {"faces": faces, "backface_collision": false})
		body_rid = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body_rid, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_layer(body_rid, 2)
		PhysicsServer3D.body_set_collision_mask(body_rid, 0)
		PhysicsServer3D.body_add_shape(body_rid, shape_rid)
		PhysicsServer3D.body_set_space(body_rid, world.get_world_3d().space)
	else:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		node = StaticBody3D.new()
		node.collision_layer = 2
		node.collision_mask = 0
		node.add_child(collision)
		world.add_child(node)
		body_rid = node.get_rid()
	var upload_usec := Time.get_ticks_usec() - started
	var end_to_query_started := started
	# Raycast działa w prawdziwym physics notification: wymagane dla direct
	# space state podczas run_on_separate_thread=true.
	var query_sample := await _sample(func():
		var query := PhysicsRayQueryParameters3D.create(Vector3(7.5, 22, 7.5), Vector3(7.5, -2, 7.5), 2)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
		return {"hit": not hit.is_empty(), "rid_matches": hit.get("rid", RID()) == body_rid,
			"position": hit.get("position", Vector3.ZERO)}
	)
	var end_to_query_usec := Time.get_ticks_usec() - end_to_query_started
	_check(query_sample.payload.hit and query_sample.payload.rid_matches,
		"%s round%d flush/query finds the actual newly uploaded Jolt collider" % ["RID" if direct else "resource", round_index])
	var after_upload := await _sample_physics(MONITOR_CAPTURE_FRAMES)
	var subsequent_query := await _sample(func():
		var query := PhysicsRayQueryParameters3D.create(Vector3(7.5, 22, 7.5), Vector3(7.5, -2, 7.5), 2)
		return {"hit": not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()}
	)
	var result := {"direct_rid": direct, "round": round_index,
		"main_upload_usec": upload_usec, "first_physics_callback_query_usec": query_sample.callback_usec,
		"first_query_physics_monitor_usec": query_sample.physics_process_usec,
		"upload_to_completed_query_wall_usec": end_to_query_usec,
		"later_query_usec": subsequent_query.callback_usec,
		"idle_physics_usec": idle, "after_upload_physics_usec": after_upload,
		"hit_position": str(query_sample.payload.position), "hit_valid": query_sample.payload.hit}
	print("BENCH COLLISION %s round%d: main upload %.3f ms; physics query %.3f ms; observed post-upload physics max %.3f ms (idle max %.3f ms)." % [
		"RID" if direct else "resource", round_index, upload_usec / 1000.0,
		query_sample.callback_usec / 1000.0, after_upload.max_usec / 1000.0, idle.max_usec / 1000.0])
	if direct:
		PhysicsServer3D.free_rid(body_rid)
		PhysicsServer3D.free_rid(shape_rid)
	else:
		node.free()
	await _sample_physics(4)
	return result


func _graphs_match(a: AStar3D, b: AStar3D) -> bool:
	var a_ids := a.get_point_ids()
	var b_ids := b.get_point_ids()
	a_ids.sort()
	b_ids.sort()
	if a_ids != b_ids:
		return false
	for point_id in a_ids:
		var a_neighbors := a.get_point_connections(point_id)
		var b_neighbors := b.get_point_connections(point_id)
		a_neighbors.sort()
		b_neighbors.sort()
		if a_neighbors != b_neighbors:
			return false
	return true


func _benchmark_navigation() -> Dictionary:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	# Deterministic current world dimensions; remove the first 32 X columns.
	for x in range(Integrity.SIZE_X):
		for z in range(Integrity.SIZE_Z):
			data[Integrity.index_of(Vector3i(x, 12, z))] = Catalog.BlockType.STONE
	var baseline := Pathfinder.new()
	var sliced := Pathfinder.new()
	root.add_child(baseline)
	root.add_child(sliced)
	baseline.set_process(false)
	sliced.set_process(false)
	baseline.synchronous_update_limit = 1000000 # Tylko benchmark: dawny synchroniczny burst.
	baseline.rebuild(data)
	sliced.rebuild(data)
	var changed: Array[Vector3i] = []
	for x in range(32):
		for z in range(Integrity.SIZE_Z):
			var cell := Vector3i(x, 12, z)
			data[Integrity.index_of(cell)] = Catalog.BlockType.AIR
			changed.append(cell)
	var started := Time.get_ticks_usec()
	baseline.update_cells(data, changed)
	var sync_usec := Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	sliced.update_cells(data, changed)
	var enqueue_usec := Time.get_ticks_usec() - started
	_check(sliced.is_update_pending() and not baseline.is_update_pending(),
		"navigation benchmark compares synchronous burst with an actually queued update")
	var latency_started := Time.get_ticks_usec()
	var slice_costs: Array[float] = []
	var slice_operations: Array[int] = []
	var frames := 0
	var budget_ok := true
	while sliced.is_update_pending() and frames < 1000:
		await process_frame
		started = Time.get_ticks_usec()
		sliced._process(1.0 / 60.0)
		slice_costs.append(float(Time.get_ticks_usec() - started))
		slice_operations.append(sliced.last_slice_operation_count)
		budget_ok = budget_ok and sliced.last_slice_operation_count <= sliced.navigation_operations_per_frame
		frames += 1
	var latency_usec := Time.get_ticks_usec() - latency_started
	_check(not sliced.is_update_pending() and frames < 1000 and budget_ok,
		"navigation wave terminates while respecting its operation cap")
	_check(_graphs_match(baseline.astar, sliced.astar), "synchronous and sliced navigation produce identical graph points and edges")
	_check(sliced.astar.get_point_count() == (Integrity.SIZE_X - 32) * Integrity.SIZE_Z, "navigation benchmark preserves exactly the remaining surface supports")
	var result := {"changed_voxels": changed.size(), "sync_burst_usec": sync_usec,
		"sliced_enqueue_usec": enqueue_usec, "slice_usec": _statistics(slice_costs),
		"frames": frames, "slice_operations": slice_operations, "total_wall_latency_usec": latency_usec,
		"operation_budget": sliced.navigation_operations_per_frame,
		"soft_time_budget_usec": sliced.navigation_time_budget_usec,
		"nominal_60fps_slice_latency_usec": frames * (1000000.0 / 60.0),
		"remaining_points": sliced.astar.get_point_count(),
		"same_graph": _graphs_match(baseline.astar, sliced.astar)}
	print("BENCH NAV: %d changes sync burst %.3f ms; enqueue %.3f ms; max idle slice %.3f ms; total latency %.1f ms (%d render frames)." % [
		changed.size(), sync_usec / 1000.0, enqueue_usec / 1000.0,
		result.slice_usec.max_usec / 1000.0, latency_usec / 1000.0, frames])
	baseline.free()
	sliced.free()
	return result
