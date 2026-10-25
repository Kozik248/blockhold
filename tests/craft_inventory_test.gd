extends SceneTree
## Exact construction costs and exclusive input/station reservations.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const INVALID := Vector3i(-1, -1, -1)
const STOCKPILE := Vector3i(2, 0, 2)
const TARGET := Vector3i(7, 1, 7)
const STATION := Vector3i(9, 1, 8)
const OTHER_STATION := Vector3i(12, 1, 8)
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_typed_stock()
	_test_build_costs_and_queue()
	_test_station_serialization()
	_test_destroyed_station()
	_test_loose_station_invalidation()
	_test_bootstrap()
	_test_changed_stock()
	if _failures == 0:
		print("PASS: crafting inventory (%d checks)." % _checks)
	else:
		printerr("FAIL: crafting inventory: %d failed / %d checks." % [_failures, _checks])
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
	_check(body != null, "fixture deposits material %d" % material)
	if body != null:
		body.sleeping = true
		body.set_physics_process(false)
	return body


func _loose(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = world.spawn_debris(material, world.to_global(Vector3(5.5, 1.3, 5.5)))
	body.sleeping = true
	body.set_physics_process(false)
	return body


func _station(world: Node, cell: Vector3i = STATION) -> void:
	world._register_block(cell, Catalog.BlockType.CHOPPING_BLOCK, 0, Catalog.BlockType.STONE)
	world._rebuild_static()
	var dirty: Array[Vector3i] = [cell]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, dirty)
	_check(world.is_crafting_station(cell), "fixture creates a built crafting station")


func _job(manager: Node, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id:
			return task
	return {}


func _test_typed_stock() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var warehouse: Node = world.get_warehouse()
	var stone := _stock(world, Catalog.BlockType.STONE)
	_stock(world, Catalog.BlockType.ORE)
	_stock(world, Catalog.BlockType.WOOD_LOG)
	var plank := _stock(world, Catalog.BlockType.WOOD_PLANK)
	_check(warehouse.available_count() == 4 and warehouse.available_count(INVALID, Catalog.BlockType.STONE) == 1
		and warehouse.available_count(INVALID, Catalog.BlockType.WOOD_PLANK) == 1,
		"available inventory supports wildcard reads and exact resource filters")
	_check(warehouse.reserve(9001, INVALID, Catalog.BlockType.WOOD_PLANK)
		and warehouse.get_reserved_resource(9001) == plank,
		"plank reservation skips closer stone, ore and raw logs")
	_check(not warehouse.reserve(9001, INVALID, Catalog.BlockType.STONE) and warehouse.get_reserved_resource(9001) == plank,
		"reusing a live reservation with a different requested type does not change its promise")
	_check(not warehouse.reserve(9002, INVALID, Catalog.BlockType.WOOD_PLANK),
		"two owners cannot reserve the same one physical plank")
	_check(warehouse.take_reserved(9001, Catalog.BlockType.STONE) == Catalog.BlockType.AIR and not plank.picked_up,
		"typed withdrawal rejects a mismatched request without consuming the body")
	_check(warehouse.take_reserved(9001, Catalog.BlockType.WOOD_PLANK) == Catalog.BlockType.WOOD_PLANK
		and warehouse.take_reserved(9001, Catalog.BlockType.WOOD_PLANK) == Catalog.BlockType.AIR,
		"typed withdrawal returns the exact material only once")
	_check(warehouse.material_count(Catalog.BlockType.STONE) == 1 and warehouse.material_count(Catalog.BlockType.ORE) == 1
		and warehouse.material_count(Catalog.BlockType.WOOD_LOG) == 1 and not stone.picked_up,
		"consuming a plank leaves the other resource categories untouched")
	scene.free()


func _test_build_costs_and_queue() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_check(world.place_blueprint(TARGET, Catalog.BlockType.STOCKPILE), "queue fixture places a plank-cost stockpile")
	_check(world.place_blueprint(TARGET + Vector3i.RIGHT * 3, Catalog.BlockType.LARGE_BLOCK), "queue fixture places a stone-cost brick")
	var stone := _stock(world, Catalog.BlockType.STONE)
	_stock(world, Catalog.BlockType.WOOD_LOG)
	_stock(world, Catalog.BlockType.ORE)
	var claim: Dictionary = manager.get_next_task(TARGET, 101)
	_check(claim.get("target_cell", INVALID) == TARGET + Vector3i.RIGHT * 3
		and claim.get("required_material", 0) == 2,
		"unaffordable nearer blueprint does not block a farther affordable job")
	var id: int = claim.get("id", -1)
	_check(manager.get_build_resource(id) == stone, "build locks its exact recipe material")
	_check(manager.get_next_task(TARGET, 202).is_empty(), "raw wood and ore cannot pay a stockpile's plank cost")
	_check(manager.take_build_resource(id, 202) == Catalog.BlockType.AIR and not stone.picked_up,
		"a different worker cannot withdraw the builder's reserved input")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.STONE and manager.take_build_resource(id, 101) == Catalog.BlockType.AIR,
		"owning builder can withdraw the required input once")
	var plank := _stock(world, Catalog.BlockType.WOOD_PLANK)
	var second: Dictionary = manager.get_next_task(TARGET, 202)
	_check(second.get("target_cell", INVALID) == TARGET and second.get("required_material", 0) == Catalog.BlockType.WOOD_PLANK
		and manager.get_build_resource(second.get("id", -1)) == plank,
		"a pending plank recipe becomes reservable after the matching delivery")
	_check(manager.owns_task(id, 101), "other allocations cannot invalidate already carried build material")
	manager.clear_tasks()
	var old_id: int = second.get("id", -1)
	var fresh_id: int = manager.add_build_task(TARGET)
	_check(fresh_id > old_id and manager.take_build_resource(old_id, 202) == Catalog.BlockType.AIR,
		"clearing work never recycles receipts for old worker handles")
	scene.free()


func _test_station_serialization() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	_station(world, OTHER_STATION)
	_check(manager.add_craft_task(TARGET) == -1, "craft orders reject bare ground")
	_check(world.place_blueprint(TARGET, Catalog.BlockType.CHOPPING_BLOCK)
		and manager.add_craft_task(TARGET) == -1, "craft orders reject unfinished ghost stations")
	var first: int = manager.add_craft_task(STATION)
	var second: int = manager.add_craft_task(STATION)
	var third: int = manager.add_craft_task(OTHER_STATION)
	_check(first > 0 and second > first and third > second, "each click appends one separate production batch")
	_check(manager.get_next_task(STATION, 101).is_empty(), "crafting remains pending without a wood log")
	_stock(world, Catalog.BlockType.WOOD_LOG)
	_stock(world, Catalog.BlockType.WOOD_LOG)
	_stock(world, Catalog.BlockType.WOOD_LOG)
	var claim: Dictionary = manager.get_next_task(STATION, 101)
	_check(claim.get("id", -1) == first and claim.get("required_material", 0) == Catalog.BlockType.WOOD_LOG,
		"station claims one batch and one actual raw log")
	var other: Dictionary = manager.get_next_task(STATION, 202)
	_check(other.get("id", -1) == third and _job(manager, second).get("state", -1) == Tasks.TaskState.PENDING,
		"busy station keeps additional batches pending while another station can operate")
	_check(manager.get_next_task(STATION, 303).is_empty(), "remaining input cannot start two workers on one station")
	_check(manager.release_task(first, 101), "abandoning a craft releases its station and exact log")
	claim = manager.get_next_task(STATION, 303)
	_check(claim.get("id", -1) == first, "released older batch can be claimed again")
	_check(manager.take_build_resource(first, 303) == Catalog.BlockType.WOOD_LOG
		and manager.take_build_resource(first, 303) == Catalog.BlockType.AIR, "craft input transfer uses the same single-use receipt as BUILD")
	_check(manager.get_next_task(STATION, 404).is_empty(), "station stays exclusive after the input leaves storage")
	_check(manager.complete_task(first, 303), "finishing a batch releases the station")
	claim = manager.get_next_task(STATION, 404)
	_check(claim.get("id", -1) == second, "next queued batch starts after the previous one completes")
	scene.free()


func _test_destroyed_station() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	_station(world)
	var log := _stock(world, Catalog.BlockType.WOOD_LOG)
	var first: int = manager.add_craft_task(STATION)
	var second: int = manager.add_craft_task(STATION)
	manager.get_next_task(STATION, 101)
	world.request_remove_voxel(STATION)
	world._physics_process(0.0)
	_check(not world.is_crafting_station(STATION) and _job(manager, first).is_empty() and _job(manager, second).is_empty(),
		"destroying a station invalidates all its queued and reserved batches")
	_check(not log.picked_up and warehouse.available_count(INVALID, Catalog.BlockType.WOOD_LOG) == 1,
		"station destruction before pickup releases rather than destroys the stored log")
	_check(manager.take_build_resource(first, 101) == Catalog.BlockType.AIR,
		"old owner cannot withdraw from a destroyed station's stale receipt")
	scene.free()


func _test_bootstrap() -> void:
	var scene := _fixture(false)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_check(world.place_blueprint(TARGET, Catalog.BlockType.CHOPPING_BLOCK), "bootstrap plans a stone-cost station without stockpile")
	_loose(world, Catalog.BlockType.WOOD_LOG)
	_check(manager.get_next_task(TARGET, 101).is_empty(), "loose raw log cannot substitute a station's stone recipe")
	var stone := _loose(world, Catalog.BlockType.STONE)
	var claim: Dictionary = manager.get_next_task(TARGET, 101)
	var id: int = claim.get("id", -1)
	_check(manager.is_build_resource_loose(id) and manager.get_build_resource(id) == stone,
		"without any stockpile the exact loose stone can bootstrap construction")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.STONE, "bootstrap pickup returns stone, not an arbitrary loose material")
	_check(world.commit_build(TARGET, Catalog.BlockType.STONE), "bootstrap station can be completed using its stone cost")
	var craft_id: int = manager.add_craft_task(TARGET)
	claim = manager.get_next_task(TARGET, 202)
	_check(claim.get("id", -1) == craft_id and manager.is_build_resource_loose(craft_id),
		"without stockpile the built station can reserve a loose log to make the first planks")
	_check(manager.take_build_resource(craft_id, 202) == Catalog.BlockType.WOOD_LOG,
		"first production input preserves the loose log type")
	manager.complete_task(craft_id, 202)
	_check(world.place_blueprint(TARGET + Vector3i.RIGHT * 2, Catalog.BlockType.STOCKPILE), "first stockpile waits for a plank")
	_check(manager.get_next_task(TARGET, 303).is_empty(), "consumed log does not become a free stockpile")
	var plank := _loose(world, Catalog.BlockType.WOOD_PLANK)
	claim = manager.get_next_task(TARGET, 303)
	_check(claim.get("required_material", 0) == Catalog.BlockType.WOOD_PLANK
		and manager.get_build_resource(claim.get("id", -1)) == plank,
		"first stockpile can use a real loose crafted plank")
	scene.free()


func _test_loose_station_invalidation() -> void:
	var scene := _fixture(false)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	_station(world)
	var log := _loose(world, Catalog.BlockType.WOOD_LOG)
	var id: int = manager.add_craft_task(STATION)
	manager.get_next_task(STATION, 101)
	_check(manager.is_build_resource_loose(id) and manager.get_build_resource(id) == log,
		"bootstrap craft locks the exact loose input")
	world.request_remove_voxel(STATION)
	world._physics_process(0.0)
	_check(not manager.owns_task(id, 101) and not log.picked_up
		and not manager._loose_build_reservations.has(log.get_instance_id()),
		"destroying a bootstrap station releases its loose input without deleting it")
	_station(world, OTHER_STATION)
	var next_id: int = manager.add_craft_task(OTHER_STATION)
	var next: Dictionary = manager.get_next_task(OTHER_STATION, 202)
	_check(next.get("id", -1) == next_id and manager.get_build_resource(next_id) == log,
		"released loose log can be used at another surviving station")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.AIR,
		"old station receipt cannot steal the reallocated loose log")
	scene.free()


func _test_changed_stock() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	world.place_blueprint(TARGET, Catalog.BlockType.STONE)
	var loose := _loose(world, Catalog.BlockType.STONE)
	var claim: Dictionary = manager.get_next_task(TARGET, 101)
	var id: int = claim.get("id", -1)
	_check(manager.is_build_resource_loose(id) and manager.get_build_resource(id) == loose and not loose.picked_up,
		"with an active stockpile BUILD can reserve a settled matching ground resource directly")
	_check(manager.get_next_task(TARGET, 202).is_empty() and manager.add_haul_task(loose) == -1,
		"direct ground BUILD reservation excludes other builders and HAUL without consuming the body")
	_check(manager.release_task(id, 101) and loose.is_available(),
		"abandoning ground BUILD returns its original physical body to the available pool")
	loose.free()
	var stone := _stock(world, Catalog.BlockType.STONE)
	claim = manager.get_next_task(TARGET, 101)
	id = claim.get("id", -1)
	stone.material_id = Catalog.BlockType.WOOD_LOG
	_check(not manager.owns_task(id, 101) and warehouse.available_count(INVALID, Catalog.BlockType.WOOD_LOG) == 1,
		"changed resource identity invalidates the reservation instead of paying the wrong recipe")
	_check(manager.take_build_resource(id, 101) == Catalog.BlockType.AIR and not stone.picked_up,
		"invalidated typed receipt cannot consume the changed body")
	_station(world)
	var craft_id: int = manager.add_craft_task(STATION)
	var loose_log := _loose(world, Catalog.BlockType.WOOD_LOG)
	stone.sleeping = false
	claim = manager.get_next_task(STATION, 202)
	_check(claim.get("id", -1) == craft_id and manager.is_build_resource_loose(craft_id)
		and manager.get_build_resource(craft_id) == loose_log and not loose_log.picked_up,
		"plank crafting can use a settled loose log while stored inventory is unavailable")
	_check(manager.release_task(craft_id, 202) and loose_log.is_available(),
		"abandoning direct plank input releases rather than consumes the loose log")
	loose_log.free()
	_check(manager.get_next_task(STATION, 202).is_empty(), "a waking stored log is not an available replacement input")
	stone.sleeping = true
	claim = manager.get_next_task(STATION, 202)
	_check(claim.get("id", -1) == craft_id, "log input now belongs to an actual crafting job")
	stone.sleeping = false
	_check(not manager.owns_task(craft_id, 202) and _job(manager, craft_id).get("state", -1) == Tasks.TaskState.PENDING,
		"a waking input releases crafting ownership and the workstation")
	stone.sleeping = true
	claim = manager.get_next_task(STATION, 303)
	_check(claim.get("id", -1) == craft_id, "settled replacement availability allows retrying the same batch")
	scene.free()
