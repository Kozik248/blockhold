extends SceneTree
const F = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const T = preload("res://scripts/system/tutorial_progress.gd")
const V = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
	return ok
func until(condition: Callable, seconds: float) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
	return condition.call()
func finish(scene: Node) -> void:
	current_scene = null
	scene.free()
	await process_frame
	print("%s: paid Hold tutorial progress (%d checks,%d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
func run() -> void:
	var scene := F.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(5, 0, 3), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	F.sync(world)
	var worker: WorkerAI = world.get_workers()[0]
	worker.autonomy_enabled = true
	var sword: Node3D = world.deposit_resource(C.BlockType.SWORD, Vector3i(5, 0, 3))
	var paid_id: int = sword.resource_id
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(7, 0, 3)
	rack.set_active(true)
	if not check(await until(func(): return rack.has_equipment(), 20.0), "real hauling supplies one finite sword"):
		await finish(scene)
		return
	check(world.execute_game_command(world.make_rearm_command(worker, rack)).accepted == 1, "normal Rearm reserves the physical sword")
	if not check(await until(func(): return worker.role == WorkerAI.Role.KNIGHT, 20.0), "actual arrival equips the funded defender"):
		await finish(scene)
		return
	var id: int = world.get_entity_id(worker)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.HOLD_POSITION, [id])).accepted == 1, "demo accepts an ordinary military Hold")
	check(world.tutorial_progress.flags == 0, "demonstrator Hold grants no normal-session achievement")
	world.preset = 7
	world.last_island_seed = 42
	world.start_game_session()
	check(world.game_session.active and not world.tutorial_progress.step_complete(4), "normal Sandbox starts without a fabricated defense achievement")
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP, [id])).accepted == 1 and not world.tutorial_progress.step_complete(4), "Stop does not complete the defense exercise")
	var civilian := F.extra_worker(world, Vector3i(3, 0, 10), true)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.HOLD_POSITION, [world.get_entity_id(civilian)])).reason == "role" and not world.tutorial_progress.step_complete(4), "rejected civilian Hold cannot award military progress")
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.HOLD_POSITION, [id])).accepted == 1, "normal session accepts Hold from the actual paid defender")
	check(world.tutorial_progress.step_complete(4), "committed military Hold completes the defense exercise")
	var saved := world.serialize()
	var bytes := var_to_bytes(saved)
	check(V.validate(saved) == OK and world.deserialize(saved) == OK, "normal checkpoint with Hold progress restores through extracted serializer")
	check(await until(func(): return not world.is_world_loading(), 45.0), "ordinary progress restore completes")
	worker = world.resolve_entity(id)
	check(world.tutorial_progress.step_complete(4) and var_to_bytes(saved) == bytes, "Load preserves the defense achievement and caller checkpoint bytes")
	check(worker.unit_order.kind == 6 and worker.get_equipment_resource_id() == paid_id, "progress persistence keeps exact physical weapon and Hold intention")
	await finish(scene)
