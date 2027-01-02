extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const STATION := Vector3i(9, 1, 8)
const ORE_PALLET := Vector3i(5, 0, 5)
const PLANK_PALLET := Vector3i(5, 0, 7)
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var tasks := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0] as WorkerAI
	world._register_block(ORE_PALLET, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(PLANK_PALLET, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(world.place_blueprint(STATION, C.BlockType.FORGE)
		and world.commit_build(STATION, [C.BlockType.STONE, C.BlockType.STONE]), "real two-stone forge constructed")
	var ore := world.deposit_resource(C.BlockType.ORE, ORE_PALLET)
	var plank := world.deposit_resource(C.BlockType.WOOD_PLANK, PLANK_PALLET)
	_check(ore != null and plank != null, "one exact recipe exists as physical stored inputs")
	if ore == null or plank == null:
		_finish(scene)
		return
	var ore_id := world.get_resource_id(ore)
	var plank_id := world.get_resource_id(plank)
	_check(world.request_craft(STATION), "manual sword intention queued")
	var task := tasks.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(not task.is_empty() and task.type == TaskManager.TaskType.CRAFT_SWORD, "manual production reserves its real inputs")
	if task.is_empty():
		_finish(scene)
		return
	var intent_id: int = task.intent_id
	worker.current_task = task
	var first_id := world.get_resource_id(tasks.get_build_resource(task.id))
	var first_material := tasks.take_build_resource(task.id, worker.get_instance_id())
	_check(tasks.deliver_task_resource(task.id, worker.get_instance_id(), first_material, Vector3(STATION) + Vector3(0.5, 1.0, 0.5), first_id),
		"first ingredient becomes delivered escrow")
	var second_id := world.get_resource_id(tasks.get_build_resource(task.id))
	worker.carried_material = tasks.take_build_resource(task.id, worker.get_instance_id())
	worker.carried_resource_id = second_id
	var in_transit := world.serialize()
	_check(in_transit.task_intents.size() == 1 and in_transit.task_intents[0].id == intent_id
		and in_transit.workers[0].carried_resource_id == second_id, "checkpoint includes intention plus the unfinished delivery")
	_check(in_transit.debris.any(func(record: Dictionary) -> bool: return record.resource_id == first_id),
		"delivered ingredient is a physical refund with its original ID")
	_check(world.deserialize(in_transit) == OK, "mid-delivery save restores")
	_check(world.deserialize(in_transit) == OK, "repeated restore replaces rather than duplicates its resources")
	worker = world.get_workers()[0] as WorkerAI
	_check(worker.carried_resource_id == second_id and world.resolve_resource(first_id) != null
		and world.resolve_resource(second_id) == null, "each saved ingredient still has exactly one owner")
	worker.autonomy_enabled = true
	var last_tick := Engine.get_physics_frames() + 60 * Engine.physics_ticks_per_second
	while worker.state != WorkerAI.State.WORKING and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	_check(worker.state == WorkerAI.State.WORKING, "restored carrier deposits, hauls refunds and resumes the original production through Jolt")
	if worker.state != WorkerAI.State.WORKING:
		printerr("Diagnostic: state=%d status=%s tasks=%s" % [worker.state, worker.get("current_task"), tasks.get_counts()])
		_finish(scene)
		return
	await create_timer(0.4).timeout
	var working := world.serialize()
	var progress: float = working.task_intents[0].work_seconds if not working.task_intents.is_empty() else 0.0
	_check(progress > 0.0 and progress < 2.0 and working.task_intents[0].id == intent_id,
		"actual partial production time is persisted on the original intention")
	var old_task_id: int = worker.current_task.id
	_check(world.deserialize(working) == OK, "working checkpoint restores")
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var resumed_progress := false
	last_tick = Engine.get_physics_frames() + 60 * Engine.physics_ticks_per_second
	while Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
		if worker.state == WorkerAI.State.WORKING:
			resumed_progress = worker._work_time >= progress
		if world.get_node("Debris").get_children().any(func(body: Node) -> bool:
			return not body.picked_up and not body.is_queued_for_deletion() and body.material_id == C.BlockType.SWORD):
			break
	var final := world.serialize()
	var swords: Array = final.debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.SWORD)
	_check(resumed_progress, "resumed work continues from the saved timer")
	_check(swords.size() == 1 and final.task_intents.is_empty(), "restored recipe produces exactly one sword and retires the intention")
	_check(world.resolve_resource(ore_id) == null and world.resolve_resource(plank_id) == null,
		"the exact original ingredients are consumed once")
	_check(not world.complete_craft(STATION, worker, old_task_id), "late pre-load completion cannot produce another result")
	_check(world.serialize().debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.SWORD).size() == 1,
		"late completion leaves the product balance unchanged")
	_finish(scene)

func _finish(scene: Node) -> void:
	scene.free()
	print("%s: task intent physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
