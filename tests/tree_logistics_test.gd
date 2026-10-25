extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## CHOP_TREE: własność rezerwacji, praca z boku, przerwania i zachowanie drewna.
## --headless --path . --script res://tests/tree_logistics_test.gd

const I = preload("res://scripts/world/structural_integrity_manager.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const TREE_CELL := Vector3i(6, 0, 5)
const START := Vector3i(3, 0, 5)
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_queue_and_external_removal()
	_test_exactly_three_logs()
	_test_worker_chopping_and_haul()
	_test_navigation_interrupt()
	_test_support_loss()
	_test_panic_interrupt()
	_test_work_reach_and_rearm()
	await _test_tree_click()
	if failures == 0:
		print("PASS: tree logistics (%d checks)." % checks)
	else:
		printerr("FAIL: tree logistics: %d failed / %d checks." % [failures, checks])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func _fixture(preset: int = 3) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = preset
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	scene.get_node("PlayerController").set_physics_process(false)
	world.get_node("WorkerAI").reset_to(START)
	return scene


func _tree(world: Node, cell := TREE_CELL) -> TreeEntity:
	world.voxels[I.index_of(cell)] = Catalog.BlockType.DIRT
	world._rebuild_static()
	var changed: Array[Vector3i] = [cell]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
	return world.spawn_tree(cell)


func _resources(world: Node) -> Array[Node]:
	var result: Array[Node] = []
	for body: Node in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up:
			result.append(body)
	return result


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _job(manager: Node, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id:
			return task
	return {}


func _test_queue_and_external_removal() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var tree := _tree(world)
	_check(tree != null and tree.is_available(), "tree spawns as an available independent entity")
	_check(tree.is_in_group("voxel_trees") and tree.get_node("PickArea").collision_layer == 16,
		"tree exposes its group and dedicated click layer")
	_check(world.get_voxel_material(TREE_CELL + Vector3i.UP) == Catalog.BlockType.AIR,
		"the trunk is absent from voxel data")
	_check(not world.get_node("VoxelPathfinder").is_walkable(TREE_CELL),
		"tree occupancy blocks walking through the trunk")
	var id: int = manager.add_chop_task(tree)
	_check(id >= 0 and manager.add_chop_task(tree) == id and manager.tasks.size() == 1,
		"repeated chop commands deduplicate by tree instance")
	var task: Dictionary = manager.get_next_task(START, 111)
	_check(task.get("type", -1) == TaskManager.TaskType.CHOP_TREE \
		and manager.get_tree_target(task) == tree and manager.owns_task(id, 111),
		"chop reservation points weakly at the original entity")
	_check(manager.get_next_task(START, 222).is_empty() and not manager.release_task(id, 222),
		"another worker cannot claim or release a reserved tree")
	_check(manager.release_task(id, 111) and _job(manager, id).state == TaskManager.TaskState.PENDING,
		"owner can return chopping to the pending queue")
	tree.free()
	_check(manager.tasks.is_empty() and world.tree_at(TREE_CELL) == null,
		"external tree removal cancels reservations and clears the spatial index")
	_check(world.get_node("VoxelPathfinder").is_walkable(TREE_CELL),
		"external removal restores the navigation surface")
	_check(_resources(world).is_empty(), "external removal does not manufacture wood")
	scene.free()


func _test_exactly_three_logs() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var tree := _tree(world)
	manager.add_chop_task(tree)
	_check(tree.chop(), "first successful chop accepts the live tree")
	_check(not tree.chop(), "second chop in the same frame is rejected")
	var logs := _resources(world)
	_check(logs.size() == 3, "one tree creates exactly three physical logs")
	var wood_only := true
	var awake := true
	for log_body in logs:
		wood_only = wood_only and log_body.material_id == Catalog.BlockType.WOOD_LOG \
			and log_body.resource_type == DebrisBlock.ResourceType.WOOD_LOG
		awake = awake and not log_body.sleeping and not log_body.stored
	_check(wood_only and awake, "all three rewards are loose awake WOOD_LOG bodies")
	_check(manager.tasks.is_empty() and world.tree_at(TREE_CELL) == null,
		"chop removes the old task and world index synchronously")
	_check(world.get_voxel_material(TREE_CELL) == Catalog.BlockType.DIRT, "chopping preserves the soil underneath")
	_check(world.get_node("VoxelPathfinder").is_walkable(TREE_CELL),
		"chopping immediately restores the blocked AStar point")
	scene.free()


func _test_worker_chopping_and_haul() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.move_speed = 8.0
	var tree := _tree(world)
	manager.add_chop_task(tree)
	for frame in range(300):
		_tick(world)
		if worker.state == WorkerAI.State.WORKING:
			break
	_check(worker.state == WorkerAI.State.WORKING, "worker reaches the tree and starts timed chopping")
	var offset: Vector3i = worker.current_cell - TREE_CELL
	_check(absi(offset.x) + absi(offset.z) == 1 and absi(offset.y) <= 1,
		"worker works from an adjacent column without occupying the trunk")
	_tick(world, 0.5)
	_check(tree.is_available() and _resources(world).is_empty(), "half a second does not finish the tree")
	_tick(world, 0.51)
	_check(tree.is_queued_for_deletion() and worker.state == WorkerAI.State.IDLE,
		"one second finishes chopping and returns the worker to IDLE")
	var logs := _resources(world)
	_check(logs.size() == 3, "the autonomous action also emits exactly three logs")
	for index in range(logs.size()):
		var log_body: Node3D = logs[index]
		# Deterministic fixture replaces only the settling step of Jolt.
		log_body.global_position = world.to_global(Vector3(6.3 + index * 0.2, 1.2, 5.5))
		log_body.freeze = true
		log_body.sleeping = true
		log_body.set_physics_process(false)
		log_body._physics_process(0.3)
	_check(manager.tasks.size() == 3, "settled logs independently register three HAUL tasks")
	for frame in range(300):
		_tick(world)
		if worker.carried_material == Catalog.BlockType.WOOD_LOG:
			break
	_check(worker.carried_material == Catalog.BlockType.WOOD_LOG and worker.state == WorkerAI.State.HAULING,
		"existing autonomous logistics picks up the wood without converting its type")
	_check(worker.get_node("CarriedResource").mesh == BlockCatalog.resource_mesh(Catalog.BlockType.WOOD_LOG) \
		and worker.get_node("CarriedResource").material_override == null,
		"carried wood preserves the log shape and its per-surface materials")
	worker.abort_task("test przerwania transportu drewna")
	_check(worker.carried_material == Catalog.BlockType.AIR and _resources(world).size() == 3,
		"interruption drops the carried log and preserves total resource count")
	var all_wood := true
	for body in _resources(world):
		all_wood = all_wood and body.material_id == Catalog.BlockType.WOOD_LOG
	_check(all_wood, "dropped cargo retains wood type")
	scene.free()


func _test_navigation_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var tree := _tree(world, Vector3i(8, 0, 5))
	var id: int = manager.add_chop_task(tree)
	worker._claim_task()
	_check(worker.is_moving and worker.current_task.get("id", -1) == id,
		"CHOP reserves and starts an ordinary navigation route")
	var broken: Vector3i = worker._path[1]
	world.voxels[I.index_of(broken)] = Catalog.BlockType.AIR
	world._rebuild_static()
	var changed: Array[Vector3i] = [broken]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
	_check(not worker.is_moving and worker.current_task.is_empty(),
		"destroyed route immediately aborts tree work")
	_check(_job(manager, id).state == TaskManager.TaskState.PENDING,
		"interrupted CHOP returns to the queue for another attempt")
	_check(tree.is_available() and _resources(world).is_empty(),
		"interruption preserves the tree and emits no premature resources")
	scene.free()


func _test_support_loss() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	var tree := _tree(world)
	var id: int = manager.add_chop_task(tree)
	worker._claim_task()
	world.request_remove_voxel(TREE_CELL)
	_tick(world)
	_check(tree.is_queued_for_deletion() and world.tree_at(TREE_CELL) == null,
		"mining the support removes its tree and clears occupancy")
	_check(_job(manager, id).is_empty() and worker.current_task.is_empty(),
		"support loss cancels reserved chopping and stops the worker")
	_check(_resources(world).is_empty(), "soil and an unsupported tree emit no resources")
	scene.free()


func _test_work_reach_and_rearm() -> void:
	var scene := _fixture(5)
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_check(RackFixture.supply(world, world.get_weapon_rack()), "chop interruption fixture first delivers a real sword")
	var cell := Vector3i(4, 0, 6)
	var tree := _tree(world, cell)
	var id: int = manager.add_chop_task(tree)
	worker._claim_task()
	_check(world.get_weapon_rack().request_equip(worker), "equipping can interrupt a reserved chop")
	_check(_job(manager, id).state == TaskManager.TaskState.PENDING \
		and worker.state == WorkerAI.State.EQUIPPING and tree.is_available(),
		"rearming releases CHOP without harming the tree")
	worker.abort_task("reach fixture")
	worker.current_task = manager.get_next_task(cell + Vector3i.LEFT, worker.get_instance_id())
	worker.reset_to(cell + Vector3i(-1, 0, -1))
	worker.current_task = manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(not worker._can_work_here(), "diagonal proximity is insufficient for chopping")
	worker.reset_to(cell + Vector3i.LEFT)
	worker.current_task = manager.get_next_task(worker.current_cell, worker.get_instance_id())
	_check(worker._can_work_here(), "clear adjacent column is a valid chopping position")
	world.voxels[I.index_of(cell + Vector3i.UP)] = Catalog.BlockType.STONE
	_check(not worker._can_work_here(), "solid material between hand and trunk blocks chopping")
	_check(_resources(world).is_empty(), "blocked or interrupted work never creates logs")
	scene.free()


func _test_panic_interrupt() -> void:
	var scene := _fixture(5)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	var tree := _tree(world, Vector3i(4, 0, 6))
	var id: int = manager.add_chop_task(tree)
	worker._claim_task()
	# Z=4 ma rudę na wysokości głowy w demonstratorze walki.
	world.get_enemy_spawner().spawn_cell = Vector3i(3, 0, 6)
	var enemy: Node = world.get_enemy_spawner().spawn_enemy()
	_check(enemy != null, "panic fixture creates an adjacent enemy")
	if enemy != null:
		enemy.set_physics_process(false)
		worker._scan_threats(0.6)
		_check(worker.state == WorkerAI.State.FLEEING and worker.current_task.is_empty(),
			"nearby enemy interrupts chopping before any reward")
		_check(_job(manager, id).state == TaskManager.TaskState.PENDING \
			and tree.is_available() and _resources(world).is_empty(),
			"panic returns CHOP to pending and preserves the tree")
		enemy.despawn()
		worker._tick_flee(DT)
		_check(worker.state == WorkerAI.State.IDLE,
			"worker can resume ordinary tree work after the threat disappears")
	scene.free()


func _test_tree_click() -> void:
	var scene := _fixture()
	current_scene = scene
	var world: Node = scene.get_node("VoxelWorldManager")
	var player: Node = scene.get_node("PlayerController")
	var tree := _tree(world)
	world.enable_controls = true
	for frame in range(3):
		await physics_frame
	var camera := root.get_camera_3d()
	var screen := camera.unproject_position(tree.global_position + Vector3.UP * 1.0)
	player.set_mode(PlayerController.Mode.MINE)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = screen
	player._unhandled_input(event)
	player._physics_process(DT)
	var jobs: Array = world.get_node("TaskManager").tasks
	_check(jobs.size() == 1 and jobs[0].type == TaskManager.TaskType.CHOP_TREE,
		"MINE-tool LMB ray dispatches CHOP_TREE instead of digging the soil")
	_check(world.get_voxel_material(TREE_CELL) == Catalog.BlockType.DIRT and tree.is_available(),
		"click queues work without immediately removing the tree or its support")
	scene.free()
