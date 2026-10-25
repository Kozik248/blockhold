extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const TARGET := Vector3i(8, 1, 8)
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
	_exercise(false)
	_exercise(true)
	print("%s: deferred resource identity (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _exercise(construction: bool) -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.get_node("TaskManager").clear_tasks()
	world._clear_debris()
	world.preset = 7
	var anchors: Array[Vector3i] = []
	world.get_node("StructuralIntegrityManager").set_anchors(anchors, true)
	if construction:
		world._register_block(TARGET, C.BlockType.FORGE, 0, C.BlockType.STONE)
	else:
		Fixture.set_cell(world, TARGET, C.BlockType.ORE)
	Fixture.sync(world)
	world.threaded_chunk_updates = true
	var pool := world.get_debris_pool() as DebrisPool
	pool.set_process(false)
	pool.activations_per_frame = 0
	world.request_remove_voxel(TARGET)
	world._physics_process(1.0 / 60.0)
	var expected := 2 if construction else 1
	_check(world.get_voxel_material(TARGET) == C.BlockType.AIR and world.is_chunk_update_pending(false),
		"removal changes occupancy while real background collision is pending")
	_check(world._deferred_mined.size() == expected and pool.pending_count() == 0,
		"salvage waits for collision before entering the physical pool")
	if world._deferred_mined.size() != expected:
		scene.free()
		return
	var ids: Array[int] = []
	for item: Dictionary in world._deferred_mined:
		var id: int = item.get("resource_id", 0)
		_check(id > 0 and id not in ids and world.resolve_resource(id) == null,
			"each owed ingredient has a distinct identity before physical spawn")
		ids.append(id)
	var snapshot := world.serialize()
	var repeated := world.serialize()
	for i in range(expected):
		_check(snapshot.debris[i].resource_id == ids[i] and repeated.debris[i].resource_id == ids[i],
			"repeated checkpoint preserves the deferred identity")
	var corrupt := snapshot.duplicate(true)
	corrupt.debris[0].resource_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world._deferred_mined.size() == expected,
		"invalid deferred identity rejects without discarding the current removal")
	world.flush_chunk_updates()
	world._physics_process(1.0 / 60.0)
	_check(world._deferred_mined.is_empty() and pool.pending_count() == expected,
		"collision completion transfers ownership to the budgeted pool queue")
	var pending := pool.serialize_pending()
	for i in range(expected):
		_check(pending[i].resource_id == ids[i], "pool queue keeps the identity allocated at removal")
	world._physics_process(1.0 / 60.0)
	_check(pool.pending_count() == expected, "subsequent ticks cannot replay deferred salvage")
	pool.activations_per_frame = 8
	pool._process(0.0)
	for id: int in ids:
		_check(world.resolve_resource(id) is DebrisBlock, "physical activation keeps the original identity")
	_check(world.deserialize(snapshot) == OK and world._deferred_mined.is_empty(),
		"checkpoint establishes collision and restores drops without recreating the deferred queue")
	for id: int in ids:
		_check(world.resolve_resource(id) is DebrisBlock, "checkpoint taken before collision restores the same logical resource")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == expected, "post-load tick cannot duplicate restored salvage")
	scene.free()
