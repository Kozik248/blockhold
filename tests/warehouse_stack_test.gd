extends SceneTree
## Real bodies, typed capacity, exact stacking, reservation compaction and Jolt.
const Catalog = preload("res://scripts/block_catalog.gd")
const Worker = preload("res://scripts/worker_ai.gd")
const PLATE := Vector3i(2, 0, 2)
const OTHER := Vector3i(4, 0, 2)
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var sections := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for material: Catalog.BlockType in [Catalog.BlockType.STONE, Catalog.BlockType.ORE, Catalog.BlockType.WOOD_LOG, Catalog.BlockType.WOOD_PLANK, Catalog.BlockType.SWORD]:
		_test_type_capacity_and_compaction(material)
	_test_rejected_admission_and_obstruction()
	_test_pallet_destruction()
	_test_delivery_race()
	_test_no_storage_keeps_physical_cargo()
	_test_transport_credit()
	_test_building_cannot_intersect_stock()
	await _test_jolt_stability()
	_check(sections == 12, "every stack test section reached completion")
	print("%s: warehouse stacks (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_warehouse().set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	return scene


func _add_plate(world: Node, cell: Vector3i) -> void:
	world._register_block(cell, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	world._rebuild_static()
	var dirty: Array[Vector3i] = [cell]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, dirty)


func _height(material: Catalog.BlockType) -> float:
	return (Catalog.resource_shape(material) as BoxShape3D).size.y


func _expected(world: Node, cell: Vector3i, material: Catalog.BlockType, slot: int) -> Vector3:
	return world.to_global(Vector3(cell) + Vector3(0.5,
		Catalog.STOCKPILE_HEIGHT + _height(material) * 0.5 + slot * (_height(material) + WarehouseInventory.STACK_GAP), 0.5))


func _test_type_capacity_and_compaction(material: Catalog.BlockType) -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inv: Node = world.get_warehouse()
	var nav: Node = world.get_node("VoxelPathfinder")
	var initial_revision: int = nav.occupancy_revision
	var items: Array[Node] = []
	_check(inv.get_stack(PLATE).stored_type == -1 and inv.get_stack(PLATE).current_count == 0, "built empty tile has neutral type/count")
	for i in range(4):
		_check(inv.next_drop_position(PLATE, material).is_equal_approx(_expected(world, PLATE, material, i)), "drop predicts canonical model height")
		var body: Node = world.deposit_resource(material, PLATE)
		_check(body != null, "typed delivery accepts slot %d" % i)
		if body == null:
			scene.free()
			return
		items.append(body)
		_check(body.global_position.is_equal_approx(_expected(world, PLATE, material, i)), "delivery is centered at exact stack height")
		_check(body.freeze and body.sleeping and body.freeze_mode == RigidBody3D.FREEZE_MODE_STATIC, "stored body immediately freezes and sleeps")
		_check(not body.is_available(), "stored resource cannot create a loose HAUL")
		var stack: Dictionary = inv.get_stack(PLATE)
		_check(stack.current_count == i + 1 and stack.items == items and stack.stored_type == body.resource_type, "record tracks live ordered refs and resource enum")
		_check(nav.occupancy_revision == initial_revision + 1 and not nav.is_walkable(PLATE), "only first item changes navigation")
	var foreign := Catalog.BlockType.WOOD_PLANK if material != Catalog.BlockType.WOOD_PLANK else Catalog.BlockType.STONE
	_check(not inv.can_accept(PLATE, foreign) and world.deposit_resource(foreign, PLATE) == null, "different material type never enters existing stack")
	_check(not inv.can_accept(PLATE, material) and world.deposit_resource(material, PLATE) == null, "fifth delivery fails without creating resource")
	_check(inv.total_count() == 4 and world.get_node("Debris").get_child_count() == 4, "no ghost inventory or duplicate physical bodies")
	var access: Vector3i = inv.get_access_cell(PLATE, Vector3i(3, 0, 2), items[3])
	_check(access.x >= 0 and access != PLATE, "top of full stack is reachable from a neighboring tile")
	var materials: Array[int] = [material, material, material, material]
	var tokens: Array[int] = inv.reserve_batch(500, materials)
	_check(tokens.size() == 4 and inv.get_stack(PLATE).current_count == 4, "reservations keep all four physical capacity slots occupied")
	if tokens.size() != 4:
		scene.free()
		return
	_check(inv.take_reserved(tokens[1], material) == material, "middle reserved item is consumed once")
	_check(inv.take_reserved(tokens[1], material) == Catalog.BlockType.AIR, "same receipt cannot consume twice")
	var expected_refs: Array[Node] = [items[0], items[2], items[3]]
	_check(inv.get_stack(PLATE).items == expected_refs and inv.get_stack(PLATE).current_count == 3, "middle withdrawal preserves remaining references")
	for i in range(3):
		_check(expected_refs[i].global_position.is_equal_approx(_expected(world, PLATE, material, i)), "remaining bodies compact without holes")
	_check(not nav.is_walkable(PLATE) and nav.occupancy_revision == initial_revision + 1, "partial withdrawal keeps navigation blocked")
	for i in [0, 2, 3]:
		_check(inv.take_reserved(tokens[i], material) == material, "other reserved receipts survive compaction")
	_check(inv.get_stack(PLATE).stored_type == -1 and inv.get_stack(PLATE).current_count == 0 and inv.get_stack(PLATE).items.is_empty(), "last item resets tile type and references")
	_check(nav.is_walkable(PLATE) and nav.occupancy_revision == initial_revision + 2, "last item restores navigation exactly once")
	_check(world.deposit_resource(foreign, PLATE) != null, "empty tile can switch resource category")
	scene.free()
	sections += 1


func _test_rejected_admission_and_obstruction() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inv: Node = world.get_warehouse()
	for i in range(4):
		world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	var overflow: Node = world.spawn_debris(Catalog.BlockType.STONE, _expected(world, PLATE, Catalog.BlockType.STONE, 0), true)
	var foreign: Node = world.spawn_debris(Catalog.BlockType.WOOD_LOG, _expected(world, PLATE, Catalog.BlockType.WOOD_LOG, 0), true)
	var admitted: bool = inv.register_stored(overflow, PLATE)
	inv.refresh_now()
	_check(not admitted and inv.total_count() == 4 and inv.get_stack(PLATE).current_count == 4, "direct registration cannot bypass max four")
	var released_materials: Dictionary = {}
	for body in world.get_node("Debris").get_children():
		if body is DebrisBlock and not body.stored and not body.picked_up and not body.freeze:
			released_materials[body.material_id] = int(released_materials.get(body.material_id, 0)) + 1
	_check(overflow.picked_up and not overflow.stored and int(released_materials.get(Catalog.BlockType.STONE, 0)) == 1,
		"rejected excess retires the visual record and regains physical gravity without loss")
	_check(foreign.picked_up and not foreign.stored and int(released_materials.get(Catalog.BlockType.WOOD_LOG, 0)) == 1,
		"rejected wrong type rematerializes exactly one pooled physical resource")
	scene.free()
	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	inv = world.get_warehouse()
	var rubble: Node = world.spawn_debris(Catalog.BlockType.STONE, _expected(world, PLATE, Catalog.BlockType.STONE, 0))
	rubble.freeze = true
	_check(world.deposit_resource(Catalog.BlockType.STONE, PLATE) == null and inv.total_count() == 0, "loose rubble obstructs canonical bottom slot without fabricated stock")
	scene.free()
	sections += 1


func _test_pallet_destruction() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inv: Node = world.get_warehouse()
	var bodies: Array[Node] = []
	var expected_positions: Array[Vector3] = []
	for i in range(4):
		bodies.append(world.deposit_resource(Catalog.BlockType.WOOD_LOG, PLATE))
		expected_positions.append(bodies[-1].global_position)
	_check(inv.reserve(600, WarehouseInventory.INVALID_CELL, Catalog.BlockType.WOOD_LOG), "demolition test holds a real material receipt")
	world.request_remove_voxel(PLATE)
	world._physics_process(DT) # request_remove_voxel queues a main-thread transaction.
	_check(not inv.has_stockpile(PLATE) and inv.total_count() == 0 and not inv.has_reservation(600), "destroyed pallet removes stack and its reservation")
	var loose_logs: Array[Node3D] = []
	for body in world.get_node("Debris").get_children():
		if body is DebrisBlock and body.material_id == Catalog.BlockType.WOOD_LOG and not body.picked_up and not body.stored:
			loose_logs.append(body)
	_check(loose_logs.size() == 4, "demolition rematerializes all four stored resources as pooled physical logs")
	for i in range(bodies.size()):
		var found := false
		for body in loose_logs:
			if body.global_position.is_equal_approx(expected_positions[i]) and not body.freeze and not body.sleeping:
				found = true
		_check(bodies[i].picked_up and not bodies[i].stored and found,
			"demolition retires the visual record and restores physical material at its exact stack position")
	scene.free()
	sections += 1


func _test_delivery_race() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inv: Node = world.get_warehouse()
	var worker: Node = world.get_node("WorkerAI")
	_add_plate(world, OTHER)
	for i in range(4):
		world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	worker.reset_to(Vector3i(3, 0, 2))
	worker.state = Worker.State.HAULING
	worker.carried_material = Catalog.BlockType.STONE
	worker._warehouse = PLATE # Target was chosen before another worker filled it.
	worker.autonomy_enabled = true
	for tick in range(600):
		worker._physics_process(DT)
		if worker.state == Worker.State.IDLE and worker.carried_material == Catalog.BlockType.AIR:
			break
	_check(inv.get_stack(PLATE).current_count == 4 and inv.get_stack(OTHER).current_count == 1, "late full destination reroutes delivery to compatible free pallet")
	_check(worker.carried_material == Catalog.BlockType.AIR and worker.last_interrupt_reason.is_empty() and inv.total_count() == 5, "reroute preserves cargo and finishes without duplication/interruption")
	scene.free()
	sections += 1


func _test_no_storage_keeps_physical_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	for i in range(4):
		world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	worker.reset_to(Vector3i(3, 0, 2))
	worker.state = Worker.State.HAULING
	worker.carried_material = Catalog.BlockType.ORE
	worker._warehouse = PLATE
	worker.autonomy_enabled = true
	worker._physics_process(DT)
	var loose := 0
	for body: Node in world.get_node("Debris").get_children():
		if not body.stored and not body.picked_up and body.material_id == Catalog.BlockType.ORE:
			loose += 1
	_check(worker.state == Worker.State.IDLE and worker.carried_material == Catalog.BlockType.AIR and loose == 1, "no compatible storage drops exactly one physical cargo")
	_check(world.get_warehouse().total_count() == 4, "failed cargo delivery does not alter full stack")
	scene.free()
	sections += 1


func _test_transport_credit() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	worker.state = Worker.State.HAULING
	worker.current_task = {} # Real HAUL clears source task as soon as picked up.
	worker.carried_material = Catalog.BlockType.WOOD_PLANK
	_check(world.get_node("TaskManager")._dependency_supply().get(Catalog.BlockType.WOOD_PLANK, 0) == 1, "transported plank counts once toward auto craft dependencies")
	scene.free()
	sections += 1


func _test_building_cannot_intersect_stock() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inv: Node = world.get_warehouse()
	for i in range(4):
		world.deposit_resource(Catalog.BlockType.STONE, PLATE)
	var roof := PLATE + Vector3i.UP
	_check(world.place_blueprint(roof, Catalog.BlockType.STONE), "upper blueprint can be planned before stock is cleared")
	_check(not world.is_build_ready(roof) and not world.commit_build(roof, Catalog.BlockType.STONE), "solid build cannot intersect frozen stack")
	for i in range(3):
		inv.reserve(700 + i)
		inv.take_reserved(700 + i, Catalog.BlockType.STONE)
	_check(world.is_build_ready(roof) and world.commit_build(roof, Catalog.BlockType.STONE), "build is possible after higher slots are physically cleared")
	_check(inv.total_count() == 1, "nonintersecting lower resource survives roof construction")
	scene.free()
	sections += 1


func _test_jolt_stability() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var cell := Vector3i(6, 1, 7)
	_add_plate(world, cell)
	var bodies: Array[Node] = []
	for i in range(4):
		bodies.append(world.deposit_resource(Catalog.BlockType.WOOD_LOG, cell))
	var impact: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(cell) + Vector3(0.5, 3.0, 0.5)))
	impact.linear_velocity = Vector3.DOWN * 5.0
	for frame in range(90):
		await physics_frame
	for i in range(4):
		_check(bodies[i].global_position.distance_to(_expected(world, cell, Catalog.BlockType.WOOD_LOG, i)) < 0.00001, "Jolt impact cannot tip or translate frozen log stack")
		_check(bodies[i].freeze and bodies[i].sleeping and bodies[i].linear_velocity.is_zero_approx(), "stored log remains frozen asleep with zero velocity")
	_check(world.get_warehouse().get_stack(cell).current_count == 4, "Jolt simulation preserves all four stored references")
	scene.queue_free()
	await process_frame
	sections += 1
