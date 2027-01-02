extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func _until(condition: Callable) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var gate := Vector3i(8, 1, 8)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for x in [7, 9]:
		for z in range(7, 10):
			for y in [1, 2]: Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.STONE)
	Fixture.sync(world)
	for index in range(3): _check(world.deposit_resource(C.BlockType.WOOD_PLANK) != null, "exact three original physical planks supplied")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT, gate, {"block": int(C.BlockType.GATE), "rotation": 0})).accepted == 1, "gate blueprint queued through normal command")
	var id: int = world.get_construction_id(gate, true)
	var built := await _until(func(): return world.get_voxel_material(gate) == C.BlockType.GATE)
	_check(built, "actual builder fetches all three planks and builds two-cell gate")
	if built:
		_check(world.get_construction_id(gate) == id and world.get_warehouse().material_count(C.BlockType.WOOD_PLANK) == 0
			and world.get_block_state(gate).materials == [6, 6, 6], "construction preserves ID and consumes exact cost without free materials")
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": true})).accepted == 1, "native gate opens")
		worker.command_direct_move(Vector3i(8, 0, 6))
		_check(await _until(func(): return worker.current_cell == Vector3i(8, 0, 6) and not worker.is_moving), "builder actually reaches entrance approach")
		worker.command_direct_move(Vector3i(8, 0, 10))
		var committed := await _until(func(): return worker.is_moving and not worker._at_anchor and worker._segment_to == Vector3i(8, 0, 8))
		_check(committed and world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": false})).reason == "occupied"
			and worker.unit_order.cell == Vector3i(8, 0, 10), "closing cannot invalidate a granted entrance step before capsule reaches panel")
		var entered := await _until(func(): return worker.current_cell == Vector3i(8, 0, 8))
		_check(entered and worker.is_on_floor(), "real capsule crosses open portal below intact beam")
		if entered:
			_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": false})).reason == "occupied", "closing cannot crush moving capsule")
			var worker_id: int = world.get_entity_id(worker)
			_check(world.deserialize(world.serialize()) == OK, "checkpoint inside open doorway preserves physical movement intention")
			worker = world.resolve_entity(worker_id) as WorkerAI
			_check(await _until(func(): return worker.current_cell == Vector3i(8, 0, 10) and not worker.is_moving), "restored capsule exits through same portal without teleport")
			_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": false})).accepted == 1, "vacant passage closes after actual exit")
			_check(not world.get_node("VoxelPathfinder").is_walkable(Vector3i(8, 0, 8)), "closed portal removes ground access")
			world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": true}))
			var body := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(8.5, 1.4, 8.5)))
			var resource_id: int = body.resource_id
			await physics_frame
			await physics_frame
			_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": false})).reason == "occupied",
				"physical loose resource inside portal prevents closing even without actor")
			_check(world.resolve_resource(resource_id) == body and body.material_id == C.BlockType.STONE, "rejected closure preserves exact resource identity")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280, 720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5, 1.2, 8.5)), 40.0, -24.0, 14.0, true)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/gate-corridor.png")
	scene.free()
	await process_frame
	await _demolition()
	print("%s: gate native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _demolition() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var gate := Vector3i(8, 1, 8)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(gate, C.BlockType.GATE, 0, C.BlockType.WOOD_PLANK, [6, 6, 6])
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(8, 0, 6))
	worker.autonomy_enabled = true
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.DECONSTRUCT, gate)).accepted == 1, "gate demolition is ordinary paid-construction work")
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(working, "native demolition reaches actual gate work site")
	if working:
		var task_id: int = worker.current_task.id
		var elapsed: float = worker._work_time
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN, gate, {"open": true})).accepted == 1
			and worker.current_task.get("id", -1) == task_id and worker._work_time == elapsed,
			"state switch preserves exact demolition intent and elapsed work")
		_check(await _until(func(): return world.get_voxel_material(gate) == C.BlockType.AIR), "same demolition completes against open frame")
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.WOOD_PLANK) == 3), "native logistics returns exact three original paid material quantities")
	scene.free()
