extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Integracja oblężenia, obrażeń kryształu i przerwań pracy.
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const DT := 0.05
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func _fixture(preset: int = 4) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = preset
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	return scene


func _spawn(world: Node, cell: Vector3i) -> EnemyAI:
	var spawner: Node = world.get_enemy_spawner()
	spawner.spawn_cell = cell
	var enemy: EnemyAI = spawner.spawn_enemy()
	if enemy != null:
		enemy.set_physics_process(false)
	return enemy


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	for enemy in world.get_node("Enemies").get_children():
		enemy._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _live_resources(world: Node) -> Array[Node]:
	var resources: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.picked_up and not body.is_queued_for_deletion():
			resources.append(body)
	return resources


func _run() -> void:
	_test_spawner()
	_test_breach_and_crystal()
	_test_interrupted_step()
	await _test_worker_cargo_panic()
	_test_worker_stock_panic()
	_test_sensor_and_unreachable_refuge()
	_test_reset_and_objective_support()
	await _test_invasion_column()
	if failures == 0:
		print("PASS: threat PoC regression suite (%d checks)." % checks)
	else:
		printerr("FAIL: threat PoC: %d/%d checks failed." % [failures, checks])
	quit(0 if failures == 0 else 1)


func _test_spawner() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var spawner: Node = world.get_enemy_spawner()
	spawner.spawning_enabled = true
	spawner._physics_process(14.9)
	_check(spawner.alive_count() == 0, "first enemy does not appear before fifteen seconds")
	spawner._physics_process(0.11)
	_check(spawner.alive_count() == 1, "one enemy appears when the fifteen second interval elapses")
	var first: Node = world.get_node("Enemies").get_child(0)
	_check(first.current_cell == Vector3i(15, 0, 15), "spawn is on the actual edge support cell")
	spawner.spawning_enabled = false
	spawner._physics_process(50.0)
	_check(spawner.alive_count() == 1, "paused spawner does not generate enemies")
	spawner.max_enemies = 1
	_check(spawner.spawn_enemy() == null, "live enemy budget prevents unlimited spawning")
	spawner.clear_enemies()
	_check(not first.is_alive() and spawner.alive_count() == 0, "debug cleanup invalidates threat immediately before queue_free")
	spawner.spawn_cell = Vector3i(15, 1, 15)
	_check(spawner.spawn_enemy() == null, "spawner cannot create an enemy over unsupported air")
	spawner.spawn_cell = Vector3i(6, 0, 8)
	_check(spawner.spawn_enemy() == null, "spawner cannot create an enemy inside a wall")
	scene.free()


func _test_breach_and_crystal() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var nav: Node = world.get_node("VoxelPathfinder")
	var crystal: Node = world.get_home_crystal()
	var enemy := _spawn(world, Vector3i(15, 0, 15))
	_check(nav.find_path(enemy.current_cell, crystal.cell).is_empty(), "three-high closed ring blocks ordinary worker navigation")
	_check(not nav.find_siege_path(enemy.current_cell, crystal.cell).is_empty(), "siege graph finds an excavation route through the closed ring")
	enemy.move_speed = 8.0
	for frame in range(300):
		_tick(world)
		if enemy.state == EnemyAI.State.ATTACKING_WALL:
			break
	_check(enemy.state == EnemyAI.State.ATTACKING_WALL, "enemy reaches an adjacent wall and starts attacking")
	var target := enemy._wall_cell
	var position_before := enemy.global_position
	_check(target.y > 0 and enemy._can_hit(target), "enemy attacks a reachable obstruction, not its floor support")
	for frame in range(35):
		_tick(world)
	_check(world.get_voxel_material(target) > Catalog.BlockType.AIR and world._removals.is_empty(), "wall remains intact before two seconds of attack")
	_check(enemy.global_position.is_equal_approx(position_before), "enemy waits outside solid wall while attacking")
	for frame in range(8):
		_tick(world)
	_check(world.get_voxel_material(target) == Catalog.BlockType.AIR, "completed wall attack queues and commits a real voxel removal")
	_check(world.get_voxel_material(enemy.current_cell) > Catalog.BlockType.AIR, "excavation preserves the support beneath the enemy")
	var passed_through_solid := false
	var saw_flee := false
	for frame in range(600):
		_tick(world)
		var feet: Vector3 = world.to_local(enemy.global_position)
		passed_through_solid = passed_through_solid or world._solid(Vector3i((feet + Vector3.UP * 0.1).floor())) \
			or world._solid(Vector3i((feet + Vector3.UP * 1.6).floor()))
		saw_flee = saw_flee or world.get_node("WorkerAI").state == WorkerAI.State.FLEEING
		if crystal.health < crystal.max_health:
			break
	_check(not passed_through_solid, "enemy never advances into uncleared body or head cells")
	_check(enemy.current_cell == crystal.cell and enemy.state == EnemyAI.State.ATTACKING_CRYSTAL,
		"enemy crosses its breach and reaches the crystal")
	_check(crystal.health == crystal.max_health - enemy.crystal_damage, "attack at the crystal applies actual HP damage")
	_check(saw_flee, "worker in the defended court detects threat and flees")
	crystal.take_damage(10000)
	_check(not crystal.is_alive() and not world.get_enemy_spawner().spawning_enabled,
		"crystal destruction stops the next invasion wave")
	_check(not world.get_node("WorkerAI").autonomy_enabled, "game over ends worker assignments")
	var stopped := enemy.global_position
	enemy._physics_process(3.0)
	_check(enemy.global_position == stopped and crystal.health == 0, "destroyed objective stops further movement and damage")
	scene.free()


func _test_interrupted_step() -> void:
	var scene := _fixture(3)
	var world: Node = scene.get_node("VoxelWorldManager")
	world.get_home_crystal().reset_crystal(true)
	var enemy := _spawn(world, Vector3i(12, 0, 10))
	enemy._physics_process(0.2)
	_check(not enemy._at_anchor and enemy.is_moving, "enemy fixture begins halfway through a step")
	var next_cell := enemy._segment_to
	var old_position := enemy.global_position
	world.request_remove_voxel(next_cell)
	world._physics_process(DT)
	enemy._physics_process(1.0)
	_check(enemy.global_position.is_equal_approx(old_position) and not enemy.is_moving,
		"destroying active step support stops the enemy without teleporting")
	world.voxels[I.index_of(next_cell)] = Catalog.BlockType.STONE
	world._rebuild_static()
	var changed: Array[Vector3i] = [next_cell]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
	enemy._physics_process(0.1)
	_check(enemy.global_position.distance_to(old_position) > 0.0 \
		and enemy.global_position.distance_to(old_position) <= enemy.move_speed * 0.1 + 0.0001,
		"restored support resumes the preserved partial step at normal speed")
	scene.free()


func _test_worker_cargo_panic() -> void:
	var scene := _fixture(3)
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var tasks: Node = world.get_node("TaskManager")
	world.get_home_crystal().reset_crystal(true)
	worker.move_speed = 8.0
	world.place_blueprint(Vector3i(7, 1, 7))
	var stock: Node = world.deposit_resource(Catalog.BlockType.STONE)
	stock.sleeping = true
	for frame in range(200):
		_tick(world)
		if worker.carried_material > Catalog.BlockType.AIR:
			break
	_check(worker.carried_material == Catalog.BlockType.STONE and world.get_warehouse().total_count() == 0,
		"panic fixture carries one genuinely withdrawn BUILD resource")
	var task_id: int = worker.current_task.id
	var enemy := _spawn(world, worker.current_cell)
	enemy.set_physics_process(false)
	worker._threat_scan_time = 0.0
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.FLEEING and worker.current_task.is_empty(), "near enemy interrupts BUILD and enters FLEEING")
	_check(worker.carried_material == Catalog.BlockType.AIR and _live_resources(world).size() == 1,
		"panic returns exactly one carried material to a physical body")
	var drop := _live_resources(world)[0]
	_check(not drop.stored and not drop.freeze and drop.material_id == Catalog.BlockType.STONE, "panic drop preserves material and restores physics")
	_check(not tasks.owns_task(task_id, worker.get_instance_id()) and tasks.tasks[0].state == TaskManager.TaskState.PENDING,
		"abandoned construction releases its reservation into the queue")
	# Let Jolt advance at its real timestep instead of mixing 0.05 s AI
	# steps with move_and_slide's engine timestep. Enemy stays at the sighting.
	world.set_physics_process(true)
	worker.set_physics_process(true)
	var start_position: Vector3 = worker.global_position
	var physics_start := Engine.get_physics_frames()
	for frame in range(600): # Ten simulated seconds at the default 60 Hz.
		await physics_frame
		if worker.current_cell == world.get_home_crystal().cell and not worker.is_moving:
			break
	_check(worker.state == WorkerAI.State.FLEEING and worker.current_cell == world.get_home_crystal().cell,
		"worker reaches refuge and remains in panic even after moving away from the seen enemy")
	var elapsed := float(Engine.get_physics_frames() - physics_start) / Engine.physics_ticks_per_second
	_check(worker.global_position.distance_to(start_position) <= worker.move_speed * elapsed + 0.05,
		"refuge movement respects configured speed across actual physics frames")
	worker.set_physics_process(false)
	world.set_physics_process(false)
	_check(worker.current_task.is_empty() and _live_resources(world).size() == 1, "panic never reclaims work or duplicates cargo")
	enemy.take_damage(enemy.max_health)
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.IDLE, "enemy death restores IDLE before its deferred scene deletion")
	_check(world.has_blueprint(Vector3i(7, 1, 7)), "panic preserves the uncompleted construction plan")
	scene.free()


func _test_worker_stock_panic() -> void:
	var scene := _fixture(3)
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	world.get_home_crystal().reset_crystal(true)
	worker.reset_to(Vector3i(12, 0, 9))
	world.place_blueprint(Vector3i(7, 1, 7))
	var stock: Node = world.deposit_resource(Catalog.BlockType.STONE)
	stock.sleeping = true
	worker._physics_process(0.51)
	_check(worker.state == WorkerAI.State.FETCHING_RESOURCE and world.get_warehouse().available_count() == 0,
		"fetch fixture reserves physical stock before pickup")
	var enemy := _spawn(world, worker.current_cell)
	worker._threat_scan_time = 0.0
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.FLEEING and world.get_warehouse().available_count() == 1,
		"panic while fetching releases unconsumed warehouse stock")
	_check(_live_resources(world).size() == 1 and worker.carried_material == Catalog.BlockType.AIR,
		"panic before pickup does not create a second resource")
	enemy.free()
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.IDLE, "despawn without death signal also releases panic")
	for frame in range(50):
		worker._physics_process(DT)
		if not worker.current_task.is_empty():
			break
	_check(not worker.current_task.is_empty(), "worker resumes global task polling after threat removal")
	scene.free()


func _test_sensor_and_unreachable_refuge() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.reset_to(Vector3i(12, 0, 8)) # Outside a closed wall.
	var enemy := _spawn(world, Vector3i(12, 0, 4))
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.IDLE, "enemy exactly four metres away does not trigger strict radius check")
	enemy.global_position = worker.global_position + Vector3.RIGHT * 3.0
	var real_world: Node3D = enemy._world
	enemy._world = Node3D.new()
	worker._threat_scan_time = 0.0
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.IDLE, "near enemy assigned to another world is ignored")
	enemy._world.free()
	enemy._world = real_world
	worker._threat_scan_time = 0.0
	var original: Vector3 = worker.global_position
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.FLEEING and not worker.is_moving and worker.global_position == original,
		"unreachable refuge keeps the frightened worker still instead of crossing a wall")
	world.request_remove_voxel(Vector3i(11, 0, 8))
	world._physics_process(DT)
	worker._physics_process(DT)
	_check(worker.state == WorkerAI.State.FLEEING, "graph edits during panic do not restore ordinary task polling")
	scene.free()


func _test_reset_and_objective_support() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var enemy := _spawn(world, Vector3i(15, 0, 15))
	world._generate_demo()
	_check(not enemy.is_alive() and world.get_enemy_spawner().alive_count() == 0,
		"reset invalidates enemies left from the previous world")
	_check(world.get_home_crystal().health == 100 and world.get_enemy_spawner().seconds_remaining == 15.0,
		"reset restores crystal health and starts a fresh spawn interval")
	_check(not world.place_blueprint(world.get_home_crystal().cell + Vector3i.UP),
		"construction cannot place a solid blueprint inside the home crystal")
	world.request_remove_voxel(world.get_home_crystal().cell)
	world._physics_process(DT)
	_check(not world.get_home_crystal().is_alive(), "removing the crystal foundation causes defeat rather than an invulnerable floating objective")
	scene.free()


func _test_invasion_column() -> void:
	var fixture = preload("res://tests/task_marker_fixture.gd")
	var scene := fixture.create(self, true) as Node3D
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var base := world.base_cell
	var front := _spawn(world, base + Vector3i.LEFT * 2)
	var rear := _spawn(world, base + Vector3i.LEFT * 5)
	_check(front != null and rear != null, "two ordinary invaders start on separate supports")
	if front == null or rear == null:
		scene.free()
		return
	var front_id := world.get_entity_id(front)
	var rear_id := world.get_entity_id(rear)
	front.set_physics_process(true)
	rear.set_physics_process(true)
	var closest := INF
	var last_tick := Engine.get_physics_frames() + 18 * Engine.physics_ticks_per_second
	while Engine.get_physics_frames() < last_tick and world.get_home_crystal().health > 60:
		await physics_frame
		closest = minf(closest, front.global_position.distance_to(rear.global_position))
	_check(front.current_cell == base and world.get_home_crystal().health <= 60,
		"first hostile reaches the crystal and attacks normally")
	_check(closest >= 0.55 and rear.current_cell != base and rear._at_anchor,
		"second invader waits clear of the attacking body instead of stacking on it")
	print("INVASION_COLUMN closest=", closest, " first=",front.current_cell," second=",rear.current_cell)
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "occupied crystal and second attacker survive checkpoint")
	front = world.resolve_entity(front_id) as EnemyAI
	rear = world.resolve_entity(rear_id) as EnemyAI
	_check(front != null and rear != null, "both enemies retain their identity after load")
	if front != null and rear != null:
		for frame in range(12): await physics_frame
		_check(front.current_cell != rear.current_cell and rear._at_anchor, "restored attacker waits for a live predecessor")
		var before := world.get_home_crystal().health
		front.take_damage(front.health)
		last_tick = Engine.get_physics_frames() + 12 * Engine.physics_ticks_per_second
		while Engine.get_physics_frames() < last_tick and world.get_home_crystal().health == before:
			await physics_frame
		_check(rear.current_cell == base and world.get_home_crystal().health < before,
			"next living attacker advances and resumes real crystal damage after the first dies")
	current_scene = null
	scene.free()
	await process_frame
