extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const STATION := Vector3i(8, 1, 5)
const PLATE := Vector3i(2, 0, 2)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 60.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _count(world: VoxelWorldManager, material: int) -> int:
	var count := 0
	for body: Node3D in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up and body.material_id == material: count += 1
	for worker: WorkerAI in world.get_workers():
		if worker.carried_material == material: count += 1
	return count
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(STATION, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var originals: Array[int] = []
	for index in range(3):
		var log := world.get_warehouse().deposit_resource(C.BlockType.WOOD_LOG, PLATE)
		_check(log != null, "fixture deposits one physical log")
		if log != null: originals.append(log.resource_id)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(3, 0, 5))
	worker.autonomy_enabled = true
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT, STATION, {"batches": 3})).accepted == 3,
		"one command queues three manual carpenter batches")
	var working: bool = await _until(func(): return worker.state == WorkerAI.State.WORKING, 25.0)
	_check(working, "native worker reaches and begins first batch")
	if not working:
		_finish(scene); return
	await create_timer(0.2).timeout
	var checkpoint := world.serialize()
	_check(checkpoint.task_intents.size() == 3 and checkpoint.task_intents[0].work_seconds > 0.0,
		"checkpoint preserves three independent batches and current partial work")
	var ids: Array[int] = []
	for intent: Dictionary in checkpoint.task_intents: ids.append(intent.id)
	_check(world.deserialize(checkpoint) == OK, "in-progress multi-batch checkpoint restores")
	var restored := world.serialize()
	var restored_ids: Array[int] = []
	for intent: Dictionary in restored.task_intents: restored_ids.append(intent.id)
	_check(restored_ids == ids, "restore preserves original order and all three intent identities")
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var finished: bool = await _until(func(): return _count(world, C.BlockType.WOOD_PLANK) >= 6, 70.0)
	_check(finished, "native resumed production completes all three actual batches")
	if not finished:
		printerr("Batch diagnostic: state=%d cell=%s task=%s reason=%s" % [worker.state, worker.current_cell,
			str(worker.current_task), worker.last_interrupt_reason])
	_check(_count(world, C.BlockType.WOOD_PLANK) == 6 and _count(world, C.BlockType.WOOD_LOG) == 0,
		"three original logs turn into exactly six planks, including cargo and loose items")
	for id: int in originals:
		_check(world.resolve_resource(id) == null, "consumed ingredient identity is no longer a live resource")
	_check(world.serialize().task_intents.is_empty(), "completed batch intentions do not repeat after restore")
	_finish(scene)
func _finish(scene: Node3D) -> void:
	scene.free()
	print("%s: craft batches physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
