extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const P = preload("res://scripts/economy/production_policy.gd")
const STATION := Vector3i(9, 1, 5)
const PLATE := Vector3i(2, 0, 2)
const TEST_SAVE := "user://economy-rules-test.sav"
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
	var tasks := world.get_node("TaskManager") as TaskManager
	world._register_block(STATION, C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ore_ids: Array[int] = []
	for index in range(2): ore_ids.append(world.get_warehouse().deposit_resource(C.BlockType.ORE, PLATE).resource_id)
	_check(world.get_warehouse().set_stockpile_filter(PLATE, "wood_plank", 1), "occupied ore warehouse receives new plank filter with cap one")
	tasks.add_craft_batches(STATION, 1)
	var intent_id: int = tasks.tasks[0].intent_id
	tasks.tasks[0].work_seconds = 0.2
	tasks.edit_intent(intent_id, false, false)
	tasks.set_production_policy(STATION, P.Mode.TARGET, 3, false)
	tasks.production_policies[STATION].work_seconds = 0.4
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var actor_ids: Array[int] = [world.get_entity_id(first), world.get_entity_id(second)]
	world.get_node("VoxelPathfinder")._ordinary_pending = true
	_check(world.execute_game_command(world.make_game_command(preload("res://scripts/system/game_command.gd").Kind.MOVE,
		actor_ids, Vector3i(10, 0, 10))).accepted == 2, "file fixture includes pending formation during incomplete graph")
	var selection: Array[WorkerAI] = [first, second]
	world.selection_groups.store(4, selection)
	var save := root.get_node("SaveManager")
	var original_path: String = save.save_path
	save.save_path = TEST_SAVE
	paused = true
	_check(save.save_game(world) == OK and paused, "real compressed save includes combined economy rules while preserving menu pause")
	var read: Dictionary = save.read_save()
	_check(read.error == OK and read.data.world.production_policies.size() == 1
		and read.data.world.stockpile_filters.size() == 1 and read.data.world.task_intents.size() == 1,
		"verified file decodes manual queue, policy and filter together")
	_check(read.data.world.pending_group_orders.size() == 1 and read.data.world.pending_group_orders[0].actors == actor_ids,
		"actual compressed file includes both deferred actor identities and original target")
	_check(read.data.world.selection_groups.size() == 1 and read.data.world.selection_groups[0].slot == 4,
		"actual compressed file includes chosen UI group alongside simulation rules")
	_check(read.data.world.stockpile_filters[0].material_key == "wood_plank"
		and read.data.world.production_policies[0].cell is Vector3i,
		"actual Variant codec preserves semantic keys and typed cell coordinates")
	var command_before := world.make_world_command(preload("res://scripts/system/game_command.gd").Kind.SET_STOCKPILE_FILTER,
		PLATE, {"material_key": "ore", "max_count": 4})
	tasks.set_production_policy(STATION, P.Mode.MANUAL, 1, false)
	tasks.edit_intent(intent_id, false, true)
	world.get_warehouse().set_stockpile_filter(PLATE, "", 4)
	world.group_orders.clear()
	world.selection_groups.clear()
	_check(save.load_game(world) == OK and paused, "real file restores all three configurations and retains pause")
	_check(world.group_orders.requests.size() == 1 and world.group_orders.requests[0].cell == Vector3i(10, 0, 10),
		"file restores deferred goal without executing movement while still paused")
	_check(world.selection_groups.slots[4] == actor_ids and world.selection_groups.members(4).size() == 2,
		"file restores UI group as stable IDs resolving to the new live worker nodes")
	tasks = world.get_node("TaskManager") as TaskManager
	_check(not tasks.find_intent(intent_id).intent_active and is_equal_approx(tasks.find_intent(intent_id).work_seconds, 0.2),
		"manual intent identity, pause and time survive file round trip")
	_check(not tasks.production_policies[STATION].active and tasks.production_policies[STATION].limit == 3
		and is_equal_approx(tasks.production_policies[STATION].work_seconds, 0.4), "policy pause, target and own time remain separate from manual batch")
	_check(world.get_warehouse().stockpile_filters[PLATE].max_count == 1
		and not world.get_warehouse().can_accept(PLATE, C.BlockType.ORE), "restored filter still blocks further ore delivery")
	for id: int in ore_ids:
		var body := world.resolve_resource(id)
		_check(is_instance_valid(body) and body.stored and body.material_id == C.BlockType.ORE,
			"original excess and incompatible ore retained by actual file load")
	_check(world.execute_game_command(command_before).accepted == 0, "old pre-load command context cannot overwrite restored filter")
	var corrupt: Dictionary = read.data.duplicate(true)
	corrupt.world.stockpile_filters[0].material_key = "missing.resource"
	_check(save._write_snapshot(corrupt) == ERR_FILE_CORRUPT, "invalid combined snapshot cannot replace previously verified file")
	_check(save.read_save().data.world.stockpile_filters[0].material_key == "wood_plank",
		"failed transaction leaves previous valid economy configuration available")
	_check(save.save_game(world) == OK and FileAccess.file_exists(TEST_SAVE + ".bak"), "second valid combined save creates recoverable backup")
	paused = false
	save.save_path = original_path
	scene.free()
	print("%s: economy rules file (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
