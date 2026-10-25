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
	var first := world.spawn_tree(Vector3i(7, 0, 7))
	var second := world.spawn_tree(Vector3i(9, 0, 9))
	var outside := world.spawn_tree(Vector3i(13, 0, 13))
	var foreign := world.spawn_tree(Vector3i(8, 0, 8))
	foreign.faction_id = Faction.Id.HOSTILE
	Fixture.sync(world)
	var manager := world.get_task_manager()
	var command := world.make_world_command(Cmd.Kind.CHOP_AREA, Vector3i(10, 0, 10), {"end": Vector3i(6, 0, 6)})
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 2,
		"reversed rectangle schedules current neutral trees but excludes foreign and outside trees")
	_check(manager.tasks.size() == 2 and world.execute_game_command(command).reason == "duplicate",
		"one accepted area creates distinct intents and replay cannot duplicate them")
	var targets: Array = manager.tasks.map(func(task: Dictionary): return task.intent_target_id)
	_check(world.get_entity_id(first) in targets and world.get_entity_id(second) in targets
		and world.get_entity_id(outside) not in targets and world.get_entity_id(foreign) not in targets, "batch owns exact tree identities rather than future tree cells")
	command = world.make_world_command(Cmd.Kind.CHOP_AREA, Vector3i(6, 0, 6), {"end": Vector3i(10, 0, 10)})
	_check(world.execute_game_command(command).accepted == 0 and manager.tasks.size() == 2, "repeated region has no extra pending tree intents")
	command.version = 8
	_check(not Cmd.valid(command), "older command envelope cannot claim new area operation")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and world.get_task_manager().tasks.size() == 2, "actual checkpoint restores every accepted tree target and intent")
	manager = world.get_task_manager()
	var fresh := world.spawn_tree(Vector3i(11, 0, 11))
	Fixture.sync(world)
	var next: int = world._entity_registry.next_id
	world._entity_registry.next_id = world._entity_registry.MAX_ID
	command = world.make_world_command(Cmd.Kind.CHOP_AREA, Vector3i(11, 0, 11), {"end": Vector3i(13, 0, 13)})
	_check(world.execute_game_command(command).reason == "identity_capacity" and manager.tasks.size() == 2
		and fresh.is_available(), "identity capacity rejects whole area before allocating rows or harming trees")
	world._entity_registry.next_id = next
	var original_tasks: Array[Dictionary] = manager.tasks.duplicate()
	manager.tasks.clear()
	for index in range(manager.Intent.MAX_PENDING):
		manager.tasks.append({"type": manager.TaskType.MINE, "intent_id": index + 1})
	command = world.make_world_command(Cmd.Kind.CHOP_AREA, Vector3i(11, 0, 11), {"end": Vector3i(13, 0, 13)})
	_check(world.execute_game_command(command).reason == "queue_capacity" and world._entity_registry.next_id == next,
		"full intent queue rejects complete area without allocating identities")
	manager.tasks.assign(original_tasks)
	var bad := world.make_world_command(Cmd.Kind.CHOP_AREA, Vector3i(11, 0, 11), {"end": Vector3i(-1, 0, 11)})
	_check(world.execute_game_command(bad).reason == "target" and manager.tasks.size() == 2, "out-of-world area endpoint rejects without queue changes")
	scene.free()
	print("%s: chop area (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
