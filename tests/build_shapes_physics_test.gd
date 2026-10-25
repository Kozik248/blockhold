extends "res://tests/blueprint_library_physics_test.gd"
const Shape = preload("res://scripts/system/voxel_build_shape.gd")
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(4, 0, 4), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(6, 0, 4), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var originals: Dictionary = {}
	for index in range(6):
		var stock := world.deposit_resource(C.BlockType.STONE)
		originals[world.get_resource_id(stock)] = true
	var cells := Shape.generate(Vector3i(7, 1, 9), Vector3i(9, 1, 9), Vector3i.ONE, Shape.Shape.WALL, 2)
	_check(cells.size() == 6 and world.place_blueprint_design(Shape.origin(cells), Shape.entries(cells, C.BlockType.STONE, 0)) == 6, "two-layer wall plans as one funded six-prefab design")
	var planned: Dictionary = {}
	for anchor: Vector3i in cells: planned[anchor] = world.get_construction_id(anchor, true)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(3, 0, 7))
	worker.autonomy_enabled = true
	var built := await _until(func(): return world.blueprint_states.is_empty())
	_check(built, "real civilian constructs full two-level wall through ordinary fetching and support sequence")
	if built:
		for anchor: Vector3i in cells:
			_check(world.can_deconstruct(anchor) and world.get_construction_id(anchor) == planned[anchor] and world.get_voxel_material(anchor - Vector3i.UP * anchor.y) == C.BlockType.DIRT, "wall preserves each construction ID and original ground")
		var consumed := true
		for id: int in originals: consumed = consumed and world.resolve_resource(id) == null
		_check(consumed and world.get_warehouse().total_count() == 0 and worker.carried_material == C.BlockType.AIR, "six wall prefabs consume exactly six original stone resources")
		_check(world.execute_game_command(world.make_world_command(GameCommand.Kind.UNDO_PLANNING)).accepted == 0 and world.block_states.size() == 8, "completed wall cannot be erased by planning undo")
		var move := world.execute_game_command(world.make_game_command(GameCommand.Kind.MOVE, [world.get_entity_id(worker)], Vector3i(3, 0, 7)))
		_check(move.accepted == 1, "production movement command accepts builder's exit intent")
		_check(await _until(func(): return worker.current_cell == Vector3i(3, 0, 7) and not worker.is_moving), "builder physically exits wall work area after construction")
	scene.free()
	print("%s: build shapes native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
