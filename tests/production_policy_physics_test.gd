extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const P = preload("res://scripts/economy/production_policy.gd")
const STATION := Vector3i(8, 1, 5)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 65.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _policy(world: VoxelWorldManager, mode: int, limit: int, active: bool = true) -> int:
	return int(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY, STATION,
		{"mode": mode, "limit": limit, "active": active})).accepted)
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	world._register_block(STATION, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	for index in range(3):
		_check(world.get_warehouse().deposit_resource(C.BlockType.WOOD_LOG, Vector3i(2, 0, 2)) != null, "three original physical logs supplied")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(_policy(world, P.Mode.TARGET, 3) == 1, "target-three policy accepted")
	var began: bool = await _until(func(): return worker.state == WorkerAI.State.WORKING, 25.0)
	_check(began, "native policy reaches actual incomplete carpenter work")
	if not began:
		scene.free()
		quit(1)
		return
	await create_timer(0.25).timeout
	var partial := world.serialize()
	_check(partial.production_policies[0].work_seconds > 0.0 and partial.production_policies[0].work_seconds < 2.0,
		"policy snapshot captures earned actual work rather than reset-only configuration")
	_check(world.deserialize(partial) == OK, "in-progress policy checkpoint restores input refund and progress")
	manager = world.get_node("TaskManager") as TaskManager
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(await _until(func(): return manager._production_total(C.BlockType.WOOD_PLANK) >= 4 \
		and manager._production_total(C.BlockType.WOOD_LOG) == 1), "native two whole batches reach target three as four planks")
	await create_timer(1.0).timeout
	_check(manager._production_total(C.BlockType.WOOD_PLANK) == 4 and manager._production_total(C.BlockType.WOOD_LOG) == 1,
		"target holds without consuming spare log or duplicating batches")
	var coverage := manager.production_coverage(C.BlockType.WOOD_PLANK)
	_check(coverage.stock == 4 and coverage.ordered == 0 and coverage.total == 4,
		"completed batches count as actual planks, including the surplus above target")
	var checkpoint := world.serialize()
	_check(checkpoint.production_policies.size() == 1 and world.deserialize(checkpoint) == OK, "completed-target policy restores through real snapshot")
	manager = world.get_node("TaskManager") as TaskManager
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(manager.production_coverage(C.BlockType.WOOD_PLANK) == coverage, "load preserves physical and promised balance")
	_check(manager.production_policies[STATION].limit == 3 and manager.production_policies[STATION].active, "saved target and active intent survive load")
	for cell: Vector3i in [Vector3i(5, 1, 8), Vector3i(7, 1, 8)]:
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT, cell,
			{"block": int(C.BlockType.STOCKPILE), "rotation": 0})).accepted == 1, "real build demand consumes one produced plank")
	var rebuilt: bool = await _until(func(): return world.get_voxel_material(Vector3i(5, 1, 8)) == C.BlockType.STOCKPILE \
		and world.get_voxel_material(Vector3i(7, 1, 8)) == C.BlockType.STOCKPILE \
		and manager._production_total(C.BlockType.WOOD_PLANK) == 4 and manager._production_total(C.BlockType.WOOD_LOG) == 0, 90.0)
	_check(rebuilt, "two actual builds consume stock and target resumes one final original log batch")
	_check(_policy(world, P.Mode.CONTINUOUS, 1) == 1, "continuous mode replaces target policy")
	_check(await _until(func(): return manager.tasks.any(func(task: Dictionary): return task.get("policy_cell", Vector3i(-1, -1, -1)) == STATION), 4.0),
		"continuous mode keeps one pending demand when raw materials run out")
	var count := 0
	for task: Dictionary in manager.tasks:
		if task.get("policy_cell", Vector3i(-1, -1, -1)) == STATION: count += 1
	_check(count == 1, "continuous queue remains bounded instead of filling on each tick")
	_check(_policy(world, P.Mode.CONTINUOUS, 1, false) == 1, "continuous policy can pause")
	_check(world.get_warehouse().deposit_resource(C.BlockType.WOOD_LOG, Vector3i(2, 0, 2)) != null, "new raw input supplied while policy is paused")
	await create_timer(0.8).timeout
	_check(manager._production_total(C.BlockType.WOOD_PLANK) == 4, "paused policy does not consume new raw input")
	_check(_policy(world, P.Mode.CONTINUOUS, 1, true) == 1, "continuous policy resumes")
	_check(await _until(func(): return manager._production_total(C.BlockType.WOOD_PLANK) >= 6 \
		and manager._production_total(C.BlockType.WOOD_LOG) == 0), "continuous policy produces next actual two planks on material arrival")
	_check(_policy(world, P.Mode.MANUAL, 1, false) == 1 and manager.production_policies.is_empty(), "disable removes automatic demand without deleting completed products")
	scene.free()
	await process_frame
	print("%s: production policy physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
