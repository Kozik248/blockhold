extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
var actors: Array[WorkerAI] = []
var closest := INF
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 40.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		for a in range(actors.size()):
			for b in range(a + 1, actors.size()):
				closest = minf(closest, actors[a].global_position.distance_to(actors[b].global_position))
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	for z in range(3, 17): world._register_block(Vector3i(8, 0, z), C.BlockType.STONE, 0, C.BlockType.STONE)
	for z in range(3, 9): world._register_block(Vector3i(8, 1, z), C.BlockType.STONE, 0, C.BlockType.STONE)
	var stair := Vector3i(8, 1, 9)
	world._register_block(stair, C.BlockType.STAIRS, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var first := world.get_workers()[0] as WorkerAI
	first.reset_to(Vector3i(8, 0, 14))
	actors = [first, Fixture.extra_worker(world, Vector3i(8, 0, 15), true), Fixture.extra_worker(world, Vector3i(8, 0, 16), true)]
	var ids: Array[int] = []
	for worker: WorkerAI in actors:
		worker.move_speed = 2.5
		ids.append(world.get_entity_id(worker))
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(8, 1, 5))).accepted == 3,
		"single-width raised corridor accepts three separate supported goals")
	var goals: Dictionary = {}
	for worker: WorkerAI in actors:
		goals[world.get_entity_id(worker)] = worker.unit_order.cell
		_check(worker._path.has(stair), "each real planned route crosses oriented two-tread stair")
	_check(goals[ids[0]].z < goals[ids[1]].z and goals[ids[1]].z < goals[ids[2]].z,
		"front arrivals receive deeper corridor positions and cannot seal rear destinations")
	_check(await _until(func(): return actors[0].current_cell == stair or actors[0]._segment_to == stair),
		"native group reaches actual stair before checkpoint")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK, "stair/corridor group checkpoint restores without saved peer claims")
	actors.clear()
	for id: int in ids:
		var worker := world.resolve_entity(id) as WorkerAI
		worker.move_speed = 2.5
		actors.append(worker)
	_check(await _until(func(): return actors.all(func(worker: WorkerAI): return worker.current_cell == goals[world.get_entity_id(worker)] and not worker.is_moving)),
		"all three native workers climb and finish in ordered distinct corridor positions after restore")
	_check(closest >= 0.55, "corridor and stair followers preserve capsule spacing throughout motion")
	_check(actors.all(func(worker: WorkerAI): return worker.is_on_floor() and worker.state != WorkerAI.State.FALLING),
		"traffic waits never turn supported staircase motion into falling")
	scene.free()
	print("%s: worker traffic stairs physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
