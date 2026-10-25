extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 40.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for z in range(16):
		if z == 8: continue
		for y in [1, 2]: world._register_block(Vector3i(8, y, z), C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var first := world.get_workers()[0] as WorkerAI
	first.reset_to(Vector3i(3, 0, 7))
	var actors: Array[WorkerAI] = [first, Fixture.extra_worker(world, Vector3i(3, 0, 8)), Fixture.extra_worker(world, Vector3i(3, 0, 9))]
	var ids: Array[int] = []
	for worker: WorkerAI in actors:
		worker.move_speed = 2.5
		worker.set_physics_process(true)
		ids.append(world.get_entity_id(worker))
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(12, 0, 8))).accepted == 3,
		"three native workers receive distinct goals beyond one-cell gate")
	var goals: Dictionary = {}
	for worker: WorkerAI in actors:
		goals[world.get_entity_id(worker)] = worker.unit_order.cell
		_check(worker._path.has(Vector3i(8, 0, 8)), "assigned path actually crosses the only open gate")
	_check(await _until(func(): return actors.all(func(worker: WorkerAI): return worker.current_cell.x >= 6)), "whole group moves toward gate through physical motor")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK, "moving group checkpoint restores distinct full destinations")
	actors.clear()
	for id: int in ids:
		var worker := world.resolve_entity(id) as WorkerAI
		actors.append(worker)
		_check(worker.unit_order.cell == goals[id], "restored worker retains assigned goal beyond saved segment")
	_check(await _until(func(): return actors.all(func(worker: WorkerAI): return worker.current_cell == goals[world.get_entity_id(worker)] and not worker.is_moving)),
		"native group passes gate after load and reaches three different available slots")
	for a in range(actors.size()):
		for b in range(a + 1, actors.size()):
			_check(actors[a].global_position.distance_to(actors[b].global_position) >= 0.9, "completed group capsules occupy separate positions")
	for worker: WorkerAI in actors:
		worker.role = WorkerAI.Role.KNIGHT # Isolated tactical fixture, not a free promotion command.
		worker.autonomy_enabled = true
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND, ids, Vector3i(12, 0, 12))).accepted == 3,
		"group defense preflights distinct available anchors")
	_check(await _until(func(): return actors.all(func(worker: WorkerAI): return worker.current_cell == worker.unit_order.cell and not worker.is_moving)),
		"group defenders arrive at separate fixed anchors")
	_check(actors.all(func(worker: WorkerAI): return worker.unit_order.kind == Order.Kind.DEFEND), "defense posture persists separately for each assigned anchor")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK_MOVE, ids, Vector3i(12, 0, 5))).accepted == 3,
		"group attack-move uses prepared distinct destinations")
	_check(await _until(func(): return actors.all(func(worker: WorkerAI): return worker.unit_order.kind == Order.Kind.DEFEND and worker.current_cell == worker.unit_order.cell and not worker.is_moving)),
		"group attack-move ends defending distinct slots")
	scene.free()
	print("%s: group destinations physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
