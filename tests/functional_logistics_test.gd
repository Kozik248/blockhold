extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Built stockpiles, physical bootstrap materials and shared reservation safety.
## Run with --headless --path . --script res://tests/functional_logistics_test.gd.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const STOCKPILE: Catalog.BlockType = Catalog.BlockType.STOCKPILE
const DT := 1.0 / 60.0
const ORIGINAL_STOCKPILE := Vector3i(2, 0, 2)
const TARGET := Vector3i(7, 1, 7)

var _checks := 0
var _failures := 0
var _signals := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_no_unbuilt_storage()
	_test_loose_reservations()
	_test_haul_reservation_conflict()
	_test_stockpile_removal()
	_test_bootstrap_interrupt()
	_test_bootstrap_completion()
	_test_multiple_stockpiles()
	_test_quarry_batch()
	if _failures == 0:
		print("PASS: functional logistics (%d checks)." % _checks)
	else:
		printerr("FAIL: functional logistics: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture(with_stockpile: bool = false) -> Node:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	if not with_stockpile:
		# Remove through the public mutation path so metadata, inventory and graph agree.
		world.request_remove_voxel(ORIGINAL_STOCKPILE)
		world._physics_process(0.0)
		for resource in world.get_node("Debris").get_children():
			resource.free()
	return scene


func _loose(world: Node, material: Catalog.BlockType = Catalog.BlockType.ORE) -> Node:
	var body: Node = world.spawn_debris(material, world.to_global(Vector3(5.5, 1.25, 5.5)))
	body.sleeping = true
	body.set_physics_process(false)
	return body


func _resources(world: Node) -> Array[Node]:
	var result: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up:
			result.append(body)
	return result


func _tick(world: Node) -> void:
	world._physics_process(DT)
	world.get_node("WorkerAI")._physics_process(DT)


func _test_no_unbuilt_storage() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var warehouse: Node = world.get_warehouse()
	var manager: Node = world.get_node("TaskManager")
	var body := _loose(world)
	_check(not warehouse.is_active() and warehouse.get_stockpile_cells().is_empty(),
		"no ID10 means no invisible fallback warehouse")
	_check(manager.add_haul_task(body) == -1 and manager.tasks.is_empty(),
		"sleeping loose resources cannot advertise HAUL before a stockpile exists")
	_check(world.deposit_resource(Catalog.BlockType.ORE) == null and warehouse.total_count() == 0,
		"no warehouse means no remote deposit or fabricated stored resource")
	_check(world.place_blueprint(TARGET, STOCKPILE, 1), "stockpile blueprint can be planned")
	_check(not warehouse.is_active() and manager.add_haul_task(body) == -1,
		"a ghost stockpile cannot receive hauling or activate inventory")
	scene.free()


func _test_loose_reservations() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var body := _loose(world, Catalog.BlockType.WOOD_PLANK)
	world.place_blueprint(TARGET, STOCKPILE, 0)
	world.place_blueprint(TARGET + Vector3i.RIGHT * 2, STOCKPILE, 0)
	var claimed: Dictionary = manager.get_next_task(TARGET, 101)
	var id: int = claimed.get("id", -1)
	_check(id > 0 and manager.is_build_resource_loose(id) and manager.get_build_resource(id) == body,
		"first builder reserves a concrete sleeping loose material without needing HAUL")
	_check(manager.get_next_task(TARGET, 202).is_empty(),
		"a second builder cannot promise the same loose material")
	_check(manager.take_build_resource(id, 202) == Catalog.BlockType.AIR and not body.picked_up,
		"another owner cannot withdraw the reserved bootstrap item")
	_check(manager.release_task(id, 101) and manager.get_build_resource(id) == null,
		"canceling a fetch releases its loose reservation without moving the item")
	claimed = manager.get_next_task(TARGET, 202)
	id = claimed.get("id", -1)
	body.sleeping = false
	_check(not manager.owns_task(id, 202) and not body.picked_up,
		"a loose item that wakes invalidates BUILD pickup without consuming material")
	body.sleeping = true
	claimed = manager.get_next_task(TARGET, 303)
	id = claimed.get("id", -1)
	_check(manager.take_build_resource(id, 303) == Catalog.BlockType.WOOD_PLANK and body.picked_up and _resources(world).is_empty(),
		"owner consumes exactly the original loose item into construction cargo")
	_check(manager.take_build_resource(id, 303) == Catalog.BlockType.AIR and manager.owns_task(id, 303),
		"a carrying BUILD keeps ownership and cannot withdraw twice")
	manager.release_task(id, 303)
	_check(world.get_warehouse().total_count() == 0 and _resources(world).is_empty(),
		"releasing consumed reservation cannot recreate stock or duplicate cargo")
	scene.free()


func _test_haul_reservation_conflict() -> void:
	var scene := _fixture(true)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var body := _loose(world, Catalog.BlockType.WOOD_PLANK)
	var haul_id: int = manager.add_haul_task(body)
	var hauling: Dictionary = manager.get_next_task(Vector3i(5, 0, 5), 101)
	_check(haul_id > 0 and hauling.get("id", -1) == haul_id, "hauler reserves a concrete loose body")
	world.place_blueprint(TARGET, STOCKPILE, 0)
	_check(manager.get_next_task(TARGET, 202).is_empty(),
		"BUILD cannot take a loose body already reserved by a hauler")
	manager.release_task(haul_id, 101)
	var direct_build: Dictionary = manager.get_next_task(TARGET, 202)
	var id: int = direct_build.get("id", -1)
	_check(direct_build.get("type", -1) == Tasks.TaskType.BUILD and manager.is_build_resource_loose(id),
		"after HAUL releases its claim the nearby BUILD can use the matching ground plank directly")
	_check(manager.get_build_resource(id) == body and manager.add_haul_task(body) == -1,
		"the direct BUILD owns the original physical plank and prevents a conflicting HAUL")
	_check(manager.get_next_task(Vector3i(5, 0, 5), 303).is_empty(),
		"another worker cannot claim the plank reserved by the direct builder")
	manager.release_task(id, 202)
	_check(manager.add_haul_task(body) > 0 and body.is_available(),
		"released material becomes haulable again without spawning another body")
	scene.free()


func _test_stockpile_removal() -> void:
	var scene := _fixture(true)
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	var stored: Node = world.deposit_resource(Catalog.BlockType.GOLD)
	if stored == null:
		_check(false, "completed stockpile accepts physical deposit")
		scene.free()
		return
	stored.sleeping = true
	_check(warehouse.reserve(909) and warehouse.get_reservation_cell(909) == ORIGINAL_STOCKPILE,
		"stored reservations identify their actual built stockpile")
	var loose := _loose(world)
	var hauling: Dictionary = manager.get_next_task(Vector3i(5, 0, 5), 808) if manager.add_haul_task(loose) > 0 else {}
	world.request_remove_voxel(ORIGINAL_STOCKPILE)
	world._physics_process(0.0)
	_check(not warehouse.is_active() and warehouse.total_count() == 0 and not stored.stored,
		"destroying the last stockpile releases physical contents back into the world")
	_check(not warehouse.has_reservation(909) and warehouse.take_reserved(909) == Catalog.BlockType.AIR,
		"a destroyed stockpile cannot fulfill a stale inventory reservation")
	_check(not manager.owns_task(hauling.get("id", -1), 808),
		"a reserved HAUL loses ownership after the last destination disappears")
	_check(manager.add_haul_task(loose) == -1 and world.deposit_resource(Catalog.BlockType.ORE, ORIGINAL_STOCKPILE) == null,
		"removed stockpile coordinates remain ineligible for future deliveries")
	scene.free()


func _test_bootstrap_interrupt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var body := _loose(world, Catalog.BlockType.WOOD_PLANK)
	worker.move_speed = 10.0
	world.place_blueprint(TARGET, STOCKPILE, 0)
	for frame in range(360):
		_tick(world)
		if worker.carried_material > Catalog.BlockType.AIR:
			break
	_check(worker.carried_material == Catalog.BlockType.WOOD_PLANK and body.picked_up,
		"autonomous worker fetches a loose bootstrap item before construction")
	worker.abort_task("Test bootstrap interruption")
	var resources := _resources(world)
	_check(worker.carried_material == Catalog.BlockType.AIR and resources.size() == 1 and resources[0].material_id == Catalog.BlockType.WOOD_PLANK,
		"interrupting bootstrap restores exactly the carried physical material")
	_check(not world.get_warehouse().is_active() and world.has_blueprint(TARGET),
		"interrupted stockpile remains a blueprint and never activates HAUL")
	scene.free()


func _test_bootstrap_completion() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.move_speed = 10.0
	_loose(world, Catalog.BlockType.WOOD_PLANK)
	world.place_blueprint(TARGET, STOCKPILE, 2)
	for frame in range(900):
		_tick(world)
		if not world.has_blueprint(TARGET):
			break
	_check(world.get_voxel_material(TARGET) == STOCKPILE and not world.has_blueprint(TARGET),
		"autonomous bootstrap commits requested stockpile ID from a loose plank")
	_check(world.get_warehouse().has_stockpile(TARGET) and worker.carried_material == Catalog.BlockType.AIR,
		"only completed stockpile activates inventory and clears construction cargo")
	var loose := _loose(world, Catalog.BlockType.GOLD)
	_check(manager.add_haul_task(loose) > 0, "newly completed stockpile enables HAUL registration")
	var saw_haul := false
	for frame in range(900):
		_tick(world)
		saw_haul = saw_haul or worker.state == Worker.State.HAULING
		if world.get_warehouse().total_count() == 1:
			break
	var delivered := _resources(world)
	_check(saw_haul and world.get_warehouse().total_count() == 1 and delivered.size() == 1
		and worker.current_cell != TARGET
		and world.get_warehouse().can_access_from(TARGET, worker.current_cell, delivered[0]),
		"post-bootstrap hauling serves the new stockpile from an adjacent reachable stance")
	_check(not world.get_node("VoxelPathfinder").is_walkable(TARGET),
		"the first delivered resource blocks passage over its stockpile plate")
	_check(_resources(world).size() == 1 and worker.carried_material == Catalog.BlockType.AIR,
		"bootstrap plus first delivery preserve one material per built object or live resource")
	scene.free()


func _test_multiple_stockpiles() -> void:
	var scene := _fixture(true)
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var second := Vector3i(10, 1, 8)
	world.place_blueprint(second, STOCKPILE, 0)
	_check(world.commit_build(second, Catalog.BlockType.WOOD_PLANK), "second actual stockpile can be completed")
	_check(world.get_warehouse().get_stockpile_cells().size() == 2,
		"inventory discovers all built stockpiles")
	var body: Node = world.deposit_resource(Catalog.BlockType.GOLD, second)
	_check(body != null and world.to_local(body.global_position).distance_to(Vector3(second)) < 2.0,
		"explicit delivery uses the selected stockpile's local storage area")
	_check(worker._select_warehouse(Vector3i(11, 0, 8)) == second,
		"worker chooses the nearest reachable stockpile rather than a fixed coordinate")
	world.request_remove_voxel(second)
	world._physics_process(0.0)
	_check(world.get_warehouse().get_stockpile_cells() == [ORIGINAL_STOCKPILE],
		"removing one stockpile preserves other active destinations")
	_check(worker._select_warehouse(Vector3i(11, 0, 8)) == ORIGINAL_STOCKPILE,
		"worker falls back to the surviving reachable built stockpile")
	scene.free()


func _on_tasks_changed() -> void:
	_signals += 1


func _test_quarry_batch() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var cells: Array[Vector3i] = [Vector3i(9, 1, 5), Vector3i(10, 1, 5),
		Vector3i(9, 1, 5), Vector3i(-1, 2, 0), Vector3i(9, 10, 5)]
	_signals = 0
	manager.tasks_changed.connect(_on_tasks_changed)
	_check(manager.add_mine_tasks(cells) == 2 and manager.tasks.size() == 2 and _signals == 1,
		"quarry batch deduplicates solid cells, rejects invalid cells and emits once")
	_check(manager.add_mine_tasks(cells) == 0 and _signals == 1,
		"reconfirming the same quarry cannot duplicate tasks or notifications")
	scene.free()
