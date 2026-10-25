extends SceneTree
## Real worker routes, two-delivery ownership, interruption and finite equipment.
## --headless --path . --script res://tests/forge_worker_test.gd

const I = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const FORGE := Vector3i(9, 1, 5)
const PLATE := Vector3i(2, 0, 2)
const START := Vector3i(3, 0, 5)
const DT := 1.0 / 60.0
const STONE: Catalog.BlockType = Catalog.BlockType.STONE
const ORE: Catalog.BlockType = Catalog.BlockType.ORE

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_two_stone_build()
	_test_two_courier_trips()
	_test_interrupt_after_delivery()
	_test_interrupt_before_second_pickup()
	_test_interrupt_while_carrying_second()
	_test_destroy_station()
	_test_empty_rack_preserves_work()
	_test_supply_and_equipment_race()
	await _test_equipment_reservation_interrupt()
	_test_built_rack_supply()
	if _failures == 0:
		print("PASS: forge worker integration suite (%d checks)." % _checks)
	else:
		printerr("FAIL: forge worker integration suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _fixture() -> Node:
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
	world._register_block(PLATE, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	_sync(world)
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	worker.reset_to(START)
	return scene


func _sync(world: Node) -> void:
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


func _forge(world: Node) -> void:
	world._register_block(FORGE, Catalog.BlockType.FORGE, 0, STONE)
	_sync(world)


func _resources(world: Node, material: Catalog.BlockType) -> Array[Node]:
	var result: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up and body.material_id == material:
			result.append(body)
	return result


func _stored(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = StockpileFixture.deposit(world, material)
	_check(body != null, "fixture has room for a physical stored ingredient")
	if body != null:
		body.freeze = true
		body.sleeping = true
		body.set_physics_process(false)
		world.get_warehouse().refresh_now()
	return body


func _loose(world: Node, material: Catalog.BlockType, position := Vector3(4.5, 1.22, 5.5)) -> Node:
	var body: Node = world.spawn_debris(material, world.to_global(position))
	body.freeze = true
	body.sleeping = true
	body.set_physics_process(false)
	return body


func _tick(world: Node, delta := DT) -> void:
	world._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _until(world: Node, predicate: Callable, frames := 1200) -> bool:
	for frame in range(frames):
		_tick(world)
		if predicate.call():
			return true
	return false


func _working(worker: Node, type: int) -> bool:
	return worker.state == Worker.State.WORKING and worker.current_task.get("type", -1) == type


func _test_two_stone_build() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	_stored(world, STONE)
	_stored(world, STONE)
	_check(world.place_blueprint(FORGE, Catalog.BlockType.FORGE), "forge blueprint accepts its two-stone recipe")
	var first_delivery := _until(world, func(): return worker.current_task.get("delivered", []).size() == 1)
	_check(first_delivery and world.has_blueprint(FORGE) and world.get_voxel_material(FORGE) == Catalog.BlockType.AIR,
		"first stone is physically delivered without prematurely building the forge")
	_check(worker.state == Worker.State.FETCHING_RESOURCE and worker.carried_material == Catalog.BlockType.AIR
		and _resources(world, STONE).size() == 1,
		"worker leaves the first stone at the project and makes a second pickup trip")
	_check(_until(world, func(): return world.get_voxel_material(FORGE) == Catalog.BlockType.FORGE),
		"worker completes the forge after delivering both separate stones")
	_check(_resources(world, STONE).is_empty() and worker.carried_material == Catalog.BlockType.AIR
		and worker.current_task.is_empty(), "successful multi-input building consumes exactly two stones")
	scene.free()


func _test_two_courier_trips() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_forge(world)
	var ore := _stored(world, ORE)
	var plank := _stored(world, Catalog.BlockType.WOOD_PLANK)
	var task_id: int = manager.add_craft_task(FORGE)
	_check(task_id >= 0, "completed forge accepts a sword production order")
	_check(_until(world, func(): return worker.carried_material == ORE),
		"first pickup takes exactly the reserved ore")
	_check(is_instance_valid(ore) and is_instance_valid(plank) and ore.picked_up
		and not plank.picked_up and worker.current_cell.x < FORGE.x - 3,
		"the first physical withdrawal happens at the distant warehouse")
	_check(_until(world, func(): return worker.current_task.get("delivered", []).size() == 1),
		"ore reaches the forge before the plank can be fetched")
	_check(worker.current_cell.x >= FORGE.x - 1 and worker.state == Worker.State.FETCHING_RESOURCE
		and worker.carried_material == Catalog.BlockType.AIR and is_instance_valid(plank) and not plank.picked_up,
		"ore delivery starts a genuine empty-handed return trip")
	_check(_until(world, func(): return worker.carried_material == Catalog.BlockType.WOOD_PLANK),
		"second pickup retrieves the reserved plank")
	_check(worker.current_cell.x < FORGE.x - 3 and is_instance_valid(plank) and plank.picked_up,
		"the plank is fetched at storage, not teleported into the forge")
	_check(_until(world, func(): return _working(worker, Tasks.TaskType.CRAFT_SWORD)),
		"two completed deliveries unlock forging")
	_check(worker.current_task.get("delivered", []) == [ORE, Catalog.BlockType.WOOD_PLANK]
		and worker.carried_material == Catalog.BlockType.AIR and worker.current_cell.x >= FORGE.x - 1,
		"working starts next to the forge with both owned inputs deposited")
	_tick(world, 1.9)
	_check(_resources(world, Catalog.BlockType.SWORD).is_empty(), "forging requires the full two seconds")
	_tick(world, 0.11)
	_check(_resources(world, Catalog.BlockType.SWORD).size() == 1
		and _resources(world, ORE).is_empty() and _resources(world, Catalog.BlockType.WOOD_PLANK).is_empty(),
		"one recipe creates exactly one sword and consumes both ingredients")
	_check(worker.state == Worker.State.IDLE and worker.current_task.is_empty(),
		"successful forging returns the civilian to IDLE")
	_check(not world.complete_craft(FORGE, worker, task_id) and _resources(world, Catalog.BlockType.SWORD).size() == 1,
		"a stale completion cannot duplicate the sword")
	scene.free()


func _test_interrupt_after_delivery() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	_forge(world)
	_stored(world, ORE)
	var plank := _stored(world, Catalog.BlockType.WOOD_PLANK)
	world.request_craft(FORGE)
	_check(_until(world, func(): return worker.current_task.get("delivered", []).size() == 1),
		"interruption fixture delivers ore first")
	worker.abort_task("Test interrupt after first delivery")
	_check(_resources(world, ORE).size() == 1 and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1
		and not plank.picked_up and plank.stored, "aborting refunds delivered ore while preserving the uncollected plank")
	_check(world.get_warehouse().available_count(Vector3i(-1, -1, -1), Catalog.BlockType.WOOD_PLANK) == 1,
		"interruption releases the uncollected ingredient's reservation")
	worker.abort_task("Repeated interruption")
	_check(_resources(world, ORE).size() == 1 and _resources(world, Catalog.BlockType.SWORD).is_empty(),
		"repeated cancellation cannot duplicate the deposited ingredient")
	scene.free()


func _test_interrupt_while_carrying_second() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	_forge(world)
	_stored(world, ORE)
	_stored(world, Catalog.BlockType.WOOD_PLANK)
	world.request_craft(FORGE)
	_check(_until(world, func(): return worker.carried_material == Catalog.BlockType.WOOD_PLANK and worker.is_moving),
		"bridge-loss fixture carries the second ingredient toward the forge")
	if worker.carried_material == Catalog.BlockType.WOOD_PLANK and worker.is_moving:
		world.request_remove_voxel(worker._segment_to)
		_tick(world)
		_check(worker.carried_material == Catalog.BlockType.AIR and not worker.is_moving and worker.current_task.is_empty(),
			"removing the next support interrupts the second transport")
		_check(_resources(world, ORE).size() == 1 and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1
			and _resources(world, Catalog.BlockType.SWORD).is_empty(),
			"bridge loss returns the stationed ore and drops the carried plank exactly once")
	scene.free()


func _test_interrupt_before_second_pickup() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	_forge(world)
	_stored(world, ORE)
	var plank := _stored(world, Catalog.BlockType.WOOD_PLANK)
	var task_id: int = manager.add_craft_task(FORGE)
	_check(_until(world, func(): return worker.current_task.get("delivered", []).size() == 1 \
		and worker.state == Worker.State.FETCHING_RESOURCE and worker.is_moving),
		"return-trip fixture deposits ore and leaves for the second ingredient")
	if worker.current_task.get("delivered", []).size() == 1 and worker.is_moving:
		world.request_remove_voxel(worker._segment_to)
		_tick(world)
		_check(worker.carried_material == Catalog.BlockType.AIR and worker.current_task.is_empty() and not worker.is_moving,
			"support loss interrupts the empty-handed return trip before second pickup")
		_check(_resources(world, ORE).size() == 1 and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1
			and not plank.picked_up and plank.stored,
			"return-trip interruption refunds only the delivered ore and leaves the plank stored")
		_check(world.get_warehouse().available_count(Vector3i(-1, -1, -1), Catalog.BlockType.WOOD_PLANK) == 1,
			"return-trip interruption releases the reserved uncollected plank")
		_check(not manager.owns_task(task_id, worker.get_instance_id())
			and _resources(world, Catalog.BlockType.SWORD).is_empty(),
			"the interrupted job loses its owner and produces no sword")
		worker.abort_task("Repeated graph interruption")
		_check(_resources(world, ORE).size() == 1 and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1,
			"repeating the interrupt cannot duplicate either recipe ingredient")
	scene.free()


func _test_destroy_station() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	_forge(world)
	_stored(world, ORE)
	_stored(world, Catalog.BlockType.WOOD_PLANK)
	world.request_craft(FORGE)
	_check(_until(world, func(): return _working(worker, Tasks.TaskType.CRAFT_SWORD)),
		"station-loss fixture has delivered both ingredients")
	_tick(world, 0.8)
	world.request_remove_voxel(FORGE)
	_tick(world)
	_check(worker.current_task.is_empty() and _resources(world, ORE).size() == 1
		and _resources(world, Catalog.BlockType.WOOD_PLANK).size() == 1,
		"destroying a working forge refunds both delivered ingredients")
	_tick(world, 2.5)
	_check(_resources(world, Catalog.BlockType.SWORD).is_empty(), "destroyed forge cannot finish its old work timer")
	scene.free()


func _rack(world: Node) -> Node:
	var rack: Node = world.get_weapon_rack()
	rack.cell = Vector3i(3, 0, 8)
	rack.configure(world)
	rack.set_active(true)
	return rack


func _test_empty_rack_preserves_work() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var rack := _rack(world)
	_check(not rack.has_equipment(), "new rack begins empty")
	_stored(world, STONE)
	world.place_blueprint(FORGE, Catalog.BlockType.STONE)
	_check(_until(world, func(): return worker.carried_material == STONE),
		"empty-rack fixture has an active civilian delivery")
	var task_id: int = worker.current_task.get("id", -1)
	var before_state: int = worker.state
	var messages: Array[String] = []
	worker.status_changed.connect(func(message: String): messages.append(message))
	_check(not worker.request_rearm(rack), "empty rack refuses class change")
	_check(worker.current_task.get("id", -1) == task_id and worker.state == before_state
		and worker.carried_material == STONE and worker.is_moving,
		"failed class change preserves the current task, route and cargo")
	_check(messages.has("Brak mieczy w zbrojowni!"), "empty rack emits the precise player-facing message")
	scene.free()


func _test_supply_and_equipment_race() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var rack := _rack(world)
	_loose(world, Catalog.BlockType.SWORD)
	_check(_until(world, func(): return rack.has_equipment()),
		"empty rack automatically requests and receives a loose physical sword")
	_check(_resources(world, Catalog.BlockType.SWORD).is_empty() and worker.carried_material == Catalog.BlockType.AIR,
		"delivery exchanges exactly one physical sword for one rack charge")
	var second: Node = load("res://scenes/worker.tscn").instantiate()
	world.add_child(second)
	second.configure(world.get_node("VoxelPathfinder"), world)
	second.configure_tasks(manager, PLATE)
	second.autonomy_enabled = true
	second.set_physics_process(false)
	second.reset_to(Vector3i(5, 0, 8))
	_check(worker.request_rearm(rack), "first civilian reserves the rack's only sword")
	_check(not second.request_rearm(rack) and second.role == Worker.Role.CIVILIAN,
		"second civilian cannot promise the same equipment")
	_check(not second.become_knight(rack), "direct remote promotion cannot bypass equipment ownership")
	_check(_until(world, func(): return worker.role == Worker.Role.KNIGHT),
		"reserved equipment promotes its worker only after arrival")
	_check(not rack.has_equipment(), "promotion consumes the single charge")
	var supply_count := 0
	for task: Dictionary in manager.tasks:
		if task.type == Tasks.TaskType.SUPPLY_RACK:
			supply_count += 1
	_check(supply_count == 1, "empty rack immediately requests exactly one replacement sword")
	_check(not second.request_rearm(rack) and second.role == Worker.Role.CIVILIAN,
		"one delivered sword cannot create two knights")
	_check(not worker.request_rearm(rack), "already promoted knight cannot consume equipment repeatedly")
	scene.free()


func _test_built_rack_supply() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var target := Vector3i(8, 1, 8)
	_stored(world, Catalog.BlockType.WOOD_PLANK)
	_check(world.place_blueprint(target, Catalog.BlockType.WEAPON_RACK), "constructed rack starts as a normal plank-cost blueprint")
	_check(_until(world, func(): return world.get_voxel_material(target) == Catalog.BlockType.WEAPON_RACK),
		"worker builds the rack with the ordinary construction pipeline")
	var rack: Node = world._additional_racks[0] if not world._additional_racks.is_empty() else null
	_check(rack != null and rack.cell == target and not rack.has_equipment(),
		"newly built rack contains no free equipment")
	if rack == null:
		scene.free()
		return
	_stored(world, Catalog.BlockType.SWORD)
	_check(_until(world, func(): return rack.has_equipment()), "built rack receives a stored sword from the warehouse")
	_check(worker.current_cell != target and rack.can_access_from(worker.current_cell),
		"rack delivery happens from an adjacent service tile")
	_check(worker.request_rearm(rack) and _until(world, func(): return worker.role == Worker.Role.KNIGHT),
		"a supplied built rack equips a knight from its real adjacent access")
	scene.free()


func _test_equipment_reservation_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var rack := _rack(world)
	_loose(world, Catalog.BlockType.SWORD)
	_check(_until(world, func(): return rack.has_equipment()),
		"promotion interruption fixture receives a physical sword")
	worker.reset_to(START)
	# Route interruption must run on actual physics frames, with scene colliders.
	world.set_physics_process(true)
	worker.set_physics_process(true)
	await physics_frame
	await physics_frame
	_check(worker.request_rearm(rack) and worker.is_moving,
		"civilian starts a real route with the only equipment reserved")
	if worker.is_moving:
		var lost_support: Vector3i = worker._segment_to
		world.request_remove_voxel(lost_support)
		for frame in range(120):
			await physics_frame
			if world.get_voxel_material(lost_support) == Catalog.BlockType.AIR and not worker.is_moving:
				break
		_check(worker.role == Worker.Role.CIVILIAN and not worker.is_moving and rack.has_equipment(),
			"broken equipment route retains both the civilian role and unconsumed sword")
		var second: Node = load("res://scenes/worker.tscn").instantiate()
		world.add_child(second)
		second.configure(world.get_node("VoxelPathfinder"), world)
		second.configure_tasks(world.get_node("TaskManager"), PLATE)
		second.autonomy_enabled = true
		second.move_speed = 8.0
		second.reset_to(Vector3i(5, 0, 8))
		_check(second.request_rearm(rack),
			"another civilian can claim equipment released by a broken route")
		for frame in range(600):
			await physics_frame
			if second.role == Worker.Role.KNIGHT:
				break
		_check(second.role == Worker.Role.KNIGHT and not rack.has_equipment(),
			"replacement civilian reaches the rack and consumes the retained charge exactly once")
	scene.free()
