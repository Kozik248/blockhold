extends SceneTree
## Real Jolt settling plus the same pickup/deposit/reservation API used by workers.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const StockpileFixture = preload("res://tests/stockpile_fixture.gd")
const Debris = preload("res://scripts/economy/debris_block.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const DT := 1.0 / 60.0
const STOCKPILE := Vector3i(2, 0, 2)
const MATERIALS: Array[Catalog.BlockType] = [Catalog.BlockType.STONE, Catalog.BlockType.ORE, Catalog.BlockType.WOOD_LOG]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_definitions_and_full_collapse()
	await _test_settle_pickup_and_stockpile()
	await _test_autonomous_log_delivery()
	if _failures == 0:
		print("PASS: resource types (%d checks)." % _checks)
	else:
		printerr("FAIL: resource types: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	return scene


func _live_resources(world: Node) -> Array[Node]:
	var result: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up:
			result.append(body)
	return result


func _test_definitions_and_full_collapse() -> void:
	_check(Catalog.resource_material(Catalog.BlockType.WOOD_LOG) == Catalog.BlockType.WOOD_LOG and not Catalog.is_buildable(Catalog.BlockType.WOOD_LOG),
		"wood is a transport resource, never a buildable voxel ID")
	_check(Catalog.resource_visual_material(Catalog.BlockType.ORE).metallic > 0.5
		and Catalog.terrain_material(Catalog.BlockType.ORE).metallic > 0.5,
		"both ore chunks and ore terrain have a metallic material")
	_check(Catalog.resource_mesh(Catalog.BlockType.STONE) is BoxMesh and Catalog.resource_mesh(Catalog.BlockType.ORE) is SphereMesh
		and Catalog.resource_mesh(Catalog.BlockType.WOOD_LOG) is ArrayMesh,
		"stone, ore and logs have distinct recognizable silhouettes")
	for material in MATERIALS:
		var body := Debris.new()
		body.configure(Catalog.resource_mesh(material), Catalog.resource_shape(material))
		body.configure_resource(null, null, material)
		var expected: int = MATERIALS.find(material)
		_check(body.resource_type == expected and body.material_id == material,
			"enum and transport key agree for material %d" % material)
		var shape := body.get_node("CollisionShape3D").shape as BoxShape3D
		var mesh: Mesh = body.get_node("MeshInstance3D").mesh
		var bounds := mesh.get_aabb()
		_check(shape.size.x <= 0.401 and shape.size.y <= 0.401 and shape.size.z <= 0.401
			and bounds.size.x <= shape.size.x + 0.001
			and bounds.size.y <= shape.size.y + 0.001
			and bounds.size.z <= shape.size.z + 0.001,
			"resource silhouette fits conservative collision and existing warehouse slots")
		body.free()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	var full := Debris.new()
	full.configure(mesh, shape)
	full.configure_resource(null, null, Catalog.BlockType.ORE)
	_check(full.get_node("MeshInstance3D").mesh == mesh
		and full.get_node("CollisionShape3D").shape == shape,
		"full collapsed voxel retains exact original visual and physical size")
	full.configure_resource(null, null, Catalog.BlockType.AIR)
	full.sleeping = true
	_check(not full.is_available() and full.take() == Catalog.BlockType.AIR,
		"inert fallen earth cannot manufacture a transport material")
	full.free()


func _test_settle_pickup_and_stockpile() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var manager: Node = world.get_node("TaskManager")
	var warehouse: Node = world.get_warehouse()
	var bodies: Array[Node] = []
	for index in range(MATERIALS.size()):
		var material: Catalog.BlockType = MATERIALS[index] as Catalog.BlockType
		var body: Node = world.spawn_debris(material,
			world.to_global(Vector3(5.2 + index * 0.7, 2.0, 5.5)))
		bodies.append(body)
		_check(not body.sleeping and not body.is_available(), "new typed resource starts in real physics")
	for frame in range(480):
		await physics_frame
		var all_sleeping := true
		for body in bodies:
			all_sleeping = all_sleeping and body.sleeping
		if all_sleeping and manager.tasks.size() == MATERIALS.size():
			break
	_check(manager.tasks.size() == 3, "Jolt settling registers one HAUL for every typed resource")
	for index in range(bodies.size()):
		var body: Node = bodies[index]
		var material: Catalog.BlockType = MATERIALS[index] as Catalog.BlockType
		_check(body.sleeping and body.is_available(), "resource %d settles and becomes collectible" % material)
		var matched := false
		for task: Dictionary in manager.tasks:
			matched = matched or (task.type == Tasks.TaskType.HAUL and manager.get_resource(task) == body)
		_check(matched, "HAUL references the exact physical resource, not just its type")
		var picked: int = body.take()
		_check(picked == material and body.take() == Catalog.BlockType.AIR, "pickup conserves material and cannot be duplicated")
		var stored: Node = StockpileFixture.deposit(world, picked)
		_check(stored != null and stored.stored and stored.material_id == material,
			"deposit preserves the picked resource type")
	_check(manager.tasks.is_empty(), "stored deliveries do not restart the HAUL loop")
	for frame in range(480):
		await physics_frame
		if warehouse.available_count() == 3:
			break
	var counts: Dictionary = warehouse.count_by_material()
	_check(counts == {Catalog.BlockType.STONE: 1, Catalog.BlockType.ORE: 1, Catalog.BlockType.WOOD_LOG: 1} and warehouse.total_count() == 3,
		"physical warehouse count distinguishes stone, ore and wood")
	_check(warehouse.available_count() == 3 and warehouse.get_occupied_cells().size() == 3,
		"three resource types remain available on three separate typed pallets")
	_check(manager.tasks.is_empty(), "sleeping stored logs never advertise recursive hauling")
	_check(warehouse.reserve(70001), "stored materials support the existing exclusive reservation API")
	var reserved: Node = warehouse.get_reserved_resource(70001)
	var expected_material: Catalog.BlockType = reserved.material_id as Catalog.BlockType if reserved != null else Catalog.BlockType.AIR
	_check(reserved != null and warehouse.count_by_material() == counts,
		"reservation leaves per-type physical inventory unchanged")
	_check(warehouse.take_reserved(70001) == expected_material
		and warehouse.take_reserved(70001) == Catalog.BlockType.AIR,
		"reserved pickup returns the exact original material only once")
	_check(warehouse.material_count(expected_material) == 0 and warehouse.total_count() == 2,
		"consuming one stored item decrements only its own type")
	scene.free()


func _test_autonomous_log_delivery() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var warehouse: Node = world.get_warehouse()
	worker.move_speed = 12.0
	world.spawn_debris(Catalog.BlockType.WOOD_LOG, world.to_global(Vector3(5.5, 1.8, 4.5)))
	var saw_log_cargo := false
	for frame in range(900):
		await physics_frame
		world._physics_process(DT)
		worker._physics_process(DT)
		saw_log_cargo = saw_log_cargo or worker.carried_material == Catalog.BlockType.WOOD_LOG
		if warehouse.material_count(Catalog.BlockType.WOOD_LOG) == 1:
			break
	_check(saw_log_cargo, "worker picks up a settled wood log into typed cargo")
	_check(warehouse.material_count(Catalog.BlockType.WOOD_LOG) == 1 and worker.carried_material == Catalog.BlockType.AIR,
		"autonomous HAUL delivers a log without converting it into stone")
	var live := _live_resources(world)
	_check(live.size() == 1 and live[0].stored and live[0].resource_type == Debris.ResourceType.WOOD_LOG,
		"one physical log survives the entire autonomous pickup/carry/deposit cycle")
	scene.free()
