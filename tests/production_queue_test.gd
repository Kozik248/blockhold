extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const STATION := Vector3i(9, 1, 8)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _edit(world: VoxelWorldManager, id: int, active: bool, cancel: bool = false) -> Dictionary:
	return world.execute_game_command(world.make_game_command(Cmd.Kind.CANCEL_INTENT if cancel else Cmd.Kind.SET_INTENT_ACTIVE,
		[], Vector3i.ZERO, id, 0, {} if cancel else {"active": active}))
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0] as WorkerAI
	world._register_block(STATION, C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ore := world.get_warehouse().deposit_resource(C.BlockType.ORE, Vector3i(2, 0, 2))
	var plank := world.get_warehouse().deposit_resource(C.BlockType.WOOD_PLANK, Vector3i(4, 0, 2))
	_check(ore != null and plank != null and manager.add_craft_batches(STATION, 3) == 3, "fixture has three manual recipes and one physical ingredient set")
	var first: Dictionary = manager.tasks[0]
	var second: Dictionary = manager.tasks[1]
	var third: Dictionary = manager.tasks[2]
	var ids: Array[int] = [first.intent_id, second.intent_id, third.intent_id]
	_check(_edit(world, ids[0], false).accepted == 1 and not first.intent_active, "pause command disables targeted intent")
	_check(_edit(world, ids[0], false).accepted == 1 and manager.tasks.size() == 3, "repeat pause does not delete or duplicate intent")
	var claimed := manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(not claimed.is_empty() and claimed.intent_id == ids[1], "scheduler skips paused first batch and reserves second")
	worker.current_task = claimed
	_check(world.get_warehouse().available_count() == 0, "actual ingredient set is reserved for second batch")
	var ore_id: int = ore.resource_id
	var plank_id: int = plank.resource_id
	_check(_edit(world, ids[1], false, true).accepted == 1 and manager.find_intent(ids[1]).is_empty(), "cancel command removes the reserved batch")
	_check(worker.current_task.is_empty() and world.get_warehouse().available_count() == 2
		and world.resolve_resource(ore_id) == ore and world.resolve_resource(plank_id) == plank,
		"cancellation releases worker and both original ingredients without replacement")
	_check(_edit(world, ids[1], false, true).accepted == 0, "late duplicate cancellation cannot target a new intent")
	_check(_edit(world, ids[0], true).accepted == 1 and first.intent_active, "resume command reactivates original first batch")
	var command := world.make_game_command(Cmd.Kind.SET_INTENT_ACTIVE, [], Vector3i.ZERO, ids[0], 0, {"active": false})
	var old := command.duplicate(true)
	old.version = 4
	_check(not Cmd.valid(old) and world.execute_game_command(old).accepted == 0, "version 4 cannot declare new intent editing opcode")
	var corrupt := command.duplicate(true)
	corrupt.payload.active = 1
	_check(not Cmd.valid(corrupt), "pause flag must be bool")
	corrupt = command.duplicate(true)
	corrupt.target_id = 0
	_check(not Cmd.valid(corrupt), "intent editor requires positive stable target identity")
	_check(world.execute_game_command(command, Faction.Id.HOSTILE).accepted == 0 and first.intent_active,
		"foreign sender cannot pause player recipe")
	_check(world.execute_game_command(command).accepted == 1 and world.execute_game_command(command).accepted == 0,
		"command replay cannot edit queue twice")
	var snapshot := world.serialize()
	_check(snapshot.task_intents.size() == 2 and snapshot.task_intents[0].id == ids[0]
		and not snapshot.task_intents[0].active and snapshot.task_intents[1].id == ids[2], "snapshot retains paused intent and excludes canceled batch")
	_check(world.deserialize(snapshot) == OK, "edited queue restores through real world boundary")
	manager = world.get_node("TaskManager") as TaskManager
	_check(not manager.find_intent(ids[0]).intent_active and manager.find_intent(ids[1]).is_empty()
		and not manager.find_intent(ids[2]).is_empty(), "restore preserves pause/cancel identity distinctions")
	_check(world.execute_game_command(command).accepted == 0, "pre-load context cannot edit restored queue")
	_check(_edit(world, ids[0], true).accepted == 1, "fresh context resumes restored original intent")
	scene.free()
	await process_frame
	print("%s: production queue (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
