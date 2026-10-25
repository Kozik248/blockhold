extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Crystal lifecycle, population recovery and transactional spawn validation.
## Deterministic clock stepping complements population_physics_test's Jolt loop.

const Worker = preload("res://scripts/ai/worker_ai.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const DT := 1.0 / 60.0
var _checks := 0
var _failures := 0
var _sections := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_initialization_and_reset()
	_test_knight_recovery()
	_test_death_and_countdown_reset()
	_test_world_filter_and_queued_deletion()
	_test_unusable_crystals()
	_test_obstructed_spawn()
	_test_invalid_scene()
	_test_paid_obstruction_and_retry()
	_test_reentrant_cancellation()
	_test_reentrant_completion()
	_test_crystal_destruction()
	_check(_sections == 11, "all crystal sections completed without script errors")
	print("%s: summoning crystal (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)
	return ok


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
	world.get_node("WorkerAI").move_speed = 8.0
	world.get_warehouse().set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	return scene


func _prepare_ritual(world: Node) -> bool:
	var body: Node = world.deposit_resource(Catalog.BlockType.ORE)
	if body == null:
		return false
	body.sleeping = true
	body.freeze = true
	if not world.request_summon():
		return false
	var worker: Node = world.get_node("WorkerAI")
	for _frame in range(1200):
		world._physics_process(DT)
		worker._physics_process(DT)
		if worker.state == Worker.State.WORKING:
			# Finalization itself is under test; time and physical movement have
			# independent job/physics coverage. Preserve the real pickup receipt.
			worker._work_time = 3.0
			return true
	return false


func _loose_ore_count(world: Node) -> int:
	var count := 0
	for body: Node in world.get_node("Debris").get_children():
		if body.material_id == Catalog.BlockType.ORE and not body.picked_up and not body.stored:
			count += 1
	return count


func _test_initialization_and_reset() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	world.position = Vector3(30.0, 7.0, -20.0)
	var spawned: Array[Node] = []
	crystal.worker_spawned.connect(func(worker: Node): spawned.append(worker))
	var worker: Node = crystal.spawn_worker()
	if _check(worker != null, "configured PackedScene creates a worker on a translated world"):
		_check(spawned == [worker], "one public spawn emits one worker_spawned signal")
		_check(worker.get_parent() == world.get_node("Workers"), "new capsule belongs to the world's dynamic Workers container")
		_check(worker._world == world and worker._pathfinder == world.get_node("VoxelPathfinder")
			and worker._tasks == world.get_node("TaskManager") and worker._home_crystal == crystal,
			"spawn assigns world, navigation, task manager and home crystal")
		_check(worker.is_in_group("voxel_workers") and worker.is_alive()
			and worker.role == Worker.Role.CIVILIAN and worker.autonomy_enabled,
			"new worker immediately joins the live autonomous civilian population")
		_check(worker.global_position.is_equal_approx(world.to_global(worker._pathfinder.surface_position(worker.current_cell))),
			"spawn uses voxel surface transformed to global coordinates")
		_check(crystal.can_access_from(worker.current_cell) and crystal.civilian_count() == 2,
			"new capsule occupies a neighboring reachable cell and enters the population count")
		_check(worker._pathfinder.graph_changed.is_connected(worker._on_graph_changed)
			and world.blueprints_changed.is_connected(worker._on_blueprints_changed),
			"newborn receives graph and blueprint interruption signals")
		worker.take_damage(10000)
		_check(crystal.civilian_count() == 1 and world.get_workers(false).size() == 2,
			"dead added worker remains resettable but does not count as a civilian")
	var second: Node = crystal.spawn_worker()
	_check(second != null, "death frees the first worker's spawning space")
	world._generate_demo()
	_check(world.get_workers(false).size() == 1 and world.get_workers()[0] == world.get_node("WorkerAI"),
		"world reset removes both dead and living summoned workers")
	_check(not is_instance_valid(worker) and not is_instance_valid(second), "reset does not retain stale dynamic capsules")
	_check(world.get_node("WorkerAI").role == Worker.Role.CIVILIAN and world.get_node("TaskManager").tasks.is_empty(),
		"reset restores the original civilian and clears the old queue")
	scene.free()
	_sections += 1


func _test_knight_recovery() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var crystal: Node = world.get_home_crystal()
	var rack: Node = world.get_weapon_rack()
	rack.set_active(true)
	_check(RackFixture.supply(world, rack), "knight fixture delivers a physical sword to the rack")
	_check(worker.request_rearm(rack), "last civilian accepts legitimate paid rearming")
	for _frame in range(300):
		worker._physics_process(DT)
		if worker.role == Worker.Role.KNIGHT:
			break
	_check(worker.role == Worker.Role.KNIGHT and crystal.civilian_count() == 0,
		"a live knight does not satisfy the civilian population requirement")
	var messages: Array[String] = []
	var reentrant_ticks: Array[bool] = []
	crystal.status_changed.connect(func(message: String): messages.append(message))
	crystal.worker_spawned.connect(func(_worker: Node):
		reentrant_ticks.append(true)
		crystal._physics_process(20.0))
	crystal._physics_process(14.99)
	_check(world.get_workers().size() == 1 and crystal.emergency_remaining > 0.0,
		"emergency after rearming waits the full fifteen seconds")
	crystal._physics_process(0.02)
	_check(world.get_workers().size() == 2 and crystal.civilian_count() == 1,
		"one free civilian appears after the fifteen-second threshold")
	_check(worker.role == Worker.Role.KNIGHT and rack.charges == 0,
		"emergency preserves the knight and does not invent another sword")
	_check(messages.count("Awaryjne przyzwanie cywila!") == 1 and world.get_warehouse().total_count() == 0,
		"free recovery emits the exact HUD message without spending warehouse ore")
	_check(reentrant_ticks == [true], "worker_spawned callback cannot reenter the emergency clock to duplicate the rescue")
	crystal._physics_process(60.0)
	_check(world.get_workers().size() == 2 and messages.size() == 1,
		"a living civilian prevents repeated free growth")
	scene.free()
	_sections += 1


func _test_death_and_countdown_reset() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	world.get_node("WorkerAI").take_damage(10000)
	crystal._physics_process(10.0)
	_check(crystal.civilian_count() == 0 and is_equal_approx(crystal.emergency_remaining, 5.0),
		"death starts the same fifteen-second emergency countdown")
	var returned: Node = crystal.spawn_worker()
	_check(returned != null, "a civilian can return during the countdown")
	crystal._physics_process(0.1)
	_check(is_equal_approx(crystal.emergency_remaining, 15.0), "returning civilian resets rather than pauses the countdown")
	returned.take_damage(10000)
	crystal._physics_process(5.1)
	_check(world.get_workers().is_empty(), "the previous ten seconds cannot trigger an early second recovery")
	crystal._physics_process(9.8)
	_check(world.get_workers().is_empty(), "second population loss waits its own full interval")
	crystal._physics_process(0.2)
	_check(world.get_workers().size() == 1 and crystal.civilian_count() == 1,
		"second loss recovers after a fresh fifteen seconds")
	scene.free()
	_sections += 1


func _test_world_filter_and_queued_deletion() -> void:
	var first := _fixture()
	var second := _fixture()
	var world: Node = first.get_node("VoxelWorldManager")
	var other_world: Node = second.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	world.get_node("WorkerAI").take_damage(10000)
	_check(crystal.civilian_count() == 0 and other_world.get_home_crystal().civilian_count() == 1,
		"group-wide scan counts civilians only from the same world")
	crystal._physics_process(15.0)
	_check(world.get_workers().size() == 1 and other_world.get_workers().size() == 1,
		"a second world's civilian neither suppresses nor receives this world's rescue")
	var queued: Node = world.get_workers()[0]
	queued.queue_free()
	_check(crystal.civilian_count() == 0 and world.get_workers().is_empty(),
		"queued deletion excludes a capsule immediately, before end-of-frame cleanup")
	crystal._physics_process(15.0)
	_check(crystal.civilian_count() == 1 and world.get_workers().size() == 1,
		"queued-deletion capsule neither blocks the spawn slot nor hides population loss")
	first.free()
	second.free()
	_sections += 1


func _test_unusable_crystals() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	world.get_node("WorkerAI").take_damage(10000)
	crystal.reset_crystal(false)
	crystal._physics_process(30.0)
	_check(crystal.spawn_worker() == null and world.get_workers().is_empty(), "inactive crystal grants neither explicit nor emergency spawn")
	crystal.reset_crystal(true)
	world._resetting_environment = true
	crystal._physics_process(30.0)
	_check(crystal.spawn_worker() == null and world.get_workers().is_empty(), "world reset suppresses both spawn routes")
	world._resetting_environment = false
	_check(is_equal_approx(crystal.emergency_remaining, 15.0), "reset suppression does not bank emergency time")
	crystal.take_damage(10000)
	crystal._physics_process(30.0)
	_check(crystal.spawn_worker() == null and world.get_workers().is_empty(), "destroyed crystal cannot revive the defeated economy")
	_check(crystal.get_node("PickArea").collision_layer == 0, "destroyed crystal no longer receives summon clicks")
	scene.free()
	_sections += 1


func _test_obstructed_spawn() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	world.get_node("WorkerAI").take_damage(10000)
	var blockers: Array[Node] = []
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		var feet: Vector3 = world.get_node("VoxelPathfinder").surface_position(crystal.cell + direction)
		var body: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(feet + Vector3.UP * 0.3))
		body.freeze = true
		blockers.append(body)
	_check(crystal.spawn_worker() == null, "physical debris occupying all four adjacent cells blocks direct spawning")
	crystal._physics_process(15.1)
	_check(world.get_workers().is_empty(), "blocked emergency does not teleport a capsule through debris")
	blockers[0].free()
	crystal._physics_process(0.49)
	_check(world.get_workers().is_empty(), "blocked spawn retries are throttled to half-second intervals")
	crystal._physics_process(0.02)
	_check(crystal.civilian_count() == 1, "emergency retries after space clears without charging another fifteen seconds")
	scene.free()
	_sections += 1


func _test_invalid_scene() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	var invalid := PackedScene.new()
	var plain := Node3D.new()
	_check(invalid.pack(plain) == OK, "fixture creates a valid PackedScene with the wrong root type")
	plain.free()
	crystal.worker_scene = invalid
	_check(crystal.spawn_worker() == null and world.get_workers().size() == 1,
		"non-WorkerAI PackedScene is rejected without a leaked node")
	_check(_prepare_ritual(world), "invalid-scene fixture reaches paid finalization with a real receipt")
	var worker: Node = world.get_node("WorkerAI")
	_check(not crystal.complete_summon(worker) and worker.carried_material == Catalog.BlockType.ORE,
		"invalid spawn scene cannot consume carried ore")
	crystal.worker_scene = null
	_check(crystal.spawn_worker() == null and not crystal.complete_summon(worker), "missing PackedScene fails safely for both public and paid spawn")
	crystal.worker_scene = PackedScene.new()
	_check(crystal.spawn_worker() == null and not crystal.complete_summon(worker), "empty PackedScene fails safely without attempting instantiation")
	_check(world.get_workers().size() == 1 and worker.carried_material == Catalog.BlockType.ORE, "repeated invalid-scene attempts create no units and preserve the input")
	scene.free()
	_sections += 1


func _test_paid_obstruction_and_retry() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	var worker: Node = world.get_node("WorkerAI")
	_check(_prepare_ritual(world), "blocked-ritual fixture reaches crystal with reserved ore")
	var blockers: Array[Node] = []
	for _index in range(3):
		var blocker: Node = crystal.spawn_worker()
		_check(blocker != null, "remaining adjacent slot accepts a separate capsule")
		if blocker != null:
			blockers.append(blocker)
	_check(crystal._spawn_cell() == Vector3i(-1, -1, -1), "summoner plus three neighbors exhaust all safe spawn cells")
	_check(not crystal.complete_summon(worker), "paid ritual cannot finalize into an occupied capsule")
	_check(worker.carried_material == Catalog.BlockType.ORE and world.get_node("TaskManager").resources_ready(worker.current_task.id, worker.get_instance_id(), Catalog.BlockType.ORE),
		"blocked paid spawn preserves the carried ore and its task receipt")
	blockers[0].free()
	_check(crystal.complete_summon(worker), "same ritual can retry after one adjacent capsule leaves")
	_check(worker.carried_material == Catalog.BlockType.AIR and world.get_workers().size() == 4,
		"successful retry spends one ore and fills exactly the freed slot")
	scene.free()
	_sections += 1


func _test_reentrant_cancellation() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	var worker: Node = world.get_node("WorkerAI")
	_check(_prepare_ritual(world), "reentrant-cancellation fixture reaches paid finalization")
	var container := Node3D.new()
	container.name = "Workers"
	world.add_child(container)
	var attempts: Array[bool] = []
	container.child_entered_tree.connect(func(node: Node):
		node.role_changed.connect(func(_role: int):
			attempts.append(crystal.spawn_worker() == null)
			worker.abort_task("test: cancellation during newborn configuration")))
	_check(not crystal.complete_summon(worker), "synchronous cancellation during configure rejects finalization")
	_check(attempts == [true], "recursive spawn during newborn initialization is guarded")
	_check(world.get_workers().size() == 1 and container.get_child_count() == 0,
		"unpaid newborn is removed when configuration cancels its original ritual")
	_check(worker.carried_material == Catalog.BlockType.AIR and _loose_ore_count(world) == 1,
		"cancelled reentrant ritual refunds exactly its one physical ore")
	_check("Cywile: 1" in scene.get_node("HUD/Panel/Text/TaskCounts").text,
		"rollback also refreshes the HUD population after removing the unpaid newborn")
	scene.free()
	_sections += 1


func _test_reentrant_completion() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	var worker: Node = world.get_node("WorkerAI")
	_check(_prepare_ritual(world), "recursive-completion fixture reaches paid finalization")
	var container := Node3D.new()
	container.name = "Workers"
	world.add_child(container)
	var attempts: Array[bool] = []
	container.child_entered_tree.connect(func(node: Node):
		node.role_changed.connect(func(_role: int): attempts.append(crystal.complete_summon(worker))))
	_check(crystal.complete_summon(worker) and attempts == [false], "inner completion is rejected while the outer transaction succeeds")
	_check(world.get_workers().size() == 2 and worker.carried_material == Catalog.BlockType.AIR and _loose_ore_count(world) == 0,
		"recursive completion cannot duplicate population or refund a consumed ore")
	scene.free()
	_sections += 1


func _test_crystal_destruction() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	var spawned: Array[Node] = []
	for _index in range(2):
		spawned.append(crystal.spawn_worker())
	_check(spawned[0] != null and spawned[1] != null, "crystal-destruction fixture includes multiple added civilians")
	world.request_mine(Vector3i(9, 1, 5))
	world.request_mine(Vector3i(10, 1, 5))
	for index in range(spawned.size()):
		var worker: Node = spawned[index]
		# This section explicitly steps AI; disable frame-based polling as in
		# the original-worker fixture. Autonomous coverage lives in population_physics_test.
		worker.set_physics_process(false)
		worker.command_assign_marker(world.get_task_markers()[index])
		worker._physics_process(0.6)
	_check(not spawned[0].current_task.is_empty() and not spawned[1].current_task.is_empty(),
		"new civilians participate in distinct assignments before defeat")
	crystal.take_damage(10000)
	for worker: Node in world.get_workers():
		_check(not worker.autonomy_enabled and worker.current_task.is_empty() and not worker.is_moving,
			"crystal death disables and interrupts every original or summoned worker")
	_check(world.get_node("TaskManager").tasks.is_empty(), "defeat clears the shared queue for the entire population")
	_check(crystal.spawn_worker() == null, "defeated crystal cannot create another worker")
	scene.free()
	_sections += 1
