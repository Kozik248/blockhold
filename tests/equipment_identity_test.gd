extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	var rack := world.get_weapon_rack()
	rack.set_active(true)
	rack.charges = 1 # Explicit legacy fixture; serializer must identify its one item once.
	worker.role = WorkerAI.Role.KNIGHT
	var snapshot := world.serialize()
	_check(snapshot.entity_identity.version == 5, "equipment-aware identity header is version five")
	var rack_id: int = snapshot.racks[0].equipment_resource_id
	var worn_id: int = snapshot.workers[0].equipment_resource_id
	_check(rack_id > 0 and worn_id > 0 and rack_id != worn_id, "rack and worn sword own distinct positive global item identities")
	_check(world.serialize().racks[0].equipment_resource_id == rack_id
		and world.serialize().workers[0].equipment_resource_id == worn_id, "repeated serialization does not replace either sword identity")
	for corruption: int in range(10):
		var bad := snapshot.duplicate(true)
		match corruption:
			0: bad.racks[0].equipment_resource_id = worn_id
			1: bad.workers[0].equipment_resource_id = bad.workers[0].entity_id
			2: bad.racks[0].equipment_resource_id = true
			3: bad.racks[0].erase("equipment_resource_id")
			4: bad.workers[0].equipment_resource_id = 0
			5: bad.racks[0].charges = 0
			6: bad.workers[0].role = WorkerAI.Role.CIVILIAN
			7: bad.workers[0].equipment_key = "missing.equipment"
			8: bad.racks[0].equipment_key = true
			9: bad.workers[0].erase("equipment_key")
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(worker), "corrupt equipment ownership rejects before teardown %d" % corruption)
	_check(world.deserialize(snapshot) == OK, "rack and worn item checkpoint restores")
	worker = world.get_workers()[0]
	rack = world.get_weapon_rack()
	_check(rack.equipment_resource_id == rack_id and worker.equipment_resource_id == worn_id, "real restored owners retain original item identities")
	_check(worker.command_return_work(), "restored knight can return equipment to work")
	_check(worker.equipment_resource_id == 0 and world.serialize().debris.any(func(item: Dictionary): return item.resource_id == worn_id),
		"return transfers worn sword identity into one physical or queued drop")
	var after := world.serialize()
	_check(worker.command_return_work() and world.serialize().debris.size() == after.debris.size(), "repeat return cannot manufacture another sword")
	world.get_debris_pool().activations_per_frame = 0
	rack.set_active(false)
	_check(rack.equipment_resource_id == 0 and world.serialize().debris.any(func(item: Dictionary): return item.resource_id == rack_id),
		"destroyed rack queues the same item identity under exhausted activation budget")
	_check(world.deserialize(snapshot) == OK, "checkpoint restores again for migration")
	var legacy := snapshot.duplicate(true)
	legacy.entity_identity.version = 4
	for record: Dictionary in legacy.racks + legacy.workers:
		record.erase("equipment_resource_id")
		record.erase("equipment_key")
	_check(world.deserialize(legacy) == OK, "previous identity schema without gear fields migrates")
	var migrated := world.serialize()
	_check(migrated.racks[0].equipment_resource_id >= snapshot.entity_identity.next_id
		and migrated.workers[0].equipment_resource_id >= snapshot.entity_identity.next_id
		and migrated.racks[0].equipment_resource_id != migrated.workers[0].equipment_resource_id,
		"legacy two owned swords allocate fresh distinct identities above original high water")
	_check(world.deserialize(migrated) == OK and world.serialize().workers[0].equipment_resource_id == migrated.workers[0].equipment_resource_id,
		"resaved migration never allocates that worn item twice")
	scene.free()
	print("%s: equipment identity (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
