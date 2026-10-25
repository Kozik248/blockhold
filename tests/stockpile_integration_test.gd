extends SceneTree
## --headless --path . --log-file .godot/stockpile-integration.log --script res://tests/stockpile_integration_test.gd
## Physical stock, per-cell navigation masks and autonomous adjacent access.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const DEPOT := Vector3i(2, 0, 2)
const DT := 1.0 / 60.0

var _checks := 0
var _failures := 0
var _completed_sections := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_last_resource_opens_cell()
	_test_adjacent_ownership_and_movement()
	_test_active_route_avoids_new_stock()
	_test_recessed_resource_access()
	await _test_jolt_flat_plate()
	await _test_autonomous_bootstrap_and_build()
	_check(_completed_sections == 6, "all integration sections reached completion without a script error")
	print("%s: stockpile integration (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture(preset: int = 3) -> Node:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = preset
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_warehouse().set_physics_process(false)
	return scene


func _build_depot(world: Node, cell: Vector3i) -> bool:
	if not world.place_blueprint(cell, Catalog.BlockType.STOCKPILE):
		return false
	return world.commit_build(cell, Catalog.build_material(Catalog.BlockType.STOCKPILE))


func _stock(world: Node, cell: Vector3i, material: Catalog.BlockType = Catalog.BlockType.STONE) -> Node:
	var body: Node = world.deposit_resource(material, cell)
	if body != null:
		# Mask tests isolate state changes; Jolt verifies frozen storage below.
		body.sleeping = true
		body.freeze = true
	return body


func _tick(world: Node) -> void:
	world._physics_process(DT)
	world.get_node("WorkerAI")._physics_process(DT)
	world.get_warehouse().refresh_now()


func _test_last_resource_opens_cell() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inventory: Node = world.get_warehouse()
	var nav: Node = world.get_node("VoxelPathfinder")
	var changes: Array = []
	inventory.occupancy_changed.connect(func(cells: Array[Vector3i]) -> void: changes.append(cells.duplicate()))
	_check(nav.is_walkable(DEPOT) and nav.astar.has_point(Integrity.index_of(DEPOT)), "empty stockpile is a real A* surface")
	_check(is_equal_approx(nav.surface_position(DEPOT).y, DEPOT.y + 0.15), "navigation surface follows the flat 0.15m plate")
	var initial_revision: int = nav.occupancy_revision
	var first := _stock(world, DEPOT, Catalog.BlockType.STONE)
	_check(first != null, "first resource can be deposited on an empty flat stockpile")
	if first == null:
		scene.free()
		return
	_check(first.stored and inventory.get_occupied_cells() == [DEPOT], "physical stored body owns precisely its stockpile cell")
	_check(not nav.is_walkable(DEPOT) and not nav.astar.has_point(Integrity.index_of(DEPOT)), "deposit removes its A* point synchronously")
	_check(nav.occupancy_revision > initial_revision and changes.size() == 1 and DEPOT in changes[0], "first body emits a cell change and increments occupancy revision")
	var full_revision: int = nav.occupancy_revision
	var second := _stock(world, DEPOT, Catalog.BlockType.STONE)
	_check(second != null and inventory.total_count() == 2, "two resources of the same type fit into one ordered stack")
	_check(nav.occupancy_revision == full_revision and changes.size() == 1, "additional stock does not issue redundant graph changes")
	var start := Vector3i(3, 0, 2)
	var access: Vector3i = inventory.get_access_cell(DEPOT, start, first)
	_check(access != DEPOT and nav.is_walkable(access) and inventory.can_access_from(DEPOT, access, first), "full stockpile remains reachable from a walkable neighbor")
	_check(inventory.reserve(9001, start), "resource can be reserved while the stockpile itself is blocked")
	_check(inventory.take_reserved(9001) > Catalog.BlockType.AIR and inventory.total_count() == 1, "taking the first body updates physical stock immediately")
	_check(not nav.is_walkable(DEPOT) and nav.occupancy_revision == full_revision, "removing one of two resources keeps the cell blocked")
	_check(inventory.reserve(9002, start) and inventory.take_reserved(9002) > Catalog.BlockType.AIR, "last remaining body can be withdrawn from the neighboring cell")
	_check(inventory.total_count() == 0 and inventory.get_occupied_cells().is_empty(), "last withdrawal clears occupancy before queued deletion runs")
	_check(nav.is_walkable(DEPOT) and nav.astar.has_point(Integrity.index_of(DEPOT)), "last withdrawal restores stockpile A* point")
	_check(not nav.find_path(start, DEPOT).is_empty() and changes.size() == 2 and DEPOT in changes[1], "restored stockpile reconnects its navigation edges")
	_check(world.get_voxel_material(DEPOT) == Catalog.BlockType.STOCKPILE, "stock changes preserve the physical stockpile building")
	scene.free()
	_completed_sections += 1


func _test_adjacent_ownership_and_movement() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inventory: Node = world.get_warehouse()
	var nav: Node = world.get_node("VoxelPathfinder")
	var a := Vector3i(6, 1, 7)
	var b := Vector3i(7, 1, 7)
	_check(_build_depot(world, a) and _build_depot(world, b), "adjacent independently built stockpiles are registered")
	var body := _stock(world, a)
	_check(body != null, "raised flat stockpile accepts physical stock")
	if body == null:
		scene.free()
		return
	_check(inventory.get_occupied_cells() == [a] and nav.is_walkable(b), "resource near a shared border never occupies the adjacent stockpile")
	var changes: Array = []
	inventory.occupancy_changed.connect(func(cells: Array[Vector3i]) -> void: changes.append(cells.duplicate()))
	var revision: int = nav.occupancy_revision
	body.global_position = world.to_global(Vector3(b) + Vector3(0.5, 0.35, 0.5))
	inventory.refresh_now()
	_check(inventory.total_count() == 1 and body.stored, "moving stock between cells preserves total count and stored status")
	_check(inventory.get_occupied_cells() == [b] and nav.is_walkable(a) and not nav.is_walkable(b), "same-total movement updates both cell masks")
	_check(nav.occupancy_revision > revision and changes.size() == 1 and a in changes[0] and b in changes[0], "same-total movement emits both affected cells in one refresh")
	var another := _stock(world, a, Catalog.BlockType.ORE)
	_check(another != null and inventory.total_count() == 2 and inventory.get_occupied_cells().size() == 2, "each adjacent stockpile owns its separate resource")
	_check(inventory.reserve(9010, Vector3i(8, 0, 7)) and inventory.get_reservation_cell(9010) == b, "reservation selects the physically closest accessible stockpile")
	_check(inventory.take_reserved(9010) == Catalog.BlockType.STONE and nav.is_walkable(b) and not nav.is_walkable(a), "withdrawing from one stockpile leaves its occupied neighbor blocked")
	if another != null:
		another.global_position = world.to_global(Vector3(10.5, 1.3, 10.5))
		inventory.refresh_now()
		_check(not another.stored and inventory.get_occupied_cells().is_empty() and nav.is_walkable(a), "resource pushed outside every stockpile releases its cell and becomes loose")
	scene.free()
	_completed_sections += 1


func _test_active_route_avoids_new_stock() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var nav: Node = world.get_node("VoxelPathfinder")
	worker.autonomy_enabled = false
	worker.move_speed = 10.0
	var start := Vector3i(5, 0, 2)
	var target := Vector3i(1, 0, 2)
	worker.reset_to(start)
	_check(DEPOT in nav.find_path(start, target), "initial route crosses the empty stockpile")
	_check(worker.move_to(target), "worker starts an existing route past the stockpile")
	_check(_stock(world, DEPOT) != null, "new stock can block a future route segment")
	var entered_occupied := false
	for frame in range(240):
		worker._physics_process(DT)
		entered_occupied = entered_occupied or worker.current_cell == DEPOT
		if not worker.is_moving:
			break
	_check(not entered_occupied, "worker never enters the newly occupied stockpile")
	_check(worker.current_cell == target, "worker automatically resumes toward the same destination on an alternate route")
	scene.free()
	_completed_sections += 1


func _test_recessed_resource_access() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inventory: Node = world.get_warehouse()
	var body := _stock(world, DEPOT, Catalog.BlockType.SWORD)
	_check(body != null, "a physical sword can be stored on the recessed starting plate")
	if body == null:
		scene.free()
		return
	# Real Jolt places a flat sword at plate top + half its 0.12m height.
	for x in [0.28, 0.72]:
		for z in [0.28, 0.72]:
			body.global_position = world.to_global(Vector3(DEPOT) + Vector3(x, 0.21, z))
			var access: Vector3i = inventory.get_access_cell(DEPOT, Vector3i(3, 0, 2), body)
			_check(access != Vector3i(-1, -1, -1), "settled sword in every low plate slot remains retrievable over the terrain lip")
	var stand := Vector3i(3, 0, 2)
	var hand: Vector3 = world.get_node("VoxelPathfinder").surface_position(stand) + Vector3.UP * 0.85
	var target: Vector3 = world.to_local(body.global_position)
	_check(not inventory._clear_reach_segment(hand, target), "regression fixture actually obstructs the direct reach through terrain")
	world.voxels[Integrity.index_of(DEPOT + Vector3i.UP)] = Catalog.BlockType.STONE
	_check(not inventory.can_access_from(DEPOT, stand, body), "solid roof blocks the bent reach too; access cannot pass through geometry")
	scene.free()
	_completed_sections += 1


func _test_jolt_flat_plate() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var cell := Vector3i(6, 1, 7)
	_check(_build_depot(world, cell), "physics test builds its own flat stockpile above the floor")
	await physics_frame
	await physics_frame
	var body: Node = world.deposit_resource(Catalog.BlockType.STONE, cell)
	_check(body != null, "flat stockpile has a valid physical drop slot")
	if body == null:
		scene.free()
		return
	for frame in range(240):
		await physics_frame
		if frame > 30 and body.sleeping:
			break
	world.get_warehouse().refresh_now()
	var local: Vector3 = world.to_local(body.global_position)
	_check(body.sleeping and body.freeze, "deposited resource remains frozen and sleeping under Jolt")
	_check(absf(local.y - (cell.y + 0.15 + 0.2)) < 0.05, "resource rests on plate top at y+0.15 with its 0.2m half-height")
	_check(local.x >= cell.x and local.x < cell.x + 1.0 and local.z >= cell.z and local.z < cell.z + 1.0, "real physics keeps first resource inside the stockpile footprint")
	_check(body.stored and world.get_warehouse().total_count() == 1 and not world.get_node("VoxelPathfinder").is_walkable(cell), "settled stock remains counted and blocks exactly its flat plate")
	scene.free()
	_completed_sections += 1


func _test_autonomous_bootstrap_and_build() -> void:
	var scene := _fixture(6)
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var nav: Node = world.get_node("VoxelPathfinder")
	var inventory: Node = world.get_warehouse()
	# Isolate the bootstrap contract from whichever starter bundle the demo uses.
	# One plank pays for the first stockpile; two stones remain for HAUL + BUILD.
	for body in world.get_node("Debris").get_children():
		body.free()
	for index in range(3):
		world.spawn_debris(Catalog.BlockType.WOOD_PLANK if index == 0 else 2,
			world.to_global(Vector3(4.5 + index * 0.45, 5.25, 8.5)))
	worker.move_speed = 10.0
	worker.autonomy_enabled = true
	var depot := Vector3i(6, 5, 8)
	var target := Vector3i(9, 5, 8)
	_check(not inventory.is_active(), "bootstrap starts without an existing stockpile")
	_check(world.place_blueprint(depot, Catalog.BlockType.STOCKPILE), "first stockpile can be planned using loose starting resources")
	var saw_haul := false
	var stood_on_stock := false
	for frame in range(1200):
		await physics_frame
		_tick(world)
		saw_haul = saw_haul or worker.state == Worker.State.HAULING
		if inventory.total_count() > 0:
			stood_on_stock = stood_on_stock or worker.current_cell == depot
		if world.get_voxel_material(depot) == Catalog.BlockType.STOCKPILE and inventory.total_count() == 2 and worker.state == Worker.State.IDLE:
			break
	_check(world.get_voxel_material(depot) == Catalog.BlockType.STOCKPILE and not world.has_blueprint(depot), "worker builds first flat stockpile autonomously from its required loose plank")
	_check(saw_haul and inventory.total_count() == 2, "worker hauls the other two loose resources into the newly built stockpile")
	_check(not stood_on_stock and not nav.is_walkable(depot), "worker deposits from neighboring walkable surfaces and never stands inside stored stock")
	_check(world.place_blueprint(target, Catalog.BlockType.STONE), "subsequent construction can request material from occupied stockpile")
	var retrieved_from_neighbor := false
	for frame in range(720):
		await physics_frame
		_tick(world)
		if inventory.total_count() == 1 and worker.carried_material > Catalog.BlockType.AIR:
			retrieved_from_neighbor = worker.current_cell != depot and nav.is_walkable(worker.current_cell)
		if world.get_voxel_material(target) == Catalog.BlockType.STONE:
			break
	_check(retrieved_from_neighbor, "builder retrieves reserved stock while standing on an accessible neighbor")
	_check(world.get_voxel_material(target) == Catalog.BlockType.STONE and not world.has_blueprint(target), "BUILD completes after fetching from blocked stockpile")
	_check(inventory.total_count() == 1 and not nav.is_walkable(depot), "one consumed resource leaves the remaining physical stock and its mask intact")
	scene.free()
	_completed_sections += 1
