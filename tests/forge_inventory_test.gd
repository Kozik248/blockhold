extends SceneTree
## Multi-ingredient receipts, refunds and physical sword allocation.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const INVALID := Vector3i(-1, -1, -1)
const STATION := Vector3i(9, 1, 8)
const TARGET := Vector3i(7, 1, 7)
const STOCKPILE := Vector3i(2, 0, 2)
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_atomic_warehouse()
	_test_claim_reentrancy()
	_test_input_mutation()
	_test_two_stone_build()
	_test_sword_receipt()
	_test_refund_and_future_input_loss()
	_test_refund_beside_current_cargo()
	_test_station_lifetime()
	_test_reset_and_consumption()
	_test_bootstrap_rules()
	_test_rack_sources()
	print("%s: forge inventory (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture(with_stockpile: bool = true) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	if not with_stockpile:
		world.request_remove_voxel(STOCKPILE)
		world._physics_process(0.0)
		for body in world.get_node("Debris").get_children():
			body.free()
	return scene


func _stock(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = StockpileFixture.deposit(world, material)
	_check(body != null, "fixture deposits requested physical material")
	if body != null:
		body.sleeping = true
		body.set_physics_process(false)
	return body


func _loose(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = world.spawn_debris(material, world.to_global(Vector3(5.5, 1.3, 5.5)))
	body.sleeping = true
	body.set_physics_process(false)
	return body


func _station(world: Node) -> void:
	world._register_block(STATION, Catalog.BlockType.FORGE, 0, Catalog.BlockType.STONE)
	world._rebuild_static()
	var dirty: Array[Vector3i] = [STATION]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, dirty)
	_check(world.is_crafting_station(STATION), "fixture is a built forge")


func _job(manager: Node, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id:
			return task
	return {}


func _loose_count(world: Node, material: Catalog.BlockType) -> int:
	var count := 0
	for body in world.get_node("Debris").get_children():
		if not body.picked_up and not body.stored and body.material_id == material:
			count += 1
	return count


func _test_atomic_warehouse() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var warehouse: Node = world.get_warehouse()
	var ore := _stock(world, Catalog.BlockType.ORE)
	var materials: Array[int] = [Catalog.BlockType.ORE, Catalog.BlockType.WOOD_PLANK]
	_check(warehouse.reserve_batch(800, materials).is_empty()
		and warehouse.available_count(INVALID, Catalog.BlockType.ORE) == 1, "missing plank cannot partially reserve ore")
	var plank := _stock(world, Catalog.BlockType.WOOD_PLANK)
	var tokens: Array[int] = warehouse.reserve_batch(800, materials)
	_check(tokens.size() == 2 and tokens[0] != tokens[1], "complete recipe gets two distinct receipts")
	if tokens.size() == 2:
		_check(warehouse.get_reserved_resource(tokens[0]) == ore
			and warehouse.get_reserved_resource(tokens[1]) == plank, "receipt ordering matches ore then plank")
		_check(warehouse.reserve_batch(801, materials).is_empty(), "second recipe cannot steal either reserved ingredient")
		_check(warehouse.take_reserved(tokens[0], Catalog.BlockType.WOOD_PLANK) == Catalog.BlockType.AIR and not ore.picked_up,
			"wrong material cannot consume the ore token")
		warehouse.release_batch(tokens)
		_check(warehouse.available_count() == 2, "batch release restores both physical resources")
	scene.free()


func _test_claim_reentrancy() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	world.place_blueprint(TARGET, Catalog.BlockType.STONE)
	_stock(world, Catalog.BlockType.STONE)
	warehouse.refresh_now()
	var nested: Array[Dictionary] = []
	var reenter := func() -> void:
		nested.append(manager.get_next_task(TARGET, 202))
	warehouse.stock_changed.connect(reenter, CONNECT_ONE_SHOT)
	var task: Dictionary = manager.get_next_task(TARGET, 101)
	_check(nested.size() == 1 and nested[0].is_empty(),
		"synchronous stock signal cannot claim a half-committed single-input task")
	_check(not task.is_empty() and manager.owns_task(task.id, 101),
		"original allocation retains its sole worker owner after stock notification")
	scene.free()
	# A callback may cancel a world order while its claim publishes inventory.
	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	manager = world.get_node("TaskManager")
	warehouse = world.get_warehouse()
	world.place_blueprint(TARGET, Catalog.BlockType.STONE)
	_stock(world, Catalog.BlockType.STONE)
	warehouse.refresh_now()
	var changed: Array[Vector3i] = [TARGET]
	var cancel := func() -> void:
		manager.invalidate_build_cells(changed)
	warehouse.stock_changed.connect(cancel, CONNECT_ONE_SHOT)
	task = manager.get_next_task(TARGET, 101)
	_check(task.is_empty() and warehouse.available_count(INVALID, Catalog.BlockType.STONE) == 1,
		"order cancelled by a synchronous callback returns no stale claim and releases input")
	scene.free()


func _test_input_mutation() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stock(world, Catalog.BlockType.ORE)
	var plank := _stock(world, Catalog.BlockType.WOOD_PLANK)
	var id: int = manager.add_craft_task(STATION)
	manager.get_next_task(STATION, 101)
	manager.take_build_resource(id, 101)
	manager.deliver_task_resource(id, 101, Catalog.BlockType.ORE, world.to_global(Vector3(8.5, 1.4, 8.5)))
	plank.material_id = Catalog.BlockType.STONE
	_check(not manager.owns_task(id, 101) and manager.take_build_resource(id, 101) == Catalog.BlockType.AIR,
		"mutating a future input cannot pay its originally reserved material")
	_check(_loose_count(world, Catalog.BlockType.ORE) == 1 and not plank.picked_up
		and world.get_warehouse().available_count(INVALID, Catalog.BlockType.STONE) == 1,
		"future-input mutation refunds delivered ore and releases the changed physical body")
	scene.free()


func _test_two_stone_build() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	_check(world.place_blueprint(TARGET, Catalog.BlockType.FORGE), "forge blueprint can be placed")
	var stone := _stock(world, Catalog.BlockType.STONE)
	_check(manager.get_next_task(TARGET, 101).is_empty() and warehouse.available_count(INVALID, Catalog.BlockType.STONE) == 1,
		"one stone cannot begin a two-stone forge")
	_stock(world, Catalog.BlockType.STONE)
	var task: Dictionary = manager.get_next_task(TARGET, 101)
	var id: int = task.get("id", -1)
	_check(task.get("requirements", []) == [Catalog.BlockType.STONE, Catalog.BlockType.STONE] and warehouse.available_count(INVALID, Catalog.BlockType.STONE) == 0,
		"forge reserves both stones before the first trip")
	_check(manager.get_build_resource(id) == stone and manager.get_build_resource_cell(id) == STOCKPILE,
		"multi-input pickup exposes the physical warehouse and current body")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.STONE and not manager.resources_ready(id, 101, Catalog.BlockType.STONE),
		"first stone alone cannot pay the blueprint")
	var position: Vector3 = world.to_global(Vector3(7.5, 1.4, 6.5))
	_check(manager.deliver_task_resource(id, 101, Catalog.BlockType.STONE, position) and manager.has_more_task_resources(id),
		"first delivery advances to a second reserved stone")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.STONE and manager.deliver_task_resource(id, 101, Catalog.BlockType.STONE, position),
		"second trip delivers the second actual stone")
	_check(manager.resources_ready(id, 101, Catalog.BlockType.AIR) and not manager.has_more_task_resources(id),
		"two recorded deliveries satisfy the full forge bill")
	_check(manager.consume_resources(id, 101, 0) and not manager.consume_resources(id, 101, 0),
		"the complete bill can be committed exactly once")
	manager.complete_task(id, 101)
	_check(_loose_count(world, Catalog.BlockType.STONE) == 0, "successful consumption does not refund construction stones")
	scene.free()


func _test_sword_receipt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	_station(world)
	var id: int = manager.add_craft_task(STATION)
	var next_id: int = manager.add_craft_task(STATION)
	_stock(world, Catalog.BlockType.ORE)
	_check(manager.get_next_task(STATION, 101).is_empty() and warehouse.available_count(INVALID, Catalog.BlockType.ORE) == 1,
		"sword stays pending without both ingredients")
	_stock(world, Catalog.BlockType.WOOD_PLANK)
	var task: Dictionary = manager.get_next_task(STATION, 101)
	_check(task.get("id", -1) == id and task.get("type", -1) == Tasks.TaskType.CRAFT_SWORD,
		"forge queues the sword recipe rather than the plank recipe")
	_check(manager.take_build_resource(id, 202) == Catalog.BlockType.AIR and manager.take_build_resource(id, 101) == Catalog.BlockType.ORE,
		"only recipe owner can fetch the ore")
	var position: Vector3 = world.to_global(Vector3(8.5, 1.4, 8.5))
	_check(not manager.deliver_task_resource(id, 101, Catalog.BlockType.WOOD_PLANK, position)
		and manager.deliver_task_resource(id, 101, Catalog.BlockType.ORE, position), "delivery receipt rejects a substituted material")
	_check(not manager.deliver_task_resource(id, 101, Catalog.BlockType.ORE, position), "one pickup cannot be delivered twice")
	_check(manager.get_build_resource(id).material_id == Catalog.BlockType.WOOD_PLANK,
		"second pickup refers to the original reserved plank")
	_check(not manager.resources_ready(id, 101, Catalog.BlockType.AIR), "one delivered ingredient cannot forge a sword")
	_stock(world, Catalog.BlockType.ORE)
	_stock(world, Catalog.BlockType.WOOD_PLANK)
	_check(manager.get_next_task(STATION, 202).is_empty() and _job(manager, next_id).state == Tasks.TaskState.PENDING,
		"station stays exclusive throughout both supply trips")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.WOOD_PLANK
		and manager.deliver_task_resource(id, 101, Catalog.BlockType.WOOD_PLANK, position), "second delivery completes the recipe")
	_check(manager.resources_ready(id, 101, Catalog.BlockType.AIR) and not manager.resources_ready(id, 202, Catalog.BlockType.AIR),
		"only owner can use the complete delivered recipe")
	_check(manager.consume_resources(id, 101, 0) and manager.complete_task(id, 101), "successful production consumes its receipt")
	_check(manager.get_next_task(STATION, 202).get("id", -1) == next_id,
		"next production batch can reserve forge after completion")
	scene.free()


func _test_refund_and_future_input_loss() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stock(world, Catalog.BlockType.ORE)
	var plank := _stock(world, Catalog.BlockType.WOOD_PLANK)
	var id: int = manager.add_craft_task(STATION)
	manager.get_next_task(STATION, 101)
	manager.take_build_resource(id, 101)
	var position: Vector3 = world.to_global(Vector3(8.5, 1.4, 8.5))
	_check(manager.deliver_task_resource(id, 101, Catalog.BlockType.ORE, position), "ore is held at worksite before interruption")
	plank.sleeping = false
	_check(not manager.owns_task(id, 101) and _job(manager, id).state == Tasks.TaskState.PENDING,
		"loss of future input invalidates the entire work receipt")
	_check(_loose_count(world, Catalog.BlockType.ORE) == 1 and not plank.picked_up, "delivered ore returns physically; untouched plank is preserved")
	manager.owns_task(id, 101)
	manager.release_task(id, 101)
	_check(_loose_count(world, Catalog.BlockType.ORE) == 1, "repeated interrupt cannot duplicate the delivered ore")
	scene.free()


func _test_refund_beside_current_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var worker: Node3D = world.get_node("WorkerAI")
	_station(world)
	_stock(world, Catalog.BlockType.ORE)
	_stock(world, Catalog.BlockType.WOOD_PLANK)
	var id: int = manager.add_craft_task(STATION)
	var owner_id := worker.get_instance_id()
	worker.current_task = manager.get_next_task(STATION, owner_id)
	worker.global_position = world.to_global(Vector3(8.5, 1.0, 8.5))
	manager.take_build_resource(id, owner_id)
	manager.deliver_task_resource(id, owner_id, Catalog.BlockType.ORE, worker.global_position + Vector3.UP * 0.4)
	worker.carried_material = manager.take_build_resource(id, owner_id)
	worker.state = WorkerAI.State.MOVING_TO_TASK
	worker.abort_task("test interrupt at the original ingredient delivery point")
	_check(worker.carried_material == Catalog.BlockType.AIR and _loose_count(world, Catalog.BlockType.ORE) == 1
		and _loose_count(world, Catalog.BlockType.WOOD_PLANK) == 1,
		"interrupt restores exactly one stashed ore and one currently carried plank")
	var boxes: Array[AABB] = []
	for body: Node3D in world.get_node("Debris").get_children():
		if body.get("picked_up") or body.get("stored"):
			continue
		var half: Vector3 = world.get_warehouse()._body_half_extents(body)
		boxes.append(AABB(world.to_local(body.global_position) - half, half * 2.0))
	_check(boxes.size() == 2 and not boxes[0].intersects(boxes[1]),
		"refund and worker cargo spawn with disjoint physical collision bounds")
	manager.release_task(id, owner_id)
	_check(_loose_count(world, Catalog.BlockType.ORE) == 1 and _loose_count(world, Catalog.BlockType.WOOD_PLANK) == 1,
		"repeated abort does not duplicate either worksite stash or current cargo")
	scene.free()


func _test_station_lifetime() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stock(world, Catalog.BlockType.ORE)
	_stock(world, Catalog.BlockType.WOOD_PLANK)
	var id: int = manager.add_craft_task(STATION)
	manager.get_next_task(STATION, 101)
	manager.take_build_resource(id, 101)
	var position: Vector3 = world.to_global(Vector3(8.5, 1.4, 8.5))
	manager.deliver_task_resource(id, 101, Catalog.BlockType.ORE, position)
	world._register_block(STATION, Catalog.BlockType.FORGE, 0, Catalog.BlockType.STONE)
	_check(not manager.owns_task(id, 101) and _job(manager, id).is_empty(),
		"replacement forge at same coordinate does not inherit prior station work")
	_check(_loose_count(world, Catalog.BlockType.ORE) == 1 and world.get_warehouse().available_count(INVALID, Catalog.BlockType.WOOD_PLANK) == 1,
		"replaced station refunds delivered ore and releases its untouched plank")
	scene.free()


func _test_reset_and_consumption() -> void:
	for consume in [false, true]:
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var manager: Node = world.get_node("TaskManager")
		_station(world)
		_stock(world, Catalog.BlockType.ORE)
		_stock(world, Catalog.BlockType.WOOD_PLANK)
		var id: int = manager.add_craft_task(STATION)
		manager.get_next_task(STATION, 101)
		var position: Vector3 = world.to_global(Vector3(8.5, 1.4, 8.5))
		for material in [Catalog.BlockType.ORE, Catalog.BlockType.WOOD_PLANK]:
			manager.take_build_resource(id, 101)
			manager.deliver_task_resource(id, 101, material, position)
		if consume:
			manager.consume_resources(id, 101, 0)
			manager.release_task(id, 101)
		else:
			manager.clear_tasks()
		_check(_loose_count(world, Catalog.BlockType.ORE) == 0 and _loose_count(world, Catalog.BlockType.WOOD_PLANK) == 0,
			"reset or already committed receipt cannot respawn consumed world state")
		scene.free()
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_stock(world, Catalog.BlockType.ORE)
	_stock(world, Catalog.BlockType.WOOD_PLANK)
	var id: int = manager.add_craft_task(STATION)
	manager.get_next_task(STATION, 101)
	var position: Vector3 = world.to_global(Vector3(8.5, 1.4, 8.5))
	for material in [Catalog.BlockType.ORE, Catalog.BlockType.WOOD_PLANK]:
		manager.take_build_resource(id, 101)
		manager.deliver_task_resource(id, 101, material, position)
	manager.release_task(id, 101)
	_check(_loose_count(world, Catalog.BlockType.ORE) == 1 and _loose_count(world, Catalog.BlockType.WOOD_PLANK) == 1,
		"interrupt after both deliveries refunds exactly both ingredients")
	var returned: Array[Node3D] = []
	for body in world.get_node("Debris").get_children():
		if not body.picked_up and not body.stored:
			returned.append(body)
	_check(returned.size() == 2 and returned[0].global_position.distance_to(returned[1].global_position) >= 0.44,
		"two ingredients returned to the same worksite do not overlap")
	scene.free()


func _test_bootstrap_rules() -> void:
	var scene := _fixture(false)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_loose(world, Catalog.BlockType.ORE)
	_loose(world, Catalog.BlockType.WOOD_PLANK)
	manager.add_craft_task(STATION)
	_check(manager.get_next_task(STATION, 101).is_empty(), "sword crafting explicitly waits for warehouse inventory")
	world.place_blueprint(TARGET, Catalog.BlockType.FORGE)
	_loose(world, Catalog.BlockType.STONE)
	_check(manager.get_next_task(TARGET, 101).is_empty(), "bootstrap forge also waits for both loose stones")
	_loose(world, Catalog.BlockType.STONE)
	var task: Dictionary = manager.get_next_task(TARGET, 101)
	_check(task.get("type", -1) == Tasks.TaskType.BUILD and task.get("requirements", []) == [Catalog.BlockType.STONE, Catalog.BlockType.STONE]
		and manager.is_build_resource_loose(task.get("id", -1)), "two loose stones atomically bootstrap a forge")
	scene.free()


func _test_rack_sources() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var rack: Node = world.get_node("WeaponRack")
	rack.set_active(true)
	var id: int = manager.add_supply_rack_task(rack)
	_check(id > 0 and manager.add_supply_rack_task(rack) == id, "empty rack deduplicates its supply order")
	_check(manager.get_next_task(rack.cell, 101).is_empty(), "empty inventory cannot manufacture rack charges")
	var sword := _loose(world, Catalog.BlockType.SWORD)
	var haul_id: int = manager.add_haul_task(sword)
	var exclude_supply: Array[int] = [id]
	var haul: Dictionary = manager.get_next_task(Vector3i(5, 1, 5), 202, exclude_supply)
	_check(haul.get("id", -1) == haul_id and manager.get_next_task(rack.cell, 101).is_empty(),
		"rack supplier cannot steal a sword already reserved by HAUL")
	manager.release_task(haul_id, 202)
	var exclude_haul: Array[int] = [haul_id]
	var supplied: Dictionary = manager.get_next_task(rack.cell, 101, exclude_haul)
	_check(supplied.get("id", -1) == id and manager.get_build_resource(id) == sword
		and manager.is_build_resource_loose(id), "rack can reserve a loose sword with an active warehouse")
	_check(manager.get_supply_rack(supplied) == rack and manager.take_build_resource(id, 101) == Catalog.BlockType.SWORD,
		"rack supply uses an instance-bound destination and physical single-use sword")
	manager.cancel_rack(rack.get_instance_id())
	_check(not manager.owns_task(id, 101) and _job(manager, id).is_empty(), "removed rack invalidates its reserved supply order")
	scene.free()
