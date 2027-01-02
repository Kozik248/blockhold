extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable) -> bool:
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for x in range(8, 10): Fixture.set_cell(world, Vector3i(x, 1, 8), C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(2, 1, 1))
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(4, 0, 8))
	worker.command_assign_marker(marker)
	var carrying := await _until(func(): return worker.carried_material == C.BlockType.STONE)
	_check(carrying, "native manual miner reaches actual carried resource before checkpoint")
	if carrying:
		var cargo_id: int = worker.carried_resource_id
		var worker_id: int = world.get_entity_id(worker)
		var marker_id: int = world.get_entity_id(marker)
		for index in range(4): _check(world.deposit_resource(C.BlockType.STONE, Vector3i(2, 0, 2)) != null, "original pallet fills after actual pickup")
		marker.set_work_enabled(false)
		var snapshot := world.serialize()
		_check(world.deserialize(snapshot) == OK, "paused crew and carried identity checkpoint loads")
		worker = world.resolve_entity(worker_id) as WorkerAI
		marker = world.resolve_entity(marker_id) as TaskMarker3D
		await create_timer(1.0).timeout
		_check(worker.assigned_marker() == marker and marker.get_assigned_worker_count() == 1 and worker.carried_resource_id == cargo_id
			and worker.carried_material == C.BlockType.STONE and worker._marker_navigation_waiting,
			"restored manual crew holds exact cargo while compatible warehouse is full")
		world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
		Fixture.sync(world)
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 5), "new storage resumes original delivery without manual reassignment")
		var found := false
		for body: Node3D in world.get_warehouse()._stock:
			if body.resource_id == cargo_id: found = true
		_check(found and worker.assigned_marker() == marker and not marker.work_enabled, "paused restored crew keeps delivered ID and explicit membership")
		_check(world.get_voxel_material(Vector3i(9, 1, 8)) == C.BlockType.STONE, "paused restored crew does not excavate a new block")
		marker.set_work_enabled(true)
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 6), "resume finishes remaining real mining and physical delivery")
		var identities: Dictionary = {}
		for body: Node3D in world.get_warehouse()._stock: identities[body.resource_id] = true
		_check(identities.size() == 6 and identities.has(cargo_id) and not identities.has(0), "six unique resources include exactly both mined blocks and four fixture inputs")
	scene.free()
	await process_frame
	await _bootstrap()
	print("%s: manual crew checkpoint native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _bootstrap() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var plate := Vector3i(2, 0, 2)
	world._register_block(plate, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for x in range(8, 10): Fixture.set_cell(world, Vector3i(x, 1, 8), C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(2, 1, 1))
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(4, 0, 8))
	worker.command_assign_marker(marker)
	var carrying := await _until(func(): return worker.carried_material == C.BlockType.STONE)
	_check(carrying, "bootstrap fixture obtains cargo through actual mining and pickup")
	if carrying:
		var cargo_id: int = worker.carried_resource_id
		var marker_id: int = world.get_entity_id(marker)
		var worker_id: int = world.get_entity_id(worker)
		# Checkpoint exactly after removal, before the actor's next AI tick.
		var changed: Array[Vector3i] = []
		var salvage: Array[Dictionary] = []
		world._remove_block(plate, changed, salvage)
		for record: Dictionary in salvage:
			world.spawn_resource_with_id(record.material, world.to_global(Vector3(record.cell) + Vector3(0.5, 1.4, 0.5)), record.resource_id)
		marker.set_work_enabled(false)
		_check(world.deserialize(world.serialize()) == OK, "checkpoint at destroyed last pallet loads original cargo and manual crew")
		worker = world.resolve_entity(worker_id) as WorkerAI
		marker = world.resolve_entity(marker_id) as TaskMarker3D
		_check(await _until(func(): return world.resolve_resource(cargo_id) is DebrisBlock and worker.carried_material == C.BlockType.AIR),
			"no warehouse makes same carried identity available as a physical bootstrap resource")
		_check(worker.assigned_marker() == marker and marker.get_assigned_worker_count() == 1 and not marker.work_enabled,
			"bootstrap cargo drop retains restored explicit crew and pause")
		var count := 0
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.STONE: count += 1
		_check(count == 1 and world.resolve_resource(cargo_id).material_id == C.BlockType.STONE,
			"bootstrap emits exactly one original stone and does not repeat excavation")
	scene.free()
