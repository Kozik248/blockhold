extends SceneTree
## Duże transakcje A*: budżety, bezpieczne przerwania i odroczony cache oblężeń.

const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _run() -> void:
	_test_small_and_batched_edits()
	await _test_bridge_interrupt()
	_test_siege_initialization_and_mid_build_edits()
	_test_occupancy_and_reset()
	_test_raw_duplicates_and_edge_phase_edits()
	if _failures == 0:
		print("PASS: navigation time slicing (%d checks)." % _checks)
	else:
		printerr("FAIL: navigation time slicing: %d failed / %d checks." % [_failures, _checks])
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _empty() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	return data


func _put(data: PackedByteArray, cell: Vector3i, value: Catalog.BlockType = Catalog.BlockType.STONE) -> void:
	data[Integrity.index_of(cell)] = value


func _new_nav(parent: Node, data: PackedByteArray) -> VoxelPathfinder:
	var nav := Pathfinder.new()
	parent.add_child(nav)
	nav.set_process(false) # Test deterministycznie steruje pojedynczymi klatkami.
	nav.synchronous_update_limit = 8
	nav.navigation_operations_per_frame = 7
	nav.navigation_time_budget_usec = 100000
	nav.rebuild(data)
	return nav


func _graphs_match(a: AStar3D, b: AStar3D) -> bool:
	var a_ids := a.get_point_ids()
	var b_ids := b.get_point_ids()
	a_ids.sort()
	b_ids.sort()
	if a_ids != b_ids:
		return false
	for point_id in a_ids:
		if not a.get_point_position(point_id).is_equal_approx(b.get_point_position(point_id)):
			return false
		var a_neighbors := a.get_point_connections(point_id)
		var b_neighbors := b.get_point_connections(point_id)
		a_neighbors.sort()
		b_neighbors.sort()
		if a_neighbors != b_neighbors:
			return false
	return true


func _test_small_and_batched_edits() -> void:
	var data := _empty()
	for x in range(1, 33):
		for z in range(1, 9):
			_put(data, Vector3i(x, 3, z))
	var nav := _new_nav(root, data)
	var source := Vector3i(1, 3, 1)
	var target := Vector3i(32, 3, 1)
	var path := nav.find_path(source, target)
	_check(not path.is_empty(), "initial normal path is available immediately")
	var single := Vector3i(31, 3, 8)
	_put(data, single, Catalog.BlockType.AIR)
	nav.update_cells(data, [single, single])
	_check(not nav.is_update_pending() and nav.last_update_cell_count == 4,
		"small duplicate edit retains synchronous latency and deduplicated supports")
	var changed: Array[Vector3i] = []
	for x in range(8, 17):
		var cell := Vector3i(x, 3, 4)
		_put(data, cell, Catalog.BlockType.AIR)
		changed.append(cell)
		changed.append(cell)
	var notifications := [0]
	nav.graph_changed.connect(func(): notifications[0] += 1)
	nav.update_cells(data, changed)
	_check(nav.is_update_pending() and nav._pending_dirty.is_empty(),
		"large edit queues raw cells without expanding all supports in the caller tick")
	_check(notifications[0] == 1, "batch invalidates active paths synchronously once")
	_check(nav.find_path(source, target).is_empty() and not nav.is_path_valid(path),
		"queries and existing paths cannot consume a partially updated graph")
	_check(not nav.is_walkable(changed[0]), "walkability reads the latest snapshot before any slice")
	nav._process(1.0 / 60.0)
	_check(nav.last_slice_operation_count == 7 and nav.is_update_pending(),
		"one frame respects the point-operation cap and cannot finish the large batch")
	# Zmiana w trakcie przebudowy ma zostać scalona, również nowy schodek.
	var restored := changed[0]
	_put(data, restored)
	var stair := Vector3i(12, 4, 2)
	_put(data, stair, Catalog.BlockType.STAIRS)
	nav.update_cells(data, [restored, stair, restored])
	_check(notifications[0] == 1 and nav.is_update_pending(),
		"edits during a batch coalesce without exposing an intermediate revision")
	_check(nav._solid(restored) and not nav.is_walkable(restored),
		"coalesced restoration updates bytes immediately while public movement remains blocked")
	# Brak aliasowania bufora źródłowego: niezgłoszony bajt nie zmienia grafu.
	var unreported := Vector3i(2, 3, 8)
	_put(data, unreported, Catalog.BlockType.AIR)
	_check(nav._solid(unreported), "world data does not alias the pathfinder snapshot")
	_put(data, unreported)
	var frames := 0
	var obeyed_budget := true
	while nav.is_update_pending() and frames < 1000:
		nav._process(1.0 / 60.0)
		obeyed_budget = obeyed_budget and nav.last_slice_operation_count <= 7
		frames += 1
	_check(frames > 1 and frames < 1000 and obeyed_budget, "large update completes over bounded frame slices")
	_check(notifications[0] == 2, "one ready notification follows all coalesced edits")
	var reference := Pathfinder.new()
	reference.rebuild(data)
	_check(_graphs_match(nav.astar, reference.astar), "batched graph equals a fresh rebuild including mid-batch edits")
	_check(not nav.find_path(source, target).is_empty(), "stable graph resumes normal path queries")
	# Czas jest limitem miękkim: kończymy rozpoczętą operację, nie całą fazę.
	for cell in changed:
		_put(data, cell)
	nav.update_cells(data, changed)
	nav.navigation_operations_per_frame = 4096
	nav.navigation_time_budget_usec = 1
	nav._process(1.0 / 60.0)
	_check(nav.last_slice_operation_count >= 1 and nav.last_slice_operation_count < 4096 \
		and nav.is_update_pending(), "elapsed-time budget stops a slice before its operation cap")
	nav.flush_updates()
	_check(not nav.is_update_pending(), "loading barrier finishes all ordinary updates without waiting for frames")
	reference.rebuild(data)
	_check(_graphs_match(nav.astar, reference.astar), "flush barrier preserves the exact normal graph")
	reference.free()
	nav.free()


func _test_bridge_interrupt() -> void:
	# A real capsule and live voxel collider are required now that movement
	# always uses CharacterBody3D gravity instead of absolute interpolation.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node3D = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.preset = 0
	root.add_child(scene)
	world.set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	var ground: StaticBody3D = scene.get_node("Ground")
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	var data := _empty()
	for x in range(1, 12):
		_put(data, Vector3i(x, 3, 2))
	world.voxels = data
	world._rebuild_static()
	var nav: VoxelPathfinder = world.get_node("VoxelPathfinder")
	nav.set_process(false)
	nav.synchronous_update_limit = 8
	nav.navigation_operations_per_frame = 7
	nav.navigation_time_budget_usec = 100000
	nav.rebuild(data)
	var worker: WorkerAI = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	_check(worker.reset_to(Vector3i(1, 3, 2)), "worker is placed on the physical bridge")
	for _frame in range(120):
		await physics_frame
		if worker.is_on_floor():
			break
	_check(worker.is_on_floor(), "bridge fixture establishes real Jolt floor contact")
	_check(worker.move_to(Vector3i(11, 3, 2)),
		"worker starts an intact bridge route")
	for _frame in range(4):
		await physics_frame
	var before := worker.global_position
	var changed: Array[Vector3i] = []
	for x in range(5, 9):
		var cell := Vector3i(x, 3, 2)
		_put(data, cell, Catalog.BlockType.AIR)
		changed.append(cell)
	world.voxels = data
	world._rebuild_static()
	nav.update_cells(data, changed)
	_check(nav.is_update_pending() and not worker.is_moving,
		"large bridge collapse cancels movement before the first update frame")
	_check(worker.global_position.is_equal_approx(before), "interrupt does not teleport an in-flight worker")
	_check(not nav.can_step(Vector3i(4, 3, 2), Vector3i(5, 3, 2)),
		"per-step safety rejects the removed support while graph mutation waits")
	for _frame in range(6):
		await physics_frame
	_check(Vector2(worker.global_position.x, worker.global_position.z).distance_to(Vector2(before.x, before.z)) < 0.001
		and absf(worker.global_position.y - before.y) < 0.01 and worker.is_on_floor(),
		"cancelled worker cannot advance while real physics preserves floor contact")
	nav.flush_updates()
	_check(nav.find_path(Vector3i(1, 3, 2), Vector3i(11, 3, 2)).is_empty(),
		"completed graph does not invent an edge across the destroyed bridge")
	scene.free()
	await process_frame


func _test_siege_initialization_and_mid_build_edits() -> void:
	var data := _empty()
	for x in range(1, 33):
		for z in range(1, 17):
			_put(data, Vector3i(x, 3, z))
	for y in range(4, 7):
		for z in range(1, 17):
			_put(data, Vector3i(15, y, z))
	var nav := _new_nav(root, data)
	var source := Vector3i(2, 3, 8)
	var target := Vector3i(31, 3, 8)
	_check(nav.find_path(source, target).is_empty(), "siege fixture has an enclosed ordinary route")
	_check(nav.find_siege_path(source, target).is_empty() and nav.is_update_pending() \
		and nav.siege_full_rebuild_count == 0, "first large siege query schedules cache work instead of blocking AI")
	nav._process(1.0 / 60.0)
	_check(nav.last_slice_operation_count == 7 and nav.siege_astar.get_point_count() <= 7,
		"first siege frame creates at most its bounded number of support points")
	_check(nav.find_siege_path(source, target).is_empty(), "partial siege cache is never published")
	var changed: Array[Vector3i] = []
	for z in range(7, 10):
		for y in range(4, 7):
			var cell := Vector3i(15, y, z)
			_put(data, cell, Catalog.BlockType.AIR)
			changed.append(cell)
	nav.update_cells(data, changed)
	_check(nav.find_siege_path(source, target).is_empty(), "world edits during siege build keep the query barrier closed")
	nav.flush_updates(true)
	_check(not nav.is_update_pending() and nav.siege_full_rebuild_count == 1,
		"load barrier finishes one full siege build and its coalesced corrections")
	var path := nav.find_siege_path(source, target)
	_check(not path.is_empty() and path.front() == source and path.back() == target,
		"stable siege cache becomes queryable without another full build")
	var reference := Pathfinder.new()
	reference.rebuild(data)
	reference._ensure_siege_graph()
	_check(_graphs_match(nav.astar, reference.astar), "ordinary coalesced siege-edit graph equals full rebuild")
	_check(_graphs_match(nav.siege_astar, reference.siege_astar), "cache handles removed candidates during its initial point phase")
	# Pozostały duży zakres lokalnych zmian również nie synchronizuje w A* query.
	changed.clear()
	for x in range(22, 31):
		var cell := Vector3i(x, 4, 8)
		_put(data, cell)
		changed.append(cell)
	nav.update_cells(data, changed)
	nav.flush_updates()
	_check(nav.find_siege_path(source, target).is_empty() and nav.is_update_pending(),
		"large local siege refresh is deferred until sliced instead of rebuilt in a query")
	nav.flush_updates()
	reference.rebuild(data)
	reference._ensure_siege_graph()
	_check(_graphs_match(nav.siege_astar, reference.siege_astar) and nav.siege_full_rebuild_count == 1,
		"large local siege batch preserves incremental cache and graph equivalence")
	reference.free()
	nav.free()


func _test_occupancy_and_reset() -> void:
	var data := _empty()
	var plates: Array[Vector3i] = []
	for x in range(1, 17):
		var plate := Vector3i(x, 4, 3)
		_put(data, plate, Catalog.BlockType.STOCKPILE)
		plates.append(plate)
	var nav := _new_nav(root, data)
	nav.set_stockpile_occupancy(plates)
	_check(nav.is_update_pending() and nav.is_stockpile_blocked(plates[0]),
		"large pallet occupancy batch immediately updates safety mask and defers graph mutations")
	nav.flush_updates()
	_check(nav.astar.get_point_count() == 0, "occupied stockpile tiles disappear from the normal graph")
	var empty_cells: Array[Vector3i] = []
	nav.set_stockpile_occupancy(empty_cells)
	_check(nav.is_update_pending() and nav._is_walkable_snapshot(plates[0]) \
		and not nav.is_walkable(plates[0]), "bulk stack removal reopens snapshot but waits for atomic publication")
	nav.flush_updates(true)
	_check(nav.astar.get_point_count() == 16 and nav.siege_astar.get_point_count() == 16,
		"loading barrier reconstructs both graphs after stack removal")
	var trees: Array[Vector3i] = []
	for plate in plates:
		trees.append(plate + Vector3i.UP)
	nav.set_tree_occupancy(trees)
	_check(nav.is_update_pending() and not nav.is_walkable(plates[0]),
		"large tree mask is time sliced with an immediately safe snapshot")
	nav._process(1.0 / 60.0)
	nav.rebuild(_empty())
	_check(not nav.is_update_pending() and nav.last_slice_operation_count == 0,
		"new-world rebuild clears ordinary and siege queued work")
	nav._process(1.0 / 60.0)
	_check(nav.astar.get_point_count() == 0 and nav.last_slice_operation_count == 0,
		"a later process frame cannot resurrect points from the previous world")
	# Zmiana sceny podczas pierwszego cache oblężenia ma ten sam bezpieczny reset.
	nav.set_tree_occupancy(empty_cells)
	nav.rebuild(data)
	nav.find_siege_path(plates[0], plates[-1])
	_check(nav.is_update_pending(), "large initial cache job is active before reset")
	nav.rebuild(_empty())
	nav.flush_updates()
	_check(not nav.is_update_pending() and nav.astar.get_point_count() == 0,
		"reset also abandons unfinished lazy siege initialization")
	nav.free()


func _test_raw_duplicates_and_edge_phase_edits() -> void:
	var data := _empty()
	for x in range(1, 20):
		_put(data, Vector3i(x, 3, 3))
	var nav := _new_nav(root, data)
	var edited := Vector3i(8, 3, 3)
	_put(data, edited, Catalog.BlockType.AIR)
	var repeated: Array[Vector3i] = []
	for duplicate in range(40):
		repeated.append(edited)
	nav.update_cells(data, repeated)
	repeated.clear() # Kolejka musi posiadać własną kopię danych zgłoszenia.
	nav.flush_updates()
	_check(nav.last_update_cell_count == 1 and not nav._solid(edited),
		"raw duplicate burst retires its original point and skips empty lower supports even when caller clears its array")
	var invalid: Array[Vector3i] = []
	for index in range(20):
		invalid.append(Vector3i(-index - 1, 0, 0))
	nav.update_cells(data, invalid)
	nav.flush_updates()
	_check(not nav.is_update_pending() and nav.astar.get_point_count() == 18,
		"a large all-out-of-bounds burst terminates without changing the graph")
	var changed: Array[Vector3i] = []
	for x in range(10, 19):
		var cell := Vector3i(x, 4, 3)
		_put(data, cell)
		changed.append(cell)
	nav.update_cells(data, changed)
	var slices := 0
	while nav._refresh_phase != 2 and nav.is_update_pending() and slices < 1000:
		nav._process(1.0 / 60.0)
		slices += 1
	_check(nav.is_update_pending() and nav._refresh_phase == 2,
		"fixture reaches partial edge reconnection phase before the second edit")
	_put(data, edited)
	var floor_deleted := Vector3i(3, 3, 3)
	_put(data, floor_deleted, Catalog.BlockType.AIR)
	nav.update_cells(data, [edited, floor_deleted])
	_check(nav.find_path(Vector3i(1, 3, 3), Vector3i(19, 3, 3)).is_empty(),
		"mid-edge-phase changes keep the query barrier closed")
	nav.flush_updates(true)
	var reference := Pathfinder.new()
	reference.rebuild(data)
	reference._ensure_siege_graph()
	_check(_graphs_match(nav.astar, reference.astar),
		"edits arriving after disconnect phase reconstruct correct normal edges")
	_check(_graphs_match(nav.siege_astar, reference.siege_astar),
		"raw duplicate and edge-phase coalescing preserve the exact weighted cache")
	reference.free()
	nav.free()
