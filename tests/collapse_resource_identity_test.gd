extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const COLUMN := Vector3i(8, 1, 8)
const FORGE := Vector3i(8, 2, 8)
const BRICK := Vector3i(8, 3, 8)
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
	world.get_node("TaskManager").clear_tasks()
	world._clear_debris()
	var anchors: Array[Vector3i] = []
	world.get_node("StructuralIntegrityManager").set_anchors(anchors, true)
	Fixture.set_cell(world, COLUMN, C.BlockType.STONE)
	world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(BRICK, C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE)
	Fixture.sync(world)
	world.debris_per_wave = 1
	world._wave_time = 10.0
	var pool := world.get_debris_pool() as DebrisPool
	pool.set_process(false)
	pool.activations_per_frame = 0
	world.request_remove_voxel(COLUMN)
	world._physics_process(1.0 / 60.0)
	_check(world._pending_resource_ids.has(FORGE) and world._pending_resource_ids.has(BRICK),
		"collapse allocates identities when supported objects detach")
	if not world._pending_resource_ids.has(FORGE) or not world._pending_resource_ids.has(BRICK):
		scene.free()
		quit(1)
		return
	var forge_ids: Array = world._pending_resource_ids[FORGE].duplicate()
	var brick_ids: Array = world._pending_resource_ids[BRICK].duplicate()
	_check(forge_ids.size() == 2 and brick_ids.size() == 1, "IDs match actual construction receipts")
	var ids: Array = forge_ids + brick_ids
	var seen: Dictionary = {}
	for id: int in ids:
		_check(id > 0 and not seen.has(id) and world.resolve_resource(id) == null,
			"each waiting ingredient has a distinct ID before a physical representation")
		seen[id] = true
	for cell: Vector3i in world._pending_resource_ids:
		if cell != FORGE and cell != BRICK:
			_check(world._pending_resource_ids[cell].is_empty(), "secondary footprint cells create no extra identities")
	var snapshot := world.serialize()
	_check(snapshot.pending_resource_ids == world.serialize().pending_resource_ids,
		"repeated snapshot does not allocate new collapse identities")
	var worker := world.get_workers(false)[0] as WorkerAI
	var bad := snapshot.duplicate(true)
	bad.pending_resource_ids[FORGE][0] = bad.workers[0].entity_id
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(worker), "actor collision rejects before teardown")
	bad = snapshot.duplicate(true)
	bad.pending_resource_ids[FORGE][1] = bad.pending_resource_ids[FORGE][0]
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "duplicate waiting IDs reject")
	bad = snapshot.duplicate(true)
	bad.pending_resource_ids[FORGE][0] = bad.debris[0].resource_id
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "waiting ID cannot collide with queued physical loot")
	bad = snapshot.duplicate(true)
	bad.pending_resource_ids[FORGE].pop_back()
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "ID count must match the salvage receipt")
	bad = snapshot.duplicate(true)
	bad.pending_resource_ids[Vector3i(1, 1, 1)] = [forge_ids[0]]
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "identity cannot refer to an unrelated cell")
	for invalid: Variant in [0, -1, true, 1.5, 9007199254740991]:
		bad = snapshot.duplicate(true)
		# Parsed saves use untyped arrays; preserve that format for bad type probes.
		bad.pending_resource_ids[FORGE] = [invalid, forge_ids[1]]
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "invalid waiting ID rejects: %s" % str(invalid))
	_check(world.deserialize(snapshot) == OK and world._pending_resource_ids[FORGE] == forge_ids,
		"checkpoint restores waiting identities")
	world._spawn_wave()
	_check(not world._pending_resource_ids.has(FORGE) and world._pending_resource_ids[BRICK] == brick_ids,
		"one wave retires only the released object's receipts")
	var partial := world.serialize()
	_check(world.deserialize(partial) == OK, "checkpoint between waves remains valid")
	while not world._pending.is_empty():
		world._spawn_wave()
	_check(world._pending_resource_ids.is_empty() and world._pending_salvage.is_empty(), "last wave clears logical custody")
	var queued := pool.serialize_pending()
	_check(queued.size() == 4, "collapse and mined support preserve exactly four paid stones")
	var queued_ids: Dictionary = {}
	for record: Dictionary in queued:
		queued_ids[record.resource_id] = true
	for id: int in ids:
		_check(queued_ids.has(id), "budgeted pool retains the ID from collapse staging")
	pool.activations_per_frame = 8
	pool._process(0.0)
	for id: int in ids:
		_check(world.resolve_resource(id) is DebrisBlock, "activation binds the original waiting resource identity")
	_check(not world.resolve_resource(forge_ids[0])._full_size_geometry
		and world.resolve_resource(brick_ids[0])._full_size_geometry, "activation preserves normal versus full-size collapse shapes")
	var legacy := snapshot.duplicate(true)
	legacy.erase("pending_resource_ids")
	_check(world.deserialize(legacy) == OK, "older collapse checkpoint remains readable")
	_check(world._pending_resource_ids[FORGE].size() == 2 and world._pending_resource_ids[FORGE][0] not in ids,
		"older waiting receipts acquire fresh identities")
	_check(world.serialize().pending_resource_ids == world.serialize().pending_resource_ids,
		"migrated identities remain stable across repeated snapshots")
	scene.free()
	print("%s: collapse resource identity (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
