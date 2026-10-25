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
	for cell: Vector3i in [Vector3i(6,1,7), Vector3i(7,1,7), Vector3i(8,1,7), Vector3i(8,2,7), Vector3i(9,1,7), Vector3i(9,2,7)]:
		world._register_block(cell, C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var target := Vector3i(7,2,7)
	_check(world.place_blueprint(target), "fixture plans the step that closes the roof exit")
	var peer := Fixture.extra_worker(world, Vector3i(8,2,7))
	peer.command_stop()
	var builder := world.get_workers()[0] as WorkerAI
	var task: Dictionary = {}
	for candidate: Dictionary in builder._tasks.tasks:
		if candidate.type == TaskManager.TaskType.BUILD and candidate.target_cell == target: task = candidate
	_check(not task.is_empty(), "real closing blueprint advertises a construction task")
	_check(not builder._build_exit_available(task, Vector3i(7,0,8), Vector3i(3,0,7)), "safe outside builder cannot close another stopped civilian's only exit")
	_check(peer.reset_to(Vector3i(4,0,8)), "peer can leave roof before closing construction")
	_check(builder._build_exit_available(task, Vector3i(7,0,8), Vector3i(3,0,7)), "peer movement invalidates cached refusal and permits safe closure")
	_check(peer.reset_to(Vector3i(7,1,7)), "peer can stand on the access column before construction")
	_check(peer.command_direct_move(Vector3i(6,1,7)) and not peer._at_anchor and peer._segment_to == Vector3i(6,1,7), "peer really commits a step away from the closing column")
	_check(builder._build_exit_available(task, Vector3i(7,0,8), Vector3i(3,0,7)), "committed departure permits closure using destination rather than blocked source")
	scene.free()
	print("%s: build peer exit (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
