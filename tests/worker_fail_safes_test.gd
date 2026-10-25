extends SceneTree
## Real Jolt regressions: natural settling, physical obstruction and body overlap.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const START := Vector3i(4, 0, 5)
const DESTINATION := Vector3i(9, 0, 5)
const MINE := Vector3i(10, 1, 5)
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)


func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func _until(predicate: Callable, frames := 240) -> bool:
	for i in range(frames):
		if predicate.call():
			return true
		await physics_frame
	return predicate.call()


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.preset = 3
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.threaded_chunk_updates = false
	world.debris_pool_capacity = 16
	root.add_child(scene)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	world.get_enemy_spawner().spawning_enabled = false
	world.get_home_crystal().set_physics_process(false)
	world.get_home_crystal().cell = Vector3i(11, 0, 10)
	world.get_node("WorkerAI").autonomy_enabled = false
	var ground: StaticBody3D = scene.get_node("Ground")
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	for z in range(3, 11):
		for x in range(3, 13):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.DIRT
	world.voxels[Integrity.index_of(MINE)] = Catalog.BlockType.DIRT
	world._register_block(Vector3i(3, 0, 3), Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	world.get_warehouse().mark_dirty()
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.get_node("WorkerAI").reset_to(START)
	return scene


func _test_sleep_timeout(world: Node) -> void:
	var body: DebrisBlock = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(7.5, 3.0, 8.5)))
	# A deliberately driven body must never become collectible merely with age.
	body.gravity_scale = 0.0
	body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.angular_damp = 0.0
	body.angular_velocity = Vector3(0, 2, 0)
	await _frames(150)
	_check(not body.sleeping and body.angular_velocity.length() > 1.0,
		"a continuously rotating resource cannot settle naturally before the deadline")
	await _frames(60)
	_check(not body.sleeping and body.angular_velocity.length() > 1.0 and not body.is_available(),
		"persistent rotation remains awake and uncollectible beyond the old three-second timeout")
	var manager: TaskManager = world.get_node("TaskManager")
	_check(manager.tasks.all(func(task: Dictionary) -> bool: return task.get("resource_id", -1) != body.get_instance_id()),
		"an actively moving resource advertises no HAUL job")
	body.gravity_scale = 1.0
	body.angular_damp = 3.0
	_check(await _until(func(): return body.sleeping, 480), "released resource falls onto actual ground and settles naturally under Jolt")
	_check(body.is_available() and not body.freeze and world.to_local(body.global_position).y < 2.0,
		"naturally settled physical cargo becomes collectible on the ground")
	await _frames(18)
	var haul_found := false
	for task: Dictionary in world.get_node("TaskManager").tasks:
		haul_found = haul_found or task.get("resource_id", -1) == body.get_instance_id()
	_check(haul_found, "the stabilized resource advertises a real HAUL task")
	var old_generation: int = body.pool_generation
	var old_resource_id: int = body.resource_id
	var stale_task: Dictionary = {}
	for task: Dictionary in manager.tasks:
		if task.get("resource_id", -1) == body.get_instance_id(): stale_task = task.duplicate()
	world.get_debris_pool().release(body)
	var reused: DebrisBlock = world.spawn_debris(Catalog.BlockType.WOOD_LOG, world.to_global(Vector3(7.5, 4.0, 8.5)))
	_check(reused == body and reused.pool_generation > old_generation and reused.resource_id != old_resource_id
		and not reused.sleeping and not reused.freeze, "pool reuse starts new physical motion and a fresh resource identity")
	_check(not stale_task.is_empty() and manager.get_resource(stale_task) == null, "old settled-resource receipt cannot target a reused pooled body")
	world.get_debris_pool().release(reused)


func _test_watchdog(world: Node) -> void:
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_check(await _until(func(): return worker.is_on_floor()), "worker starts on a real voxel collider")
	var task_id: int = manager.add_mine_task(MINE)
	worker.current_task = manager.get_next_task(START, worker.get_instance_id())
	_check(manager.owns_task(task_id, worker.get_instance_id()), "blocked march starts with a genuine task reservation")
	worker.carried_material = Catalog.BlockType.WOOD_LOG
	worker._show_carried_resource()
	worker.state = Worker.State.MOVING_TO_TASK
	var reasons: Array[String] = []
	worker.movement_cancelled.connect(func(reason: String): reasons.append(reason))
	# Collider deliberately absent from the graph models an unexpected obstruction.
	var wall := StaticBody3D.new()
	wall.collision_layer = 2
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.1, 2.0, 3.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	world.add_child(wall)
	wall.global_position = world.to_global(Vector3(5.05, 2.0, 5.5))
	await _frames(2)
	_check(worker.move_to(DESTINATION), "graph permits the march through the unexpected physical wall")
	_check(await _until(func(): return reasons.has("Zaciąłem się!"), 160), "watchdog cancels a capsule physically blocked by Jolt")
	_check(worker.state == Worker.State.IDLE and not worker.is_moving and worker.current_task.is_empty(),
		"watchdog returns the worker to IDLE and removes its active assignment")
	_check(not manager.owns_task(task_id, worker.get_instance_id()), "watchdog releases the task reservation")
	_check(worker.carried_material == Catalog.BlockType.AIR and not worker._carry_visual.visible,
		"watchdog detaches the carried cargo")
	var logs := 0
	for body: DebrisBlock in world.get_node("Debris").get_children():
		logs += int(body.material_id == Catalog.BlockType.WOOD_LOG and body.pool_active)
	_check(logs == 1, "watchdog returns exactly one physical resource to the world")
	_check(worker.current_cell == START and worker._at_anchor and worker._waypoints.is_empty(),
		"next path uses the actual support rather than the unfinished segment destination")
	_check(worker._skipped_tasks.has(task_id), "the failed goal is skipped in the next task selection round")
	wall.queue_free()
	await _frames(2)
	world._clear_debris()
	var second := Vector3i(6, 1, 6)
	world.voxels[Integrity.index_of(second)] = Catalog.BlockType.DIRT
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var next_task: int = manager.add_mine_task(second)
	worker.autonomy_enabled = true
	_check(await _until(func(): return worker.current_task.get("id", -1) == next_task, 120),
		"after cancellation the worker autonomously claims another goal")
	worker.autonomy_enabled = false
	worker.abort_task("Test cleanup")
	worker.reset_to(START)
	# Peers have no physical capsule collision, but RTS traffic must route around them.
	var other: Node = load("res://scenes/worker.tscn").instantiate()
	world.add_child(other)
	other.configure(world.get_node("VoxelPathfinder"), world)
	other.reset_to(Vector3i(6, 0, 5))
	_check(worker.collision_layer == 0 and other.collision_layer == 0 and worker.collision_mask == 3,
		"worker collision configuration excludes all other agents")
	worker.state = Worker.State.MOVING_TO_TASK
	_check(worker.move_to(DESTINATION), "worker can plan a route toward a goal beyond a stationary peer")
	var nearest := INF
	for frame in range(600):
		nearest = minf(nearest, worker.global_position.distance_to(other.global_position))
		if not worker.is_moving: break
		await physics_frame
	_check(not worker.is_moving and worker.current_cell == DESTINATION,
		"normal progress completes a traffic detour without a watchdog cancellation")
	_check(nearest >= 0.8, "traffic detour keeps physical separation from the stationary peer")
	other.queue_free()
	await _frames(2)
	worker.reset_to(START)
	worker.move_speed = 0.1
	worker.state = Worker.State.MOVING_TO_TASK
	worker.move_to(Vector3i(5, 0, 5))
	await _frames(150)
	_check(worker.is_moving and world.to_local(worker.global_position).x > 4.6,
		"intentional slow movement is not mistaken for a stuck worker")
	worker.abort_task("Test cleanup")
	worker.move_speed = 1.5
	world.voxels[Integrity.index_of(second)] = Catalog.BlockType.AIR
	var removed: Array[Vector3i] = [second]
	manager.invalidate_mine_cells(removed)


func _test_anti_entombment(world: Node) -> void:
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var target := Vector3i(8, 1, 8)
	worker.reset_to(START)
	_check(world.place_blueprint(target), "a supported blueprint is accepted")
	var resource: DebrisBlock = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(4.5, 1.25, 6.5)))
	resource.sleeping = true
	# Exclude unrelated pending jobs to claim the real BUILD resource reservation.
	var excluded: Array[int] = []
	for task: Dictionary in manager.tasks:
		if task.type != TaskManager.TaskType.BUILD:
			excluded.append(task.id)
	worker.current_task = manager.get_next_task(START, worker.get_instance_id(), excluded)
	var task_id: int = worker.current_task.get("id", -1)
	_check(worker.current_task.get("type", -1) == TaskManager.TaskType.BUILD,
		"anti-entombment starts with a real BUILD and material reservation")
	worker.carried_material = resource.take()
	worker._show_carried_resource()
	worker.state = Worker.State.WORKING
	worker._work_time = 1.0
	worker.set_physics_process(false)
	# The graph anchor stays beside the project, but actual capsule drifts into it.
	worker.current_cell = Vector3i(7, 0, 8)
	worker.global_position = world.to_global(Vector3(7.85, 1.0, 8.5))
	_check(worker._blueprint_intersects_body(target), "capsule overlap is detected even with feet outside the block")
	worker._commit_carried_block()
	_check(world.has_blueprint(target) and world.get_voxel_material(target) == Catalog.BlockType.AIR,
		"overlap cancels construction before it can entomb the worker")
	_check(worker.state == Worker.State.IDLE and not manager.owns_task(task_id, worker.get_instance_id())
		and worker.carried_material == Catalog.BlockType.AIR, "unsafe build releases ownership and drops paid cargo")
	worker.global_position = world.to_global(Vector3(7.5, 1.0, 8.5))
	_check(not worker._blueprint_intersects_body(target), "adjacent capsule remains a valid building position")
	# Verify the farther cell of rotated multi-cell blueprints as well.
	for rotation in range(4):
		world.blueprint_states[target] = {"id": Catalog.BlockType.LARGE_BLOCK, "rotation": rotation}
		var footprint := Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation)
		worker.global_position = world.to_global(Vector3(target + footprint.back()) + Vector3(0.5, 0, 0.5))
		_check(worker._blueprint_intersects_body(target), "rotation %d protects the entire large-block footprint" % rotation)


func _run() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	print("Testing natural debris settling in Jolt...")
	await _test_sleep_timeout(world)
	print("Testing movement watchdog in Jolt...")
	await _test_watchdog(world)
	print("Testing actual capsule overlap before construction...")
	_test_anti_entombment(world)
	scene.free()
	await process_frame
	print("%s: worker fail-safes (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
