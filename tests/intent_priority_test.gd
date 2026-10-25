extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var near := world.spawn_tree(Vector3i(5, 0, 3))
	var far := world.spawn_tree(Vector3i(12, 0, 12))
	Fixture.sync(world)
	var manager := world.get_task_manager()
	manager.add_chop_task(near)
	manager.add_chop_task(far)
	var far_id: int = manager.tasks[1].intent_id
	var worker := world.get_workers()[0] as WorkerAI
	var command := world.make_game_command(Cmd.Kind.SET_INTENT_PRIORITY, [], Vector3i.ZERO, far_id, 0, {"priority": 10})
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1, "owned bounded priority command edits stable intent")
	_check(world.execute_game_command(command).reason == "duplicate", "priority replay is deduplicated")
	var task := manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(task.intent_id == far_id, "higher priority distant tree is claimed before lower priority near tree")
	worker.current_task = task
	task.work_seconds = 0.75
	var owner: int = task.owner_id
	var changed := world.make_game_command(Cmd.Kind.SET_INTENT_PRIORITY, [], Vector3i.ZERO, far_id, 0, {"priority": -5})
	_check(world.execute_game_command(changed).accepted == 1 and task.owner_id == owner and worker.current_task == task
		and task.work_seconds == 0.75, "changing reserved priority does not interrupt ownership or discard earned work")
	for value: Variant in [true, 1.5, -11, 11]:
		var bad := changed.duplicate(true)
		bad.payload.priority = value
		_check(not Cmd.valid(bad), "invalid priority DTO value rejects %s" % str(value))
	var previous := changed.duplicate(true)
	previous.version = 9
	_check(not Cmd.valid(previous), "old envelope cannot claim priority opcode")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and manager.find_intent(far_id).intent_priority == -5
		and manager.find_intent(far_id).work_seconds == 0.75, "real checkpoint retains priority and progress without old owner")
	var stale := world.make_game_command(Cmd.Kind.SET_INTENT_PRIORITY, [], Vector3i.ZERO, far_id, 0, {"priority": 2})
	manager.edit_intent(far_id, false, true)
	_check(world.execute_game_command(stale).accepted == 0, "deleted target cannot receive late priority update")
	scene.free()
	print("%s: intent priority (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
