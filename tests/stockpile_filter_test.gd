extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const F = preload("res://scripts/economy/stockpile_filter.gd")
const PLATE := Vector3i(2, 0, 2)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _rule(world: VoxelWorldManager, key: String, count: int) -> Dictionary:
	return world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER, PLATE,
		{"material_key": key, "max_count": count}))
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var inventory := world.get_warehouse()
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(_rule(world, "ore", 2).accepted == 1, "filter command accepts known kind and bounded stack limit")
	_check(not inventory.can_accept(PLATE, C.BlockType.WOOD_PLANK) and inventory.can_accept(PLATE, C.BlockType.ORE),
		"empty ore palette rejects plank rather than choosing arbitrary first type")
	var first := inventory.deposit_resource(C.BlockType.ORE, PLATE)
	var second := inventory.deposit_resource(C.BlockType.ORE, PLATE)
	_check(first != null and second != null and inventory.deposit_resource(C.BlockType.ORE, PLATE) == null,
		"physical admissions stop exactly at configured two-item limit")
	var id1: int = first.resource_id
	var id2: int = second.resource_id
	_check(_rule(world, "wood_plank", 1).accepted == 1, "occupied palette can receive a future incompatible rule")
	_check(inventory.material_count(C.BlockType.ORE) == 2 and world.resolve_resource(id1) == first
		and world.resolve_resource(id2) == second and first.stored and second.stored,
		"new kind/lower limit preserves both old frozen items and their identities")
	_check(not inventory.can_accept(PLATE, C.BlockType.ORE) and not inventory.can_accept(PLATE, C.BlockType.WOOD_PLANK),
		"occupied incompatible palette admits no additional kind before old goods leave")
	var snapshot := world.serialize()
	_check(snapshot.stockpile_filters.size() == 1 and F.valid(snapshot.stockpile_filters[0]), "filter is serialized as a bounded data-only DTO")
	for mutation in ["key", "limit", "target", "duplicate"]:
		var bad := snapshot.duplicate(true)
		match mutation:
			"key": bad.stockpile_filters[0].material_key = "missing"
			"limit": bad.stockpile_filters[0].max_count = 5
			"target": bad.stockpile_filters[0].target_id += 1
			"duplicate": bad.stockpile_filters.append(bad.stockpile_filters[0].duplicate())
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(first), "invalid filter rejects before scene changes: " + mutation)
	_check(world.deserialize(snapshot) == OK, "occupied filter checkpoint restores")
	inventory = world.get_warehouse()
	_check(inventory.stockpile_filters[PLATE].material_key == "wood_plank" and inventory.material_count(C.BlockType.ORE) == 2,
		"restore keeps restrictive rule and preexisting goods independently")
	first = world.resolve_resource(id1)
	second = world.resolve_resource(id2)
	_check(first.take_stored() == C.BlockType.ORE and second.take_stored() == C.BlockType.ORE, "actual consumption empties old ore stack")
	_check(inventory.can_accept(PLATE, C.BlockType.WOOD_PLANK) and not inventory.can_accept(PLATE, C.BlockType.ORE),
		"emptied palette begins accepting its configured future kind")
	_check(inventory.deposit_resource(C.BlockType.WOOD_PLANK, PLATE) != null
		and inventory.deposit_resource(C.BlockType.WOOD_PLANK, PLATE) == null, "new type follows saved one-item limit")
	var command := world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER, PLATE, {"material_key": "", "max_count": 4})
	var old := command.duplicate(true)
	old.version = 6
	_check(not Cmd.valid(old), "version 6 cannot declare filter opcode")
	_check(world.execute_game_command(command, Faction.Id.HOSTILE).accepted == 0, "foreign sender cannot change palette rule")
	_check(world.execute_game_command(command).accepted == 1 and inventory.stockpile_filters.is_empty(), "all/default removes explicit filter")
	_check(world.execute_game_command(command).accepted == 0, "replay cannot apply filter twice")
	var stale := world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER, PLATE, {"material_key": "ore", "max_count": 2})
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	_check(world.execute_game_command(stale).accepted == 0, "old command cannot change rebuilt palette")
	var legacy := snapshot.duplicate(true)
	legacy.erase("stockpile_filters")
	_check(world.deserialize(legacy) == OK and inventory.stockpile_filters.is_empty(), "old world has default admission and no invented filters")
	scene.free()
	await process_frame
	print("%s: stockpile filters (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
