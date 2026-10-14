extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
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
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(8, 0, 8))
	first.reset_to(Vector3i(7, 0, 8))
	first._path.assign([first.current_cell, second.current_cell])
	second._path.assign([second.current_cell, first.current_cell, Vector3i(6, 0, 8)])
	for worker: WorkerAI in [first, second]:
		worker._at_anchor = true
		worker.is_moving = true
		worker._path_index = 1
		worker.state = WorkerAI.State.FETCHING_RESOURCE
	_check(world.get_entity_id(first) < world.get_entity_id(second), "fixture has stable lower-ID actor aiming at peer's current tile")
	var route := world.worker_traffic.detour(second, second._path.back(), first.current_cell)
	_check(not route.is_empty() and route.back() == Vector3i(6, 0, 8) and first.current_cell not in route,
		"higher-ID moving actor may detour when lower-ID peer cannot avoid its occupied destination")
	_check(first._path.back() == second.current_cell and first.is_moving and second.is_moving,
		"detour planning preserves both ongoing movement intents")
	first._path.append(Vector3i(9, 0, 8))
	_check(world.worker_traffic.detour(second, second._path.back(), first.current_cell).is_empty(),
		"ordinary head-on flow retains stable-ID winner when neither goal is occupied by peer")
	for cell: Vector3i in [Vector3i(6, 0, 8), Vector3i(7, 0, 7), Vector3i(7, 0, 9)]:
		Fixture.extra_worker(world, cell)
	second._path.assign([second.current_cell, first.current_cell, Vector3i(6, 0, 6)])
	var fallback := world.worker_traffic.detour(second, second._path.back(), first.current_cell)
	_check(not fallback.is_empty() and fallback.back() == Vector3i(6, 0, 6) and first.current_cell not in fallback,
		"higher-ID actor clears a crowd when the preferred actor has no available detour")
	scene.free()
	print("%s: traffic occupied destination (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
