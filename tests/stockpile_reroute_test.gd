extends SceneTree
## Mid-step occupancy changes must preserve position, speed and cargo.
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const PLATE := Vector3i(8, 5, 8)
const START := Vector3i(7, 4, 8)
const DESTINATION := Vector3i(9, 4, 8)
const DT := 1.0 / 60.0
const SERVICE_DEPOT := PLATE + Vector3i.RIGHT
const BUILD_TARGET := Vector3i(11, 5, 8)
var checks := 0
var failures := 0

func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0 # Keep a normal 1/60 simulation delta, run fixtures faster.
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 6 # Stała geometria testu niezależnie od domyślnej wyspy.
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.threaded_chunk_updates = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_warehouse().set_physics_process(false)
	var worker: Node = world.get_node("WorkerAI")
	worker.set_physics_process(false)
	worker.autonomy_enabled = false
	world._clear_debris() # Return pooled bodies through their actual lifecycle.
	world.place_blueprint(PLATE, Catalog.BlockType.STOCKPILE)
	world.commit_build(PLATE, Catalog.build_material(Catalog.BlockType.STOCKPILE))
	worker.reset_to(START)
	worker.move_speed = 2.0
	worker.set_physics_process(true)
	for _tick in range(30):
		await _step()
		if worker.is_on_floor():
			break
	_check(worker.is_on_floor(), "fixture establishes an actual Jolt floor contact")
	worker.set_physics_process(false)
	return scene

func _run() -> void:
	await _test_mid_step_reverse()
	await _test_occupied_source_escape()
	await _test_wait_for_crossing_actor()
	await _test_plate_shape_queries()
	await _test_haul_service_destination_blocked_mid_step()
	await _test_fetch_service_destination_blocked_mid_step()
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	print("%s: stockpile reroute (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _step() -> int:
	var previous := Engine.get_physics_frames()
	await physics_frame
	await process_frame
	return maxi(1, Engine.get_physics_frames() - previous)


func _enter_plate(world: Node, worker: Node) -> bool:
	# The 15 cm riser now takes real collision-swept ticks. Observe an actual
	# crossing rather than pretending one synthetic 0.25 s tick moved 0.5 m.
	worker.set_physics_process(true)
	for _tick in range(60):
		await _step()
		if not world.is_stockpile_clear(PLATE) and not worker._at_anchor \
				and worker._segment_to == PLATE:
			worker.set_physics_process(false)
			return true
		if not worker.is_moving:
			break
	worker.set_physics_process(false)
	return false

func _test_mid_step_reverse() -> void:
	var scene: Node = await _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.carried_material = Catalog.BlockType.ORE
	_check(worker.move_to(DESTINATION) and worker._segment_to == PLATE, "empty plate is the shortest route")
	_check(await _enter_plate(world, worker), "the capsule physically begins entering the empty plate")
	var before: Vector3 = worker.global_position
	_check(not world.is_stockpile_clear(PLATE), "actor already entering plate prevents HAUL deposit")
	# Simulate an external stored body sliding into the plate, bypassing HAUL's
	# deliberate wait. The graph still needs a safe continuous return route.
	var body: Node = world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	_check(body != null and worker.global_position.is_equal_approx(before), "graph update cannot teleport the worker")
	_check(worker.is_moving and worker._returning_to_anchor and worker.carried_material == Catalog.BlockType.ORE,
		"blocked current segment reverses with the carried material retained")
	var continuous := true
	var avoided := true
	worker.set_physics_process(true)
	for tick in range(240):
		var old: Vector3 = worker.global_position
		var elapsed := await _step()
		continuous = continuous and worker.global_position.distance_to(old) <= worker.move_speed * DT * elapsed + 0.002
		avoided = avoided and worker.current_cell != PLATE
		if not worker.is_moving:
			break
	_check(continuous and avoided, "return and detour obey speed and never anchor on loaded plate")
	_check(worker.current_cell == DESTINATION and worker.carried_material == Catalog.BlockType.ORE,
		"mid-step reroute completes its original destination without losing cargo")
	scene.free()

func _test_occupied_source_escape() -> void:
	var scene: Node = await _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.reset_to(PLATE)
	world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	_check(not world.get_node("VoxelPathfinder").is_walkable(PLATE), "occupied source remains removed from public graph")
	_check(worker.move_to(DESTINATION), "worker may leave its newly occupied source")
	worker.set_physics_process(true)
	for tick in range(120):
		await _step()
		if not worker.is_moving:
			break
	_check(worker.current_cell == DESTINATION, "escape reaches a free support without enabling transit through stock")
	scene.free()

func _test_wait_for_crossing_actor() -> void:
	var scene: Node = await _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	# Use the existing worker as the passing actor; no animation or autonomous
	# task tick can move it while checking the guard.
	worker.reset_to(PLATE)
	_check(not world.is_stockpile_clear(PLATE), "standing capsule blocks a HAUL deposit underneath it")
	worker.reset_to(START)
	_check(world.is_stockpile_clear(PLATE), "neighboring service cell leaves the plate safe for deposit")
	scene.free()

func _test_plate_shape_queries() -> void:
	var scene: Node = await _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_check(world.is_solid_at(Vector3(PLATE) + Vector3(0.5, 0.1, 0.5)), "plate material obstructs physical reach")
	_check(not world.is_solid_at(Vector3(PLATE) + Vector3(0.5, 0.4, 0.5)), "stored resource remains accessible in open plate cell")
	_check(world._trace_build_cell(Vector3(PLATE) + Vector3(-1, 0.4, 0.5), Vector3.RIGHT, 3.0) == world.NO_BUILD_HIT,
		"build ray can pass through open space above the plate")
	_check(world._trace_build_cell(Vector3(PLATE) + Vector3(-1, 0.1, 0.5), Vector3.RIGHT, 3.0) == PLATE + Vector3i.LEFT,
		"plate side intercepts a low build ray")
	scene.free()


func _test_haul_service_destination_blocked_mid_step() -> void:
	var scene: Node = await _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var inventory: Node = world.get_warehouse()
	_check(world.place_blueprint(SERVICE_DEPOT, Catalog.BlockType.STOCKPILE) and world.commit_build(SERVICE_DEPOT, Catalog.build_material(Catalog.BlockType.STOCKPILE)),
		"HAUL fixture builds depot A beside its empty service plate B")
	# A real HAUL has already consumed its source task after pickup. Its state,
	# destination depot and carried material must survive replanning together.
	worker.state = WorkerAI.State.HAULING
	worker.carried_material = Catalog.BlockType.ORE
	worker._warehouse = SERVICE_DEPOT
	var access: Vector3i = worker._warehouse_access()
	_check(access == PLATE and worker.move_to(access) and worker._segment_to == access,
		"HAUL service destination is the empty neighboring plate and current step")
	_check(await _enter_plate(world, worker), "HAUL physically begins its service-plate crossing")
	var before: Vector3 = worker.global_position
	var blocker: Node = world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	_check(blocker != null and worker.global_position.is_equal_approx(before),
		"blocking HAUL's service destination never teleports the worker")
	_check(worker.is_moving and worker._returning_to_anchor and worker.state == WorkerAI.State.HAULING
		and worker.carried_material == Catalog.BlockType.ORE and worker.last_interrupt_reason.is_empty(),
		"HAUL retains its cargo and state while reversing toward a safe planning origin")
	worker.autonomy_enabled = true
	var continuous := true
	var avoided := true
	var interrupted := false
	worker.set_physics_process(true)
	for tick in range(600):
		var old: Vector3 = worker.global_position
		var elapsed := await _step()
		continuous = continuous and worker.global_position.distance_to(old) <= worker.move_speed * DT * elapsed + 0.002
		avoided = avoided and worker.current_cell != PLATE
		interrupted = interrupted or not worker.last_interrupt_reason.is_empty()
		if worker.state == WorkerAI.State.IDLE and worker.carried_material == Catalog.BlockType.AIR:
			break
	_check(continuous and avoided and not interrupted,
		"HAUL returns and chooses another service side without crossing stock or cancelling cargo")
	_check(worker.state == WorkerAI.State.IDLE and worker.carried_material == Catalog.BlockType.AIR
		and SERVICE_DEPOT in inventory.get_occupied_cells() and inventory.total_count() == 2,
		"HAUL delivers its original cargo into depot A despite the occupied service plate B")
	scene.free()


func _test_fetch_service_destination_blocked_mid_step() -> void:
	var scene: Node = await _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var inventory: Node = world.get_warehouse()
	var tasks: Node = world.get_node("TaskManager")
	_check(world.place_blueprint(SERVICE_DEPOT, Catalog.BlockType.STOCKPILE) and world.commit_build(SERVICE_DEPOT, Catalog.build_material(Catalog.BlockType.STOCKPILE)),
		"FETCH fixture builds depot A beside its empty service plate B")
	var reserved: Node = world.deposit_resource(Catalog.build_material(Catalog.BlockType.STONE), SERVICE_DEPOT)
	_check(reserved != null and world.place_blueprint(BUILD_TARGET, Catalog.BlockType.STONE),
		"FETCH starts with a physical resource and a valid construction blueprint")
	if reserved == null:
		scene.free()
		return
	reserved.sleeping = true
	reserved.freeze = true
	var task: Dictionary = tasks.get_next_task(START, worker.get_instance_id())
	_check(not task.is_empty() and task.type == TaskManager.TaskType.BUILD,
		"FETCH owns a real BUILD task and its concrete reserved resource")
	if task.is_empty():
		scene.free()
		return
	worker.current_task = task
	worker.state = WorkerAI.State.FETCHING_RESOURCE
	worker._build_pickup = worker._find_build_pickup(task)
	_check(worker._build_pickup == PLATE and worker.move_to(worker._build_pickup)
		and worker._segment_to == PLATE,
		"FETCH service destination is the empty neighboring plate and current step")
	_check(await _enter_plate(world, worker), "FETCH physically begins its service-plate crossing")
	var before: Vector3 = worker.global_position
	var blocker: Node = world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	_check(blocker != null and worker.global_position.is_equal_approx(before),
		"blocking FETCH's service destination never teleports the builder")
	_check(worker.is_moving and worker._returning_to_anchor and worker.state == WorkerAI.State.FETCHING_RESOURCE
		and tasks.owns_task(task.id, worker.get_instance_id()) and inventory.get_reserved_resource(task.id) == reserved,
		"FETCH keeps its BUILD ownership and original resource reservation while reversing")
	_check(worker._build_pickup != PLATE and worker._build_pickup.x >= 0,
		"FETCH chooses another reachable pickup side from its safe current cell")
	worker.autonomy_enabled = true
	var continuous := true
	var avoided := true
	var interrupted := false
	var carried_original := false
	worker.set_physics_process(true)
	for tick in range(900):
		var old: Vector3 = worker.global_position
		var elapsed := await _step()
		continuous = continuous and worker.global_position.distance_to(old) <= worker.move_speed * DT * elapsed + 0.002
		avoided = avoided and worker.current_cell != PLATE
		interrupted = interrupted or not worker.last_interrupt_reason.is_empty()
		carried_original = carried_original or worker.carried_material == Catalog.build_material(Catalog.BlockType.STONE)
		if world.get_voxel_material(BUILD_TARGET) == Catalog.BlockType.STONE:
			break
	_check(continuous and avoided and not interrupted and carried_original,
		"FETCH preserves continuous movement and retrieves the originally reserved material after detouring")
	_check(world.get_voxel_material(BUILD_TARGET) == Catalog.BlockType.STONE and not world.has_blueprint(BUILD_TARGET)
		and inventory.total_count() == 1 and PLATE in inventory.get_occupied_cells(),
		"BUILD completes with the original reserved resource while the blocking stock remains on plate B")
	scene.free()

