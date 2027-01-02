extends SceneTree
## Million-voxel terrain, terrace topology, actual startup and optional GPU QA.
## --headless --path . --script res://tests/monumental_island_test.gd
## --path . --audio-driver Dummy --script res://tests/monumental_island_test.gd -- --capture

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const World = preload("res://scripts/world/voxel_world_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const SEEDS := [1, 42, 12345, 20261010]
const NONE := Vector3i(-1, -1, -1)

var _checks := 0
var _failures := 0
var _capture := false
var _metrics: Dictionary = {"seed_metrics": []}
var _ready_signal_count := 0


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	_check(Integrity.DIMENSIONS == Vector3i(128, 64, 128), "requested asymmetric grid is 128 x 64 x 128")
	_check(Integrity.VOLUME == 1048576, "byte grid has exactly 1 MiB of voxels")
	_check(World.RENDER_CHUNK_SIZE == 16, "render and collision regions retain 16-voxel chunks")
	_test_index_boundaries()
	if not "--scene-only" in OS.get_cmdline_user_args():
		_test_terrain()
	else:
		# Scene-only reruns profile loading without repeating the same seed work.
		# Keep prior terrain evidence and explicitly identify its provenance.
		var previous_metrics: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://output/monumental-island-metrics.json"))
		if previous_metrics is Dictionary and not previous_metrics.get("seed_metrics", []).is_empty():
			_metrics["seed_metrics"] = previous_metrics.seed_metrics
			_metrics["terrain_metrics_measured_in_prior_full_run"] = true
	await _test_actual_startup()
	_metrics["rendered"] = _capture
	var metrics_path := "res://output/monumental-island-gpu-metrics.json" if _capture else "res://output/monumental-island-metrics.json"
	var file := FileAccess.open(metrics_path, FileAccess.WRITE)
	_check(file != null, "performance measurements can be exported")
	_metrics["checks"] = _checks
	_metrics["failures"] = _failures
	if file != null:
		file.store_string(JSON.stringify(_metrics, "\t"))
		file.close()
	print("%s: monumental island (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_index_boundaries() -> void:
	var encoded: Dictionary = {}
	for x in [0, 15, 16, 63, 64, 127]:
		for y in [0, 15, 16, 47, 48, 63]:
			for z in [0, 15, 16, 63, 64, 127]:
				var cell := Vector3i(x, y, z)
				var index := Integrity.index_of(cell)
				_check(Integrity.contains(cell) and index >= 0 and index < Integrity.VOLUME
					and Integrity.cell_of(index) == cell and not encoded.has(index), "boundary/chunk coordinate roundtrip: %s" % cell)
				encoded[index] = true
	for cell in [Vector3i(-1, 0, 0), Vector3i(128, 0, 0), Vector3i(0, -1, 0),
			Vector3i(0, 64, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 128)]:
		_check(not Integrity.contains(cell), "all six out-of-grid coordinates rejected: %s" % cell)


func _test_terrain() -> void:
	var world := World.new()
	world.generate_on_ready = false
	world.preset = 7
	world.surface_ore_probability = 0.0 # Terrain height statistics exclude decorative +1 ore.
	var previous := PackedByteArray()
	for seed_value: int in SEEDS:
		var started := Time.get_ticks_usec()
		world.generate_island(seed_value)
		var generation_ms := float(Time.get_ticks_usec() - started) / 1000.0
		var data := world.voxels.duplicate()
		_check(data.size() == Integrity.VOLUME, "seed %d: complete byte buffer" % seed_value)
		if data.size() != Integrity.VOLUME:
			continue
		_check(world.last_island_seed == seed_value, "seed %d: seed recorded" % seed_value)
		_check(_all_margins_air(data), "seed %d: six complete exterior faces remain air" % seed_value)
		var material_counts := _material_counts(data)
		_check(material_counts.get(Catalog.BlockType.DIRT, 0) > 8000, "seed %d: broad dirt-covered island" % seed_value)
		_check(material_counts.get(Catalog.BlockType.STONE, 0) > 90000, "seed %d: massive rock core" % seed_value)
		_check(material_counts.get(Catalog.BlockType.ORE, 0) > 5000, "seed %d: deep ore scales with island volume" % seed_value)
		_check(material_counts.size() == 4, "seed %d: only AIR/DIRT/STONE/ORE are generated" % seed_value)
		started = Time.get_ticks_usec()
		var detached := Integrity.compute_detached(data, world.island_anchors, false)
		var bfs_ms := float(Time.get_ticks_usec() - started) / 1000.0
		_check(detached.is_empty(), "seed %d: all natural terrain is supported by the existing six-neighbor BFS" % seed_value)
		_check(world.island_anchors.size() == 4, "seed %d: four internal levitation anchors are retained" % seed_value)
		var stats := _surface_stats(data, int(world.terrace_height))
		_check(stats.all_heights_quantized, "seed %d: all surface heights use exact terrace multiples" % seed_value)
		_check(stats.level_count >= 3, "seed %d: several distinct plateau levels" % seed_value)
		_check(stats.flat_edges > stats.cliff_edges * 3, "seed %d: wide flat formations dominate narrow cliff transitions" % seed_value)
		_check(stats.cliff_edges > 150 and stats.max_cliff >= 4, "seed %d: steep four-block vertical terrace cliffs" % seed_value)
		_check(stats.largest_flat_patch > 700 and stats.largest_flat_span >= 24, "seed %d: connected plateau is large enough for an extensive fortress" % seed_value)
		_check(stats.lowest > 0 and stats.highest < Integrity.SIZE_Y - 2, "seed %d: floating tip and headroom respect height margins" % seed_value)
		_check(stats.lowest_slice < stats.widest_slice / 4, "seed %d: bottom tapers into a narrow floating tip" % seed_value)
		_check(stats.contiguous_columns, "seed %d: terrain columns have no hidden disconnected cavities" % seed_value)
		world.generate_island(seed_value)
		_check(world.voxels == data, "seed %d: repeated generation is byte-for-byte deterministic" % seed_value)
		if not previous.is_empty():
			_check(previous != data, "seed %d: different seeds produce different plateau maps" % seed_value)
		previous = data
		stats["seed"] = seed_value
		stats["generation_ms"] = generation_ms
		stats["bfs_ms"] = bfs_ms
		stats["solid_voxels"] = Integrity.VOLUME - int(material_counts.get(Catalog.BlockType.AIR, 0))
		stats["ore_voxels"] = material_counts.get(Catalog.BlockType.ORE, 0)
		_metrics.seed_metrics.append(stats)
		print("SEED %d: generation=%.1f ms BFS=%.1f ms solid=%d plateau=%d cliff=%d" % [seed_value, generation_ms, bfs_ms, stats.solid_voxels, stats.largest_flat_patch, stats.max_cliff])
	world.free()


func _all_margins_air(data: PackedByteArray) -> bool:
	for z in range(Integrity.SIZE_Z):
		for x in range(Integrity.SIZE_X):
			if data[Integrity.index_of(Vector3i(x, 0, z))] != Catalog.BlockType.AIR \
				or data[Integrity.index_of(Vector3i(x, Integrity.SIZE_Y - 1, z))] != Catalog.BlockType.AIR:
				return false
	for y in range(Integrity.SIZE_Y):
		for z in range(Integrity.SIZE_Z):
			if data[Integrity.index_of(Vector3i(0, y, z))] != Catalog.BlockType.AIR \
				or data[Integrity.index_of(Vector3i(Integrity.SIZE_X - 1, y, z))] != Catalog.BlockType.AIR:
				return false
		for x in range(Integrity.SIZE_X):
			if data[Integrity.index_of(Vector3i(x, y, 0))] != Catalog.BlockType.AIR \
				or data[Integrity.index_of(Vector3i(x, y, Integrity.SIZE_Z - 1))] != Catalog.BlockType.AIR:
				return false
	return true


func _material_counts(data: PackedByteArray) -> Dictionary:
	var counts: Dictionary = {}
	for raw_id in data:
		counts[raw_id] = int(counts.get(raw_id, 0)) + 1
	return counts


func _surface_stats(data: PackedByteArray, step: int) -> Dictionary:
	var heights := PackedInt32Array()
	heights.resize(Integrity.SIZE_X * Integrity.SIZE_Z)
	heights.fill(-1)
	var slices := PackedInt32Array()
	slices.resize(Integrity.SIZE_Y)
	var levels: Dictionary = {}
	var quantized := true
	var contiguous := true
	var lowest := Integrity.SIZE_Y
	var highest := 0
	for z in range(1, Integrity.SIZE_Z - 1):
		for x in range(1, Integrity.SIZE_X - 1):
			var top := -1
			var floor_y := -1
			for y in range(1, Integrity.SIZE_Y - 1):
				if data[Integrity.index_of(Vector3i(x, y, z))] != Catalog.BlockType.AIR:
					floor_y = y if floor_y == -1 else floor_y
					top = y
					slices[y] += 1
			if top == -1:
				continue
			heights[x + Integrity.SIZE_X * z] = top
			levels[top] = true
			quantized = quantized and top % step == 0
			lowest = mini(lowest, floor_y)
			highest = maxi(highest, top)
			for y in range(floor_y, top + 1):
				contiguous = contiguous and data[Integrity.index_of(Vector3i(x, y, z))] != Catalog.BlockType.AIR
	var flat_edges := 0
	var cliff_edges := 0
	var max_cliff := 0
	for z in range(1, Integrity.SIZE_Z - 2):
		for x in range(1, Integrity.SIZE_X - 2):
			var id := x + Integrity.SIZE_X * z
			if heights[id] == -1:
				continue
			for next_id in [id + 1, id + Integrity.SIZE_X]:
				if heights[next_id] != -1:
					var difference := absi(heights[next_id] - heights[id])
					flat_edges += int(difference == 0)
					cliff_edges += int(difference >= step)
					max_cliff = maxi(max_cliff, difference)
	var visited := PackedByteArray()
	visited.resize(heights.size())
	var queue := PackedInt32Array()
	queue.resize(heights.size())
	var largest := 0
	var span := 0
	for id in range(heights.size()):
		if heights[id] == -1 or visited[id] != 0:
			continue
		var head := 0
		var tail := 1
		queue[0] = id
		visited[id] = 1
		var min_x := Integrity.SIZE_X
		var max_x := 0
		var min_z := Integrity.SIZE_Z
		var max_z := 0
		while head < tail:
			var current := queue[head]
			head += 1
			var x := current % Integrity.SIZE_X
			var z := floori(float(current) / float(Integrity.SIZE_X))
			min_x = mini(min_x, x)
			max_x = maxi(max_x, x)
			min_z = mini(min_z, z)
			max_z = maxi(max_z, z)
			for next_id in [current - 1, current + 1, current - Integrity.SIZE_X, current + Integrity.SIZE_X]:
				if next_id >= 0 and next_id < heights.size() and visited[next_id] == 0 and heights[next_id] == heights[id]:
					visited[next_id] = 1
					queue[tail] = next_id
					tail += 1
		if tail > largest:
			largest = tail
			span = mini(max_x - min_x + 1, max_z - min_z + 1)
	var widest_slice := 0
	for count in slices:
		widest_slice = maxi(widest_slice, count)
	return {"all_heights_quantized": quantized, "level_count": levels.size(), "flat_edges": flat_edges,
		"cliff_edges": cliff_edges, "max_cliff": max_cliff, "largest_flat_patch": largest,
		"largest_flat_span": span, "lowest": lowest, "highest": highest,
		"lowest_slice": slices[lowest], "widest_slice": widest_slice, "contiguous_columns": contiguous}


func _test_actual_startup() -> void:
	root.size = Vector2i(1280, 800)
	var scene := load("res://scenes/main.tscn").instantiate() as Node3D
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.island_seed = 12345
	world.preset = 7
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.audio_feedback_enabled = false
	_check(world.has_signal("world_ready") and world.has_method("is_world_loading"), "world exposes an asynchronous initial-load readiness gate")
	if world.has_signal("world_ready"):
		world.connect("world_ready", _on_test_world_ready)
	var started := Time.get_ticks_usec()
	root.add_child(scene)
	current_scene = scene
	_metrics["add_to_tree_block_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
	var loading_frames := 0
	var previous_tick := Time.get_ticks_usec()
	var max_gap := 0
	var loading_peak_memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var loading_agents_held := true
	var initial_agent_positions: Dictionary = {}
	while world.has_method("is_world_loading") and bool(world.call("is_world_loading")):
		for worker: WorkerAI in world.get_workers():
			var id := worker.get_instance_id()
			if initial_agent_positions.has(id):
				loading_agents_held = loading_agents_held and worker.global_position.is_equal_approx(initial_agent_positions[id])
			else:
				initial_agent_positions[id] = worker.global_position
		await process_frame
		loading_frames += 1
		var tick := Time.get_ticks_usec()
		max_gap = maxi(max_gap, tick - previous_tick)
		previous_tick = tick
		loading_peak_memory = maxi(loading_peak_memory, int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		if tick - started > 1200000000:
			_check(false, "initial chunk loading completes within the test watchdog")
			break
	_metrics["actual_startup_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
	_metrics["loading_process_frames"] = loading_frames
	_metrics["max_loading_frame_gap_ms"] = float(max_gap) / 1000.0
	_metrics["loading_peak_static_memory_bytes"] = loading_peak_memory
	_check(loading_frames >= 2, "render/process frames continue while initial chunks are generated")
	_check(loading_agents_held, "agents remain stationary while terrain collision chunks are incomplete")
	_check(_ready_signal_count == 1, "world_ready is emitted exactly once for initial generation")
	world.get_enemy_spawner().spawning_enabled = false
	scene.get_node("PlayerController").set_physics_process(false)
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var workers := world.get_workers()
	_check(workers.size() == 4, "new world starts with exactly four workers")
	var cells: Dictionary = {}
	for worker: WorkerAI in workers:
		worker.autonomy_enabled = false
		_check(worker.role == WorkerAI.Role.CIVILIAN and worker.health > 0, "initial worker is a living civilian")
		_check(nav.is_walkable(worker.current_cell) and not cells.has(worker.current_cell), "initial worker has a unique safe walkable cell")
		cells[worker.current_cell] = true
	_check(world.get_node("Debris").get_child_count() == 0, "no free starting resources are spawned")
	_check(world.get_warehouse().get_stockpile_cells().is_empty(), "no free storage structures are present")
	var safe_base := true
	for z in range(-1, 2):
		for x in range(-1, 2):
			var cell := world.base_cell + Vector3i(x, 0, z)
			safe_base = safe_base and world.get_voxel_material(cell) == Catalog.BlockType.DIRT \
				and world._top_cell(cell.x, cell.z) == cell and world.tree_at(cell) == null
	_check(safe_base, "crystal and four civilians occupy a flat 3x3 patch with no trees or ore")
	var trees := world.get_node("Environment").get_children()
	_check(trees.size() >= 300, "larger island supports hundreds of trees")
	var tree_conflicts := false
	for tree: TreeEntity in trees:
		tree_conflicts = tree_conflicts or world.get_voxel_material(tree.cell) != Catalog.BlockType.DIRT
	_check(not tree_conflicts, "trees do not overlap surface ore")
	var surface_ore := 0
	for z in range(1, Integrity.SIZE_Z - 1):
		for x in range(1, Integrity.SIZE_X - 1):
			var cell := world._top_cell(x, z)
			surface_ore += int(world.get_voxel_material(cell) == Catalog.BlockType.ORE)
	_check(surface_ore >= 150, "surface deposits scale automatically with the larger footprint")
	var spawn := world.get_enemy_spawner().spawn_cell
	_check(nav.is_walkable(spawn), "enemy spawn remains on a walkable plateau")
	_check(not nav.find_path(spawn, world.base_cell).is_empty(), "enemy spawn can reach the crystal despite steep cliffs")
	_check(Vector2(spawn.x - world.base_cell.x, spawn.z - world.base_cell.z).length() >= 15.0, "enemy spawn is outside the base's immediate neighborhood")
	_check(world.last_updated_render_chunks == 256 and world._render_chunks.size() <= 256,
		"8 x 4 x 8 regions are scanned while empty chunks omit scene nodes and physics bodies")
	_check(not world.is_chunk_update_pending(), "initial chunk barrier completes before autonomous agents start")
	var chunks_valid := true
	var triangles := 0
	var nonempty := 0
	for key: Vector3i in world._render_chunks:
		var record: Dictionary = world._render_chunks[key]
		chunks_valid = chunks_valid and key.x >= 0 and key.x < 8 and key.y >= 0 and key.y < 4 and key.z >= 0 and key.z < 8
		if record.mesh.mesh != null:
			nonempty += 1
			triangles += record.faces.size() / 3
			chunks_valid = chunks_valid and record.body_rid.is_valid() and record.shape_rid.is_valid()
	_check(chunks_valid and nonempty > 80, "populated chunks have valid direct PhysicsServer3D bodies and shapes")
	_check(triangles < 300000, "greedy geometry remains far below a cube-per-voxel representation")
	var rig := scene.get_node("CameraBase") as RTSCameraController
	rig.controls_enabled = false
	var camera := rig.get_node("CameraElevation/Camera3D") as Camera3D
	_check(camera.position.z >= 150.0 and rig.max_zoom >= camera.position.z, "default overview zoom accommodates the monumental island")
	_check(camera.global_position.y > world.to_global(Vector3(world.base_cell)).y, "initial camera is above the island")
	var fog := scene.get_node("IslandLighting/VoidFog") as FogVolume
	var fog_top := world.to_local(fog.global_position).y + fog.size.y * 0.5
	_check(fog.size.x >= 128.0 and is_equal_approx(fog_top, 32.0), "local underside fog scales to the new world dimensions")
	_metrics["tree_count"] = trees.size()
	_metrics["surface_ore_columns"] = surface_ore
	_metrics["navigation_points"] = nav.astar.get_point_count()
	_metrics["siege_points"] = nav.siege_astar.get_point_count()
	_metrics["chunk_records"] = world._render_chunks.size()
	_metrics["nonempty_chunks"] = nonempty
	_metrics["collision_triangles"] = triangles
	_metrics["initial_chunk_enqueue_ms"] = float(world.last_chunk_enqueue_usec) / 1000.0
	_metrics["last_collision_upload_ms"] = float(world.last_collision_upload_usec) / 1000.0
	_metrics["allocated_static_memory_bytes"] = Performance.get_monitor(Performance.MEMORY_STATIC)
	print("STARTUP: %s" % JSON.stringify(_metrics))
	for frame in range(15):
		await physics_frame
		await process_frame
	var surviving := world.get_workers()
	_check(surviving.size() == 4, "four workers remain alive after real Jolt physics ticks")
	for worker: WorkerAI in surviving:
		_check(worker.is_on_floor(), "new worker rests on the generated chunk collider")
	for frame in range(30):
		await physics_frame
	# Performance monitors refresh at their own rate. This is an observation,
	# not a per-frame distribution or a guarantee for another CPU/GPU.
	_metrics["idle_physics_process_monitor_ms"] = float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	if _capture:
		scene.get_node("HUD").hide()
		scene.get_node("MainHUD").hide()
		rig.set_view(world.to_global(Vector3(64.0, 30.0, 64.0)), 40.0, -35.0, 176.0, true)
		await _capture_view("overview")
		rig.max_pitch_degrees = 60.0
		rig.set_view(world.to_global(Vector3(64.0, 22.0, 64.0)), 220.0, 14.0, 150.0, true)
		await _capture_view("underside")
	current_scene = null
	scene.free()
	await process_frame


func _capture_view(name: String) -> void:
	for frame in range(24):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(not image.is_empty(), "GPU produced an image of %s" % name)
	_check(image.save_png("res://output/monumental-island-%s.png" % name) == OK, "saved actual GPU %s screenshot" % name)
	_check(image.get_pixel(8, 8) != image.get_pixel(image.get_width() / 2, image.get_height() / 2), "GPU %s image contains visible terrain" % name)


func _on_test_world_ready() -> void:
	_ready_signal_count += 1
