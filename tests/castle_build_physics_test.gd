extends "res://tests/blueprint_library_physics_test.gd"
var world: VoxelWorldManager
var highest_feet := 0.0
var opened_gate := false
const GATE := Vector3i(9, 1, 10)

func _wait(condition: Callable, seconds: int = 600, require_build_progress: bool = true) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var second := Engine.physics_ticks_per_second
	var last_tick := Engine.get_physics_frames() + seconds * second
	var next_report := Engine.get_physics_frames() + 15 * second
	var remaining := world.blueprint_states.size()
	var last_progress := Engine.get_physics_frames()
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		if world.blueprint_states.size() < remaining:
			remaining = world.blueprint_states.size()
			last_progress = Engine.get_physics_frames()
		elif require_build_progress and Engine.get_physics_frames() - last_progress > 60 * second:
			print("STALLED: no completed construction for %d physics ticks" % (60 * second))
			return false
		if not opened_gate and world.get_voxel_material(GATE) == C.BlockType.GATE:
			var result := world.execute_game_command(world.make_world_command(GameCommand.Kind.SET_GATE_OPEN, GATE, {"open": true}))
			opened_gate = result.accepted == 1
		for actor: WorkerAI in world.get_workers():
			highest_feet = maxf(highest_feet, world.to_local(actor.global_position).y)
		if Engine.get_physics_frames() >= next_report:
			next_report = Engine.get_physics_frames() + 15 * second
			print("PROGRESS remaining=", world.blueprint_states.size(), " physics_frames=", Engine.get_physics_frames())
			for actor: WorkerAI in world.get_workers():
				print("TRACE id=", world.get_entity_id(actor), " pos=", world.to_local(actor.global_position), " cell=", actor.current_cell, " next=", actor._segment_to,
					" state=", actor.state, " moving=", actor.is_moving, " traffic=", actor._traffic_waiting, " anchor=", actor._at_anchor,
					" path=", actor._path, " watchdog=", actor._movement_watchdog_time)
		await physics_frame
		await process_frame
	return bool(condition.call())

func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	# Flat landings are required both after the gate beam and above the stair.
	for z in range(1,19):
		for x in range(1,19):
			world.voxels[preload("res://scripts/world/structural_integrity_manager.gd").index_of(Vector3i(x,0,z))] = C.BlockType.DIRT
	for z in [1, 3, 5, 7]:
		for x in [2, 4, 6, 8, 10, 12, 14, 16]:
			world._register_block(Vector3i(x, 0, z), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var entries: Array = []
	for y in range(1, 6):
		for z in range(10, 17):
			for x in range(7, 12):
				if x != 7 and x != 11 and z != 10 and z != 16: continue
				if x == 9 and z == 10 and y <= 2: continue
				entries.append({"cell": Vector3i(x, y, z), "block": int(C.BlockType.STONE), "rotation": 0})
	entries.append({"cell": GATE, "block": int(C.BlockType.GATE), "rotation": 0})
	for z in range(11, 16):
		for x in [8, 10]:
			entries.append({"cell": Vector3i(x, 3, z), "block": int(C.BlockType.STONE), "rotation": 0})
	entries.append({"cell": Vector3i(9,3,15), "block": int(C.BlockType.STONE), "rotation": 0})
	for step in range(3):
		for y in range(1, step + 1):
			entries.append({"cell": Vector3i(9, y, 12 + step), "block": int(C.BlockType.STONE), "rotation": 0})
		entries.append({"cell": Vector3i(9, step + 1, 12 + step), "block": int(C.BlockType.STAIRS), "rotation": 2})
	var cost := Library.cost(entries)
	var original_ids: Array[int] = []
	for material: int in cost:
		for i in range(int(cost[material])):
			var stock := world.deposit_resource(material as C.BlockType)
			_check(stock != null, "castle fixture supplies complete physical cost")
			if stock != null: original_ids.append(world.get_resource_id(stock))
	_check(world.place_blueprint_design(Vector3i.ZERO, entries) == entries.size(), "two-storey enclosed castle with gate and interior staircase plans as one design")
	var ids: Dictionary = {}
	for anchor: Vector3i in world.blueprint_states: ids[anchor] = world.get_construction_id(anchor, true)
	for cell: Vector3i in [Vector3i(3,0,9), Vector3i(4,0,9), Vector3i(5,0,9)]:
		Fixture.extra_worker(world, cell, true)
	world.get_workers()[0].autonomy_enabled = true
	_check(await _wait(func(): return world.blueprint_states.size() <= entries.size() - 12), "four builders autonomously establish first paid castle stage")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK, "castle construction survives partial checkpoint with four builders")
	var completed := await _wait(func(): return world.blueprint_states.is_empty())
	_check(completed, "ordinary builders finish enclosed rooms, upper floor, walls and staircase after Load")
	if not completed:
		print("UNFINISHED: ", world.blueprint_states.keys())
		for actor: WorkerAI in world.get_workers():
			print("BUILDER: ", actor.current_cell, " state=", actor.state, " task=", actor.current_task, " reason=", actor.build_access_reason())
	else:
		_check(opened_gate and highest_feet >= 3.9, "gate command grants access and workers physically reach upper storey")
		for anchor: Vector3i in ids:
			_check(world.get_construction_id(anchor) == ids[anchor], "each castle prefab preserves original planned identity")
		for id: int in original_ids:
			_check(world.resolve_resource(id) == null, "original castle material is consumed exactly once across checkpoint")
		_check(world.get_warehouse().total_count() == 0, "completed castle consumes exact paid stock")
		var actors := world.get_workers()
		for i in range(actors.size()):
			world.execute_game_command(world.make_game_command(GameCommand.Kind.MOVE, [world.get_entity_id(actors[i])], Vector3i(3 + i, 0, 9)))
		_check(await _wait(func():
			for actor: WorkerAI in world.get_workers():
				if actor.is_moving or actor.current_cell.y != 0 or actor.current_cell.z != 9: return false
			return true, 90, false), "all four builders leave enclosed castle through gate after construction")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(9.5,2.5,13)), -55.0, -45.0, 32.0, true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/castle-built.png") == OK,"GPU captures completed paid two-storey castle")
	scene.free()
	print("%s: castle construction native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
