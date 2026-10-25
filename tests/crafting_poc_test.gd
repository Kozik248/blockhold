extends SceneTree
## Resource conservation, exclusive production and the first-warehouse bootstrap.
## --headless --path . --script res://tests/crafting_poc_test.gd

const I = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const STATION := Vector3i(6, 1, 5)
const STOCKPILE := Vector3i(2, 0, 2)
const START := Vector3i(3, 0, 5)
const DT := 1.0 / 60.0
const STONE: Catalog.BlockType = Catalog.BlockType.STONE
const ORE: Catalog.BlockType = Catalog.BlockType.ORE
const LOG: Catalog.BlockType = Catalog.BlockType.WOOD_LOG
const PLANK: Catalog.BlockType = Catalog.BlockType.WOOD_PLANK
const CHOPPING_BLOCK: Catalog.BlockType = Catalog.BlockType.CHOPPING_BLOCK

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_typed_build_costs()
	_test_exclusive_crafting()
	_test_input_shared_between_stations()
	_test_two_second_conversion()
	_test_completion_guards()
	_test_blocked_output()
	_test_station_loss_before_pickup()
	_test_station_loss_with_cargo()
	_test_path_interrupt()
	_test_panic_interrupt()
	_test_rearm_interrupt()
	_test_abort_and_retry_timer()
	_test_bootstrap()
	await _test_station_collision()
	await _test_production_click()
	await _test_physical_outputs_and_haul()
	if _failures == 0:
		print("PASS: crafting PoC regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: crafting PoC regression suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _fixture(with_warehouse: bool = false) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.preset = 3
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	for z in range(1, 14):
		for x in range(1, 14):
			world.voxels[I.index_of(Vector3i(x, 0, z))] = STONE
	if with_warehouse:
		world._register_block(STOCKPILE, Catalog.BlockType.STOCKPILE, 0, PLANK)
	_sync(world)
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	worker.reset_to(START)
	return scene


func _sync(world: Node) -> void:
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


func _station(world: Node, cell := STATION) -> void:
	world._register_block(cell, CHOPPING_BLOCK, 0, STONE)
	_sync(world)


func _resources(world: Node, material: Catalog.BlockType = Catalog.BlockType.AIR) -> Array[Node]:
	var found: Array[Node] = []
	for body: Node in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up \
				and (material == Catalog.BlockType.AIR or body.material_id == material):
			found.append(body)
	return found


func _loose(world: Node, material: Catalog.BlockType, offset := Vector3(4.5, 1.22, 5.5)) -> Node:
	var body: Node = world.spawn_debris(material, world.to_global(offset))
	body.freeze = true
	body.sleeping = true
	body.set_physics_process(false)
	return body


func _stored(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = StockpileFixture.deposit(world, material)
	if body != null:
		body.freeze = true
		body.sleeping = true
		body.set_physics_process(false)
		world.get_warehouse().refresh_now()
	return body


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _job(manager: Node, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id:
			return task
	return {}


func _run_to_work(world: Node, type: int = Tasks.TaskType.CRAFT_PLANKS) -> bool:
	var worker: Node = world.get_node("WorkerAI")
	for frame in range(600):
		_tick(world)
		if worker.state == Worker.State.WORKING and worker.current_task.get("type", -1) == type:
			return true
	return false


func _test_typed_build_costs() -> void:
	var costs := {Catalog.BlockType.STONE: STONE, Catalog.BlockType.LARGE_BLOCK: STONE, Catalog.BlockType.STOCKPILE: PLANK, Catalog.BlockType.STAIRS: PLANK, Catalog.BlockType.WEAPON_RACK: PLANK, Catalog.BlockType.CHOPPING_BLOCK: STONE}
	for block_id: Catalog.BlockType in costs:
		var scene := _fixture(true)
		var world: Node = scene.get_node("VoxelWorldManager")
		var manager: Node = world.get_node("TaskManager")
		var target := Vector3i(8, 1, 7)
		var required: int = costs[block_id]
		var wrong: int = PLANK if required == STONE else STONE
		var wrong_body := _stored(world, wrong)
		_check(wrong_body != null, "build %d: wrong-material fixture occupies a physical stock slot" % block_id)
		_check(world.place_blueprint(target, block_id), "build %d: valid project can wait for its recipe material" % block_id)
		_check(manager.get_next_task(START, 101).is_empty(),
			"build %d: stock of the wrong material cannot reserve BUILD" % block_id)
		_check(not world.commit_build(target, wrong) and world.has_blueprint(target)
			and world.get_voxel_material(target) == Catalog.BlockType.AIR and not wrong_body.picked_up,
			"build %d: wrong commit material leaves project, stock and terrain intact" % block_id)
		var right_body := _stored(world, required)
		var task: Dictionary = manager.get_next_task(START, 101)
		_check(right_body != null and task.get("type", -1) == Tasks.TaskType.BUILD,
			"build %d: matching physical stock unlocks the project" % block_id)
		if not task.is_empty():
			_check(manager.get_build_resource(task.id) == right_body,
				"build %d: reservation points at the exact matching body" % block_id)
			_check(manager.take_build_resource(task.id, 202) == Catalog.BlockType.AIR and not right_body.picked_up,
				"build %d: other worker cannot consume the reserved material" % block_id)
			_check(manager.take_build_resource(task.id, 101) == required and right_body.picked_up
				and not wrong_body.picked_up, "build %d: owner consumes only its matching material" % block_id)
			_check(world.commit_build(target, required) and world.get_voxel_material(target) == block_id,
				"build %d: exact material creates the intended block" % block_id)
		scene.free()


func _test_exclusive_crafting() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_check(world.is_crafting_station(STATION), "completed chopping block exposes a production station")
	_check(not world.get_node("VoxelPathfinder").is_walkable(STATION), "workers cannot walk on a chopping block")
	_check(not world.request_craft(STATION + Vector3i.RIGHT), "an ordinary empty cell rejects production")
	var first_id: int = manager.add_craft_task(STATION)
	var second_id: int = manager.add_craft_task(STATION)
	_check(first_id >= 0 and second_id > first_id, "each production command creates a separate batch")
	_check(manager.get_next_task(START, 101).is_empty(), "crafting waits when there is no log to reserve")
	var stone := _loose(world, STONE)
	var ore := _loose(world, ORE, Vector3(4.7, 1.22, 5.5))
	_check(manager.get_next_task(START, 101).is_empty(), "stone and ore cannot substitute for the log recipe")
	var log_a := _loose(world, LOG, Vector3(4.2, 1.22, 5.5))
	var log_b := _loose(world, LOG, Vector3(4.4, 1.22, 5.7))
	var task: Dictionary = manager.get_next_task(START, 101)
	_check(task.get("id", -1) == first_id and manager.get_build_resource(first_id) in [log_a, log_b],
		"bootstrap crafting reserves an available real log")
	_check(manager.get_next_task(START, 202).is_empty(), "one station cannot reserve two production batches simultaneously")
	_check(not manager.release_task(first_id, 202), "another worker cannot release the active station")
	_check(manager.take_build_resource(first_id, 202) == Catalog.BlockType.AIR, "another worker cannot steal the station's input")
	_check(manager.release_task(first_id, 101), "owner can release both station and input")
	task = manager.get_next_task(START, 202)
	_check(task.get("id", -1) == first_id and manager.owns_task(first_id, 202), "released batch can be retried by another worker")
	_check(not stone.picked_up and not ore.picked_up, "irrelevant resources remain untouched during reservation")
	manager.release_task(first_id, 202)
	# Settled loose inputs remain useful even with an active warehouse.
	world._register_block(STOCKPILE, Catalog.BlockType.STOCKPILE, 0, PLANK)
	_sync(world)
	task = manager.get_next_task(START, 101)
	_check(task.get("id", -1) == first_id and manager.is_build_resource_loose(first_id)
		and manager.get_build_resource(first_id) in [log_a, log_b],
		"active warehouse allows a direct settled log reservation for plank production")
	_check(manager.release_task(first_id, 101), "direct log reservation releases both station and physical input")
	var stored_log := _stored(world, LOG)
	task = manager.get_next_task(START, 101)
	_check(stored_log != null and task.get("id", -1) == first_id
		and manager.get_build_resource(first_id) == stored_log,
		"ordinary crafting reserves its exact stored log")
	scene.free()


func _test_two_second_conversion() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	var working := _run_to_work(world)
	_check(working and worker.carried_material == LOG, "worker fetches one log before working at the station")
	if not working:
		scene.free()
		return
	var offset: Vector3i = worker.current_cell - STATION
	_check(absi(offset.x) + absi(offset.z) == 1 and worker.current_cell != STATION,
		"crafting is performed from an adjacent reachable support cell")
	_tick(world, 1.9)
	_check(_resources(world, PLANK).is_empty() and worker.carried_material == LOG,
		"less than two seconds cannot convert the carried log")
	_tick(world, 0.11)
	_check(_resources(world, PLANK).size() == 2 and _resources(world, LOG).is_empty(),
		"one completed recipe converts exactly one log into exactly two physical planks")
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.state == Worker.State.IDLE
		and _job(manager, id).is_empty(), "completion clears cargo, consumes the task and returns the worker to IDLE")
	_check(not world.complete_craft(STATION, worker, id) and _resources(world, PLANK).size() == 2,
		"reentrant completion cannot mint a second pair of planks")
	var awake := true
	for plank in _resources(world, PLANK):
		awake = awake and plank is RigidBody3D and not plank.sleeping and not plank.stored \
			and not plank.freeze and plank.collision_layer != 0
	_check(awake, "crafting output starts as real loose physics bodies")
	scene.free()


func _test_input_shared_between_stations() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var second_station := Vector3i(10, 1, 8)
	_station(world)
	_station(world, second_station)
	var log_body := _loose(world, LOG)
	var first_id: int = manager.add_craft_task(STATION)
	var second_id: int = manager.add_craft_task(second_station)
	var first: Dictionary = manager.get_next_task(START, 101)
	_check(first.get("id", -1) == first_id and manager.get_build_resource(first_id) == log_body,
		"first station reserves the only available log")
	_check(manager.get_next_task(second_station + Vector3i.DOWN, 202).is_empty(),
		"a second station cannot reserve an input already promised to the first")
	manager.release_task(first_id, 101)
	var second: Dictionary = manager.get_next_task(second_station + Vector3i.DOWN, 202)
	_check(second.get("id", -1) == second_id and manager.get_build_resource(second_id) == log_body,
		"releasing a station makes its exact input available to another station")
	_check(_resources(world, LOG).size() == 1 and not log_body.picked_up,
		"cross-station reservations never duplicate or prematurely consume input")
	scene.free()


func _test_blocked_output() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	_check(_run_to_work(world), "blocked-output fixture starts with a valid carried log")
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		var support := STATION + direction + Vector3i.DOWN
		_loose(world, STONE, world.get_node("VoxelPathfinder").surface_position(support) + Vector3.UP * 0.25)
	_check(world._craft_output_positions(STATION).is_empty(),
		"physical resources can occupy every safe production output slot")
	_tick(world, 2.01)
	_check(_resources(world, PLANK).is_empty() and _resources(world, LOG).size() == 1,
		"blocked output creates neither partial results nor loss of the original log")
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.state == Worker.State.IDLE
		and _job(manager, id).get("state", -1) == Tasks.TaskState.PENDING,
		"blocked production safely drops its input and releases the station for retry")
	scene.free()


func _test_station_loss_before_pickup() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	var log_body := _loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	var task: Dictionary = manager.get_next_task(START, 101)
	_check(task.get("id", -1) == id, "station-loss fixture reserves a production input")
	world.request_remove_voxel(STATION)
	world._physics_process(DT)
	_check(not world.is_crafting_station(STATION) and _job(manager, id).is_empty(),
		"destroying the station invalidates unstarted production")
	_check(not log_body.picked_up and _resources(world, LOG).size() == 1
		and _resources(world, PLANK).is_empty(), "station loss before pickup preserves the log and produces no planks")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.AIR, "stale production ownership cannot withdraw after station destruction")
	scene.free()


func _test_completion_guards() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	_check(_run_to_work(world), "completion-guard fixture arrives with its reserved log")
	_check(not world.complete_craft(STATION, worker, id),
		"direct completion cannot bypass the two-second work requirement")
	# Isolate all following ownership/material guards from the timer guard.
	worker._work_time = 2.0
	_check(not world.complete_craft(STATION + Vector3i.RIGHT, worker, id),
		"production cannot redirect a reserved recipe to a different cell")
	_check(not world.complete_craft(STATION, worker, id + 10000),
		"invented task ID cannot complete a recipe")
	var impostor := Node3D.new()
	root.add_child(impostor)
	_check(not world.complete_craft(STATION, impostor, id),
		"a different scene actor cannot impersonate the input owner")
	impostor.free()
	worker.carried_material = ORE
	_check(not world.complete_craft(STATION, worker, id),
		"a carried ore chunk cannot be transmuted into wooden planks")
	worker.carried_material = LOG
	_check(_resources(world, PLANK).is_empty() and worker.carried_material == LOG
		and manager.owns_task(id, worker.get_instance_id()),
		"rejected completion attempts preserve the exact pending recipe and cargo")
	_check(world.complete_craft(STATION, worker, id) and _resources(world, PLANK).size() == 2,
		"the unchanged rightful owner can still complete after rejected impostor attempts")
	scene.free()


func _test_station_loss_with_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	_station(world)
	_loose(world, LOG)
	manager.add_craft_task(STATION)
	_check(_run_to_work(world), "station-loss fixture reaches timed production with a log")
	_tick(world, 0.7)
	world.request_remove_voxel(STATION)
	_tick(world)
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.current_task.is_empty(),
		"station destruction interrupts the active carrier")
	_check(_resources(world, LOG).size() == 1 and _resources(world, PLANK).is_empty(),
		"interrupted production returns exactly its one log without partial output")
	_tick(world, 2.5)
	_check(_resources(world, PLANK).is_empty(), "old production timer cannot finish after station destruction")
	scene.free()


func _test_path_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	_station(world, Vector3i(11, 1, 5))
	_loose(world, LOG)
	var id: int = manager.add_craft_task(Vector3i(11, 1, 5))
	for frame in range(300):
		_tick(world)
		if worker.carried_material == LOG and worker.is_moving:
			break
	_check(worker.carried_material == LOG and worker.is_moving,
		"path-interrupt fixture is carrying a reserved log toward production")
	if worker.carried_material == LOG and worker.is_moving:
		world.request_remove_voxel(worker._segment_to)
		_tick(world)
		_check(worker.carried_material == Catalog.BlockType.AIR and not worker.is_moving,
			"destroying the next support cancels transport and releases cargo")
		_check(_resources(world, LOG).size() == 1 and _resources(world, PLANK).is_empty(),
			"broken route conserves one log and creates no product")
		var task := _job(manager, id)
		_check(task.is_empty() or task.state == Tasks.TaskState.PENDING,
			"broken route cannot keep the station reserved by the interrupted worker")
	scene.free()


func _test_rearm_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var rack: Node = world.get_weapon_rack()
	rack.cell = Vector3i(3, 0, 8)
	rack.configure(world)
	rack.set_active(true)
	_check(RackFixture.supply(world, rack), "craft interruption fixture supplies one real sword")
	_station(world)
	_loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	_check(_run_to_work(world), "rearm fixture begins production")
	_tick(world, 1.1)
	_check(worker.request_rearm(rack), "class change can interrupt partially completed production")
	_check(worker.carried_material == Catalog.BlockType.AIR and _resources(world, LOG).size() == 1
		and _resources(world, PLANK).is_empty(), "rearming drops the log and discards partial progress")
	_check(_job(manager, id).get("state", -1) == Tasks.TaskState.PENDING,
		"class change returns production to the global pending queue")
	for frame in range(300):
		_tick(world)
	_check(worker.role == Worker.Role.KNIGHT and _resources(world, PLANK).is_empty(),
		"knight never resumes the discarded civilian production timer")
	scene.free()


func _test_panic_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	_check(_run_to_work(world), "panic fixture starts timed crafting")
	_tick(world, 0.9)
	var crystal: Node = world.get_home_crystal()
	crystal.cell = Vector3i(11, 0, 11)
	crystal.reset_crystal(true)
	world.get_enemy_spawner().spawn_cell = worker.current_cell + Vector3i.FORWARD
	var enemy: Node = world.get_enemy_spawner().spawn_enemy()
	_check(enemy != null, "panic fixture creates a nearby real enemy")
	if enemy != null:
		enemy.set_physics_process(false)
		worker._scan_threats(0.6)
		_check(worker.state == Worker.State.FLEEING and worker.carried_material == Catalog.BlockType.AIR,
			"nearby enemy interrupts production and drops the held input")
		_check(_resources(world, LOG).size() == 1 and _resources(world, PLANK).is_empty()
			and _job(manager, id).get("state", -1) == Tasks.TaskState.PENDING,
			"panic releases the station while preserving exactly its unprocessed log")
		_tick(world, 2.1)
		_check(_resources(world, PLANK).is_empty(), "crafting timer cannot complete while the civilian flees")
		enemy.despawn()
		worker._tick_flee(DT)
		_check(worker.state == Worker.State.IDLE, "civilian returns to ordinary work when the threat disappears")
	scene.free()


func _test_abort_and_retry_timer() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, LOG)
	var id: int = manager.add_craft_task(STATION)
	_check(_run_to_work(world), "retry fixture begins production")
	_tick(world, 1.1)
	var earned: float = worker._work_time
	worker.abort_task("Test interrupted production")
	_check(_resources(world, LOG).size() == 1 and _resources(world, PLANK).is_empty()
		and _job(manager, id).get("state", -1) == Tasks.TaskState.PENDING,
		"explicit interrupt releases station and log with no partial planks")
	_check(is_equal_approx(float(_job(manager, id).get("work_seconds", -1.0)), earned),
		"persistent production intent retains actually earned work after interrupt")
	for log_body in _resources(world, LOG):
		log_body.freeze = true
		log_body.sleeping = true
		log_body.set_physics_process(false)
	_check(_run_to_work(world), "interrupted production can fetch its dropped log and retry")
	_check(is_equal_approx(float(worker._work_time), earned), "retry restores the same intent's partial work after fetching conserved input")
	_tick(world, maxf(0.0, 2.0 - earned - 0.01))
	_check(_resources(world, PLANK).is_empty() and worker.carried_material == LOG,
		"retry produces nothing before the remaining earned-work deadline")
	_tick(world, 0.02)
	_check(_resources(world, PLANK).size() == 2 and _resources(world, LOG).is_empty(),
		"retried production completes once with the same conserved input")
	scene.free()


func _test_bootstrap() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	_check(not world.get_warehouse().is_active(), "bootstrap begins with no active warehouse")
	_loose(world, STONE)
	_check(world.place_blueprint(STATION, CHOPPING_BLOCK), "one loose stone can start the chopping-block project")
	for frame in range(600):
		_tick(world)
		if world.is_crafting_station(STATION):
			break
	_check(world.is_crafting_station(STATION) and _resources(world, STONE).is_empty(),
		"worker builds the first station from loose stone without a warehouse")
	var tree_cell := Vector3i(9, 0, 5)
	world.voxels[I.index_of(tree_cell)] = Catalog.BlockType.DIRT
	_sync(world)
	var tree: Node = world.spawn_tree(tree_cell)
	_check(tree != null and manager.add_chop_task(tree) >= 0, "bootstrap can order fresh wood from a surface tree")
	for frame in range(600):
		_tick(world)
		if _resources(world, LOG).size() == 3:
			break
	_check(_resources(world, LOG).size() == 3, "autonomous chopping supplies exactly three bootstrap logs")
	for body in _resources(world, LOG):
		body.freeze = true
		body.sleeping = true
		body.set_physics_process(false)
	var craft_id: int = manager.add_craft_task(STATION)
	_check(craft_id >= 0 and _run_to_work(world), "without stockpile the worker can carry a loose log to production")
	_tick(world, 2.01)
	_check(_resources(world, LOG).size() == 2 and _resources(world, PLANK).size() == 2,
		"bootstrap recipe conserves the other two logs and creates two planks")
	for body in _resources(world, PLANK):
		body.freeze = true
		body.sleeping = true
		body.set_physics_process(false)
	var first_stockpile := Vector3i(4, 1, 7)
	_check(world.place_blueprint(first_stockpile, Catalog.BlockType.STOCKPILE), "first stockpile project can be planned before storage exists")
	for frame in range(600):
		_tick(world)
		if world.get_warehouse().is_active():
			break
	_check(world.get_voxel_material(first_stockpile) == Catalog.BlockType.STOCKPILE and world.get_warehouse().is_active(),
		"worker closes the bootstrap by building a physical stockpile from one plank")
	_check(_resources(world, PLANK).size() == 1 and worker.carried_material == Catalog.BlockType.AIR,
		"first warehouse consumes exactly one plank and preserves the second")
	scene.free()


func _test_station_collision() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_station(world)
	await physics_frame
	await physics_frame
	# The axe/stump decoration leaves this corner visually empty. The entire
	# cell is nevertheless a physical obstacle, matching navigation and reach.
	var point := Vector3(STATION) + Vector3(0.03, 0.98, 0.03)
	var query := PhysicsRayQueryParameters3D.create(
		world.to_global(point + Vector3.UP), world.to_global(point + Vector3.DOWN), 2)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, float(STATION.y + 1)),
		"real Jolt collider reserves the full one-block workstation, including decorative gaps")
	_check(world.is_solid_at(point), "reach tests agree with the workstation's physical volume")
	var nav: Node = world.get_node("VoxelPathfinder")
	_check(not nav.is_walkable(STATION) and not nav._siege_support_available(STATION),
		"neither civilian nor siege agents may stand on top of the workstation")
	world.request_remove_voxel(STATION)
	world._physics_process(DT)
	_check(nav.is_walkable(STATION + Vector3i.DOWN), "removing the station restores the underlying walking surface")
	scene.free()


func _test_production_click() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_station(world)
	var rig: Node = scene.get_node("CameraBase")
	rig.set_view(Vector3(6.5, 1.0, 5.5), 35.0, -55.0, 16.0, true)
	await physics_frame
	await physics_frame
	var camera: Camera3D = scene.get_node("CameraBase/CameraElevation/Camera3D")
	var screen := camera.unproject_position(world.to_global(Vector3(STATION) + Vector3(0.5, 0.8, 0.5)))
	var player: Node = scene.get_node("PlayerController")
	world.enable_controls = true
	player.set_mode(PlayerController.Mode.CRAFT)
	var before: int = world.get_node("TaskManager").tasks.size()
	# Production is dispatched through the public input path, not a direct task call.
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = screen
	event.pressed = true
	player._unhandled_input(event)
	world._unhandled_input(event)
	player._physics_process(DT)
	world._physics_process(DT)
	var tasks: Array = world.get_node("TaskManager").tasks
	_check(tasks.size() == before + 1 and tasks.back().get("type", -1) == Tasks.TaskType.CRAFT_PLANKS,
		"production click on a real station queues one CRAFT batch")
	scene.free()


func _test_physical_outputs_and_haul() -> void:
	var scene := _fixture(true)
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stored(world, LOG)
	manager.add_craft_task(STATION)
	_check(_run_to_work(world), "physical fixture fetches a stored log for its recipe")
	_tick(world, 2.01)
	_check(_resources(world, PLANK).size() == 2, "physical fixture starts with two live outputs")
	# Let Jolt settle both bodies and let the usual debounce register HAUL.
	var registered := false
	for frame in range(420):
		await physics_frame
		var count := 0
		for task: Dictionary in manager.tasks:
			if task.type == Tasks.TaskType.HAUL:
				var body: Node = manager.get_resource(task)
				if body != null and body.material_id == PLANK:
					count += 1
		if count == 2:
			registered = true
			break
	_check(registered, "both planks settle under Jolt and independently register real HAUL work")
	worker.set_physics_process(true)
	world.set_physics_process(true)
	var stored_both := false
	for frame in range(900):
		await physics_frame
		if world.get_warehouse().material_count(PLANK) == 2:
			stored_both = true
			break
	_check(stored_both, "civilian hauls both physical planks into the stockpile with type preserved")
	_check(_resources(world, PLANK).size() == 2 and _resources(world, LOG).is_empty(),
		"physics and hauling preserve total recipe output without duplicate input")
	scene.free()
