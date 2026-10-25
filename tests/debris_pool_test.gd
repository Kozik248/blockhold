extends SceneTree
## Fixed capacity, no body churn, physics budgets and logical storage custody.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const PLATE := Vector3i(2, 0, 2)
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)


func _fixture(count := 16) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	world.debris_pool_capacity = count
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	world.get_debris_pool().set_process(false)
	return scene


func _run() -> void:
	var warm := _fixture(300)
	var warm_world: Node = warm.get_node("VoxelWorldManager")
	var warm_pool: Node = warm_world.get_debris_pool()
	_check(warm_pool.capacity == 300 and warm_pool.available_count() == 300,
		"default prewarm creates exactly 300 reusable bodies during loading")
	var all_parked := true
	for body: DebrisBlock in warm_pool._all:
		all_parked = all_parked and not body.visible and body.sleeping and body.freeze \
			and body.process_mode == Node.PROCESS_MODE_DISABLED and body.get_child_count() == 2 \
			and not PhysicsServer3D.body_get_space(body.get_rid()).is_valid()
	_check(all_parked, "inactive bodies have no physics space, no collision work and two preallocated children")
	_check(warm_world.get_node("Debris").get_child_count() == 0,
		"AI and warehouse scans never see the 300 parked bodies")
	warm.free()

	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var pool: Node = world.get_debris_pool()
	var tasks: Node = world.get_node("TaskManager")
	var inventory: Node = world.get_warehouse()
	var body: DebrisBlock = world.spawn_debris(Catalog.BlockType.ORE, Vector3(5.5, 10.0, 5.5), false, true)
	var original_id := body.get_instance_id()
	var old_generation := body.pool_generation
	body.linear_velocity = Vector3(7, 8, 9)
	body.angular_velocity = Vector3(1, 2, 3)
	body.constant_force = Vector3.ONE
	body.constant_torque = Vector3.ONE
	body.mass = 9.0
	body.gravity_scale = 0.0
	body.axis_lock_linear_x = true
	body.continuous_cd = true
	body.sleeping = true
	body.set_physics_process(false)
	tasks.add_haul_task(body)
	_check(not tasks.tasks.is_empty(), "loose settled resource creates a live HAUL before consumption")
	var old_task: Dictionary = tasks.tasks[0].duplicate(true)
	_check(body.take() == Catalog.BlockType.ORE and pool.available_count() == 16 and pool.active_count() == 0,
		"pickup returns the actual body to the fixed pool immediately")
	_check(tasks.tasks.is_empty() and not PhysicsServer3D.body_get_space(body.get_rid()).is_valid(),
		"pickup removes HAUL ownership and detaches the body from Jolt")
	var reused: DebrisBlock = world.spawn_debris(Catalog.BlockType.WOOD_PLANK, Vector3(6.5, 4.0, 6.5))
	_check(reused.get_instance_id() == original_id and reused.pool_generation > old_generation,
		"pickup and respawn reuse the same instance with a new generation")
	reused.sleeping = true
	_check(tasks.get_resource(old_task) == null,
		"old HAUL reservation cannot retrieve a different material from a reused body")
	reused.sleeping = false
	_check(not reused.picked_up and not reused.stored and not reused.freeze and not reused.sleeping,
		"reactivation resets all logistics and sleeping flags")
	_check(reused.linear_velocity == Vector3.ZERO and reused.angular_velocity == Vector3.ZERO \
		and reused.constant_force == Vector3.ZERO and reused.constant_torque == Vector3.ZERO \
		and reused.mass == 2.0 and reused.gravity_scale == 1.0 and not reused.axis_lock_linear_x,
		"reactivation clears velocity, force, mass, gravity and axis locks")
	_check(reused.material_id == Catalog.BlockType.WOOD_PLANK and reused.resource_type == DebrisBlock.ResourceType.WOOD_PLANK \
		and reused.get_node("MeshInstance3D").mesh == Catalog.resource_mesh(Catalog.BlockType.WOOD_PLANK) \
		and reused.get_node("CollisionShape3D").shape == Catalog.resource_shape(Catalog.BlockType.WOOD_PLANK) \
		and reused.get_child_count() == 2 and reused.is_physics_processing() and not reused.continuous_cd,
		"reactivation resets typed geometry, callback and CCD without allocating children")
	reused._request_kill_z(old_generation)
	pool._process(0.0)
	_check(reused.pool_active and pool.active_count() == 1,
		"delayed Kill-Z for the old generation cannot release a reused body")
	reused.sleeping = true
	var old_input := {"material": Catalog.BlockType.WOOD_PLANK, "resource": weakref(reused),
		"resource_id": original_id, "resource_generation": reused.pool_generation,
		"loose": true, "withdrawn": false}
	_check(tasks._input_resource({"id": 701}, old_input) == reused,
		"typed BUILD/CRAFT input initially resolves its exact live resource generation")
	pool.release(reused)
	var replacement: DebrisBlock = world.spawn_debris(Catalog.BlockType.WOOD_PLANK, Vector3(6.5, 4.0, 6.5))
	replacement.sleeping = true
	_check(replacement.get_instance_id() == original_id \
		and tasks._input_resource({"id": 701}, old_input) == null,
		"old BUILD/CRAFT input cannot claim a reused body even when its material type is identical")
	pool.reset()
	tasks.clear_tasks()

	var immediate := 0
	for index in range(21):
		var point := Vector3(4.5 + index, 15.0, 6.5)
		var saved := {"position": point, "transform": Transform3D(Basis.IDENTITY, point),
			"rotation": Vector3.ZERO, "material_id": Catalog.BlockType.STONE, "resource_type": 0,
			"stored": false, "full_size": false, "sleeping": true,
			"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO}
		if pool.request_spawn(2, point, false, saved) != null:
			immediate += 1
	_check(immediate == 8 and pool.active_count() == 8 and pool.pending_count() == 13,
		"mass spawn permits eight activations and preserves every remaining request")
	var cached_counts: Dictionary = pool.pending_material_counts()
	cached_counts[Catalog.BlockType.STONE] = 1000
	_check(pool.pending_material_counts().get(Catalog.BlockType.STONE, 0) == 13,
		"pending product counts are cached independently and returned by value")
	pool._process(0.0)
	pool._process(0.0)
	_check(pool.active_count() == 8 and pool.pending_count() == 13,
		"unlimited render polling cannot exceed the same physics interval budget")
	var pending: Array[Dictionary] = pool.serialize_pending()
	pending[0].position = Vector3.ZERO
	_check(pool.serialize_pending()[0].position != Vector3.ZERO,
		"serialized pending drops are immutable snapshots of their queue data")
	_check(world.serialize().debris.size() == 21 and Validator.validate(world.serialize()) == OK,
		"checkpoint includes all active and queued drops in the existing validated save schema")
	# Actual bounded-pool restore, including a queue larger than its capacity.
	# Disable autonomous pickups in the snapshot so conservation is inspected
	# before any worker transfers ownership into its separate cargo ledger.
	var snapshot: Dictionary = world.serialize()
	for worker: Dictionary in snapshot.workers:
		worker.autonomy_enabled = false
	_check(snapshot.debris.size() == 21 and world.deserialize(snapshot) == OK,
		"save/load roundtrip accepts all 21 resources with a 16-body capacity")
	_check(world.serialize().debris.size() == 21 and pool._all.size() == 16 \
		and pool.active_count() + pool.pending_count() == 21,
		"deserialization preserves every physical and queued drop without exceeding the original pool")
	await physics_frame
	pool._process(0.0)
	_check(pool.active_count() == 16 and pool.pending_count() == 5 and pool.available_count() == 0,
		"capacity exhaustion keeps five unmaterialized resources instead of creating extra bodies")
	var ids: Dictionary = {}
	for active: DebrisBlock in pool._active.values():
		ids[active.get_instance_id()] = true
	var consumed: DebrisBlock = pool._active.values()[0]
	consumed.sleeping = true
	consumed.take()
	await physics_frame
	pool._process(0.0)
	_check(pool.active_count() == 16 and pool.pending_count() == 4 and pool._all.size() == 16,
		"freed capacity drains the FIFO without growing the physical pool")
	var same_instances := true
	for active: DebrisBlock in pool._active.values():
		same_instances = same_instances and ids.has(active.get_instance_id())
	_check(same_instances, "queue drainage reuses preexisting RIDs and node instances")
	pool.reset()
	_check(pool.pending_count() == 0 and pool.pending_material_counts().is_empty() \
		and pool.available_count() == 16 and pool.active_count() == 0,
		"world reset discards old queued drops and reclaims every active body")
	tasks.clear_tasks()

	var record: Node3D = world.deposit_resource(Catalog.BlockType.WOOD_LOG, PLATE)
	_check(record is StoredResource and not record is RigidBody3D \
		and pool.available_count() == 16 and inventory.total_count() == 1,
		"deposit stores one visual record without occupying a physical pool slot")
	for index in range(3):
		world.deposit_resource(Catalog.BlockType.WOOD_LOG, PLATE)
	_check(inventory.get_stack(PLATE).current_count == 4 and inventory._stack_colliders.size() == 1,
		"four resource visuals share exactly one aggregate static stack collider")
	var no_rebuild: int = inventory._stack_colliders[PLATE].get_instance_id()
	for index in range(50):
		inventory.total_count()
		inventory.available_count()
		inventory._physics_process(0.25)
	_check(not inventory._dirty and inventory._stack_colliders[PLATE].get_instance_id() == no_rebuild,
		"unchanged inventory polling keeps the cached stack without rebuilding its collider")
	var positions: Array[Vector3] = []
	for stored: Node3D in inventory.get_stack(PLATE).items:
		positions.append(stored.global_position)
	world.request_remove_voxel(PLATE)
	world._physics_process(1.0 / 60.0)
	var rematerialized := 0
	for active: DebrisBlock in pool._active.values():
		if active.material_id == Catalog.BlockType.WOOD_LOG and active.global_position in positions:
			rematerialized += 1
	_check(rematerialized == 4 and inventory.total_count() == 0 and inventory._stack_colliders.is_empty(),
		"pallet destruction replaces all four stored entries with physical resources at exact positions")
	_check(record.picked_up and not record.stored, "pallet destruction retires the visual receipt exactly once")
	scene.free()
	print("%s: debris pooling (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
