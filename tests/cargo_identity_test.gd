extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _plate(world: VoxelWorldManager) -> void:
	world._register_block(Vector3i(5, 0, 3), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world.get_warehouse().set_stockpile_cells([Vector3i(5, 0, 3)])
	Fixture.sync(world)

func _run() -> void:
	await _haul()
	_escrow()
	print("%s: cargo/escrow identity (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _haul() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.get_node("TaskManager").clear_tasks()
	world._clear_debris()
	_plate(world)
	var worker := world.get_workers(false)[0] as WorkerAI
	var tasks := world.get_node("TaskManager") as TaskManager
	var body := world.spawn_debris(C.BlockType.WOOD_LOG, world.to_global(Vector3(3.5, 1.3, 3.5)))
	body.freeze = true
	body.sleeping = true
	var id: int = body.resource_id
	tasks.clear_tasks()
	tasks.add_haul_task(body)
	worker.current_task = tasks.get_next_task(worker.current_cell, worker.get_instance_id())
	worker._pick_up_resource()
	_check(worker.carried_material == C.BlockType.WOOD_LOG and worker.carried_resource_id == id,
		"production pickup transfers the drop identity to cargo")
	if worker.carried_material == C.BlockType.AIR:
		scene.free()
		return
	_check(world.resolve_resource(id) == null, "picked representation cannot resolve while carried")
	worker.abort_task("identity test")
	_check(worker.carried_resource_id == 0 and worker.carried_material == C.BlockType.AIR,
		"abort clears cargo ownership")
	body = world.resolve_resource(id) as DebrisBlock
	_check(body != null and body.material_id == C.BlockType.WOOD_LOG, "abort returns the same logical resource")
	worker.abort_task("repeat")
	var count := 0
	for resource in world.get_node("Debris").get_children():
		if not resource.picked_up and resource.resource_id == id:
			count += 1
	_check(count == 1, "repeated abort does not duplicate identity")
	if body == null:
		scene.free()
		return
	body.freeze = true
	body.sleeping = true
	tasks.add_haul_task(body)
	worker.current_task = tasks.get_next_task(worker.current_cell, worker.get_instance_id())
	worker._pick_up_resource()
	if worker.carried_material == C.BlockType.AIR:
		_check(false, "second pickup has cargo")
		scene.free()
		return
	var snapshot := world.serialize()
	_check(snapshot.workers[0].get("carried_resource_id", 0) == id, "snapshot includes cargo identity")
	var corrupt := snapshot.duplicate(true)
	corrupt.workers[0].carried_resource_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and worker.carried_resource_id == id,
		"cargo/actor collision rejects before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.workers[0].carried_material = C.BlockType.AIR
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "empty cargo cannot claim an identity")
	for bad: Variant in [0, -1, true, 1.5, 9007199254740991]:
		corrupt = snapshot.duplicate(true)
		corrupt.workers[0].carried_resource_id = bad
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and worker.carried_resource_id == id,
			"invalid cargo identity rejects without changing the live carrier: %s" % str(bad))
	_check(world.deserialize(snapshot) == OK, "cargo checkpoint restores")
	worker = world.get_workers(false)[0] as WorkerAI
	_check(worker.carried_resource_id == id and worker.carried_material == C.BlockType.WOOD_LOG,
		"restore keeps the original cargo identity")
	worker.autonomy_enabled = true
	for frame in range(600):
		await physics_frame
		await process_frame
		if worker.carried_material == C.BlockType.AIR:
			break
	_check(world.resolve_resource(id) is StoredResource, "restored cargo reaches warehouse with the same ID through Jolt movement")
	_check(worker.carried_resource_id == 0, "successful delivery clears cargo identity")
	_check(world.deserialize(snapshot) == OK, "original checkpoint can restore again")
	worker = world.get_workers(false)[0] as WorkerAI
	world.get_debris_pool().activations_per_frame = 0
	worker.abort_task("queued return")
	_check(world.get_debris_pool().serialize_pending()[0].resource_id == id, "abort preserves identity even without activation budget")
	var legacy := snapshot.duplicate(true)
	legacy.workers[0].erase("carried_resource_id")
	_check(world.deserialize(legacy) == OK, "older cargo checkpoint remains readable")
	worker = world.get_workers(false)[0] as WorkerAI
	_check(worker.carried_resource_id > 0 and worker.carried_resource_id != id,
		"older cargo gets a fresh identity")
	var restored_id := worker.carried_resource_id
	world.deposit_resource(C.BlockType.STONE, Vector3i(5, 0, 3))
	_check(not worker._deposit_carried_resource(), "incompatible stockpile rejects delivery")
	_check(worker.carried_material == C.BlockType.WOOD_LOG and worker.carried_resource_id == restored_id,
		"rejected delivery restores the exact cargo identity")
	worker.abort_task("rejected delivery")
	_check(world.get_debris_pool().serialize_pending()[0].resource_id == restored_id,
		"rejected cargo can still return once with the original identity")
	scene.free()

func _escrow() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.get_node("TaskManager").clear_tasks()
	world._clear_debris()
	_plate(world)
	var worker := world.get_workers(false)[0] as WorkerAI
	var tasks := world.get_node("TaskManager") as TaskManager
	world.deposit_resource(C.BlockType.STONE, Vector3i(5, 0, 3))
	world.deposit_resource(C.BlockType.STONE, Vector3i(5, 0, 3))
	_check(world.place_blueprint(Vector3i(8, 1, 8), C.BlockType.FORGE), "two-input build fixture created")
	var task := tasks.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(not task.is_empty(), "build reserves both stored ingredients")
	if task.is_empty():
		scene.free()
		return
	var id := world.get_resource_id(tasks.get_build_resource(task.id))
	var material := tasks.take_build_resource(task.id, worker.get_instance_id())
	_check(not tasks.deliver_task_resource(task.id, worker.get_instance_id(), material, Vector3(8, 2, 8), id + 100),
		"delivery rejects a different logical ingredient")
	_check(tasks.deliver_task_resource(task.id, worker.get_instance_id(), material, Vector3(8, 2, 8), id),
		"delivery accepts the identity from its withdrawal receipt")
	_check(task.delivered_resource_ids == [id], "escrow owns delivered identity")
	var snapshot := world.serialize()
	var found := false
	for record: Dictionary in snapshot.debris:
		if record.get("resource_id", 0) == id:
			found = true
	_check(found, "checkpoint converts escrow to a refund with the same identity")
	_check(tasks.serialize().delivered_resources[0].resource_id == id, "repeated snapshot does not allocate another escrow identity")
	tasks.release_task(task.id, worker.get_instance_id())
	_check(world.resolve_resource(id) is DebrisBlock and task.delivered_resource_ids.is_empty(),
		"cancellation refunds the delivered identity once")
	_check(world.deserialize(snapshot) == OK and world.resolve_resource(id) is DebrisBlock,
		"checkpoint restores escrow as a physical resource with its original identity")
	scene.free()
