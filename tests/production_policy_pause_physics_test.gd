extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const P = preload("res://scripts/economy/production_policy.gd")
const STATION := Vector3i(9, 1, 5)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 45.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _stored(world: VoxelWorldManager, id: int) -> bool:
	var body := world.resolve_resource(id)
	return is_instance_valid(body) and body.get("stored") == true
func _physical_swords(world: VoxelWorldManager) -> int:
	var total := 0
	for body: Node3D in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up and body.material_id == C.BlockType.SWORD: total += 1
	for worker: WorkerAI in world.get_workers():
		if worker.carried_material == C.BlockType.SWORD: total += 1
	return total
func _policy(world: VoxelWorldManager, mode: int, active: bool) -> int:
	return int(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY, STATION,
		{"mode": mode, "limit": 1, "active": active})).accepted)
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	world._register_block(STATION, C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ore := world.get_warehouse().deposit_resource(C.BlockType.ORE, Vector3i(2, 0, 2))
	var plank := world.get_warehouse().deposit_resource(C.BlockType.WOOD_PLANK, Vector3i(4, 0, 2))
	_check(ore != null and plank != null, "fixture supplies two physical ingredients")
	var ore_id: int = ore.resource_id
	var plank_id: int = plank.resource_id
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(_policy(world, P.Mode.TARGET, true) == 1, "target one sword accepted")
	var working: bool = await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(working, "native policy delivers both inputs and begins forge work")
	if not working: _finish(scene); return
	await create_timer(0.3).timeout
	var progress: float = world.serialize().production_policies[0].work_seconds
	_check(progress > 0.0 and progress < 2.0, "incomplete native work earns time")
	_check(_policy(world, P.Mode.TARGET, false) == 1 and worker.current_task.is_empty(), "policy pause actually interrupts the worker")
	_check(await _until(func(): return _stored(world, ore_id) and _stored(world, plank_id)), "pause returns both original ingredient identities through native haul")
	_check(manager._production_total(C.BlockType.SWORD) == 0, "paused policy has no false promised or completed sword")
	var snapshot := world.serialize()
	_check(snapshot.production_policies.size() == 1 and not snapshot.production_policies[0].active
		and snapshot.production_policies[0].work_seconds >= progress, "paused policy keeps earned time in checkpoint")
	_check(world.deserialize(snapshot) == OK, "paused two-input policy restores")
	manager = world.get_node("TaskManager") as TaskManager
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(_stored(world, ore_id) and _stored(world, plank_id), "restored inputs retain original identities")
	await create_timer(0.6).timeout
	_check(manager._production_total(C.BlockType.SWORD) == 0 and worker.current_task.get("policy_cell", Vector3i.ZERO) != STATION,
		"saved paused policy does not restart on planner ticks")
	_check(_policy(world, P.Mode.TARGET, true) == 1, "saved target resumes")
	working = await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(working and worker._work_time >= progress, "resumed actual work recollects ingredients and retains earned time")
	_check(_policy(world, P.Mode.MANUAL, false) == 1 and manager.production_policies.is_empty(), "disable interrupts resumed batch and removes policy")
	_check(await _until(func(): return _stored(world, ore_id) and _stored(world, plank_id)), "disable refunds the same inputs a second time")
	_check(manager._production_total(C.BlockType.ORE) == 1 and manager._production_total(C.BlockType.WOOD_PLANK) == 1
		and manager._production_total(C.BlockType.SWORD) == 0, "repeated interruption preserves exact quantities")
	_check(manager.add_craft_batches(STATION, 1) == 1, "manual production can reuse returned policy inputs")
	_check(await _until(func(): return world.resolve_resource(ore_id) == null and world.resolve_resource(plank_id) == null \
		and _physical_swords(world) == 1), "one manual batch consumes the original inputs into one physical sword")
	await create_timer(0.8).timeout
	_check(manager.production_policies.is_empty() and manager._production_total(C.BlockType.SWORD) == 1
		and world.serialize().task_intents.is_empty(), "disabled policy never recreates demand after completed manual work")
	_finish(scene)
func _finish(scene: Node3D) -> void:
	scene.free()
	print("%s: production policy pause physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
