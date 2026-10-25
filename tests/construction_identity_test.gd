extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const CELL := Vector3i(8, 1, 8)
const PLAN := Vector3i(11, 1, 8)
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
	_check(world.get_construction_id(Vector3i(3, 0, 3)) == 0, "natural terrain has no fabricated construction identity")
	_check(world.place_blueprint(CELL, C.BlockType.LARGE_BLOCK, 1), "rotated multi-cell blueprint created")
	var id := world.get_construction_id(CELL, true)
	_check(id > 0 and world.resolve_construction(id).is_blueprint, "project has a logical identity before construction")
	for offset: Vector3i in C.footprint(C.BlockType.LARGE_BLOCK, 1):
		_check(world.get_construction_id(CELL + offset, true) == id, "all blueprint footprint cells resolve one identity")
	_check(not world.commit_build(CELL, C.BlockType.WOOD_LOG) and world.get_construction_id(CELL, true) == id,
		"failed payment preserves the project identity")
	_check(world.commit_build(CELL, C.BlockType.STONE), "paid project completes")
	_check(world.get_construction_id(CELL) == id and world.get_construction_id(CELL, true) == 0,
		"completion transfers the project identity to its constructed object")
	for offset: Vector3i in C.footprint(C.BlockType.LARGE_BLOCK, 1):
		_check(world.get_construction_id(CELL + offset) == id, "all constructed footprint cells keep the same identity")
	var resolved := world.resolve_construction(id)
	_check(resolved.anchor == CELL and not resolved.is_blueprint, "lookup identifies the constructed anchor and stage")
	resolved.materials.clear()
	_check(not world.block_states[CELL].materials.is_empty(), "lookup returns an independent value snapshot")
	_check(world.place_blueprint(PLAN, C.BlockType.STONE), "second independent project created")
	var plan_id := world.get_construction_id(PLAN, true)
	_check(plan_id > 0 and plan_id != id, "new project receives a distinct identity")
	world.spawn_debris(C.BlockType.ORE, world.to_global(Vector3(14, 2, 14)))
	var snapshot := world.serialize()
	var built_index := -1
	for i in range(snapshot.block_states.size()):
		if snapshot.block_states[i].anchor == CELL:
			built_index = i
	var corrupt := snapshot.duplicate(true)
	corrupt.block_states[built_index].construction_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.get_construction_id(CELL) == id,
		"construction/actor collision rejects before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.blueprint_states[0].construction_id = id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "project and constructed object cannot share an ID")
	corrupt = snapshot.duplicate(true)
	corrupt.block_states[built_index].construction_id = corrupt.debris[0].resource_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "construction/resource collision rejects")
	for bad: Variant in [0, -1, true, 1.5, 9007199254740991]:
		corrupt = snapshot.duplicate(true)
		corrupt.block_states[built_index].construction_id = bad
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "invalid construction ID rejects: %s" % str(bad))
	_check(world.deserialize(snapshot) == OK and world.get_construction_id(CELL) == id
		and world.get_construction_id(PLAN, true) == plan_id, "checkpoint preserves both construction stages")
	var command := world.make_world_command(Cmd.Kind.DECONSTRUCT, CELL)
	_check(command.target_id == id, "demolition command addresses the construction identity")
	command.target_id = world.get_entity_id(world.get_workers()[0])
	_check(world.execute_game_command(command).reason == "target", "another entity cannot masquerade as the construction target")
	command.target_id = id
	_check(world.execute_game_command(command).accepted == 1, "matching identity delegates paid demolition work")
	var stale := world.make_world_command(Cmd.Kind.DECONSTRUCT, CELL)
	world.request_remove_voxel(CELL)
	world._physics_process(1.0 / 60.0)
	_check(world.resolve_construction(id).is_empty(), "removed construction cannot resolve")
	_check(world.place_blueprint(CELL, C.BlockType.LARGE_BLOCK, 1), "replacement project can occupy the same anchor")
	var replacement := world.get_construction_id(CELL, true)
	_check(replacement != id and replacement != plan_id, "replacement has a fresh identity")
	_check(world.commit_build(CELL, C.BlockType.STONE), "replacement completes")
	_check(world.execute_game_command(stale).reason == "target", "old demolition cannot affect replacement construction")
	world._erase_blueprint(PLAN)
	_check(world.resolve_construction(plan_id).is_empty(), "cancelled project loses its identity")
	_check(world.place_blueprint(PLAN, C.BlockType.STONE) and world.get_construction_id(PLAN, true) != plan_id,
		"recreating a cancelled project gets a new ID")
	var legacy := snapshot.duplicate(true)
	for record: Dictionary in legacy.block_states + legacy.blueprint_states:
		record.erase("construction_id")
	_check(world.deserialize(legacy) == OK, "former save without construction IDs remains readable")
	_check(world.get_construction_id(CELL) != id and world.get_construction_id(PLAN, true) != plan_id,
		"legacy construction stages receive fresh identities")
	_check(world.serialize().block_states[0].construction_id == world.serialize().block_states[0].construction_id,
		"repeated legacy snapshot keeps its assigned identity")
	scene.free()
	print("%s: construction identity (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
