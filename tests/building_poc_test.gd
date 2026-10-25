extends SceneTree
## Regression checks for blueprints, physical stock and autonomous construction.
## Run: --headless --path . --script res://tests/building_poc_test.gd

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const TARGET := Vector3i(7, 1, 7)
const ORE := Vector3i(9, 1, 5)
const DT := 1.0 / 60.0

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_blueprint_validation()
	_test_physical_stock()
	_test_build_reservations()
	_test_commit_and_support_loss()
	_test_fetch_interrupt()
	_test_carry_interrupt()
	_test_blueprint_interrupt()
	_test_reset()
	_test_two_level_construction()
	_test_warehouse_obstacles_and_capacity()
	_test_full_warehouse_cargo()
	await _test_boundary_blueprint_picking()
	await _test_click_dispatch()
	await _test_complete_core_loop()
	if _failures == 0:
		print("PASS: building PoC regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: building PoC regression suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture() -> Node:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	return scene


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _resources(world: Node) -> Array[Node]:
	var result: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up:
			result.append(body)
	return result


func _task_at(manager: Node, cell: Vector3i) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.type == Tasks.TaskType.BUILD and task.target_cell == cell:
			return task
	return {}


func _stock(world: Node, material: Catalog.BlockType = Catalog.BlockType.STONE) -> Node:
	var body: Node = world.deposit_resource(material)
	# These tests isolate stock ownership. Real Jolt settling is tested below.
	body.sleeping = true
	return body


func _start_carrying(world: Node) -> bool:
	var worker: Node = world.get_node("WorkerAI")
	worker.move_speed = 10.0
	for frame in range(360):
		_tick(world)
		if worker.carried_material > Catalog.BlockType.AIR and worker.is_moving:
			return true
	return false


func _test_blueprint_validation() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var nav: Node = world.get_node("VoxelPathfinder")
	var original_count: int = nav.astar.get_point_count()
	_check(not world.place_blueprint(Vector3i(-1, 0, 0)), "blueprint rejects negative coordinates")
	_check(not world.place_blueprint(Vector3i(Integrity.SIZE_X, 0, 0)), "blueprint rejects coordinates beyond world")
	_check(not world.place_blueprint(Vector3i(7, 0, 7)), "blueprint rejects an occupied solid voxel")
	_check(not world.place_blueprint(TARGET + Vector3i.UP), "unsupported blueprint cannot float above air")
	_check(world.place_blueprint(TARGET), "empty cell directly above solid accepts a blueprint")
	_check(world.has_blueprint(TARGET) and world.get_voxel_material(TARGET) == Catalog.BlockType.AIR,
		"ghost data remains separate from solid voxel data")
	_check(not world.place_blueprint(TARGET) and manager.tasks.size() == 1,
		"duplicate blueprint clicks cannot duplicate BUILD work")
	_check(world.place_blueprint(TARGET + Vector3i.UP), "blueprint supports planning the next vertical layer")
	_check(world.is_build_ready(TARGET) and not world.is_build_ready(TARGET + Vector3i.UP),
		"upper planned layer waits for actual solid construction beneath it")
	var overhang := TARGET + Vector3i(1, 1, 0)
	_check(world.place_blueprint(overhang) and not world.is_build_ready(overhang),
		"a neighboring anchored ghost supports an overhang plan, whose construction waits for real support")
	_check(nav.astar.get_point_count() == original_count and not nav.is_walkable(TARGET),
		"planning ghost cubes does not add navigation support or remove headroom")
	var ghosts: MultiMeshInstance3D = world.get_node("Blueprints")
	# Dummy RenderingServer used by --headless cannot read back instance
	# transforms. Verify the planned population and authored geometry here;
	# GPU input/render suites cover the resulting on-screen positions.
	_check(ghosts.multimesh.instance_count == 3 and world.blueprint_states.size() == 3
		and world.has_blueprint(TARGET) and world.has_blueprint(TARGET + Vector3i.UP) and world.has_blueprint(overhang)
		and ghosts.multimesh.mesh != null and ghosts.material_override is StandardMaterial3D
		and ghosts.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA,
		"the transparent authored small-block MultiMesh has one instance for each of the three accepted plans")
	_check(world.place_blueprint(Vector3i.ZERO) and world.is_build_ready(Vector3i.ZERO),
		"an empty y=0 cell can start a structure on world ground")
	_check(manager.get_next_task(Vector3i(3, 0, 2), 11).is_empty(),
		"available plans alone cannot start construction without physical stock")
	scene.free()


func _test_physical_stock() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var warehouse: Node = world.get_warehouse()
	_check(warehouse.total_count() == 0 and warehouse.available_count() == 0,
		"empty warehouse counts zero real stored bodies")
	var first: Node = world.deposit_resource(Catalog.BlockType.ORE)
	_check(warehouse.total_count() == 1 and warehouse.available_count() == 1
		and first.freeze and first.sleeping,
		"stored delivery is immediately frozen, sleeping and available")
	_check(warehouse.available_count() == 1, "frozen stock is available for construction without a settling delay")
	_check(warehouse.reserve(100) and warehouse.available_count() == 0,
		"reservation removes a concrete body from available inventory")
	_check(not warehouse.reserve(200), "two reservations cannot promise the same physical body")
	_check(warehouse.total_count() == 1, "reservation does not remove the body from physical stock")
	warehouse.release(100)
	_check(warehouse.available_count() == 1 and not warehouse.has_reservation(100),
		"releasing a task makes its original stock available again")
	_check(warehouse.reserve(200) and warehouse.take_reserved(200) == Catalog.BlockType.ORE,
		"withdrawal returns exactly the reserved body's original material")
	_check(warehouse.take_reserved(200) == Catalog.BlockType.AIR and warehouse.total_count() == 0 and _resources(world).is_empty(),
		"withdrawal cannot duplicate a body while queue_free is still pending")
	var moved: Node = _stock(world, Catalog.BlockType.GOLD)
	_check(warehouse.reserve(300), "new delivery can be reserved after previous stock was consumed")
	var displaced_position: Vector3 = world.to_global(Vector3(8.5, 1.3, 8.5))
	moved.global_position = displaced_position
	warehouse.refresh_now() # Editor relocation dirties cached lightweight stock explicitly.
	_check(moved is StoredResource and moved.picked_up and not moved.stored
		and warehouse.total_count() == 0 and not warehouse.has_reservation(300),
		"moving a stored visual outside its pallet retires the record and releases its exact reservation")
	var displaced: Array[Node] = []
	for body in _resources(world):
		if body.material_id == Catalog.BlockType.GOLD:
			displaced.append(body)
	_check(displaced.size() == 1 and displaced[0] is DebrisBlock
		and displaced[0].global_position.is_equal_approx(displaced_position)
		and not displaced[0].freeze and not displaced[0].sleeping,
		"displaced lightweight stock becomes exactly one awake pooled body at the same position")
	if displaced.size() == 1:
		displaced[0].sleeping = true # Model later Jolt settling in this synchronous fixture.
		displaced[0]._physics_process(0.3)
		var advertised := 0
		for task: Dictionary in world.get_node("TaskManager").tasks:
			if task.type == Tasks.TaskType.HAUL and task.resource_id == displaced[0].get_instance_id():
				advertised += 1
		_check(advertised == 1, "the rematerialized settled body advertises exactly one HAUL with its new resource identity")
	else:
		_check(false, "displaced stock provides one pooled physical body for haul registration")
	scene.free()


func _test_build_reservations() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	world.place_blueprint(TARGET)
	world.place_blueprint(TARGET + Vector3i.UP)
	world.place_blueprint(TARGET + Vector3i.RIGHT * 2)
	_stock(world, Catalog.BlockType.STONE)
	var claimed: Dictionary = manager.get_next_task(TARGET, 101)
	var task_id: int = claimed.get("id", -1)
	_check(claimed.get("target_cell", Vector3i(-1, -1, -1)) == TARGET
		and claimed.get("type", -1) == Tasks.TaskType.BUILD,
		"claim chooses nearest ready blueprint and reserves its construction material")
	_check(warehouse.total_count() == 1 and warehouse.available_count() == 0,
		"claimed BUILD locks real material without consuming it before pickup")
	_check(manager.get_next_task(TARGET, 202).is_empty(),
		"another worker cannot claim a different blueprint using already reserved material")
	_check(manager.take_build_resource(task_id, 202) == Catalog.BlockType.AIR and warehouse.total_count() == 1,
		"another worker cannot withdraw material reserved by the owner")
	_check(manager.release_task(task_id, 101) and warehouse.available_count() == 1,
		"abandoned BUILD releases its warehouse reservation")
	claimed = manager.get_next_task(TARGET, 202)
	task_id = claimed.get("id", -1)
	_check(manager.take_build_resource(task_id, 202) == Catalog.BlockType.STONE and warehouse.total_count() == 0,
		"owning builder consumes exactly one stored item at pickup")
	_check(manager.take_build_resource(task_id, 202) == Catalog.BlockType.AIR and manager.owns_task(task_id, 202),
		"carrying task retains ownership without allowing a second withdrawal")
	manager.release_task(task_id, 202)
	_check(_task_at(manager, TARGET).get("state", -1) == Tasks.TaskState.PENDING,
		"releasing construction after pickup leaves its blueprint pending")
	_check(warehouse.available_count() == 0,
		"releasing carrying task cannot invent replacement warehouse stock")
	scene.free()


func _test_commit_and_support_loss() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var nav: Node = world.get_node("VoxelPathfinder")
	world.place_blueprint(TARGET)
	world.place_blueprint(TARGET + Vector3i.UP)
	_check(not world.commit_build(TARGET + Vector3i.UP, Catalog.BlockType.STONE),
		"commit refuses an upper project whose support is still a ghost")
	_check(world.commit_build(TARGET, Catalog.BlockType.STONE), "commit turns a supported ghost into a solid block")
	_check(not world.has_blueprint(TARGET) and world.get_voxel_material(TARGET) == Catalog.BlockType.STONE,
		"construction preserves supplied material and removes only the completed ghost")
	_check(nav.is_walkable(TARGET) and not nav.is_walkable(TARGET + Vector3i.DOWN),
		"commit replaces covered floor node with newly walkable block top")
	_check(nav.last_update_cell_count > 0 and nav.last_update_cell_count <= 4,
		"one committed voxel updates a bounded neighborhood instead of rebuilding the graph")
	_check(world.is_build_ready(TARGET + Vector3i.UP),
		"finishing lower block unlocks construction of its planned upper layer")
	_check(not world.commit_build(TARGET, Catalog.BlockType.GOLD) and world.get_voxel_material(TARGET) == Catalog.BlockType.STONE,
		"repeated commit cannot overwrite a finished voxel or consume another plan")
	world.place_blueprint(TARGET + Vector3i.UP * 2)
	world.request_remove_voxel(TARGET + Vector3i.DOWN)
	world._physics_process(DT)
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.AIR, "BFS removes constructed solid when its sole ground connection is mined")
	_check(not world.has_blueprint(TARGET + Vector3i.UP) and not world.has_blueprint(TARGET + Vector3i.UP * 2),
		"support loss removes the complete unsupported chain of planned upper blocks")
	_check(_task_at(manager, TARGET + Vector3i.UP).is_empty() and _task_at(manager, TARGET + Vector3i.UP * 2).is_empty(),
		"invalidated ghosts cannot leave stale pending BUILD tasks")
	scene.free()


func _test_carry_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	world.place_blueprint(TARGET)
	_stock(world, Catalog.BlockType.STONE)
	_check(_start_carrying(world), "builder fetches real stock and starts a route to its blueprint")
	_check(worker.carried_material == Catalog.BlockType.STONE and world.get_warehouse().total_count() == 0 and _resources(world).is_empty(),
		"in-flight construction material exists once in worker cargo")
	var route: Array[Vector3i] = worker._path.duplicate()
	if route.size() >= 3:
		var before: Vector3 = worker.global_position
		var broken := route[-2]
		world.voxels[Integrity.index_of(broken)] = Catalog.BlockType.AIR
		world._rebuild_static()
		var changed: Array[Vector3i] = [broken]
		world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
		_check(worker.state == Worker.State.IDLE and not worker.is_moving,
			"breaking a carrying builder's route immediately cancels its movement")
		_check(worker.global_position.is_equal_approx(before) and worker.carried_material == Catalog.BlockType.AIR,
			"interrupted builder stays in place and relinquishes cargo")
		var dropped := _resources(world)
		_check(dropped.size() == 1 and dropped[0].material_id == Catalog.BlockType.STONE and not dropped[0].stored and not dropped[0].freeze,
			"build interruption restores exactly one freely simulated haulable resource")
		_check(world.has_blueprint(TARGET) and _task_at(manager, TARGET).get("state", -1) == Tasks.TaskState.PENDING,
			"route interruption returns surviving blueprint to pending construction")
		if dropped.size() == 1:
			dropped[0].sleeping = true
			dropped[0]._physics_process(0.3)
			var haul_count := 0
			for task: Dictionary in manager.tasks:
				haul_count += 1 if task.type == Tasks.TaskType.HAUL else 0
			_check(haul_count == 1, "dropped construction cargo creates exactly one HAUL task once settled")
	else:
		_check(false, "build interrupt fixture provides a future path segment to destroy")
	scene.free()


func _test_fetch_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.reset_to(Vector3i(12, 0, 9))
	world.place_blueprint(TARGET)
	_stock(world, Catalog.BlockType.STONE)
	for frame in range(45):
		_tick(world)
		if worker.state == Worker.State.FETCHING_RESOURCE:
			break
	_check(worker.state == Worker.State.FETCHING_RESOURCE and worker.carried_material == Catalog.BlockType.AIR,
		"BUILD initially sends its worker to fetch rather than inventing carried material")
	_check(world.get_warehouse().total_count() == 1 and world.get_warehouse().available_count() == 0,
		"stock remains physically present and exclusively reserved while the builder approaches")
	var route: Array[Vector3i] = worker._path.duplicate()
	if route.size() >= 3:
		var broken := route[-2]
		world.voxels[Integrity.index_of(broken)] = Catalog.BlockType.AIR
		world._rebuild_static()
		var changed: Array[Vector3i] = [broken]
		world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
		_check(worker.state == Worker.State.IDLE and worker.current_task.is_empty(),
			"breaking the route to the warehouse cancels the builder before pickup")
		_check(world.get_warehouse().available_count() == 1 and _resources(world).size() == 1,
			"cancelled fetching releases existing stock without spawning replacement cargo")
		_check(_task_at(manager, TARGET).get("state", -1) == Tasks.TaskState.PENDING,
			"interrupted fetch returns its unbuilt blueprint to pending work")
	else:
		_check(false, "fetch interrupt fixture provides a future path segment to destroy")
	scene.free()


func _test_blueprint_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	world.place_blueprint(TARGET)
	world.place_blueprint(TARGET + Vector3i.UP)
	_stock(world, Catalog.BlockType.STONE)
	_check(_start_carrying(world), "support-loss fixture begins with an actual carrying builder")
	world.request_remove_voxel(TARGET + Vector3i.DOWN)
	_tick(world)
	_check(not world.has_blueprint(TARGET) and not world.has_blueprint(TARGET + Vector3i.UP),
		"mining the planned foundation invalidates both reserved and dependent projects")
	_check(_task_at(manager, TARGET).is_empty() and _task_at(manager, TARGET + Vector3i.UP).is_empty(),
		"foundation destruction removes reserved construction jobs from the global queue")
	_check(worker.state == Worker.State.IDLE and worker.carried_material == Catalog.BlockType.AIR and not worker.is_moving,
		"worker abandons invalidated blueprint and clears its carrying route")
	var cargo_count := 0
	for body in _resources(world):
		cargo_count += 1 if body.material_id == Catalog.BlockType.STONE else 0
	_check(cargo_count == 2, "support loss returns one carried stone plus the mined stone foundation, without duplication")
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.AIR, "cancelled construction never materializes an unsupported solid")
	scene.free()


func _test_reset() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	world.place_blueprint(TARGET)
	_stock(world)
	_check(_start_carrying(world), "reset fixture starts while a builder carries a consumed stock item")
	world._generate_demo()
	_check(not world.has_blueprint(TARGET) and world.get_node("TaskManager").tasks.is_empty(),
		"world reset clears all plans and construction reservations")
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.state == Worker.State.IDLE and not worker.is_moving,
		"world reset clears construction state without leaving a carrying route")
	_check(world.get_warehouse().total_count() == 0 and _resources(world).is_empty(),
		"world reset does not leak carried material or stale stock into the next scene")
	scene.free()


func _test_click_dispatch() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.enable_controls = true
	var player: Node = scene.get_node("PlayerController")
	player.set_mode(PlayerController.Mode.BUILD)
	await physics_frame
	await physics_frame
	var camera: Camera3D = scene.get_node("CameraBase/CameraElevation/Camera3D")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(world.to_global(Vector3(TARGET) + Vector3(0.5, 0.001, 0.5)))
	player._unhandled_input(click)
	player._physics_process(0.0)
	_check(player.is_dragging_build and not world.has_blueprint(TARGET),
		"Build-mode LPM press starts a visible plan without prematurely committing the drag")
	click.pressed = false
	player._unhandled_input(click)
	player._physics_process(0.0)
	world._physics_process(0.0)
	_check(world.has_blueprint(TARGET) and not player.is_dragging_build,
		"Build-mode LPM release on a solid top commits one blueprint in the immediately adjacent empty cell")
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.AIR, "Build-mode LPM places only a ghost and consumes no resource")
	click.position = camera.unproject_position(world.to_global(Vector3(TARGET) + Vector3(0.5, 1.001, 0.5)))
	click.pressed = true
	player._unhandled_input(click)
	player._physics_process(0.0)
	click.pressed = false
	player._unhandled_input(click)
	player._physics_process(0.0)
	world._physics_process(0.0)
	_check(world.has_blueprint(TARGET + Vector3i.UP), "Build-mode LPM can pick an unbuilt ghost top to plan the next layer")
	player.set_mode(PlayerController.Mode.MINE)
	click.position = camera.unproject_position(world.to_global(Vector3(ORE) + Vector3(0.5, 1.001, 0.5)))
	click.pressed = true
	player._unhandled_input(click)
	player._physics_process(0.0)
	click.pressed = false
	player._unhandled_input(click)
	player._physics_process(0.0)
	world._physics_process(0.0)
	var mine_count := 0
	for task: Dictionary in world.get_node("TaskManager").tasks:
		mine_count += 1 if task.type == Tasks.TaskType.MINE and task.target_cell == ORE else 0
	var markers: Array[TaskMarker3D] = world.get_task_markers()
	_check(markers.size() == 1 and markers[0].anchor == ORE and markers[0].volume == Vector3i.ONE
		and mine_count == 0 and world.get_voxel_material(ORE) == Catalog.BlockType.ORE,
		"Mine-mode LPM creates one persistent one-cell quarry flag rather than loose MINE tasks or immediate destruction")
	scene.free()


func _test_two_level_construction() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.move_speed = 12.0
	var step := TARGET + Vector3i.LEFT
	world.place_blueprint(TARGET)
	world.place_blueprint(TARGET + Vector3i.UP)
	world.place_blueprint(step)
	for item in range(3):
		_stock(world, Catalog.BlockType.STONE)
	for frame in range(480):
		_tick(world)
		if worker.state == Worker.State.WORKING:
			break
	_check(worker.state == Worker.State.WORKING and worker.carried_material == Catalog.BlockType.STONE,
		"construction worker reaches its work position carrying the reserved material")
	var first_target: Vector3i = worker.current_task.get("target_cell", Vector3i(-1, -1, -1))
	for frame in range(50):
		_tick(world)
	_check(world.has_blueprint(first_target) and world.get_voxel_material(first_target) == Catalog.BlockType.AIR,
		"construction does not materialize a block during the initial 0.83 seconds of work")
	var upper_started_with_support := false
	for frame in range(1800):
		_tick(world)
		if worker.current_task.get("target_cell", Vector3i(-1, -1, -1)) == TARGET + Vector3i.UP:
			upper_started_with_support = world.get_voxel_material(TARGET) > Catalog.BlockType.AIR
		if world.get_voxel_material(TARGET + Vector3i.UP) != Catalog.BlockType.AIR:
			break
	_check(upper_started_with_support, "upper BUILD is only claimed after lower construction becomes solid")
	_check(world.get_voxel_material(step) == Catalog.BlockType.STONE and world.get_voxel_material(TARGET) == Catalog.BlockType.STONE
		and world.get_voxel_material(TARGET + Vector3i.UP) == Catalog.BlockType.STONE,
		"worker can build a step and use its new navigation surface to finish a second layer")
	_check(world.get_warehouse().total_count() == 0 and _resources(world).is_empty()
		and worker.carried_material == Catalog.BlockType.AIR,
		"three completed stair blocks consume exactly three physical stock items")
	_check(world.get_node("TaskManager").tasks.is_empty()
		and world.get_node("Blueprints").multimesh.instance_count == 0,
		"finishing all layers leaves neither BUILD tasks nor rendered ghost instances")
	scene.free()


func _test_complete_core_loop() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.move_speed = 12.0
	world.place_blueprint(TARGET)
	# Now the small block requires stone; keep the real MINE -> HAUL -> BUILD flow.
	world.voxels[Integrity.index_of(ORE)] = Catalog.BlockType.STONE
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	_check(world.request_mine(ORE), "the autonomous build loop begins with a real player-style quarry flag")
	worker.command_assign_marker(world.get_task_markers()[0])
	var saw_mining := false
	var saw_hauling := false
	var saw_fetching := false
	var saw_building := false
	for frame in range(1200):
		await physics_frame
		_tick(world)
		saw_mining = saw_mining or (worker.state == Worker.State.WORKING and worker.current_task.get("type", -1) == Tasks.TaskType.MINE)
		saw_hauling = saw_hauling or worker.state == Worker.State.HAULING
		saw_fetching = saw_fetching or worker.state == Worker.State.FETCHING_RESOURCE
		saw_building = saw_building or (worker.state == Worker.State.WORKING and worker.current_task.get("type", -1) == Tasks.TaskType.BUILD)
		if world.get_voxel_material(TARGET) != Catalog.BlockType.AIR:
			break
	_check(saw_mining and saw_hauling, "builder obtains its material through autonomous mining and physical hauling")
	_check(saw_fetching and saw_building, "worker fetches stored material and performs timed construction beside its blueprint")
	_check(world.get_voxel_material(ORE) == Catalog.BlockType.AIR and world.get_voxel_material(TARGET) == Catalog.BlockType.STONE,
		"MINE -> HAUL -> BUILD transfers the mined stone into its matching structure")
	_check(not world.has_blueprint(TARGET) and world.get_warehouse().total_count() == 0,
		"completed core loop removes ghost and consumes exactly its one warehouse resource")
	_check(_resources(world).is_empty() and worker.carried_material == Catalog.BlockType.AIR,
		"successful construction leaves no duplicated loose or carried resource")
	_check(worker.state == Worker.State.IDLE and manager.tasks.is_empty() and world.get_task_markers().is_empty(),
		"successful construction completes BUILD ownership and the exhausted quarry flag, returning the worker to idle")
	_check(world.get_node("VoxelPathfinder").is_walkable(TARGET),
		"autonomously built block immediately participates in navigation")
	scene.free()


func _test_boundary_blueprint_picking() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	# A wall at x=0 hides valid ground farther inside the chunk. Its outside
	# face produces x=-1, which must remain distinct from "nothing was hit".
	for y in range(3):
		world.voxels[Integrity.index_of(Vector3i(0, y, 4))] = Catalog.BlockType.STONE
	world._rebuild_static()
	var origin := Vector3(-3.0, 4.0, 4.5)
	var ground_point := Vector3(5.0, 0.0, 4.5)
	var direction := (ground_point - origin).normalized()
	_check(world._trace_build_cell(origin, direction, 200.0) == Vector3i(-1, 2, 4),
		"DDA returns the actual outside neighbor when the ray hits a chunk boundary wall")
	_check(world._trace_build_cell(origin, Vector3.LEFT, 200.0) == Vector3i(-999, -999, -999),
		"a ray which misses all voxels returns the distinct no-hit sentinel")
	_check(world._trace_build_cell(origin, direction, 1.0) == Vector3i(-999, -999, -999),
		"the same wall beyond maximum ray distance is a genuine miss")
	var camera: Camera3D = scene.get_node("CameraBase/CameraElevation/Camera3D")
	scene.get_node("CameraBase").set_process(false)
	camera.global_position = world.to_global(origin)
	camera.look_at(world.to_global(ground_point), Vector3.UP)
	await physics_frame
	await physics_frame
	var screen := camera.unproject_position(world.to_global(ground_point))
	var picked: Vector3i = world._pick_blueprint_cell(screen)
	_check(picked == Vector3i(-1, 2, 4),
		"camera picking preserves boundary obstruction instead of falling back to hidden ground")
	_check(not world.place_blueprint(picked) and not world.has_blueprint(Vector3i(5, 0, 4)),
		"clicking a chunk's outside wall cannot place a project on the ground behind it")
	scene.free()


func _fill_warehouse_space(world: Node) -> void:
	# Pending collapse voxels occupy the whole in-chunk storage shaft without
	# changing the already valid navigation route. Physical rubble also closes
	# the space above the flat plate inside y=0 and the part above the ceiling.
	var bottom: Node = world.spawn_debris(Catalog.BlockType.STONE,
		world.to_global(Vector3(2.5, Catalog.STOCKPILE_HEIGHT + 0.5, 2.5)), false, true)
	bottom.sleeping = true
	for y in range(1, Integrity.SIZE_Y):
		for x in range(1, 4):
			for z in range(1, 4):
				world.pending_voxels[Integrity.index_of(Vector3i(x, y, z))] = Catalog.BlockType.STONE
	var cap: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(2.5, float(Integrity.SIZE_Y) + 0.5, 2.5)), false, true)
	cap.sleeping = true


func _test_warehouse_obstacles_and_capacity() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var warehouse: Node = world.get_warehouse()
	# Two real entries fill the bottom slots. A third entry would extend into
	# y=1, where physical obstacles must reject the one ordered stack position.
	world.deposit_resource(Catalog.BlockType.STONE)
	world.deposit_resource(Catalog.BlockType.STONE)
	var obstacle := Vector3i(2, 1, 2)
	var cube := AABB(Vector3(obstacle), Vector3.ONE)
	var default_drop: Vector3 = world.to_local(warehouse.next_drop_position())
	_check(AABB(default_drop - Vector3.ONE * 0.2, Vector3.ONE * 0.4).intersects(cube),
		"obstacle fixture blocks a slot which the empty warehouse would normally select")
	world.voxels[Integrity.index_of(obstacle)] = Catalog.BlockType.STONE
	var safe_drop: Vector3 = warehouse.next_drop_position()
	_check(not safe_drop.is_finite(),
		"ordered stack rejects its next position occupied by a solid voxel")
	world.voxels[Integrity.index_of(obstacle)] = Catalog.BlockType.AIR
	world.pending_voxels[Integrity.index_of(obstacle)] = Catalog.BlockType.STONE
	safe_drop = warehouse.next_drop_position()
	_check(not safe_drop.is_finite(),
		"ordered stack also rejects pending collapse cubes before they acquire physics bodies")
	world.pending_voxels[Integrity.index_of(obstacle)] = Catalog.BlockType.AIR
	var loose: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(obstacle) + Vector3.ONE * 0.5), false, true)
	safe_drop = warehouse.next_drop_position()
	_check(not safe_drop.is_finite(),
		"full-size loose rubble blocks the next ordered slot without becoming stored stock")
	loose.free()
	_fill_warehouse_space(world)
	_check(not warehouse.next_drop_position().is_finite(),
		"completely occupied bounded warehouse reports failure instead of searching above its stock zone")
	var before := _resources(world).size()
	_check(world.deposit_resource(Catalog.BlockType.GOLD) == null and _resources(world).size() == before,
		"failed delivery returns null and does not spawn an overlapping or out-of-bounds resource")
	scene.free()


func _test_full_warehouse_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.move_speed = 12.0
	var item: Node = world.spawn_debris(Catalog.BlockType.ORE, world.to_global(Vector3(8.5, 1.3, 7.5)))
	item.sleeping = true
	item._physics_process(0.3)
	for frame in range(360):
		_tick(world)
		if worker.state == Worker.State.HAULING:
			break
	_check(worker.state == Worker.State.HAULING and worker.carried_material == Catalog.BlockType.ORE,
		"full-warehouse fixture begins after a real resource was transferred into worker cargo")
	_fill_warehouse_space(world)
	for frame in range(360):
		_tick(world)
		if worker.state == Worker.State.IDLE:
			break
	_check(worker.state == Worker.State.IDLE and worker.carried_material == Catalog.BlockType.AIR,
		"failed warehouse delivery cancels hauling and relinquishes carried inventory")
	var returned: Array[Node] = []
	for body in _resources(world):
		if body.material_id == Catalog.BlockType.ORE:
			returned.append(body)
	_check(returned.size() == 1 and not returned[0].stored and not returned[0].freeze,
		"full warehouse preserves exactly one copper resource by returning it to physical simulation")
	_check(world.get_warehouse().total_count() == 0,
		"a failed delivery cannot increase stored inventory")
	scene.free()
