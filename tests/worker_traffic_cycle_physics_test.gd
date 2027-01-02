extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
var closest := INF
var world: VoxelWorldManager
var ids: Array[int] = []
var cells: Array[Vector3i] = [Vector3i(7, 0, 8), Vector3i(8, 0, 8), Vector3i(8, 0, 9), Vector3i(7, 0, 9)]
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _workers() -> Array[WorkerAI]:
	var result: Array[WorkerAI] = []
	for id: int in ids: result.append(world.resolve_entity(id) as WorkerAI)
	return result
func _observe() -> void:
	var workers := _workers()
	for a in range(workers.size()):
		for b in range(a + 1, workers.size()):
			closest = minf(closest, workers[a].global_position.distance_to(workers[b].global_position))
func _until(condition: Callable, timeout_ms: int) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(timeout_ms * 0.001 * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		_observe()
		await physics_frame
		await process_frame
	_observe()
	return bool(condition.call())
func _arrived() -> bool:
	var workers := _workers()
	for index in range(workers.size()):
		if workers[index].current_cell != cells[(index + 1) % cells.size()] or workers[index].is_moving: return false
	return true
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var first := world.get_workers()[0] as WorkerAI
	first.reset_to(cells[0])
	ids.append(world.get_entity_id(first))
	for index in range(1, cells.size()):
		var worker := Fixture.extra_worker(world, cells[index], true)
		worker.autonomy_enabled = false
		ids.append(world.get_entity_id(worker))
	for index in range(ids.size()):
		_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, [ids[index]], cells[(index + 1) % cells.size()])).accepted == 1,
			"native cycle retains individual occupied endpoint command")
	_check(await _until(func(): return _workers().all(func(worker: WorkerAI): return worker._traffic_waiting), 5000),
		"four adjacent native actors simultaneously wait in a directed movement cycle")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "movement-cycle checkpoint restores four intentions without traffic reservations")
	_check(await _until(_arrived, 15000), "native four-actor cycle clears itself and each unit reaches its original endpoint after Load")
	_check(closest >= 0.55, "cycle detours never overlap physical capsules")
	scene.free()
	print("%s: worker traffic cycle native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
