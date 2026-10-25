extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)

func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var pool := world.get_debris_pool() as DebrisPool
	pool.set_process(false)
	var body := world.spawn_debris(C.BlockType.STONE, Vector3(8, 2, 8))
	var id := world.get_resource_id(body)
	var node_id := body.get_instance_id()
	_check(id > 0 and world.resolve_resource(id) == body, "spawn allocates a logical resource identity")
	pool.release(body, body.pool_generation)
	_check(world.resolve_resource(id) == null, "inactive pool body cannot resolve as a live resource")
	body = world.spawn_debris(C.BlockType.ORE, Vector3(8, 2, 8))
	_check(body.get_instance_id() == node_id and world.get_resource_id(body) != id,
		"reusing the same physical body allocates a new resource identity")
	id = world.get_resource_id(body)
	var plate := Vector3i(8, 0, 8)
	world._register_block(plate, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world.get_warehouse().set_stockpile_cells([plate])
	_check(world.get_warehouse().register_stored(body, plate), "warehouse accepts the physical resource")
	var stored := world.resolve_resource(id) as StoredResource
	_check(stored != null and stored.resource_id == id and stored.stored, "physical-to-stored conversion preserves identity")
	if stored == null:
		scene.free()
		quit(1)
		return
	_check(world.deserialize(world.serialize()) == OK and world.resolve_resource(id) is StoredResource,
		"save/load preserves stored identity without creating a physical body")
	stored = world.resolve_resource(id) as StoredResource
	stored.release_from_stockpile()
	body = world.resolve_resource(id) as DebrisBlock
	_check(body != null and body.resource_id == id and not body.stored, "release from warehouse preserves identity in a new physical representation")
	pool.activations_per_frame = 0
	_check(world.spawn_debris(C.BlockType.WOOD_LOG, Vector3(10, 3, 10)) == null, "budget queues a drop without material loss")
	var pending := pool.serialize_pending()
	var pending_id: int = pending[0].resource_id
	_check(pending_id > 0 and pending_id != id and world.resolve_resource(pending_id) == null, "pending drop has identity before a body becomes available")
	_check(pool.serialize_pending()[0].resource_id == pending_id, "repeated pending snapshot keeps the same identity")
	_check(world.deserialize(world.serialize()) == OK and pool.serialize_pending().size() == 2,
		"save/load preserves drops while physical activation remains budgeted")
	var restored_pending := pool.serialize_pending()
	_check(restored_pending[0].resource_id == id and restored_pending[1].resource_id == pending_id,
		"pending save restores the same ordered logical identities")
	pool.activations_per_frame = 8
	pool._process(0.0)
	_check(world.resolve_resource(pending_id) != null, "activation binds the queued logical drop to its body")
	var snapshot := world.serialize()
	var corrupt := snapshot.duplicate(true)
	corrupt.debris[0].resource_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.resolve_resource(id) != null,
		"resource/actor ID collision rejects before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.debris[1].resource_id = corrupt.debris[0].resource_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "duplicate resource identities reject save")
	_check(world.deserialize(snapshot) == OK and world.resolve_resource(id) != null
		and world.resolve_resource(pending_id) != null, "save/load preserves active logical resource identities")
	var legacy := snapshot.duplicate(true)
	for record: Dictionary in legacy.debris:
		record.erase("resource_id")
	_check(world.deserialize(legacy) == OK, "older resource records without identity remain readable")
	_check(world.resolve_resource(id) == null, "legacy migration assigns fresh resource identities")
	scene.free()
	print("%s: resource identity/pool/storage (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
