extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Ore ownership, ritual timing and cancellation; Jolt has a separate full-chain suite.
const Tasks = preload("res://scripts/ai/task_manager.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const DT := 1.0 / 60.0
var _checks := 0
var _failures := 0
var _sections := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_queue_and_exact_cost()
	_test_loose_ore_and_haul_ownership()
	_test_ritual_time_and_receipt()
	_test_interruptions()
	_test_crystal_lifetime()
	_check(_sections == 5, "all summoning job sections completed without script errors")
	print("%s: summoning jobs (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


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
	return scene


func _stock(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = StockpileFixture.deposit(world, material)
	_check(body != null, "fixture allocates an actual stored resource")
	if body != null:
		body.sleeping = true
		body.freeze = true
	return body


func _loose(world: Node) -> Node:
	var body: Node = world.spawn_debris(Catalog.BlockType.ORE, world.to_global(Vector3(5.5, 1.3, 5.5)))
	body.sleeping = true
	body.freeze = true
	return body


func _until_working(world: Node, worker: Node) -> bool:
	for _frame in range(1200):
		world._physics_process(DT)
		worker._physics_process(DT)
		if worker.state == Worker.State.WORKING:
			return true
	return false


func _loose_ores(world: Node) -> int:
	var count := 0
	for body: Node in world.get_node("Debris").get_children():
		if not body.picked_up and not body.stored and body.material_id == Catalog.BlockType.ORE:
			count += 1
	return count


func _test_queue_and_exact_cost() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var crystal: Node = world.get_home_crystal()
	var first: int = manager.add_summon_task(crystal)
	var second: int = manager.add_summon_task(crystal)
	_check(first > 0 and second > first and manager.tasks.size() == 2, "each explicit summon click enqueues one distinct paid order")
	_check(manager.get_next_task(crystal.cell, 101).is_empty(), "absence of ore keeps orders pending")
	_stock(world, Catalog.BlockType.STONE)
	_stock(world, Catalog.BlockType.WOOD_PLANK)
	_check(manager.get_next_task(crystal.cell, 101).is_empty(), "stone or plank cannot replace ore")
	var ore := _stock(world, Catalog.BlockType.ORE)
	_stock(world, Catalog.BlockType.ORE)
	var task: Dictionary = manager.get_next_task(crystal.cell, 101)
	_check(task.get("id", -1) == first and task.requirements == [Catalog.BlockType.ORE], "oldest ritual reserves exactly one ore")
	_check(manager.get_next_task(crystal.cell, 202).is_empty(), "a second worker cannot run a simultaneous ritual even with more ore")
	_check(manager.take_build_resource(first, 202) == Catalog.BlockType.AIR and not ore.picked_up, "another worker cannot steal the reserved input")
	_check(manager.take_build_resource(first, 101) == Catalog.BlockType.ORE, "owner physically withdraws ore")
	_check(not manager.resources_ready(first, 101, Catalog.BlockType.STONE) and manager.resources_ready(first, 101, Catalog.BlockType.ORE), "receipt requires the exact carried resource")
	_check(manager.consume_resources(first, 101, 3) and not manager.consume_resources(first, 101, 3), "ore payment can be consumed only once")
	manager.complete_task(first, 101)
	_check(manager.get_next_task(crystal.cell, 202).get("id", -1) == second, "finishing first ritual releases crystal for the next order")
	scene.free()
	_sections += 1


func _test_loose_ore_and_haul_ownership() -> void:
	for hauling in [false, true]:
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var manager: Node = world.get_node("TaskManager")
		var crystal: Node = world.get_home_crystal()
		var ore := _loose(world)
		var haul: int = manager.add_haul_task(ore)
		var summon: int = manager.add_summon_task(crystal)
		if hauling:
			var excluded: Array[int] = [summon]
			_check(manager.get_next_task(crystal.cell, 202, excluded).get("id", -1) == haul, "hauler first reserves the loose ore")
			_check(manager.get_next_task(crystal.cell, 101).is_empty(), "summoning respects the existing HAUL reservation")
			manager.release_task(haul, 202)
		var skip_haul: Array[int] = [haul]
		var ritual: Dictionary = manager.get_next_task(crystal.cell, 101, skip_haul)
		_check(ritual.get("id", -1) == summon and manager.is_build_resource_loose(summon), "summoning accepts loose ore despite an active warehouse")
		_check(manager.get_next_task(crystal.cell, 202).is_empty(), "hauler cannot steal ore reserved for a ritual")
		_check(manager.take_build_resource(summon, 101) == Catalog.BlockType.ORE and ore.picked_up, "loose ore pickup uses the same single-use payment receipt")
		scene.free()
	_sections += 1


func _test_ritual_time_and_receipt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var crystal: Node = world.get_home_crystal()
	_stock(world, Catalog.BlockType.ORE)
	_check(world.request_summon() and _until_working(world, worker), "worker fetches ore and reaches crystal autonomously")
	_check(worker.carried_material == Catalog.BlockType.ORE and crystal.can_access_from(worker.current_cell), "worker holds the original ore within crystal service reach")
	_check(not crystal.complete_summon(worker) and world.get_workers().size() == 1, "direct finalization before three seconds cannot create population")
	for _frame in range(120):
		worker._physics_process(DT)
	_check(world.get_workers().size() == 1 and worker.carried_material == Catalog.BlockType.ORE, "two seconds of energy transfer are insufficient and do not consume ore")
	for _frame in range(62):
		worker._physics_process(DT)
	_check(world.get_workers().size() == 2 and worker.carried_material == Catalog.BlockType.AIR, "three seconds produce exactly one initialized civilian")
	_check(not crystal.complete_summon(worker) and world.get_workers().size() == 2, "completed ritual cannot be replayed")
	scene.free()
	_sections += 1


func _test_interruptions() -> void:
	for reason in ["cancel", "death", "crystal"]:
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var worker: Node = world.get_node("WorkerAI")
		_stock(world, Catalog.BlockType.ORE)
		world.request_summon()
		_check(_until_working(world, worker), "interrupt fixture reaches energy transfer")
		worker._physics_process(1.0)
		match reason:
			"cancel": worker.abort_task("test: interrupted ritual")
			"death": worker.take_damage(10000)
			"crystal": world.get_home_crystal().take_damage(10000)
		_check(_loose_ores(world) == 1 and worker.carried_material == Catalog.BlockType.AIR,
			"%s returns the carried ore exactly once" % reason)
		_check(world.get_workers().size() == (0 if reason == "death" else 1), "interrupted ritual never creates a newborn")
		worker.abort_task("repeat interruption")
		_check(_loose_ores(world) == 1, "repeated cancellation does not duplicate refunded ore")
		scene.free()
	_sections += 1


func _test_crystal_lifetime() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var crystal: Node = world.get_home_crystal()
	_stock(world, Catalog.BlockType.ORE)
	var id: int = manager.add_summon_task(crystal)
	manager.get_next_task(crystal.cell, 101)
	crystal.reset_crystal(true)
	_check(not manager.owns_task(id, 101) and manager.tasks.is_empty(), "reset crystal invalidates orders from its previous lifecycle")
	_check(world.get_warehouse().available_count(Vector3i(-1, -1, -1), Catalog.BlockType.ORE) == 1,
		"invalidated ritual releases its uncollected ore")
	crystal.reset_crystal(false)
	_check(not world.request_summon(), "inactive crystal cannot enqueue a paid summon")
	scene.free()
	_sections += 1
