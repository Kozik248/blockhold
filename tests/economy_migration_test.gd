extends SceneTree
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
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
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var warehouse := world.get_warehouse()
	var materials := [2, 3, 5, 6, 7]
	var identities: Dictionary = {}
	for index in range(materials.size()):
		var cell := Vector3i(2 + index * 2, 0, 2)
		world._register_block(cell, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	for index in range(materials.size()):
		var material := int(materials[index]) as C.BlockType
		var body := warehouse.deposit_resource(material, Vector3i(2 + index * 2, 0, 2))
		_check(body != null, "fixture stores one original material %d" % int(material))
		if body != null: identities[body.resource_id] = int(material)
	var pool := world.get_debris_pool() as DebrisPool
	pool.activations_per_frame = 0 # Explicitly keep two real spawn requests queued.
	_check(world.spawn_debris(C.BlockType.DIRT, Vector3(7.5, 2.0, 7.5)) == null,
		"legacy dirt request remains queued rather than becoming a fake body")
	_check(world.spawn_debris(C.BlockType.GOLD, Vector3(8.5, 2.0, 7.5)) == null, "legacy gold request remains queued")
	var snapshot := world.serialize()
	_check(E.valid_snapshot(snapshot) and Validator.validate(snapshot) == OK, "complete typed world is valid with semantic economy keys")
	_check(snapshot.economy_catalog == {"version": 1}, "world has explicit independent catalog version")
	_check(snapshot.workers[0].carried_material_key == "", "empty cargo has no invented material kind")
	for record: Dictionary in snapshot.debris:
		_check(record.material_key == E.key_for_material(record.material_id), "live and queued items carry matching semantic keys")
		_check(record.has("resource_id") and record.resource_id > 0, "catalog kind does not replace unique resource identity")
	for record: Dictionary in snapshot.warehouses:
		_check(record.stored_key == E.key_for_group(record.stored_type) and record.current_count == 1,
			"each physical stack keeps one existing item and its kind")
	for record: Dictionary in snapshot.block_states:
		_check(record.material_keys == ["wood_plank"], "construction receipt retains original paid plank kind")
	var existing_actor := world.get_workers()[0]
	var actor_instance := existing_actor.get_instance_id()
	for mutation in ["unknown_key", "wrong_key", "missing_key", "bad_header", "missing_pending", "wrong_stack", "wrong_receipt"]:
		var corrupt := snapshot.duplicate(true)
		match mutation:
			"unknown_key": corrupt.debris[0].material_key = "unregistered"
			"wrong_key": corrupt.debris[0].material_key = "sword"
			"missing_key": corrupt.debris[0].erase("material_key")
			"bad_header": corrupt.economy_catalog.version = 2
			"missing_pending": corrupt.erase("pending_material_keys")
			"wrong_stack": corrupt.warehouses[0].stored_key = "sword"
			"wrong_receipt": corrupt.block_states[0].material_keys = ["ore"]
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and existing_actor.get_instance_id() == actor_instance,
			"invalid catalog metadata rejects before scene teardown: " + mutation)
	var legacy := snapshot.duplicate(true)
	E.strip_snapshot_keys(legacy)
	_check(Validator.validate(legacy) == OK and not legacy.has("economy_catalog"), "historical integer-only world remains accepted")
	_check(world.deserialize(legacy) == OK, "integer-only legacy world migrates through real restore")
	var migrated := world.serialize()
	_check(E.valid_snapshot(migrated) and migrated.has("economy_catalog"), "resave writes catalog keys after legacy restore")
	var resulting: Dictionary = {}
	for record: Dictionary in migrated.debris:
		resulting[record.resource_id] = record.material_id
	for id: int in identities:
		_check(resulting.get(id) == identities[id], "legacy migration preserves exact ID and integer material %d" % id)
	_check(migrated.debris.size() == 7 and resulting.values().has(1) and resulting.values().has(4),
		"migration retains five items plus both queued PoC aliases without replacement")
	_check(migrated.voxels == snapshot.voxels and migrated.block_states.size() == snapshot.block_states.size(),
		"economy migration leaves voxel bytes and authored buildings unchanged")
	_check(migrated.warehouses.size() == 5, "physical palettes survive semantic catalog migration")
	scene.free()
	await process_frame
	print("%s: economy migration (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
