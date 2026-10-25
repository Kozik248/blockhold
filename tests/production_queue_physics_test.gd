extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const STATION := Vector3i(9, 1, 5)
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
func _stored(world: VoxelWorldManager, id: int) -> bool:
	var body := world.resolve_resource(id)
	return is_instance_valid(body) and body.get("stored") == true
func _count(world: VoxelWorldManager, material: int) -> int:
	var count := 0
	for body: Node3D in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up and body.material_id == material: count += 1
	for worker: WorkerAI in world.get_workers():
		if worker.carried_material == material: count += 1
	return count
func _edit(world: VoxelWorldManager, id: int, active: bool, cancel: bool = false) -> Dictionary:
	return world.execute_game_command(world.make_game_command(Cmd.Kind.CANCEL_INTENT if cancel else Cmd.Kind.SET_INTENT_ACTIVE,
		[], Vector3i.ZERO, id, 0, {} if cancel else {"active": active}))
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
	_check(ore != null and plank != null, "fixture supplies one actual ore/plank set")
	var ore_id: int = ore.resource_id
	var plank_id: int = plank.resource_id
	manager.add_craft_batches(STATION, 2)
	var first_id: int = manager.tasks[0].intent_id
	var second_id: int = manager.tasks[1].intent_id
	_check(_edit(world, second_id, false).accepted == 1, "second batch paused before native production")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var working: bool = await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(working, "worker really delivers both ingredients and begins first forge batch")
	if not working: _finish(scene); return
	await create_timer(0.3).timeout
	var progress: float = manager.find_intent(first_id).work_seconds
	_check(progress > 0.0 and progress < 2.0, "first batch has earned incomplete work")
	_check(_edit(world, first_id, false).accepted == 1 and worker.current_task.is_empty(), "pause interrupts actual work and frees worker")
	_check(await _until(func(): return _stored(world, ore_id) and _stored(world, plank_id)), "native hauler returns both original ingredients to palettes")
	_check(_count(world, C.BlockType.SWORD) == 0 and _count(world, C.BlockType.ORE) == 1 and _count(world, C.BlockType.WOOD_PLANK) == 1,
		"paused production does not consume, duplicate or finish ingredients")
	var checkpoint := world.serialize()
	_check(checkpoint.task_intents.size() == 2 and not checkpoint.task_intents[0].active
		and checkpoint.task_intents[0].work_seconds >= progress, "checkpoint keeps two paused batches and first partial work")
	_check(world.deserialize(checkpoint) == OK, "paused production restores safely")
	manager = world.get_node("TaskManager") as TaskManager
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	_check(_edit(world, first_id, true).accepted == 1, "fresh command resumes original saved batch")
	working = await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(working and worker._work_time >= progress, "resumed real work retains earned time after recollecting materials")
	_check(_edit(world, first_id, false, true).accepted == 1 and manager.find_intent(first_id).is_empty(),
		"cancel interrupts partially resumed work and removes only first intent")
	_check(await _until(func(): return _stored(world, ore_id) and _stored(world, plank_id)), "second interruption refunds original ingredient identities again")
	_check(_edit(world, first_id, false, true).accepted == 0 and _count(world, C.BlockType.ORE) == 1
		and _count(world, C.BlockType.WOOD_PLANK) == 1, "late duplicate cancel cannot create extra refund")
	_check(_edit(world, second_id, true).accepted == 1, "untouched second saved batch can resume")
	_check(await _until(func(): return _count(world, C.BlockType.SWORD) == 1), "remaining batch physically produces one sword from the same two ingredients")
	_check(world.resolve_resource(ore_id) == null and world.resolve_resource(plank_id) == null
		and _count(world, C.BlockType.SWORD) == 1 and world.serialize().task_intents.is_empty(),
		"final consumption completes remaining queue without repeating canceled work")
	_finish(scene)
func _finish(scene: Node3D) -> void:
	scene.free()
	print("%s: production queue physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
