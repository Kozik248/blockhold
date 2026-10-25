extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Integration checks for reservations, autonomous mining and physical transport.
## Run: --headless --path . --script res://tests/logistics_poc_test.gd

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const ORE := Vector3i(9, 1, 5)
const WAREHOUSE := Vector3i(2, 0, 2)
const DT := 1.0 / 60.0

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_queue()
	_test_resources()
	_test_unreachable_and_mine_interrupt()
	_test_unreachable_batch_fairness()
	await _test_all_destruction_generates_resources()
	await _test_click_dispatch()
	await _test_end_to_end()
	await _test_carry_interrupt_and_reset()
	_test_reset_active_cargo()
	if _failures == 0:
		print("PASS: logistics PoC regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: logistics PoC regression suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture(preset: int = 3) -> Node:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = preset
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	return scene


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _task_by_id(manager: Node, task_id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == task_id:
			return task
	return {}


func _live_resources(world: Node) -> Array[Node]:
	var result: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up:
			result.append(body)
	return result


func _stored_count(world: Node) -> int:
	var result := 0
	for body in _live_resources(world):
		if body.stored:
			result += 1
	return result


func _edit_support(world: Node, cell: Vector3i) -> void:
	# Isolate navigation interruption from the additional loot created by mining.
	# The real graph_changed signal must stop and release the running job.
	world.voxels[Integrity.index_of(cell)] = Catalog.BlockType.AIR
	world._rebuild_static()
	var changed: Array[Vector3i] = [cell]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)


func _test_queue() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var first: int = manager.add_mine_task(ORE)
	_check(first >= 0, "a solid target creates a mine task")
	_check(manager.add_mine_task(ORE) == first and manager.tasks.size() == 1,
		"repeated clicks deduplicate the same mine target")
	_check(manager.add_mine_task(Vector3i(0, 15, 0)) < 0,
		"empty cells cannot create mining work")
	_check(manager.add_mine_task(Vector3i(-1, 0, 0)) < 0,
		"out-of-bounds mine requests are rejected")
	var farther: int = manager.add_mine_task(Vector3i(11, 1, 5))
	var picked: Dictionary = manager.get_next_task(Vector3i(3, 0, 2), 101)
	_check(picked.get("id", -1) == first, "queue reserves the nearest pending task")
	_check(picked.get("state", -1) == Tasks.TaskState.RESERVED and manager.owns_task(first, 101),
		"claim changes state and records the exclusive owner")
	var second: Dictionary = manager.get_next_task(Vector3i(3, 0, 2), 202)
	_check(second.get("id", -1) == farther, "second worker cannot claim the reserved task")
	_check(not manager.release_task(first, 202) and not manager.complete_task(first, 202),
		"another worker cannot release or complete somebody else's reservation")
	_check(manager.release_task(first, 101), "owner can return an unfinished task")
	var pending := _task_by_id(manager, first)
	_check(pending.get("state", -1) == Tasks.TaskState.PENDING and pending.get("owner_id", -1) == 0,
		"release restores pending state and removes owner")
	var excluded: Array[int] = [first]
	_check(manager.get_next_task(Vector3i.ZERO, 303, excluded).is_empty(),
		"per-worker exclusions skip failed routes without stealing reserved tasks")
	manager.clear_tasks()
	var left: int = manager.add_mine_task(Vector3i(4, 0, 2))
	var right: int = manager.add_mine_task(Vector3i(2, 0, 2))
	_check(left > farther and right > left, "reset never reuses stale task IDs")
	picked = manager.get_next_task(Vector3i(3, 0, 2), 404)
	_check(picked.get("id", -1) == left, "equidistant tasks retain deterministic creation order")
	var invalidated: Array[Vector3i] = [Vector3i(4, 0, 2)]
	manager.invalidate_mine_cells(invalidated)
	_check(not manager.owns_task(left, 404) and _task_by_id(manager, left).is_empty(),
		"removing a reserved mine target invalidates its reservation")
	world.voxels[Integrity.index_of(Vector3i(2, 0, 2))] = Catalog.BlockType.AIR
	_check(manager.get_next_task(Vector3i.ZERO, 505).is_empty() and manager.tasks.is_empty(),
		"claim operation also prunes mine work whose target has disappeared")
	scene.free()


func _test_resources() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var body: Node = world.spawn_debris(Catalog.BlockType.ORE, world.to_global(Vector3(5.5, 1.3, 5.5)))
	body.set_physics_process(false)
	body._physics_process(0.3)
	_check(manager.tasks.is_empty(), "airborne rubble does not advertise a haul task")
	_check(not body.is_available() and body.take() == Catalog.BlockType.AIR, "moving rubble cannot be picked up")
	body.sleeping = true
	body._physics_process(0.3)
	_check(manager.tasks.size() == 1, "settled resource registers a haul task")
	var task_id: int = manager.tasks[0].id if not manager.tasks.is_empty() else -1
	body._physics_process(0.3)
	_check(manager.add_haul_task(body) == task_id and manager.tasks.size() == 1,
		"periodic registration creates exactly one haul task per resource")
	var task: Dictionary = manager.get_next_task(Vector3i(3, 0, 2), 123)
	_check(task.get("type", -1) == Tasks.TaskType.HAUL and manager.get_resource(task) == body,
		"haul reservation references the exact physical resource")
	body.sleeping = false
	_check(body.take() == Catalog.BlockType.AIR, "an already reserved resource cannot be picked up after it wakes")
	body.sleeping = true
	_check(body.take() == Catalog.BlockType.ORE, "pickup returns the original material")
	_check(body.take() == Catalog.BlockType.AIR and body.picked_up and not body.pool_active \
		and body.get_parent() != world.get_node("Debris") \
		and not PhysicsServer3D.body_get_space(body.get_rid()).is_valid(),
		"pickup is synchronous, cannot duplicate an item and returns the actual body to its pool")
	_check(manager.tasks.is_empty(), "pickup cancels the resource's haul reservation")
	_check(manager.get_resource(task) == null, "stale haul handles cannot retrieve picked-up bodies")
	var stored: Node = world.deposit_resource(Catalog.BlockType.ORE, WAREHOUSE)
	if stored == null:
		_check(false, "physical stockpile offers a valid deposit slot")
		scene.free()
		return
	stored.sleeping = true
	world.get_warehouse().refresh_now()
	_check(manager.tasks.is_empty() and stored is StoredResource and not stored.is_available(),
		"warehouse deliveries do not become an endless hauling loop")
	var vanished: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(6.5, 1.3, 5.5)))
	vanished.sleeping = true
	vanished._physics_process(0.3)
	_check(manager.tasks.size() == 1, "second live resource receives independent work")
	world.get_debris_pool().release(vanished)
	_check(manager.tasks.is_empty(), "returning a resource to the pool clears its queued work immediately")
	scene.free()


func _test_unreachable_and_mine_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var impossible := Vector3i(3, 5, 2)
	world.voxels[Integrity.index_of(impossible)] = Catalog.BlockType.ORE
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var impossible_id: int = manager.add_mine_task(impossible)
	var reachable_id: int = manager.add_mine_task(ORE)
	for frame in range(90):
		worker._physics_process(DT)
		if worker.current_task.get("id", -1) == reachable_id:
			break
	_check(worker.current_task.get("id", -1) == reachable_id,
		"unreachable nearest task does not starve a farther reachable task")
	_check(_task_by_id(manager, impossible_id).get("state", -1) == Tasks.TaskState.PENDING,
		"unreachable target remains pending for a future route or another worker")
	_check(worker.state == Worker.State.MOVING_TO_TASK and worker.is_moving,
		"claim starts autonomous movement toward an adjacent work position")
	var route: Array[Vector3i] = worker._path.duplicate()
	if route.size() >= 3:
		var before: Vector3 = worker.global_position
		_edit_support(world, route[-2])
		_check(not worker.is_moving and worker.state == Worker.State.IDLE,
			"breaking the active mine route stops motion and enters IDLE synchronously")
		_check(worker.global_position.is_equal_approx(before), "mine interruption does not teleport the worker")
		_check(_task_by_id(manager, reachable_id).get("state", -1) == Tasks.TaskState.PENDING,
			"interrupted mining returns the task to the global pending pool")
		_check(worker.current_task.is_empty() and worker.carried_material == Catalog.BlockType.AIR,
			"mine interruption clears local reservation and cargo")
	else:
		_check(false, "mine fixture provides a future path segment to interrupt")
	scene.free()


func _test_all_destruction_generates_resources() -> void:
	var scene := _fixture(0)
	var world: Node = scene.get_node("VoxelWorldManager")
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world.request_remove_voxel(Vector3i(8, 0, 8))
	for frame in range(5):
		world._physics_process(0.1)
	_check(_live_resources(world).size() + world.get_debris_pool().pending_count() == 35,
		"mass destruction preserves every drop before time-sliced activation")
	for frame in range(120):
		if world.get_debris_pool().pending_count() == 0:
			break
		await physics_frame
		await process_frame
		world.get_debris_pool()._process(0.0)
	var bodies := _live_resources(world)
	_check(bodies.size() == 35, "one mined block plus 34 collapsed blocks yield exactly 35 resources")
	var gold := 0
	var stone := 0
	for body in bodies:
		gold += 1 if body.material_id == Catalog.BlockType.GOLD else 0
		stone += 1 if body.material_id == Catalog.BlockType.STONE else 0
	_check(gold == 1 and stone == 34, "collapse and direct mining preserve all original material IDs")
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world._physics_process(0.1)
	_check(_live_resources(world).size() == 35, "repeated removal of empty space never duplicates resources")
	scene.free()


func _test_unreachable_batch_fairness() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	# More unreachable jobs than one polling/retry window can inspect. Every
	# floating target is spatially closer than the reachable ore at x=11.
	for x in range(1, 7):
		for z in range(1, 7):
			var impossible := Vector3i(x, 5, z)
			world.voxels[Integrity.index_of(impossible)] = Catalog.BlockType.ORE
			manager.add_mine_task(impossible)
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var reachable_id: int = manager.add_mine_task(Vector3i(11, 1, 5))
	var claimed_reachable := false
	for frame in range(1200):
		worker._physics_process(DT)
		if worker.current_task.get("id", -1) == reachable_id:
			claimed_reachable = true
			break
	_check(claimed_reachable,
		"36 nearer unreachable jobs cannot monopolize retry windows and starve reachable mining")
	scene.free()


func _test_end_to_end() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.move_speed = 10.0
	manager.add_mine_task(ORE)
	for frame in range(180):
		_tick(world)
		if worker.state == Worker.State.WORKING:
			break
	_check(worker.state == Worker.State.WORKING, "worker reaches a mining stance and begins work")
	_check(worker.current_cell != ORE, "worker mines from beside the target instead of standing on the removed block")
	_check(world.get_voxel_material(ORE) == Catalog.BlockType.ORE, "reaching the target does not delete it immediately")
	for frame in range(50):
		_tick(world)
	_check(world.get_voxel_material(ORE) == Catalog.BlockType.ORE and _live_resources(world).is_empty(),
		"mining retains the voxel and creates no loot during the first 0.83 seconds")
	for frame in range(15):
		_tick(world)
	_check(world.get_voxel_material(ORE) == Catalog.BlockType.AIR, "one second of completed work queues and commits voxel removal")
	_check(_live_resources(world).size() == 1, "completed mine produces exactly one physical resource")
	var saw_hauling := false
	for frame in range(900):
		await physics_frame
		_tick(world)
		saw_hauling = saw_hauling or worker.state == Worker.State.HAULING
		if _stored_count(world) == 1:
			break
	_check(saw_hauling, "Jolt settling makes the mined item eligible for autonomous pickup")
	_check(_stored_count(world) == 1 and _live_resources(world).size() == 1,
		"mine -> settle -> pickup -> warehouse conserves exactly one physical resource")
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.state == Worker.State.IDLE,
		"warehouse arrival clears carried material and returns worker to IDLE")
	var delivered := _live_resources(world)
	_check(delivered.size() == 1 and worker.current_cell != WAREHOUSE
		and world.get_warehouse().can_access_from(WAREHOUSE, worker.current_cell, delivered[0]),
		"delivery ends at an adjacent reachable stance beside the physical stockpile")
	_check(not world.get_node("VoxelPathfinder").is_walkable(WAREHOUSE),
		"delivered stock blocks walking through its occupied plate")
	for frame in range(90):
		await physics_frame
		_tick(world)
	_check(manager.tasks.is_empty() and _stored_count(world) == 1 and worker.carried_material == Catalog.BlockType.AIR,
		"stored item remains stored after repeated polling, without a new haul task")
	scene.free()


func _test_click_dispatch() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	world.enable_controls = true
	var player: Node = scene.get_node("PlayerController")
	player.set_mode(PlayerController.Mode.MINE)
	worker.autonomy_enabled = false
	# Let the real PhysicsServer publish the newly created static collider.
	await physics_frame
	await physics_frame
	var camera: Camera3D = scene.get_node("CameraBase/CameraElevation/Camera3D")
	var screen_point := camera.unproject_position(world.to_global(Vector3(ORE) + Vector3(0.5, 1.01, 0.5)))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen_point
	player._unhandled_input(click)
	player._physics_process(0.0)
	world._physics_process(0.0)
	var flags: Array[TaskMarker3D] = world.get_task_markers()
	_check(manager.tasks.is_empty() and flags.size() == 1 and flags[0].anchor == ORE
		and flags[0].volume == Vector3i.ONE,
		"LPM raycast dispatch creates a one-cell persistent mining flag instead of loose MINE work")
	_check(world.get_voxel_material(ORE) == Catalog.BlockType.ORE and _live_resources(world).is_empty(),
		"LPM marks work without directly deleting the voxel")
	click.shift_pressed = true
	world.developer_mode = true
	world._unhandled_input(click)
	world._physics_process(0.0)
	_check(world.get_voxel_material(ORE) == Catalog.BlockType.AIR and manager.tasks.is_empty(),
		"Shift+LPM emergency removal destroys the clicked target and invalidates its pending MINE")
	_check(_live_resources(world).size() == 1, "emergency removal also produces one haulable physical resource")
	scene.free()


func _test_carry_interrupt_and_reset() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.move_speed = 10.0
	var body: Node = world.spawn_debris(Catalog.BlockType.ORE, world.to_global(Vector3(8.5, 1.3, 7.5)))
	# Actual Jolt settling is exercised above. This fixture isolates interruption.
	body.sleeping = true
	body._physics_process(0.3)
	for frame in range(240):
		_tick(world)
		if worker.state == Worker.State.HAULING:
			break
	_check(worker.state == Worker.State.HAULING and worker.carried_material == Catalog.BlockType.ORE,
		"haul pickup transfers exactly one material into worker inventory")
	_check(_live_resources(world).is_empty(), "carried item no longer has a live physical body")
	var route: Array[Vector3i] = worker._path.duplicate()
	if route.size() >= 3:
		var before: Vector3 = worker.global_position
		_edit_support(world, route[-2])
		_check(worker.state == Worker.State.IDLE and not worker.is_moving,
			"destroyed warehouse route immediately cancels carrying movement")
		_check(worker.global_position.is_equal_approx(before), "carry interruption leaves worker at the exact current position")
		var dropped := _live_resources(world)
		_check(dropped.size() == 1 and worker.carried_material == Catalog.BlockType.AIR,
			"carry interruption drops one physical item and clears cargo")
		if dropped.size() == 1:
			_check(dropped[0].material_id == Catalog.BlockType.ORE and not dropped[0].stored and not dropped[0].freeze,
				"dropped item keeps material, regains physics and is eligible for future transport")
			_check(dropped[0].global_position.distance_to(before) < 1.5,
				"interrupted cargo is dropped locally instead of at the old pickup or warehouse")
			worker.autonomy_enabled = false
			for frame in range(300):
				await physics_frame
				if manager.tasks.size() == 1:
					break
			_check(manager.tasks.size() == 1 and manager.tasks[0].type == Tasks.TaskType.HAUL,
				"dropped cargo settles and advertises one new haul task")
	else:
		_check(false, "carry fixture provides a future path segment to interrupt")
	# Reset must remove both waiting resource work and an unrelated mine reservation.
	manager.add_mine_task(ORE)
	manager.get_next_task(ORE, 777)
	world._generate_demo()
	_check(manager.tasks.is_empty() and _live_resources(world).is_empty(),
		"world reset clears all pending/reserved tasks and physical resources")
	_check(worker.current_task.is_empty() and worker.carried_material == Catalog.BlockType.AIR and worker.state == Worker.State.IDLE,
		"world reset leaves no active worker task or carried cargo")
	_check(worker.current_cell == Vector3i(3, 0, 2), "world reset returns worker to the logistics spawn")
	scene.free()


func _test_reset_active_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.move_speed = 10.0
	var body: Node = world.spawn_debris(Catalog.BlockType.ORE, world.to_global(Vector3(6.5, 1.3, 4.5)))
	body.sleeping = true
	body._physics_process(0.3)
	for frame in range(180):
		_tick(world)
		if worker.carried_material > Catalog.BlockType.AIR:
			break
	_check(worker.carried_material == Catalog.BlockType.ORE and worker.state == Worker.State.HAULING,
		"reset fixture starts with a real picked-up resource")
	manager.add_mine_task(ORE)
	manager.get_next_task(ORE, 888)
	world._generate_demo()
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.current_task.is_empty() and not worker.is_moving,
		"reset cancels an active carrying route and clears its inventory")
	_check(manager.tasks.is_empty() and _live_resources(world).is_empty(),
		"resetting with cargo does not leak a dropped resource or a stale reservation into the new world")
	scene.free()
