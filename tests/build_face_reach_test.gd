extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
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
	for y in [1,2]: world._register_block(Vector3i(8,y,8),C.BlockType.STONE,0,C.BlockType.STONE)
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	var stand := Vector3i(8,0,9)
	var target := Vector3i(8,3,8)
	_check(world.place_blueprint(target), "third level is supported by completed column")
	var task := {"type": TaskManager.TaskType.BUILD, "target_cell": target}
	_check(worker._build_work_cell(task,stand) == target, "worker reaches visible lower face of third level without reaching through the lower column")
	world.cancel_blueprint_targets([{ "cell": target, "construction_id": world.get_construction_id(target,true) }])
	world._register_block(target,C.BlockType.STONE,0,C.BlockType.STONE)
	target = Vector3i(8,4,8)
	_check(world.place_blueprint(target), "fourth level has actual support")
	Fixture.sync(world)
	task.target_cell = target
	_check(worker._build_work_cell(task,stand).x < 0, "fourth level remains beyond physical two-metre reach from ground")
	world._register_block(Vector3i(8,1,9),C.BlockType.STONE,0,C.BlockType.STONE)
	Fixture.sync(world)
	_check(worker._build_work_cell(task,Vector3i(8,1,9)) == target, "real raised stand restores access to fourth level")
	scene.free()
	print("%s: build face reach (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
