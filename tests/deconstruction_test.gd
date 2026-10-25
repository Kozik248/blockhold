extends SceneTree
## Logical structure removal, exact salvage, real agent work and Jolt rotations.
## --headless --path . --script res://tests/deconstruction_test.gd

const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const T = preload("res://scripts/ai/task_manager.gd")
const Mesher = preload("res://scripts/world/voxel_chunk_mesher.gd")
const ANCHOR := Vector3i(8, 1, 8)
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	_test_target_validation()
	_test_whole_object_and_payment()
	_test_replacement_safety()
	_test_integrity_and_refunds()
	_test_task_lifecycle()
	await _test_rotated_stair_collision()
	await _test_autonomous_worker()
	await _test_work_interrupts()
	await _test_save_restore()
	await _test_accepted_save_boundary()
	await process_frame
	print("%s: rotation and deconstruction (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _build(world: VoxelWorldManager, cell: Vector3i, block: C.BlockType, turn: int = 0) -> bool:
	return world.place_blueprint(cell, block, turn) and world.commit_build(cell, C.build_materials(block))


func _materials(world: VoxelWorldManager) -> Array[int]:
	# serialize includes real bodies, budgeted pool requests and drops waiting
	# for a collider upload. Those are all the same conserved physical resource.
	var result: Array[int] = []
	for body: Dictionary in world.serialize().debris:
		result.append(body.material_id)
	result.sort()
	return result


func _test_target_validation() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	for cell: Vector3i in [Vector3i(-1, 0, 0), Vector3i(I.SIZE_X, 1, 1), ANCHOR, Vector3i(5, 0, 5)]:
		_check(not world.can_deconstruct(cell) and world.get_deconstruction_state(cell).is_empty(),
			"terrain, air and out-of-bounds cells cannot be deconstruction targets: %s" % cell)
		_check(manager.add_deconstruct_task(cell) < 0 and not world.request_deconstruct_voxel(cell),
			"invalid input creates neither worker task nor direct removal: %s" % cell)
	var raw := Vector3i(5, 1, 5)
	world.voxels[I.index_of(raw)] = C.BlockType.LARGE_BLOCK
	_check(not world.can_deconstruct(raw), "a buildable numeric voxel without a player-built ownership record is not a building")
	world.voxels[I.index_of(raw)] = C.BlockType.AIR
	_check(world.place_blueprint(ANCHOR, C.BlockType.LARGE_BLOCK), "validation fixture accepts a supported blueprint")
	_check(not world.can_deconstruct(ANCHOR) and manager.add_deconstruct_task(ANCHOR) < 0,
		"planning ghosts cannot be demolished or create material refunds")
	_check(world.commit_build(ANCHOR, C.build_materials(C.BlockType.LARGE_BLOCK)), "completed plan changes target eligibility")
	_check(world.can_deconstruct(ANCHOR) and world.can_deconstruct(ANCHOR + Vector3i.RIGHT),
		"every member of a completed multi-cell structure is a valid target")
	scene.free()


func _test_whole_object_and_payment() -> void:
	for turn in range(4):
		var scene := Fixture.create(self)
		var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
		var manager := world.get_node("TaskManager") as TaskManager
		_check(_build(world, ANCHOR, C.BlockType.LARGE_BLOCK, turn), "rotation %d: actual blueprint builds" % turn)
		var footprint := C.footprint(C.BlockType.LARGE_BLOCK, turn)
		var member := ANCHOR + footprint[0]
		if member == ANCHOR:
			member = ANCHOR + footprint[1]
		var state := world.get_deconstruction_state(member)
		_check(not state.is_empty() and state.anchor == ANCHOR and state.rotation == turn,
			"rotation %d: secondary cell resolves full object and heading" % turn)
		var first := manager.add_deconstruct_task(member)
		_check(first >= 0 and manager.add_deconstruct_task(ANCHOR) == first,
			"rotation %d: repeated anchor/member clicks share one logical task" % turn)
		_check(world.request_deconstruct_voxel(member, int(state.token)), "rotation %d: matching object queues removal" % turn)
		world._physics_process(0.0)
		var removed := not world.block_states.has(ANCHOR)
		for offset: Vector3i in footprint:
			removed = removed and world.get_voxel_material(ANCHOR + offset) == C.BlockType.AIR
		_check(removed, "rotation %d: deconstruction removes every occupied cell atomically" % turn)
		_check(_materials(world) == [C.BlockType.STONE], "rotation %d: two occupied cells refund exactly one paid stone" % turn)
		_check(not world.request_deconstruct_voxel(member) and _materials(world) == [C.BlockType.STONE],
			"rotation %d: repeated removal cannot duplicate generic or paid debris" % turn)
		scene.free()
	for block: C.BlockType in [C.BlockType.STOCKPILE, C.BlockType.FORGE, C.BlockType.STAIRS]:
		var scene := Fixture.create(self)
		var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
		_check(_build(world, ANCHOR, block), "typed refund fixture builds %s" % C.display_name(block))
		_check(world.request_deconstruct_voxel(ANCHOR), "typed building accepts deconstruction")
		world._physics_process(0.0)
		var expected := C.build_materials(block)
		expected.sort()
		_check(_materials(world) == expected, "refund keeps the exact cost type and quantity for %s" % C.display_name(block))
		_check(world.get_functional_entity(ANCHOR) == null and not world.get_node("TaskManager").active_workstations.has(ANCHOR),
			"deconstruction retires any live workstation instance and registration")
		scene.free()


func _test_replacement_safety() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(_build(world, ANCHOR, C.BlockType.STONE), "replacement fixture builds original structure")
	var original := world.get_deconstruction_state(ANCHOR)
	_check(world.request_deconstruct_voxel(ANCHOR, int(original.token)), "original structure accepts token-bound queued command")
	# An enemy destroys the original before the queued worker order can apply.
	var changed: Array[Vector3i] = []
	var mined: Array[Dictionary] = []
	world._remove_block(ANCHOR, changed, mined)
	_check(_build(world, ANCHOR, C.BlockType.STONE), "a different paid structure replaces the original at the same cell")
	var replacement := world.get_deconstruction_state(ANCHOR)
	_check(replacement.token != original.token, "replacement has a distinct identity even when ID and rotation match")
	_check(not world.request_deconstruct_voxel(ANCHOR, int(original.token)), "stale worker token cannot remove the replacement")
	world._physics_process(0.0)
	_check(world.can_deconstruct(ANCHOR) and _materials(world).is_empty(),
		"an earlier accepted removal also rejects the replacement at apply time without phantom refund")
	scene.free()


func _test_integrity_and_refunds() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(_build(world, ANCHOR, C.BlockType.STONE), "collapse fixture builds a player-made foundation")
	_check(_build(world, ANCHOR + Vector3i.UP, C.BlockType.LARGE_BLOCK), "collapse fixture builds a two-cell balcony on that foundation")
	_check(world.place_blueprint(ANCHOR + Vector3i.UP * 2, C.BlockType.STONE), "upper planned structure depends on the balcony")
	world.wave_interval = 0.0
	world.debris_per_wave = 64
	_check(world.request_deconstruct_voxel(ANCHOR), "foundation is removed by the dedicated deconstruct API")
	world._physics_process(0.0)
	_check(world.block_states.is_empty() and world.get_voxel_material(ANCHOR + Vector3i.UP) == C.BlockType.AIR
		and world.get_voxel_material(ANCHOR + Vector3i.UP + Vector3i.RIGHT) == C.BlockType.AIR,
		"same six-neighbor integrity trigger detaches all upper balcony cells")
	_check(world.blueprint_states.is_empty(), "unsupported dependent blueprint is pruned by the same cascade")
	for step in range(4):
		world._physics_process(0.0)
	_check(_materials(world) == [C.BlockType.STONE, C.BlockType.STONE],
		"foundation and collapsed multi-cell object conserve exactly two paid stones")
	_check(world.pending_voxels.count(C.BlockType.AIR) == I.VOLUME,
		"all collapsed geometry transitions out of pending voxel representation")
	scene.free()


func _test_task_lifecycle() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0]
	_check(_build(world, ANCHOR, C.BlockType.FORGE), "task lifecycle fixture builds workstation")
	var id := manager.add_deconstruct_task(ANCHOR)
	var task := manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(id >= 0 and task.get("id", -1) == id and task.type == T.TaskType.DECONSTRUCT,
		"civilian claims deconstruction without reserving new crafting or building inputs")
	_check(manager.release_task(id, worker.get_instance_id()) and not manager.owns_task(id, worker.get_instance_id()),
		"worker interrupt releases its task reservation")
	var again := manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(again.get("id", -1) == id, "interrupted deconstruction becomes available to a worker again")
	world.request_remove_voxel(ANCHOR)
	world._physics_process(0.0)
	_check(not manager.owns_task(id, worker.get_instance_id()) and manager.tasks.all(
		func(item: Dictionary) -> bool: return item.get("id", -1) != id),
		"enemy or mining destruction invalidates a reserved deconstruction task")
	scene.free()


func _test_rotated_stair_collision() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var expected_high: Array[Vector2] = [Vector2(0.5, 0.25), Vector2(0.25, 0.5), Vector2(0.5, 0.75), Vector2(0.75, 0.5)]
	var authored_source: Array = world._snapshot_special_arrays()[C.BlockType.STAIRS].surfaces.duplicate(true)
	for turn in range(4):
		var cell := Vector3i(5 + turn * 2, 1, 6)
		_check(_build(world, cell, C.BlockType.STAIRS, turn), "heading %d: stair fixture builds" % turn)
		var transform := C.placement_transform(C.BlockType.STAIRS, turn, cell)
		var heading := transform.basis * Vector3.FORWARD
		var expected_direction: Array[Vector3] = [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]
		_check(heading == expected_direction[turn], "heading %d: preview model uses an exact distinct quarter turn" % turn)
		var generated: Dictionary = Mesher.build(world.voxels, world._snapshot_rotations(false), world._snapshot_special_arrays())
		_check(_valid_mesh_arrays(generated.surfaces), "heading %d: multiple stairs produce valid batched vertex attributes" % turn)
		_check(world._snapshot_special_arrays()[C.BlockType.STAIRS].surfaces == authored_source,
			"heading %d: rendering several stairs does not mutate immutable source geometry" % turn)
		var repeated: Dictionary = Mesher.build(world.voxels, world._snapshot_rotations(false), world._snapshot_special_arrays())
		_check(generated.surfaces == repeated.surfaces and _valid_mesh_arrays(repeated.surfaces),
			"heading %d: repeated chunk builds have identical bounded geometry" % turn)
	await physics_frame
	await physics_frame
	for turn in range(4):
		var cell := Vector3i(5 + turn * 2, 1, 6)
		var high := expected_high[turn]
		for sample in range(2):
			var point := high if sample == 0 else Vector2.ONE - high
			var origin := world.to_global(Vector3(cell) + Vector3(point.x, 3.0, point.y))
			var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 4.0, 2)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
			var expected_y := cell.y + (1.0 if sample == 0 else 0.5)
			_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, expected_y),
				"heading %d: Jolt tread %d matches the rendered quarter-turn geometry" % [turn, sample])
	scene.free()


func _valid_mesh_arrays(surfaces: Array) -> bool:
	for surface: Dictionary in surfaces:
		var arrays: Array = surface.arrays
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		for attribute in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arrays[attribute] != null and arrays[attribute].size() != count:
				return false
		if arrays[Mesh.ARRAY_TANGENT] != null and arrays[Mesh.ARRAY_TANGENT].size() != count * 4:
			return false
		if arrays[Mesh.ARRAY_INDEX] != null:
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				if index < 0 or index >= count:
					return false
	return true


func _test_autonomous_worker() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0]
	var hud := scene.get_node("MainHUD") as MainHUD
	_check(_build(world, Vector3i(5, 1, 4), C.BlockType.STOCKPILE), "autonomy fixture builds a real logistics destination")
	_check(_build(world, ANCHOR, C.BlockType.LARGE_BLOCK, 3), "autonomy fixture creates a rotated multi-cell structure")
	Fixture.sync(world)
	_check(worker.reset_to(Vector3i(7, 0, 8)), "worker starts physically adjacent to the rotated footprint")
	var id := manager.add_deconstruct_task(ANCHOR)
	worker.autonomy_enabled = true
	worker.ai_tick_interval = 1
	await physics_frame
	await physics_frame
	var started := false
	var working_ticks := 0
	var completed := false
	for frame in range(420):
		world._physics_process(DT)
		worker._physics_process(DT)
		if worker.state == WorkerAI.State.WORKING:
			if not started:
				started = true
				hud.refresh_general_cards()
				_check(hud.general_task_card.get_dot_count() == 1 and hud.idle_task_card.get_dot_count() == 0,
					"deconstructing civilian appears on logistics card instead of idle card")
			working_ticks += 1
		if started and manager.tasks.all(func(item: Dictionary) -> bool: return item.id != id):
			world._physics_process(DT)
			completed = true
			break
	_check(started and completed, "real worker autonomously approaches and completes its deconstruction")
	_check(working_ticks >= 119 and working_ticks <= 122, "deconstruction uses two full seconds of work rather than one-second mining")
	_check(worker.current_task.is_empty() and worker.state == WorkerAI.State.IDLE and not worker.is_moving,
		"successful demolition releases work and returns the agent to idle")
	_check(_materials(world) == [C.BlockType.STONE], "autonomous demolition has the same single refund as direct removal")
	world.flush_chunk_updates()
	world._physics_process(0.0)
	await process_frame
	var resource: DebrisBlock = null
	for body: DebrisBlock in world.get_node("Debris").get_children():
		resource = body
	if resource != null:
		resource.freeze = true
		resource.sleeping = true
		await physics_frame
		resource._physics_process(0.3)
		resource._physics_process(0.3)
	_check(resource != null and manager.tasks.any(func(item: Dictionary) -> bool: return item.type == T.TaskType.HAUL),
		"refunded physical material becomes a normal haul task when it settles")
	scene.free()


func _test_accepted_save_boundary() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(_build(world, ANCHOR, C.BlockType.FORGE), "accepted-save fixture builds a paid forge")
	_check(world.request_deconstruct_voxel(ANCHOR), "worker has finished and the world accepts its pending removal")
	var data := world.serialize()
	_check(ANCHOR in data.queued_removals, "accepted removal is included in the existing saved world-command queue")
	_check(world.deserialize(data) == OK, "accepted removal snapshot restores without persisting runtime object tokens")
	for worker: WorkerAI in world.get_workers(false):
		worker.set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	world._physics_process(0.0)
	_check(not world.can_deconstruct(ANCHOR) and _materials(world) == [C.BlockType.STONE, C.BlockType.STONE],
		"already-completed worker action applies after load and refunds its forge exactly once")
	world._physics_process(0.0)
	_check(_materials(world) == [C.BlockType.STONE, C.BlockType.STONE], "replaying subsequent ticks cannot repeat the restored refund")
	scene.free()


func _test_save_restore() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	_check(_build(world, ANCHOR, C.BlockType.FORGE, 2), "save fixture builds a rotated workstation")
	_check(manager.add_deconstruct_task(ANCHOR) >= 0, "save fixture has pending demolition work")
	var original_tasks := manager.tasks.filter(func(task: Dictionary) -> bool: return task.type == T.TaskType.DECONSTRUCT)
	var intent_id: int = original_tasks[0].intent_id
	var target_id: int = world.get_construction_id(ANCHOR)
	var data := world.serialize()
	_check(preload("res://scripts/system/save_state_validator.gd").validate(data) == OK, "a pending deconstruction does not corrupt the world save")
	_check(world.deserialize(data) == OK, "save restores structure and persistent demolition intent without runtime reservations")
	for worker: WorkerAI in world.get_workers(false):
		worker.set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	_check(world.can_deconstruct(ANCHOR) and world.get_deconstruction_state(ANCHOR).rotation == 2,
		"restored player-built identity and heading remain eligible for a new demolition order")
	var restored := manager.find_intent(intent_id)
	_check(not restored.is_empty() and restored.type == T.TaskType.DECONSTRUCT and restored.state == T.TaskState.PENDING
		and restored.target_cell == ANCHOR and restored.intent_target_id == target_id,
		"demolition intent retains stable ID and original structure target with a fresh reservation after load")
	_check(manager.tasks.filter(func(task: Dictionary) -> bool: return task.type == T.TaskType.DECONSTRUCT).size() == 1,
		"load creates exactly one demolition intent")
	_check(world.request_deconstruct_voxel(ANCHOR), "world accepts completion against the restored demolition target")
	world._physics_process(0.0)
	_check(_materials(world) == [C.BlockType.STONE, C.BlockType.STONE], "load preserves the paid multi-input refund without duplicate drops")
	_check(manager.find_intent(intent_id).is_empty(), "completed demolition retires restored intent without repeating salvage")
	scene.free()


func _test_work_interrupts() -> void:
	for replace in [false, true]:
		var scene := Fixture.create(self)
		var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
		var manager := world.get_node("TaskManager") as TaskManager
		var worker := world.get_workers()[0]
		_check(_build(world, ANCHOR, C.BlockType.LARGE_BLOCK), "work interrupt fixture builds a complete structure")
		Fixture.sync(world)
		worker.reset_to(Vector3i(7, 0, 8))
		var id := manager.add_deconstruct_task(ANCHOR)
		worker._claim_task()
		worker._tick_brain(DT)
		_check(worker.state == WorkerAI.State.WORKING and worker.current_task.get("id", -1) == id,
			"civilian actually enters work before its demolition target is removed")
		worker._tick_brain(0.25)
		world.request_remove_voxel(ANCHOR)
		world._physics_process(0.0)
		if replace:
			_check(_build(world, ANCHOR, C.BlockType.LARGE_BLOCK), "a new structure can occupy the removed worker target")
		worker._tick_brain(DT)
		_check(worker.current_task.is_empty() and worker.state == WorkerAI.State.IDLE,
			"target interruption stops working immediately instead of completing its old timer")
		_check(not manager.owns_task(id, worker.get_instance_id()), "interrupt removes the obsolete job reservation")
		worker._tick_brain(2.1)
		world._physics_process(0.0)
		_check(world.can_deconstruct(ANCHOR) == replace and _materials(world) == [C.BlockType.STONE],
			"late work completion cannot demolish a replacement or refund the original twice")
		scene.free()
		await process_frame
