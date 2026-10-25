extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _logs(world: VoxelWorldManager) -> int:
	return world.get_node("TaskManager")._production_total(C.BlockType.WOOD_LOG)
func _until(condition: Callable, seconds: float = 35.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var one := world.spawn_tree(Vector3i(7, 0, 7))
	var two := world.spawn_tree(Vector3i(9, 0, 9))
	var outside := world.spawn_tree(Vector3i(13, 0, 13))
	var first_id := world.get_entity_id(one)
	var second_id := world.get_entity_id(two)
	var outside_id := world.get_entity_id(outside)
	Fixture.sync(world)
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.CHOP_AREA,
		Vector3i(6, 0, 6), {"end": Vector3i(10, 0, 10)}))
	_check(result.accepted == 2 and _logs(world) == 0, "area schedules two native trees without granting any free logs")
	var manager := world.get_task_manager()
	var paused_id: int = manager.tasks[0].intent_id
	_check(manager.edit_intent(paused_id, false), "one area-created tree intent can pause independently")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(await _until(func(): return _logs(world) == 3), "native worker completes exactly the unpaused tree into three real logs")
	_check(world.resolve_entity(first_id) != null and world.resolve_entity(second_id) == null
		and world.resolve_entity(outside_id) != null, "pause and area boundary preserve the other tree identities")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and world.get_task_manager().find_intent(paused_id).intent_active == false,
		"remaining area intent and its pause restore without rescheduling completed tree")
	manager = world.get_task_manager()
	_check(manager.edit_intent(paused_id, true), "saved area intent resumes original target")
	_check(await _until(func(): return _logs(world) == 6 and world.resolve_entity(first_id) == null),
		"native restored worker produces three additional logs from remaining original tree")
	_check(world.resolve_entity(outside_id) != null and world.serialize().task_intents.is_empty(),
		"area finishes exactly its targets and leaves outside tree and no stale intents")
	scene.free()
	print("%s: chop area physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
