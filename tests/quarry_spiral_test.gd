extends SceneTree
## Independent clockwise perimeter reference plus actual AStar/Jolt escape.
## --headless --path . --script res://tests/quarry_spiral_test.gd

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _check(condition: bool, description: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)
	return condition


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("FAIL: quarry spiral suite timed out")
		quit(1)


func _run() -> void:
	_watchdog()
	_test_perimeter_and_support()
	await _test_iterator_and_completion()
	_test_whole_blocks_and_overlap()
	_test_pending_mine_guard()
	_test_move_resize_and_save()
	await _test_autonomous_excavation()
	await _test_physical_escape(Vector3i(3, 8, 3))
	await _test_physical_escape(Vector3i(5, 12, 5))
	completed = true
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	print("%s: quarry spiral (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _world(scene: Node) -> VoxelWorldManager:
	return scene.get_node("VoxelWorldManager") as VoxelWorldManager


func _stairs(world: VoxelWorldManager, top: Vector3i, size: Vector3i) -> TaskMarker3D:
	var marker := Fixture.marker(world, top, size, true)
	marker.set_process(false)
	return marker


func _reference_ring(top: Vector3i, size: Vector3i) -> Array[Vector3i]:
	# Independent implementation walks four edges and excludes repeated corners.
	var cells: Array[Vector3i] = []
	for x in range(size.x):
		cells.append(top + Vector3i(x, 0, 0))
	for z in range(1, size.z):
		cells.append(top + Vector3i(size.x - 1, 0, z))
	for x in range(size.x - 2, -1, -1):
		cells.append(top + Vector3i(x, 0, size.z - 1))
	for z in range(size.z - 2, 0, -1):
		cells.append(top + Vector3i(0, 0, z))
	return cells


func _test_perimeter_and_support() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var top := Vector3i(6, 30, 6)
	for footprint: Vector3i in [Vector3i(3, 8, 3), Vector3i(5, 14, 4), Vector3i(9, 20, 3)]:
		var marker := _stairs(world, top, footprint)
		var ring := _reference_ring(top, marker.volume)
		_check(ring.size() == 2 * (footprint.x + footprint.z) - 4,
			"rectangular perimeter has each corner exactly once: %s" % footprint)
		var topology_valid := true
		for i in range(ring.size()):
			topology_valid = topology_valid and (ring[i] - ring[(i + 1) % ring.size()]).length_squared() == 1
		_check(topology_valid, "clockwise reference perimeter is a continuous cardinal cycle")
		for depth in range(marker.volume.y):
			var actual := 0
			var layer_matches := true
			for x in range(marker.volume.x):
				for z in range(marker.volume.z):
					var cell := top + Vector3i(x, -depth, z)
					var perimeter_index := ring.find(Vector3i(cell.x, top.y, cell.z))
					var expected := perimeter_index >= 0 and perimeter_index <= depth
					var protected := marker.is_stair_block(cell)
					actual += 1 if protected else 0
					layer_matches = layer_matches and expected == protected
			_check(layer_matches and actual == depth + 1,
				"depth %d protects its tread and every higher tread's support column in %s" % [depth, footprint])
		var outside_ok := true
		for outside: Vector3i in [top + Vector3i.LEFT, top + Vector3i.UP,
			top + Vector3i(0, -marker.volume.y, 0), top + Vector3i(marker.volume.x, 0, 0),
			top + Vector3i(0, 0, marker.volume.z)]:
			outside_ok = outside_ok and not marker.is_stair_block(outside)
		_check(outside_ok, "stair predicate rejects cells outside all six volume limits")
		marker.remove_marker()
	var direct_mine := Fixture.marker(world, top, Vector3i.ONE)
	_check(not direct_mine.preserve_stairs and not direct_mine.is_stair_block(top),
		"a single-cell Mine order still excavates its chosen block")
	scene.free()


func _fill(world: VoxelWorldManager, top: Vector3i, size: Vector3i) -> void:
	for depth in range(size.y):
		for z in range(size.z):
			for x in range(size.x):
				Fixture.set_cell(world, top + Vector3i(x, -depth, z), C.BlockType.STONE)


func _test_iterator_and_completion() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var top := Vector3i(8, 6, 8)
	var marker := _stairs(world, top, Vector3i(3, 4, 3))
	_fill(world, top, marker.volume)
	var first := marker.get_next_subtask(101)
	_check(first == top + Vector3i.RIGHT and not marker.is_stair_block(first),
		"top-down iterator skips the entrance corner and issues the next unprotected top block")
	marker.release_claim(101)
	var remaining_top: Array[Vector3i] = []
	for z in range(3):
		for x in range(3):
			var cell := top + Vector3i(x, 0, z)
			if not marker.is_stair_block(cell):
				remaining_top.append(cell)
	var blocked := marker.get_next_subtask(101, remaining_top)
	_check(blocked == TaskMarker3D.INVALID_CELL and marker.has_remaining_blocks(),
		"unreachable unprotected top cells still block deeper mining")
	for cell: Vector3i in remaining_top:
		Fixture.set_cell(world, cell, C.BlockType.AIR)
	var lower := marker.get_next_subtask(101)
	_check(lower.y == top.y - 1 and not marker.is_stair_block(lower),
		"protected entrance column does not prevent descent after all mineable top cells are gone")
	marker.release_claim(101)
	var previous_y := top.y
	var mined := 8
	var ordered_and_safe := true
	while true:
		var target := marker.get_next_subtask(101)
		if target == TaskMarker3D.INVALID_CELL:
			break
		ordered_and_safe = ordered_and_safe and target.y <= previous_y and not marker.is_stair_block(target)
		previous_y = target.y
		Fixture.set_cell(world, target, C.BlockType.AIR)
		marker.release_claim(101)
		mined += 1
	_check(ordered_and_safe and mined == 36 - (1 + 2 + 3 + 4),
		"every permitted voxel is mined exactly once in non-increasing Y order")
	_check(not marker.has_remaining_blocks(), "only protected stairs remain, so mining volume is complete")
	var intact := true
	for depth in range(marker.volume.y):
		for cell: Vector3i in _reference_ring(top, marker.volume):
			var candidate := cell + Vector3i.DOWN * depth
			if marker.is_stair_block(candidate):
				intact = intact and world.get_voxel_material(candidate) == C.BlockType.STONE
	_check(intact, "top-down completion preserves all tread support columns")
	marker.hold_worker(101)
	_check(not marker.check_completion(), "last mined resource delivery keeps the flag alive despite only protected terrain remaining")
	marker.clear_worker_hold(101)
	_check(marker.check_completion(), "flag completes once no mineable blocks or outstanding haul holds remain")
	await process_frame
	_check(world.get_task_markers().is_empty(), "completed staircase quarry unregisters its flag")
	scene.free()


func _test_whole_blocks_and_overlap() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var top := Vector3i(8, 5, 8)
	var marker := _stairs(world, top, Vector3i(3, 3, 3))
	var large_anchor := top + Vector3i.LEFT
	world._register_block(large_anchor, C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE)
	_check(marker.is_stair_block(top) and not marker.is_stair_block(large_anchor),
		"large brick fixture overlaps a protected tread only through its secondary voxel")
	_check(marker.get_next_subtask(100) == TaskMarker3D.INVALID_CELL and not marker.has_remaining_blocks(),
		"iterator protects the entire grouped brick when any occupied voxel forms a stair")
	var loose_mine := Fixture.marker(world, top, Vector3i.ONE)
	_check(loose_mine.get_next_subtask(101) == TaskMarker3D.INVALID_CELL,
		"an overlapping single-cell flag cannot remove another quarry's protected support")
	_check(manager.add_mine_task(large_anchor) < 0,
		"legacy loose task API also refuses to remove a globally protected whole brick")
	scene.free()


func _test_move_resize_and_save() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var top := Vector3i(8, 25, 8)
	var marker := _stairs(world, top, Vector3i(1, 40, 2))
	_check(marker.volume == Vector3i(3, 8, 3),
		"small quarry requests clamp XZ to 3 and depth to one supported perimeter circuit")
	var old_revision := marker.revision
	marker.set_volume(Vector3i(5, 30, 4))
	_check(marker.volume == Vector3i(5, 14, 4) and marker.revision > old_revision,
		"resize recalculates spiral perimeter depth and invalidates prior claims")
	var new_top := Vector3i(12, 25, 13)
	marker.relocate(new_top)
	_check(not marker.is_stair_block(top) and marker.is_stair_block(new_top),
		"relocation computes stairs relative to the new quarry rather than the previous origin")
	marker.relocate(Vector3i(world.SIZE_X - 1, 25, world.SIZE_Z - 1))
	_check(marker.volume.x >= 3 and marker.volume.z >= 3
		and marker.anchor.x + marker.volume.x <= world.SIZE_X
		and marker.anchor.z + marker.volume.z <= world.SIZE_Z,
		"array-edge movement keeps an in-bounds 3x3 quarry rather than a clipped 1x1 trap")
	_fill(world, marker.anchor, marker.volume)
	Fixture.sync(world)
	var snapshot := world.serialize()
	var saved_volume := marker.volume
	_check(snapshot.task_markers[0].get("preserve_stairs", false)
		and Validator.validate(snapshot) == OK, "save definition persists staircase protection and passes validation")
	var wrong_mode := snapshot.duplicate(true)
	wrong_mode.task_markers[0].preserve_stairs = "true"
	_check(Validator.validate(wrong_mode) != OK, "corrupt stair-mode values cannot silently convert a saved flag")
	var too_small := snapshot.duplicate(true)
	too_small.task_markers[0].volume = Vector3i.ONE
	_check(Validator.validate(too_small) != OK, "saved full quarries smaller than 3x3 fail validation before world mutation")
	var too_deep := snapshot.duplicate(true)
	too_deep.task_markers[0].anchor = top
	too_deep.task_markers[0].volume = Vector3i(3, 9, 3)
	_check(Validator.validate(too_deep) != OK, "saved overlapping second-circuit spiral depth is rejected")
	_check(world.deserialize(snapshot) == OK, "saved staircase quarry restores through the existing world pipeline")
	var restored := world.get_task_markers()[0]
	_check(restored.preserve_stairs and restored.volume == saved_volume,
		"loading retains stair mode, footprint and its safe depth cap")
	var legacy := snapshot.duplicate(true)
	legacy.task_markers[0].erase("preserve_stairs")
	legacy.task_markers[0].volume = Vector3i.ONE
	_check(Validator.validate(legacy) == OK and world.deserialize(legacy) == OK,
		"pre-refactor small saved flags remain valid single-cell Mine orders")
	_check(not world.get_task_markers()[0].preserve_stairs and world.get_task_markers()[0].volume == Vector3i.ONE,
		"legacy tiny flags are inferred as direct Mine without silently expanding their saved target")
	scene.free()


func _test_pending_mine_guard() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var target := Vector3i(8, 1, 8)
	Fixture.set_cell(world, target, C.BlockType.STONE)
	Fixture.sync(world)
	worker.autonomy_enabled = true
	var mine := Fixture.marker(world, target, Vector3i.ONE)
	manager.assign_marker(worker, mine)
	worker._attach_marker(mine)
	worker.current_task = manager.get_marker_task(worker)
	worker.state = WorkerAI.State.WORKING
	var old_id: int = worker.current_task.id
	worker._finish_marker_mine()
	_check(world._marker_mine_orders.size() == 1 and worker._marker_spawn_pending,
		"completed mining creates a real world deletion ticket before a new protection zone is placed")
	var quarry := _stairs(world, target, Vector3i(3, 2, 3))
	world._physics_process(0.0)
	_check(quarry.is_stair_block(target) and world.get_voxel_material(target) == C.BlockType.STONE
		and not manager.owns_task(old_id, worker.get_instance_id()),
		"commit-time guard cancels a previously queued MINE that newly became a protected stair")
	_check(not worker._marker_spawn_pending and world.get_node("Debris").get_child_count() == 0,
		"rejected stair removal finishes its async wait without fake loot or an endless pending callback")
	scene.free()


func _until(predicate: Callable, frames: int = 2200) -> bool:
	for frame in range(frames):
		await physics_frame
		if predicate.call():
			return true
	return false


func _test_autonomous_excavation() -> void:
	var scene := Fixture.create(self, true)
	var world := _world(scene)
	var top := Vector3i(6, 8, 6)
	var size := Vector3i(3, 4, 3)
	for y in range(top.y + 1):
		for z in range(1, 17):
			for x in range(1, 17):
				Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.DIRT)
	Fixture.sync(world)
	var marker := _stairs(world, top, size)
	marker.set_process(true)
	var retained: Array[Vector3i] = []
	var excavated: Array[Vector3i] = []
	for depth in range(size.y):
		for z in range(size.z):
			for x in range(size.x):
				var cell := top + Vector3i(x, -depth, z)
				(retained if marker.is_stair_block(cell) else excavated).append(cell)
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.reset_to(top + Vector3i.LEFT)
	worker.move_speed = 6.0
	worker.ai_tick_interval = 1
	worker.autonomy_enabled = true
	worker.command_assign_marker(marker)
	var safe_orders := true
	var saw_deep_mine := false
	var finished := false
	for frame in range(14000):
		await physics_frame
		if worker.current_task.get("type", -1) == TaskManager.TaskType.MINE:
			var target: Vector3i = worker.current_task.target_cell
			safe_orders = safe_orders and target not in retained
			saw_deep_mine = saw_deep_mine or target.y == top.y - size.y + 1
		if world.get_task_markers().is_empty():
			finished = true
			break
		if not worker.is_alive():
			break
	_check(finished and saw_deep_mine and safe_orders,
		"autonomous IDLE -> marker -> MINE traverses every quarry level and completes without assigning stairs")
	var all_removed := true
	var all_intact := true
	for cell: Vector3i in excavated:
		all_removed = all_removed and world.get_voxel_material(cell) == C.BlockType.AIR
	for cell: Vector3i in retained:
		all_intact = all_intact and world.get_voxel_material(cell) == C.BlockType.DIRT
	_check(all_removed and all_intact and excavated.size() == 26,
		"actual queued world mutations remove all 26 mineable dirt cells and retain ten stair/support cells")
	_check(worker.is_alive() and worker.assigned_marker() == null and worker.state != WorkerAI.State.FALLING,
		"finished real miner remains alive and releases its quarry allocation")
	worker.autonomy_enabled = false
	var reached: Array[Vector3i] = []
	worker.destination_reached.connect(func(cell: Vector3i) -> void: reached.append(cell))
	var accepted := worker.move_to(top)
	var escaped := await _until(func(): return top in reached or not worker.is_alive()) if accepted else false
	_check(escaped and worker.is_alive() and worker.current_cell == top,
		"the actual miner climbs to the original surface after its autonomous deep excavation")
	scene.free()


func _test_physical_escape(size: Vector3i) -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var top := Vector3i(6, 14, 6)
	var marker := _stairs(world, top, size)
	for y in range(top.y + 1):
		for z in range(1, 17):
			for x in range(1, 17):
				Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.STONE)
	for depth in range(marker.volume.y):
		for z in range(size.z):
			for x in range(size.x):
				var cell := top + Vector3i(x, -depth, z)
				if not marker.is_stair_block(cell):
					Fixture.set_cell(world, cell, C.BlockType.AIR)
	Fixture.sync(world)
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var floor_cell := top + Vector3i(floori(size.x * 0.5), -size.y, floori(size.z * 0.5))
	var entrance := top
	var path := nav.find_path(floor_cell, entrance)
	_check(not path.is_empty() and path[0] == floor_cell and path[-1] == entrance,
		"real AStar connects the excavated %sx%s floor to its retained top entrance" % [size.x, size.z])
	var safe_path := not path.is_empty()
	for i in range(1, path.size()):
		safe_path = safe_path and nav.can_step(path[i - 1], path[i])
	_check(safe_path, "escape path uses only available <=1 block cardinal step transitions")
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.move_speed = 6.0
	worker.autonomy_enabled = false
	worker.reset_to(floor_cell)
	worker.set_physics_process(true)
	await _until(func(): return worker.is_on_floor(), 80)
	var reached: Array[Vector3i] = []
	worker.destination_reached.connect(func(cell: Vector3i) -> void: reached.append(cell))
	var accepted := worker.move_to(entrance)
	_check(accepted, "live CharacterBody accepts its spiral exit route")
	var arrived := await _until(func(): return entrance in reached or not worker.is_alive()) if accepted else false
	_check(arrived and worker.is_alive() and worker.current_cell == entrance
		and worker.state != WorkerAI.State.FALLING,
		"Jolt capsule physically climbs out of the deep %sx%s pit without teleporting or death" % [size.x, size.z])
	if arrived:
		reached.clear()
		accepted = worker.move_to(floor_cell)
		var returned := await _until(func(): return floor_cell in reached or not worker.is_alive()) if accepted else false
		_check(returned and worker.is_alive() and worker.current_cell == floor_cell,
			"the same real staircase permits safe return to the quarry floor")
	scene.free()
