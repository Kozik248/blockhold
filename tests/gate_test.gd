extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const CLOSED := 240
const OPEN := 241
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func _run() -> void:
	_check(not C.definition(CLOSED as C.BlockType).is_empty(), "closed gate has registered collision and build recipe")
	if failures == 0: _test_world()
	print("%s: gate logic (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
func _toggle(world: VoxelWorldManager, cell: Vector3i, opened: bool) -> Dictionary:
	return world.make_world_command(39 as Cmd.Kind, cell, {"open": opened})
func _test_world() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var cell := Vector3i(8, 1, 8)
	world._register_block(cell, CLOSED as C.BlockType, 0, C.BlockType.WOOD_PLANK, [6, 6, 6])
	Fixture.sync(world)
	var id: int = world.get_construction_id(cell)
	_check(not nav.is_walkable(Vector3i(8, 0, 8)), "closed gate blocks headroom through the actual doorway")
	var command := _toggle(world, cell, true)
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1, "owned state command opens completed gate")
	_check(world.execute_game_command(command).reason == "duplicate", "replayed opening cannot repeat state mutation")
	_check(world.get_voxel_material(cell) == OPEN and world.get_construction_id(cell) == id, "opening retains paid construction identity")
	_check(nav.is_walkable(Vector3i(8, 0, 8)) and nav.can_step(Vector3i(8, 0, 7), Vector3i(8, 0, 8)), "open gate enables ground passage")
	_check(not nav.can_step(Vector3i(7, 0, 8), Vector3i(8, 0, 8)), "frame posts disallow sideways entry through collision")
	_check(not nav.is_walkable(cell) and nav.is_walkable(cell + Vector3i.UP), "open void is not a false floor but top beam remains a support")
	var capture: Array = preload("res://scripts/system/blueprint_library.gd").capture(world, [cell])
	_check(capture.size() == 1 and capture[0].block == CLOSED, "library copies gate geometry with default closed state")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and world.get_voxel_material(cell) == OPEN and world.get_construction_id(cell) == id, "open state and construction identity survive checkpoint")
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(8, 0, 8))
	_check(world.execute_game_command(_toggle(world, cell, false)).reason == "occupied" and world.get_voxel_material(cell) == OPEN, "closing refuses a capsule inside doorway")
	worker.reset_to(Vector3i(3, 0, 3))
	var enemy := load("res://scenes/enemy.tscn").instantiate() as EnemyAI
	world.add_child(enemy)
	_check(enemy.configure(nav, world, world.get_home_crystal(), Vector3i(8, 0, 8)), "hostile fixture occupies actual open portal")
	enemy.set_physics_process(false)
	_check(world.execute_game_command(_toggle(world, cell, false)).reason == "occupied", "hostile capsule also prevents crushing closure")
	enemy.free()
	worker.reset_to(Vector3i(8, 2, 8))
	_check(world.execute_game_command(_toggle(world, cell, false)).accepted == 1 and not nav.is_walkable(Vector3i(8, 0, 8)), "vacant gate closes and removes passage")
	_check(nav.is_walkable(Vector3i(8, 2, 8)), "closing preserves support for actor above top beam")
	worker.reset_to(Vector3i(3, 0, 3))
	var stale := _toggle(world, cell, true)
	stale.target_revision += 1
	_check(world.execute_game_command(stale).accepted == 0 and world.get_voxel_material(cell) == CLOSED, "stale revision cannot reopen gate")
	_check(not world.can_place_blueprint(Vector3i(10, 1, 8), OPEN as C.BlockType), "internal open variant cannot be planned directly")
	for value: Variant in [1, "true", null]:
		var bad := _toggle(world, cell, true)
		bad.payload.open = value
		_check(not Cmd.valid(bad), "open payload strictly rejects non-boolean")
	for rotation in range(4):
		var rotated := Vector3i(12, 1, 5)
		world._register_block(rotated, CLOSED as C.BlockType, rotation, C.BlockType.WOOD_PLANK, [6, 6, 6])
		Fixture.sync(world)
		_check(world.execute_game_command(_toggle(world, rotated, true)).accepted == 1, "each authored quarter-turn opens")
		var floor_cell := rotated - Vector3i.UP
		var along := Vector3i.BACK if rotation % 2 == 0 else Vector3i.RIGHT
		var across := Vector3i.RIGHT if rotation % 2 == 0 else Vector3i.BACK
		_check(nav.can_step(floor_cell - along, floor_cell) and not nav.can_step(floor_cell - across, floor_cell), "rotated frame uses matching passage axis and physical posts")
		_check(nav.siege_blockers(floor_cell - along, floor_cell).is_empty(), "open passage does not advertise frame as siege excavation")
	scene.free()
