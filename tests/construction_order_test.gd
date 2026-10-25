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
	world._register_block(Vector3i(2,0,2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for y in range(1,3): world._register_block(Vector3i(8,y,8), C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	world.deposit_resource(C.BlockType.STONE)
	world.deposit_resource(C.BlockType.STONE)
	var upper := Vector3i(8,3,8)
	var lower := Vector3i(15,1,15)
	_check(world.place_blueprint(upper) and world.place_blueprint(lower), "near upper and far lower plans have real support and payment")
	var manager := world.get_node("TaskManager") as TaskManager
	var claimed := manager.get_next_task(Vector3i(8,0,8), 777)
	_check(claimed.get("target_cell") == lower, "default construction finishes lower stages before nearby upper walls")
	if not claimed.is_empty(): manager.release_task(claimed.id,777)
	for task: Dictionary in manager.tasks:
		if task.target_cell == upper: task.intent_priority = 5
	claimed = manager.get_next_task(Vector3i(8,0,8),777)
	_check(claimed.get("target_cell") == upper, "explicit priority overrides automatic construction stages")
	scene.free()
	print("%s: construction order (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
