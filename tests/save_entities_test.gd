extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Entity checkpoints deliberately omit tasks, Node references and combat targets.
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var sections := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_worker_step()
	_test_worker_cargo()
	_test_worker_no_storage()
	_test_worker_roles_and_death()
	_test_enemy_step()
	_test_debris()
	_test_tree_crystal_spawner_rack()
	_check(sections == 7, "all entity restore sections complete")
	print("%s: save entity checkpoints (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_home_crystal().reset_crystal(true)
	world.get_home_crystal().set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_warehouse().set_physics_process(false)
	return scene


func _test_worker_step() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: WorkerAI = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	worker.move_speed = 1.5
	_check(worker.move_to(Vector3i(6, 0, 2)), "worker starts a multi-cell trip")
	worker._physics_process(0.2)
	var saved := worker.serialize()
	var position := worker.global_position
	var local_position: Vector3 = world.to_local(position)
	_check(not worker._at_anchor and local_position.x > 3.5 and local_position.x < 4.5, "save captures a mid-step capsule")
	worker.reset_to(Vector3i(8, 0, 2))
	worker.deserialize(saved)
	_check(worker.global_position.is_equal_approx(position), "worker restore preserves exact physical position")
	_check(worker.current_task.is_empty() and worker.state == WorkerAI.State.IDLE, "worker starts IDLE without task or reservation")
	for _frame in range(120):
		worker._physics_process(DT)
	_check(worker.current_cell == Vector3i(4, 0, 2) and not worker.is_moving, "restore finishes only the saved geometric segment, not the old route")
	_check(worker._at_anchor and not worker._restored_step_pending, "safe step completion enables fresh autonomous planning")
	scene.free()
	sections += 1


func _test_worker_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: WorkerAI = world.get_node("WorkerAI")
	var saved := worker.serialize()
	saved.carried_material = BlockCatalog.BlockType.WOOD_LOG
	saved.autonomy_enabled = true
	worker.deserialize(saved)
	_check(worker.carried_material == BlockCatalog.BlockType.WOOD_LOG and worker.get_node("CarriedResource").visible,
		"saved physical log is attached before simulation resumes")
	_check(worker.state == WorkerAI.State.IDLE and worker.current_task.is_empty(), "attached cargo does not resurrect a consumed task")
	for _frame in range(1200):
		worker._physics_process(DT)
		if worker.carried_material == Catalog.BlockType.AIR:
			break
	_check(worker.carried_material == Catalog.BlockType.AIR and world.get_warehouse().material_count(BlockCatalog.BlockType.WOOD_LOG) == 1,
		"restored cargo delivers exactly one log to the typed stockpile")
	_check(world.get_node("Debris").get_child_count() == 1, "cargo recovery creates no duplicate physical resource")
	_check(world.get_warehouse().get_stack(Vector3i(2, 0, 2)).items[0].freeze, "recovered delivery is frozen in its canonical stack")
	scene.free()
	sections += 1


func _test_worker_no_storage() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: WorkerAI = world.get_node("WorkerAI")
	world.deposit_resource(BlockCatalog.BlockType.STONE)
	var saved := worker.serialize()
	saved.carried_material = BlockCatalog.BlockType.WOOD_LOG
	saved.autonomy_enabled = true
	worker.deserialize(saved)
	worker._physics_process(DT)
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.current_task.is_empty(), "incompatible stockpile causes one-time cargo release")
	var logs := 0
	for body: Node3D in world.get_node("Debris").get_children():
		if body.material_id == BlockCatalog.BlockType.WOOD_LOG and not body.picked_up:
			logs += 1
			_check(not body.stored and not body.freeze, "released log regains falling physics and later HAUL")
	_check(logs == 1, "no-storage recovery preserves exactly one physical log")
	worker._physics_process(DT)
	_check(world.get_node("Debris").get_child_count() == 2, "subsequent IDLE tick cannot duplicate recovered cargo")
	scene.free()
	sections += 1


func _test_worker_roles_and_death() -> void:
	var scene := _fixture()
	var worker: WorkerAI = scene.get_node("VoxelWorldManager/WorkerAI")
	var saved := worker.serialize()
	saved.role = WorkerAI.Role.KNIGHT
	saved.health = 37
	worker.deserialize(saved)
	_check(worker.role == WorkerAI.Role.KNIGHT and worker.health == 37 and worker.state == WorkerAI.State.GUARDING,
		"knight role and injured HP restore without free equipment or healing")
	_check(worker.get_node("Sword").visible and worker.get_node("Shield").visible, "restored role rebuilds military visuals")
	saved.role = WorkerAI.Role.CIVILIAN
	saved.health = 0
	worker.deserialize(saved)
	_check(not worker.visible and not worker.is_alive() and worker.state == WorkerAI.State.DEAD, "empty-population primary worker can be a hidden dead placeholder")
	scene.free()
	sections += 1


func _test_enemy_step() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var enemy: EnemyAI = load("res://scenes/enemy.tscn").instantiate()
	world.get_node("Enemies").add_child(enemy)
	_check(enemy.configure(world.get_node("VoxelPathfinder"), world, world.get_home_crystal(), Vector3i(12, 0, 8)), "enemy initializes on restored support")
	enemy.set_physics_process(false)
	enemy._physics_process(0.2)
	enemy.health = 43
	var saved := enemy.serialize()
	var position := enemy.global_position
	enemy.global_position += Vector3.ONE * 5.0
	enemy._attack_time = 1.4
	enemy.state = EnemyAI.State.ATTACKING_WALL
	enemy.deserialize(saved)
	_check(enemy.global_position.is_equal_approx(position) and enemy.health == 43, "enemy restores exact mid-step position and health")
	_check(enemy.state == EnemyAI.State.MOVING_TO_CRYSTAL and enemy._combat_target == null and enemy._attack_time == 0.0,
		"enemy discards stale combat target and attack countdown")
	_check(not enemy._at_anchor and enemy._waypoint_index == saved.segment.waypoint_index, "enemy restores only the current step checkpoint")
	enemy._physics_process(DT)
	_check(enemy.global_position.distance_to(position) <= enemy.move_speed * DT + 0.00001, "restored enemy continues without teleporting")
	world.get_home_crystal().take_damage(1000)
	_check(enemy.configure(world.get_node("VoxelPathfinder"), world, world.get_home_crystal(), Vector3i(12, 0, 8), true),
		"restoring an ended game does not reject saved enemies")
	scene.free()
	sections += 1


func _test_debris() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var body: DebrisBlock = world.spawn_debris(Catalog.BlockType.ORE, Vector3(5.2, 6.5, 3.1), false, true)
	body.global_rotation = Vector3(0.3, 0.2, -0.1)
	body.linear_velocity = Vector3(1.2, -2.0, 0.4)
	body.angular_velocity = Vector3(0.2, 0.4, 0.6)
	var saved := body.serialize()
	_check(saved.full_size and not saved.stored, "collapsed voxel geometry is recorded independently from resource type")
	body.global_position = Vector3.ZERO
	body.deserialize(saved)
	_check(body.global_transform.is_equal_approx(saved.transform), "loose debris restores position and rotation")
	_check(body.linear_velocity.is_equal_approx(saved.linear_velocity) and body.angular_velocity.is_equal_approx(saved.angular_velocity)
		and not body.freeze and not body.sleeping, "airborne debris restores velocity and remains dynamic")
	var stored: Node3D = world.deposit_resource(BlockCatalog.BlockType.WOOD_PLANK)
	var stored_saved: Dictionary = stored.serialize()
	stored.freeze = false
	stored.sleeping = false
	stored.deserialize(stored_saved)
	_check(stored.stored and stored.freeze and stored.sleeping and stored.linear_velocity == Vector3.ZERO,
		"stored debris restore immediately freezes Jolt body")
	_check(stored.resource_type == DebrisBlock.ResourceType.WOOD_PLANK and not stored.serialize().full_size,
		"stored resource preserves its catalog type and canonical shape")
	scene.free()
	sections += 1


func _test_tree_crystal_spawner_rack() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var tree: TreeEntity = world.spawn_tree(Vector3i(5, 0, 9))
	tree.rotation.y = 0.4
	var tree_saved := tree.serialize()
	tree.global_position = Vector3.ZERO
	tree.deserialize(tree_saved)
	_check(tree.global_transform.is_equal_approx(tree_saved.transform) and tree.cell == tree_saved.cell and tree.is_available(),
		"living tree restore preserves support, position and rotation")
	var crystal: HomeCrystal = world.get_home_crystal()
	crystal.health = 61
	crystal._emergency_elapsed = 7.0
	crystal._retry_time = 0.2
	var saved := crystal.serialize()
	crystal.reset_crystal(true)
	crystal.deserialize(saved)
	_check(crystal.health == 61 and crystal.emergency_remaining == 8.0 and crystal._retry_time == 0.2,
		"crystal HP and anti-softlock countdown restore exactly")
	var spawner: EnemySpawner = world.get_node("EnemySpawner")
	spawner.spawn_cell = Vector3i(12, 0, 8)
	spawner.seconds_remaining = 4.25
	spawner.spawning_enabled = true
	var wave_saved := spawner.serialize()
	spawner.seconds_remaining = 15.0
	spawner.spawning_enabled = false
	spawner.deserialize(wave_saved)
	_check(spawner.seconds_remaining == 4.25 and spawner.spawning_enabled and spawner.spawn_cell == Vector3i(12, 0, 8),
		"wave resumes saved delay instead of resetting to a new interval")
	var rack: WeaponRack = world.get_node("WeaponRack")
	rack.deserialize({"cell": Vector3i(4, 0, 8), "active": true, "charges": 1, "built_block": false})
	var rack_saved := rack.serialize()
	rack.reset_inventory()
	rack.deserialize(rack_saved)
	_check(rack.charges == 1 and rack.has_equipment() and rack._equipment_owner == null,
		"rack preserves paid sword charge while discarding old unit reservation")
	scene.free()
	sections += 1
