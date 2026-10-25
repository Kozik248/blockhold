extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Intent = preload("res://scripts/ai/task_intent.gd")
const FORGE := Vector3i(9, 1, 8)
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var command := world.make_world_command(Cmd.Kind.CRAFT, FORGE, {"batches": 5})
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 5, "one command accepts five separate batches")
	var snapshot := world.serialize()
	var ids: Dictionary = {}
	for intent: Dictionary in snapshot.task_intents:
		ids[intent.id] = true
	_check(snapshot.task_intents.size() == 5 and ids.size() == 5, "each batch has its own stable intent identity")
	_check(snapshot.task_intents[0].quantity == 1 and snapshot.task_intents[4].quantity == 1, "batch does not change one-recipe quantity contract")
	_check(manager.tasks[0].requirements == [C.BlockType.ORE, C.BlockType.WOOD_PLANK]
		and manager.tasks[4].requirements == [C.BlockType.ORE, C.BlockType.WOOD_PLANK], "every batch retains original full cost")
	_check(world.execute_game_command(command).accepted == 0 and manager.tasks.size() == 5, "command replay cannot double batch order")
	for version in [2, 3]:
		var legacy := world.make_world_command(Cmd.Kind.CRAFT, FORGE)
		legacy.version = version
		_check(Cmd.valid(legacy) and world.execute_game_command(legacy).accepted == 1, "legacy version %d still orders one batch" % version)
		legacy = world.make_world_command(Cmd.Kind.CRAFT, FORGE, {"batches": 2})
		legacy.version = version
		_check(not Cmd.valid(legacy) and world.execute_game_command(legacy).accepted == 0, "legacy envelope cannot smuggle new batch payload")
	for invalid: Variant in [0, -1, 21, true, 1.5, "3"]:
		var before: int = world._entity_registry.next_id
		var count := manager.tasks.size()
		var bad := world.make_world_command(Cmd.Kind.CRAFT, FORGE, {"batches": invalid})
		_check(not Cmd.valid(bad) and world.execute_game_command(bad).accepted == 0
			and manager.add_craft_batches(FORGE, invalid) == 0 and manager.tasks.size() == count
			and world._entity_registry.next_id == before, "invalid batch amount leaves queue and identity allocator untouched")
	var foreign := world.make_world_command(Cmd.Kind.CRAFT, FORGE, {"batches": 2})
	_check(world.execute_game_command(foreign, Faction.Id.HOSTILE).accepted == 0, "foreign sender cannot order batches")
	var stale := world.make_world_command(Cmd.Kind.CRAFT, FORGE, {"batches": 2})
	world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE)
	_check(world.execute_game_command(stale).accepted == 0, "replaced station rejects entire old batch command")
	manager.clear_tasks()
	# Only one slot remains: reserve no subset of a two-batch request.
	for index in range(Intent.MAX_PENDING - 1):
		manager.tasks.append({"intent_id": index + 1})
	var next_id: int = world._entity_registry.next_id
	_check(manager.add_craft_batches(FORGE, 2) == 0 and manager.tasks.size() == Intent.MAX_PENDING - 1
		and world._entity_registry.next_id == next_id, "queue capacity rejection is atomic and burns no IDs")
	manager.clear_tasks()
	world._entity_registry.next_id = Intent.MAX_ID - 1
	_check(manager.add_craft_batches(FORGE, 2) == 0 and manager.tasks.is_empty()
		and world._entity_registry.next_id == Intent.MAX_ID - 1, "identity exhaustion rejects whole batch before invalid intent")
	scene.free()
	# A separate world restores the ordinary valid batch snapshot and preserves all IDs.
	scene = Fixture.create(self)
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(world.deserialize(snapshot) == OK, "five-batch world snapshot restores")
	var restored := world.serialize()
	var restored_ids: Dictionary = {}
	for intent: Dictionary in restored.task_intents: restored_ids[intent.id] = true
	_check(restored.task_intents.size() == 5 and restored_ids == ids, "save/load preserves all batches without collapsing or duplicating them")
	scene.free()
	await process_frame
	print("%s: craft batches (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
