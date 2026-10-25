extends SceneTree
const Shape = preload("res://scripts/system/voxel_build_shape.gd")
const Library = preload("res://scripts/system/blueprint_library.gd")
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
	var start := Vector3i(5, 1, 5)
	var end := Vector3i(8, 5, 7)
	var layer := Shape.generate(start, end, Vector3i.ONE, Shape.Shape.LAYER, 1)
	_check(layer.size() == 12 and layer.all(func(cell: Vector3i): return cell.y == 1), "rectangle stays on starting height despite different end elevation")
	var wall := Shape.generate(start, end, Vector3i.ONE, Shape.Shape.WALL, 3)
	_check(wall.size() == 18 and wall[0] == start and wall.back().y == 3, "diagonal wall follows face-connected DDA across three prefab layers")
	var perimeter := Shape.generate(start, end, Vector3i.ONE, Shape.Shape.PERIMETER, 2)
	var unique: Dictionary = {}
	for cell: Vector3i in perimeter: unique[cell] = true
	_check(perimeter.size() == 20 and unique.size() == 20 and not unique.has(Vector3i(6, 1, 6)), "two-level outline has unique corners and empty center")
	_check(Shape.generate(start, start, Vector3i.ONE, Shape.Shape.PERIMETER, 2).size() == 2, "degenerate outline becomes one vertical column")
	var reversed := Shape.generate(Vector3i(8, 1, 7), Vector3i(5, 1, 5), Vector3i.ONE, Shape.Shape.LAYER, 1)
	var reversed_set: Dictionary = {}
	for cell: Vector3i in reversed: reversed_set[cell] = true
	var normal_set: Dictionary = {}
	for cell: Vector3i in layer: normal_set[cell] = true
	_check(normal_set == reversed_set, "reversed rectangle gives same cell set")
	var brick := Shape.generate(start, start + Vector3i(4, 0, 2), Vector3i(2, 1, 1), Shape.Shape.LAYER, 2)
	_check(brick.size() == 18 and Library.valid_entries(Shape.entries(brick, C.BlockType.LARGE_BLOCK, 0)), "large bricks tile whole nonoverlapping footprint in repeated layers")
	_check(Shape.generate(start, Vector3i(127, 1, 127), Vector3i.ONE, Shape.Shape.LAYER, 16).is_empty(), "oversized area rejects before allocating its full cell set")
	_check(Shape.generate(start, start, Vector3i.ONE, Shape.Shape.LAYER, 17).is_empty(), "excess layer count rejects")
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var plans := Shape.entries(perimeter, C.BlockType.STONE, 0)
	var origin := Shape.origin(perimeter)
	_check(world.preview_blueprint_design(origin, plans), "whole castle outline derives layered supports")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.BUILD_DESIGN, origin, {"entries": plans})).accepted == 20, "existing design command atomically plans outline")
	_check(world.planning_history.undo_steps.size() == 1, "whole shape is one undo operation")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.UNDO_PLANNING)).accepted == 20 and world.blueprint_states.is_empty(), "undo removes full outline without residual ghosts")
	Fixture.set_cell(world, Vector3i(6, 1, 5), C.BlockType.STONE)
	_check(world.place_blueprint_design(origin, plans) == 0 and world.blueprint_states.is_empty(), "one collision rejects entire shape instead of punching an implicit hole")
	Fixture.set_cell(world, Vector3i(6, 1, 7), C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(7, 1, 7), C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(8, 1, 7), C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(8, 2, 7), C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(9, 1, 7), C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(9, 2, 7), C.BlockType.STONE)
	Fixture.sync(world)
	var close_step := Vector3i(7, 2, 7)
	_check(world.place_blueprint(close_step), "fixture has remaining upper block beside occupied roof")
	var worker := world.get_workers()[0] as WorkerAI
	var task := {"id": 10000, "type": TaskManager.TaskType.BUILD, "target_cell": close_step}
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	_check(not nav.find_path(Vector3i(8, 2, 7), Vector3i(3, 0, 7)).is_empty(), "roof has current exit through remaining low step")
	_check(not worker._build_exit_available(task, Vector3i(8, 2, 7), Vector3i(3, 0, 7)), "future solid footprint rejects roof stand that loses sole return route")
	_check(worker._build_exit_available(task, Vector3i(7, 0, 8), Vector3i(3, 0, 7)) and worker._build_work_cell(task, Vector3i(7, 0, 8)).x >= 0, "physical reach permits safe two-height work from outside ground")
	print("%s: build shapes (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
