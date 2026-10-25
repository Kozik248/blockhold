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
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0] as WorkerAI
	world._register_block(Vector3i(9, 1, 8), C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(Vector3i(11, 1, 8), C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ore := world.get_warehouse().deposit_resource(C.BlockType.ORE, Vector3i(2, 0, 2))
	var log := world.get_warehouse().deposit_resource(C.BlockType.WOOD_LOG, Vector3i(4, 0, 2))
	_check(ore != null and log != null, "fixture has exact ore/log demand for one sword")
	manager.add_craft_task(Vector3i(9, 1, 8))
	var parent: Dictionary = manager.tasks[0]
	var parent_id: int = parent.intent_id
	_check(manager.set_intent_priority(parent_id, 7), "manual parent accepts high priority before dependency creation")
	var child := manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(child.get("automatic", false) and child.type == TaskManager.TaskType.CRAFT_PLANKS
		and child.dependency_of == parent.id, "planner creates and reserves automatic plank dependency")
	worker.current_task = child
	_check(child.get("intent_priority") == 7, "new automatic dependency inherits parent priority")
	_check(manager.set_intent_priority(parent_id, 3) and child.intent_priority == 3
		and worker.current_task == child, "priority update reaches reserved dependency without interrupting its owner")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_INTENT_ACTIVE, [], Vector3i.ZERO,
		parent_id, 0, {"active": false})).accepted == 1, "pause targets manual parent, not local child task ID")
	_check(worker.current_task.is_empty() and manager.tasks.size() == 1 and not parent.intent_active,
		"parent pause interrupts and removes its old derived child")
	_check(world.get_warehouse().available_count() == 2 and world.resolve_resource(ore.resource_id) == ore
		and world.resolve_resource(log.resource_id) == log, "derived reservation releases exact unchanged physical resources")
	_check(manager._dependency_supply().get(C.BlockType.WOOD_PLANK, 0) == 0,
		"paused parent/removed child cannot promise nonexistent planks")
	manager.add_craft_task(Vector3i(9, 1, 8))
	var next_parent: Dictionary = manager.tasks[1]
	var next_child := manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(next_child.get("automatic", false) and next_child.dependency_of == next_parent.id,
		"other active demand replans real plank production rather than waiting on paused promise")
	worker.current_task = next_child
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.CANCEL_INTENT, [], Vector3i.ZERO,
		next_parent.intent_id)).accepted == 1, "cancel active second parent")
	_check(manager.tasks.size() == 1 and worker.current_task.is_empty() and world.get_warehouse().available_count() == 2,
		"cancel recursively cleans active dependency without deleting paused unrelated parent")
	_check(world.serialize().task_intents.size() == 1 and not world.serialize().task_intents[0].active,
		"only original paused manual demand remains durable")
	scene.free()
	await process_frame
	print("%s: production dependency pause (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
