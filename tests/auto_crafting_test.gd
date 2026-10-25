extends SceneTree
## Real world fixtures cover dependency allocation and physical recipe outputs.
## --headless --path . --script res://tests/auto_crafting_test.gd

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const INVALID := Vector3i(-1, -1, -1)
const STOCKPILE := Vector3i(2, 0, 2)
const STATION := Vector3i(6, 1, 5)
const FORGE := Vector3i(10, 1, 5)
const TARGET := Vector3i(7, 1, 8)
const START := Vector3i(3, 0, 5)
const DT := 1.0 / 60.0

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_missing_prerequisites()
	_test_shared_batch_and_polling()
	_test_pending_raw_budget()
	_test_manual_output_credit()
	_test_transport_credit()
	_test_output_gap_and_reentrancy()
	_test_station_lifecycle()
	_test_claimed_haul_is_not_stolen()
	_test_dependency_bootstrap()
	_test_nested_forge()
	await _test_physical_bootstrap()
	print("%s: auto crafting (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _fixture(with_warehouse: bool = true) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.preset = 3
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	world.get_enemy_spawner().set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	for z in range(1, 15):
		for x in range(1, 15):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.STONE
	if with_warehouse:
		world._register_block(STOCKPILE, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	_sync(world)
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = true
	worker.move_speed = 12.0
	worker.reset_to(START)
	return scene


func _sync(world: Node) -> void:
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


func _station(world: Node, cell := STATION, block_id: Catalog.BlockType = Catalog.BlockType.CHOPPING_BLOCK) -> void:
	world._register_block(cell, block_id, 0, Catalog.BlockType.STONE)
	_sync(world)
	_check(world.is_crafting_station(cell), "fixture installs a built workstation")


func _stored(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = StockpileFixture.deposit(world, material)
	_check(body != null, "fixture deposits an exact physical resource")
	if body != null:
		body.freeze = true
		body.sleeping = true
		body.set_physics_process(false)
		world.get_warehouse().refresh_now()
	return body


func _loose(world: Node, material: Catalog.BlockType, location := Vector3(4.5, 1.25, 5.5), awake: bool = false) -> Node:
	var body: Node = world.spawn_debris(material, world.to_global(location))
	body.freeze = true
	body.sleeping = not awake
	body.set_physics_process(false)
	return body


func _jobs(manager: Node, type: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for task: Dictionary in manager.tasks:
		if task.type == type:
			found.append(task)
	return found


func _job(manager: Node, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id:
			return task
	return {}


func _resources(world: Node, material: Catalog.BlockType) -> Array[Node]:
	var found: Array[Node] = []
	for body: Node in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up and body.material_id == material:
			found.append(body)
	return found


func _poll(manager: Node, rounds: int = 20) -> void:
	for index in range(rounds):
		manager.get_next_task(START, 1000 + (index % 4))


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _run_to_work(world: Node, type: int, settle_deposits: bool = false) -> bool:
	var worker: Node = world.get_node("WorkerAI")
	for frame in range(900):
		_tick(world)
		if settle_deposits:
			# These fixtures advance brain clocks synchronously, without Jolt steps.
			# Only newly deposited stock is settled; recipe results are handled separately.
			for body: Node in world.get_node("Debris").get_children():
				if body.stored and not body.picked_up:
					body.sleeping = true
					body.freeze = true
					body.set_physics_process(false)
		if worker.state == Worker.State.WORKING and worker.current_task.get("type", -1) == type:
			return true
	return false


func _test_missing_prerequisites() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_check(world.place_blueprint(TARGET, Catalog.BlockType.STAIRS), "plank-cost BUILD accepts a blueprint before ingredients exist")
	var build: Dictionary = _jobs(manager, Tasks.TaskType.BUILD)[0]
	_stored(world, Catalog.BlockType.WOOD_LOG)
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty() and build.state == Tasks.TaskState.PENDING,
		"a missing built workstation leaves construction pending without phantom production")
	_check(world.place_blueprint(STATION, Catalog.BlockType.CHOPPING_BLOCK), "an unfinished workstation can be planned")
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(), "a ghost workstation cannot satisfy recipe dependencies")
	world._erase_blueprint(STATION)
	var changed: Array[Vector3i] = [STATION]
	manager.invalidate_build_cells(changed)
	_station(world)
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 1 and build.state == Tasks.TaskState.PENDING,
		"one built station plus a real log implicitly queues one recipe; BUILD still waits")
	scene.free()
	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	manager = world.get_node("TaskManager")
	_station(world)
	world.place_blueprint(TARGET, Catalog.BlockType.STAIRS)
	_stored(world, Catalog.BlockType.STONE)
	_stored(world, Catalog.BlockType.ORE)
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(), "stone and ore cannot substitute the missing raw log")
	_stored(world, Catalog.BlockType.WOOD_LOG)
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 1, "new raw input unlocks a previously pending dependency")
	scene.free()


func _test_shared_batch_and_polling() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	for index in range(3):
		_stored(world, Catalog.BlockType.WOOD_LOG)
	world.place_blueprint(TARGET, Catalog.BlockType.STAIRS)
	world.place_blueprint(TARGET + Vector3i.RIGHT * 3, Catalog.BlockType.STOCKPILE)
	_poll(manager, 120)
	var craft: Array[Dictionary] = _jobs(manager, Tasks.TaskType.CRAFT_PLANKS)
	_check(craft.size() == 1, "four worker identities polling 120 times share a single two-plank output batch")
	_check(_jobs(manager, Tasks.TaskType.BUILD).size() == 2
		and _jobs(manager, Tasks.TaskType.BUILD).all(func(task: Dictionary) -> bool: return task.state == Tasks.TaskState.PENDING),
		"output promises do not prematurely reserve either construction task")
	if craft.size() == 1:
		var id: int = craft[0].id
		var owner: int = craft[0].owner_id
		_check(craft[0].state == Tasks.TaskState.RESERVED and manager.release_task(id, owner),
			"a running automatic recipe can be interrupted and released")
		_poll(manager, 40)
		_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 1 and not _job(manager, id).is_empty(),
			"an interrupted automatic recipe retains its identity rather than duplicating output demand")
	scene.free()
	# Quantities, rather than one recipe per blueprint, determine output demand.
	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	manager = world.get_node("TaskManager")
	_station(world)
	for index in range(4):
		_stored(world, Catalog.BlockType.WOOD_LOG)
	for index in range(5):
		world.place_blueprint(Vector3i(3 + index * 2, 1, 10), Catalog.BlockType.STOCKPILE)
	_poll(manager, 100)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 3,
		"five one-plank construction bills request exactly three two-plank batches")
	scene.free()


func _test_pending_raw_budget() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stored(world, Catalog.BlockType.WOOD_LOG)
	for index in range(3):
		world.place_blueprint(Vector3i(4 + index * 3, 1, 10), Catalog.BlockType.STOCKPILE)
	# Wszyscy widzą popyt, ale nie mogą dojść do stacji. Produkcja pozostaje
	# PENDING, a jej kłoda nadal fizycznie leży w magazynie bez rezerwacji.
	manager._resolve_crafting_dependencies()
	for _round in range(120):
		var excluded: Array[int] = []
		for craft in _jobs(manager, Tasks.TaskType.CRAFT_PLANKS):
			excluded.append(craft.id)
		manager.get_next_task(START, 501, excluded)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 1,
		"one unreserved log cannot fund multiple pending batches when all workers exclude the station")
	_check(world.get_warehouse().available_count(INVALID, Catalog.BlockType.WOOD_LOG) == 1,
		"forecast accounting does not physically reserve or consume the log of a pending recipe")
	_stored(world, Catalog.BlockType.WOOD_LOG)
	manager._resolve_crafting_dependencies()
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 2,
		"a second real log unlocks exactly the remaining third plank's batch")
	var supply: Dictionary = {}
	var plans: Array[Dictionary] = []
	var ancestors: Array[int] = [Catalog.BlockType.WOOD_PLANK]
	_check(not manager._plan_material(Catalog.BlockType.WOOD_PLANK, 1, supply, plans, TARGET, ancestors)
		and plans.is_empty(), "a recipe ancestor guard rejects cyclic dependencies without creating tasks")
	scene.free()


func _test_transport_credit() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	_station(world)
	_stored(world, Catalog.BlockType.WOOD_LOG)
	world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE)
	var plank: Node = StockpileFixture.deposit(world, Catalog.BlockType.WOOD_PLANK)
	plank.set_physics_process(false)
	_check(plank.sleeping and plank.freeze and world.get_warehouse().available_count(INVALID, Catalog.BlockType.WOOD_PLANK) == 1,
		"typed pallet deposit is frozen and immediately available without Jolt settling")
	_poll(manager, 30)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(),
		"a deposited physical plank prevents duplicate automatic production")
	plank.free()
	worker.current_task = {"type": Tasks.TaskType.HAUL}
	worker.carried_material = Catalog.BlockType.WOOD_PLANK
	_poll(manager, 30)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(),
		"a plank carried by a HAUL worker remains credited between physical bodies")
	worker.current_task = {}
	worker.carried_material = Catalog.BlockType.AIR
	scene.free()


func _test_manual_output_credit() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stored(world, Catalog.BlockType.WOOD_LOG)
	_stored(world, Catalog.BlockType.WOOD_LOG)
	var manual_id: int = manager.add_craft_task(STATION)
	world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE)
	world.place_blueprint(TARGET + Vector3i.RIGHT * 3, Catalog.BlockType.STOCKPILE)
	_poll(manager, 40)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 1 and not _job(manager, manual_id).is_empty(),
		"an existing explicit recipe credits both its outputs against implicit construction demand")
	scene.free()


func _test_output_gap_and_reentrancy() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	_station(world)
	for index in range(3):
		_stored(world, Catalog.BlockType.WOOD_LOG)
	world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE)
	world.place_blueprint(TARGET + Vector3i.RIGHT * 3, Catalog.BlockType.STOCKPILE)
	var working := _run_to_work(world, Tasks.TaskType.CRAFT_PLANKS)
	_check(working, "autonomous worker executes an implicit recipe without a manual production click")
	if not working:
		scene.free()
		return
	var id: int = worker.current_task.id
	var reentrant_claims: Array[Dictionary] = []
	var reenter := func() -> void:
		reentrant_claims.append(manager.get_next_task(TARGET, 202))
	manager.tasks_changed.connect(reenter, CONNECT_ONE_SHOT)
	_tick(world, 2.01)
	_check(_job(manager, id).is_empty() and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 2,
		"one automatic recipe completes into exactly two live physical planks")
	_check(not reentrant_claims.is_empty() and _jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(),
		"completion notification cannot request a second recipe before physical output is published")
	var planks := _resources(world, Catalog.BlockType.WOOD_PLANK)
	_check(planks.all(func(body: Node) -> bool: return not body.sleeping and not body.stored),
		"new output promise survives the awake-body interval before HAUL registration")
	_poll(manager, 60)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(),
		"repeated worker polls while both output bodies are awake cannot duplicate production")
	for plank in planks:
		plank.freeze = true
		plank.sleeping = true
		plank.set_physics_process(false)
		manager.add_haul_task(plank)
	var excluded: Array[int] = []
	for haul in _jobs(manager, Tasks.TaskType.HAUL):
		excluded.append(haul.id)
	var first: Dictionary = manager.get_next_task(TARGET, 301, excluded)
	var second: Dictionary = manager.get_next_task(TARGET + Vector3i.RIGHT * 3, 302, excluded)
	_check(first.get("type", -1) == Tasks.TaskType.BUILD and second.get("type", -1) == Tasks.TaskType.BUILD,
		"builders can claim the settled physical outputs directly beside an active warehouse")
	if not first.is_empty() and not second.is_empty():
		_check(manager.get_build_resource(first.id) != manager.get_build_resource(second.id)
			and manager.is_build_resource_loose(first.id) and manager.is_build_resource_loose(second.id),
			"two builders lock distinct output bodies without sharing a receipt")
		_check(manager.take_build_resource(first.id, 301) == Catalog.BlockType.WOOD_PLANK
			and manager.take_build_resource(second.id, 302) == Catalog.BlockType.WOOD_PLANK,
			"both matching planks can be consumed exactly once through their owning receipts")
	_poll(manager, 30)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(),
		"carried construction materials remain credited instead of retriggering their recipe")
	scene.free()


func _test_station_lifecycle() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	var log_body := _stored(world, Catalog.BlockType.WOOD_LOG)
	world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE)
	_poll(manager)
	var craft := _jobs(manager, Tasks.TaskType.CRAFT_PLANKS)
	var old_id: int = craft[0].id if not craft.is_empty() else -1
	world.request_remove_voxel(STATION)
	world._physics_process(0.0)
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty() and _job(manager, old_id).is_empty(),
		"workstation destruction invalidates pending and reserved dependency recipes")
	_check(not log_body.picked_up and world.get_warehouse().available_count(INVALID, Catalog.BlockType.WOOD_LOG) == 1,
		"a destroyed dependency station releases its untouched physical input")
	_check(_jobs(manager, Tasks.TaskType.BUILD).size() == 1,
		"station destruction preserves the original blueprint for a later retry")
	_station(world)
	_poll(manager)
	craft = _jobs(manager, Tasks.TaskType.CRAFT_PLANKS)
	_check(craft.size() == 1 and craft[0].id > old_id,
		"replacement station at the same cell gets a fresh automatic recipe lifecycle")
	manager.clear_tasks()
	_check(manager.tasks.is_empty(), "reset clears dependency recipes and their parent tasks")
	manager.rebuild_workstations()
	manager.add_build_task(TARGET)
	_poll(manager)
	_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).size() == 1,
		"cleared dependency state cannot permanently suppress fresh orders")
	scene.free()


func _test_claimed_haul_is_not_stolen() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE)
	var build_id: int = _jobs(manager, Tasks.TaskType.BUILD)[0].id
	var plank := _loose(world, Catalog.BlockType.WOOD_PLANK)
	var haul_id: int = manager.add_haul_task(plank)
	var exclude_build: Array[int] = [build_id]
	var hauling: Dictionary = manager.get_next_task(Vector3i(4, 0, 5), 401, exclude_build)
	_check(hauling.get("id", -1) == haul_id, "fixture reserves one output for an existing physical HAUL worker")
	_check(manager.get_next_task(TARGET, 402).is_empty() and not plank.picked_up,
		"a direct-output builder cannot steal a body already owned by a hauling worker")
	manager.release_task(haul_id, 401)
	var exclude_haul: Array[int] = [haul_id]
	var builder: Dictionary = manager.get_next_task(TARGET, 402, exclude_haul)
	_check(builder.get("id", -1) == build_id and manager.get_build_resource(build_id) == plank,
		"releasing the HAUL receipt makes the same physical plank safely available for construction")
	scene.free()


func _test_dependency_bootstrap() -> void:
	var scene := _fixture(false)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, Catalog.BlockType.WOOD_LOG)
	world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE)
	var working := _run_to_work(world, Tasks.TaskType.CRAFT_PLANKS)
	_check(working, "first warehouse implicitly requests planks using a real loose log and built station")
	if working:
		_tick(world, 2.01)
		for plank in _resources(world, Catalog.BlockType.WOOD_PLANK):
			plank.freeze = true
			plank.sleeping = true
			plank.set_physics_process(false)
		for frame in range(900):
			_tick(world)
			if world.get_voxel_material(TARGET) == Catalog.BlockType.STOCKPILE:
				break
		_check(world.get_voxel_material(TARGET) == Catalog.BlockType.STOCKPILE and world.get_warehouse().is_active(),
			"civilian builds the first warehouse autonomously after dependency production")
		_check(_resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1 and _resources(world, Catalog.BlockType.WOOD_LOG).is_empty(),
			"one log pays one warehouse and leaves exactly one real unused plank")
		_check(_jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(), "finished bootstrap leaves no redundant implicit production batch")
	scene.free()


func _test_nested_forge() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_station(world, FORGE, Catalog.BlockType.FORGE)
	var rack: Node = world.get_weapon_rack()
	rack.cell = Vector3i(12, 0, 10)
	rack.configure(world)
	rack.set_active(true)
	_stored(world, Catalog.BlockType.ORE)
	_stored(world, Catalog.BlockType.WOOD_LOG)
	var working := _run_to_work(world, Tasks.TaskType.CRAFT_PLANKS)
	_check(working, "empty rack plus forge, ore and log recursively requests a plank prerequisite")
	if working:
		_tick(world, 2.01)
		for plank in _resources(world, Catalog.BlockType.WOOD_PLANK):
			plank.sleeping = true
			plank.freeze = true
			plank.set_physics_process(false)
			manager.add_haul_task(plank)
		var forging := _run_to_work(world, Tasks.TaskType.CRAFT_SWORD, true)
		_check(forging, "forging automatically fetches both ore and the nested physical plank")
		if forging:
			_tick(world, 2.01)
			var swords := _resources(world, Catalog.BlockType.SWORD)
			_check(swords.size() == 1 and _resources(world, Catalog.BlockType.ORE).is_empty()
				and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1,
				"recursive production consumes exactly one ore plus one plank and preserves the second plank")
			for sword in swords:
				sword.freeze = true
				sword.sleeping = true
				sword.set_physics_process(false)
			for frame in range(900):
				_tick(world)
				if rack.charges == 1:
					break
			_check(rack.charges == 1 and _resources(world, Catalog.BlockType.SWORD).is_empty(),
				"automatically forged physical sword is delivered as one rack charge")
			_check(_jobs(manager, Tasks.TaskType.CRAFT_SWORD).is_empty() and _jobs(manager, Tasks.TaskType.CRAFT_PLANKS).is_empty(),
				"fulfilled rack demand leaves no nested production spam")
	scene.free()


func _test_physical_bootstrap() -> void:
	# Czterech rzeczywistych agentów, Jolt, surowce wyłącznie z kopania
	# i drzewa. Ani ręczne CRAFT, ani wymuszone sleep, ani gotowy zapas.
	var scene := _fixture(false)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var crystal: Node = world.get_home_crystal()
	crystal.reset_crystal(true)
	_check(crystal.spawn_initial_workers(4) == 4, "physical economy starts with four configured civilians")
	var ore_cell := Vector3i(4, 1, 6)
	var tree_cell := Vector3i(8, 0, 3)
	var stockpile := Vector3i(10, 1, 10)
	var stairs := Vector3i(12, 1, 10)
	world.voxels[Integrity.index_of(ore_cell)] = Catalog.BlockType.STONE
	world.voxels[Integrity.index_of(tree_cell)] = Catalog.BlockType.DIRT
	_sync(world)
	var tree: Node = world.spawn_tree(tree_cell)
	_check(world.get_node("Debris").get_child_count() == 0 and world.get_warehouse().total_count() == 0,
		"physical economy begins without any loose or stored resource")
	_check(manager.add_mine_task(ore_cell) > 0 and manager.add_chop_task(tree) > 0,
		"only mining and chopping orders supply the economy's natural inputs")
	_check(world.place_blueprint(STATION, Catalog.BlockType.CHOPPING_BLOCK)
		and world.place_blueprint(stockpile, Catalog.BlockType.STOCKPILE)
		and world.place_blueprint(stairs, Catalog.BlockType.STAIRS),
		"player plans the stone workstation, warehouse and stairs before production exists")
	var outputs: Dictionary = {"plank": {}, "log": {}, "stone": {}}
	world.get_node("Debris").child_entered_tree.connect(func(body: Node) -> void:
		if body.stored:
			return
		if body.material_id == Catalog.BlockType.WOOD_PLANK:
			outputs.plank[body.resource_id] = true
		elif body.material_id == Catalog.BlockType.WOOD_LOG:
			outputs.log[body.resource_id] = true
		elif body.material_id == Catalog.BlockType.STONE:
			outputs.stone[body.resource_id] = true)
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	world.set_physics_process(true)
	for worker in world.get_workers():
		worker.move_speed = 8.0
		worker.set_physics_process(true)
	var finished := false
	for _frame in range(14400):
		await physics_frame
		if world.get_voxel_material(stockpile) == Catalog.BlockType.STOCKPILE \
				and world.get_voxel_material(stairs) == Catalog.BlockType.STAIRS \
				and world.get_warehouse().material_count(Catalog.BlockType.WOOD_LOG) == 2 \
				and manager.tasks.is_empty():
			finished = true
			break
	_check(finished, "four civilians finish MINE + CHOP -> station -> auto CRAFT -> warehouse + stairs -> HAUL under Jolt")
	if not finished:
		printerr("PHYSICS QUEUE: ", manager.tasks)
		for worker in world.get_workers():
			printerr("WORKER: ", worker.current_cell, " state=", worker.state, " cargo=", worker.carried_material, " task=", worker.current_task)
	_check(outputs.stone.size() == 1 and outputs.log.size() == 3 and outputs.plank.size() == 2,
		"one mined stone plus three tree logs create exactly one two-plank batch")
	var identities: Dictionary = {}
	for kind: String in outputs:
		for id: int in outputs[kind]: identities[id] = true
	_check(identities.size() == 6, "mining, tree logs and craft outputs retain six distinct resource identities")
	var snapshot: Dictionary = world.serialize()
	var remaining: Array = snapshot.debris
	_check(remaining.size() == 2 and remaining.all(func(item: Dictionary):
		return item.material_id == Catalog.BlockType.WOOD_LOG and item.stored and outputs.log.has(item.resource_id)),
		"only two original stored logs survive; paid stone and both plank identities are consumed")
	_check(snapshot.workers.all(func(item: Dictionary): return item.carried_material == Catalog.BlockType.AIR),
		"finished dependency chain leaves no hidden carried copy")
	_check(world.get_voxel_material(STATION) == Catalog.BlockType.CHOPPING_BLOCK \
		and world.get_warehouse().material_count(Catalog.BlockType.WOOD_LOG) == 2 \
		and _resources(world, Catalog.BlockType.WOOD_PLANK).is_empty(),
		"physical recipe balance leaves two stored logs and consumes both planks in the two buildings")
	scene.free()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
