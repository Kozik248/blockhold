extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var near := world.spawn_tree(Vector3i(5, 0, 3))
	var far := world.spawn_tree(Vector3i(11, 0, 10))
	var near_id := world.get_entity_id(near)
	var far_id := world.get_entity_id(far)
	Fixture.sync(world)
	var manager := world.get_task_manager()
	manager.add_chop_task(near)
	manager.add_chop_task(far)
	var intent: int = manager.tasks[1].intent_id
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_INTENT_PRIORITY, [], Vector3i.ZERO, intent, 0, {"priority": 10})).accepted == 1,
		"native fixture assigns high priority to farther tree")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and world.get_task_manager().find_intent(intent).intent_priority == 10,
		"priority survives actual checkpoint before native choice")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 2.5
	var completed := false
	for frame in range(60 * 40):
		if world.resolve_entity(far_id) == null:
			completed = true
			break
		await physics_frame
	_check(completed and world.resolve_entity(near_id) != null, "actual worker travels to and completes farther priority tree before nearer target")
	_check(world.get_task_manager()._production_total(C.BlockType.WOOD_LOG) == 3, "priority controls order without changing physical output quantity")
	worker.command_stop()
	scene.free()
	print("%s: intent priority physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
