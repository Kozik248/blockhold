extends SceneTree
## Integration of typed plans, whole-object mutations, quarry and real collision.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const ANCHOR := Vector3i(8, 5, 8)
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 6 # Fixture budownictwa ma pięć płaskich warstw.
	root.add_child(scene)
	world.enable_controls = false
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world._clear_debris() # Return physical bodies to the prewarmed pool.
	return scene


func _run() -> void:
	_test_types_and_rotation()
	_test_brick_atomicity()
	_test_quarry_bounds()
	await _test_shape_and_stockpile()
	await _test_built_rack()
	_check(completed, "all asynchronous integration cases completed without script errors")
	print("%s: building tools (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_types_and_rotation() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	for id in Catalog.BUILDABLE_IDS:
		for rotation in range(4):
			var contacts:Array[Vector3i] = []
			for offset:Vector3i in Catalog.required_support_cells(id,rotation):
				var contact := ANCHOR+offset
				_check(world.get_voxel_material(contact) == Catalog.BlockType.AIR and world.get_voxel_material(contact+Vector3i.DOWN) != Catalog.BlockType.AIR,"each explicit end contact has its own real grounded abutment")
				world._register_block(contact,Catalog.BlockType.STONE,0,Catalog.BlockType.STONE)
				contacts.append(contact)
			_check(world.request_blueprint(ANCHOR, id, rotation), "typed plan accepted %d/%d" % [id, rotation])
			var plan: Dictionary = world.get_blueprint_state(ANCHOR)
			_check(plan.get("id") == id and plan.get("rotation") == rotation, "plan retains type and quarter turn")
			var material: Catalog.BlockType = Catalog.build_material(id) as Catalog.BlockType
			var payment: Array[int] = Catalog.build_materials(id)
			_check(world.commit_build(ANCHOR, payment), "worker completion commits typed plan with its full cost")
			for offset in Catalog.footprint(id, rotation):
				var state: Dictionary = world.get_block_state(ANCHOR + offset)
				_check(state.id == id and state.rotation == rotation and state.anchor == ANCHOR and state.material == material,
					"every occupied cell resolves to one typed rotated object and its original resource")
			_check(not world.has_blueprint(ANCHOR), "commit removes ghost")
			world.request_remove_voxel(ANCHOR)
			world._physics_process(0.0)
			for offset in Catalog.footprint(id, rotation):
				_check(world.get_voxel_material(ANCHOR + offset) == Catalog.BlockType.AIR, "whole object is removed")
			var salvage := _salvage_materials(world)
			_check(salvage == payment, "destruction returns exactly the paid material quantities")
			world._clear_debris()
			if not contacts.is_empty():
				for contact:Vector3i in contacts:world.request_remove_voxel(contact)
				world._physics_process(0.0)
				world._clear_debris()
	scene.free()


func _salvage_materials(world: Node) -> Array[int]:
	# Material conservation includes immutable drops waiting for the per-tick
	# activation budget. A completed destruction must never lose its paid input.
	var materials: Array[int] = []
	for resource: Node in world.get_node("Debris").get_children():
		materials.append(int(resource.material_id) as Catalog.BlockType)
	for request: Dictionary in world.get_debris_pool().serialize_pending():
		materials.append(int(request.material_id) as Catalog.BlockType)
	return materials


func _test_brick_atomicity() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var boundary := Vector3i(Integrity.SIZE_X - 1, 5, 8)
	world.voxels[Integrity.index_of(boundary + Vector3i.DOWN)] = Catalog.BlockType.STONE
	_check(not world.place_blueprint(boundary, Catalog.BlockType.LARGE_BLOCK, 0), "brick rejects out-of-map second cell even with real support under its first half")
	world.voxels[Integrity.index_of(boundary + Vector3i.DOWN)] = Catalog.BlockType.AIR
	world.place_blueprint(ANCHOR + Vector3i.RIGHT, Catalog.BlockType.STONE)
	_check(not world.place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK), "brick rejects overlap at its second cell")
	_check(not world.has_blueprint(ANCHOR), "failed footprint validation leaves no partial plan")
	world._erase_blueprint(ANCHOR + Vector3i.RIGHT)
	world.get_node("TaskManager").clear_tasks()
	world.place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK)
	world.commit_build(ANCHOR, Catalog.BlockType.STONE)
	# Place the brick inside the excavation, away from its retained entrance.
	_check(world.request_quarry(ANCHOR + Vector3i.FORWARD, Vector3i(3, 1, 3)) == 1, "both brick halves count as one logical quarry target")
	_check(world.request_mine(ANCHOR + Vector3i.RIGHT) and world.get_node("TaskManager").tasks.is_empty()
		and world.get_task_markers().size() == 2, "single Mine input creates its own persistent flag without publishing loose MINE work")
	var secondary_marker: TaskMarker3D = world.get_task_markers()[1]
	_check(secondary_marker.get_next_subtask() == ANCHOR,
		"a flag over the second half still mines the whole object's unique anchor")
	world.request_remove_voxel(ANCHOR + Vector3i.RIGHT)
	world._physics_process(0.0)
	_check(not world.block_states.has(ANCHOR) and world.get_node("TaskManager").tasks.is_empty(), "secondary-cell removal clears record and tasks")
	world.place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK)
	world.place_blueprint(ANCHOR + Vector3i.UP, Catalog.BlockType.STONE)
	world.request_remove_voxel(ANCHOR + Vector3i.DOWN)
	world._physics_process(0.0)
	_check(world.has_blueprint(ANCHOR) and world.has_blueprint(ANCHOR + Vector3i.RIGHT)
		and world.has_blueprint(ANCHOR + Vector3i.UP), "one remaining foundation keeps the full overhanging brick and dependent upper plan")
	world.request_remove_voxel(ANCHOR + Vector3i.RIGHT + Vector3i.DOWN)
	world._physics_process(0.0)
	_check(not world.has_blueprint(ANCHOR) and not world.has_blueprint(ANCHOR + Vector3i.RIGHT)
		and not world.has_blueprint(ANCHOR + Vector3i.UP), "last foundation loss prunes full brick and dependent upper plan")
	scene.free()


func _test_quarry_bounds() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var boundary := Vector3i(Integrity.SIZE_X - 1, 4, Integrity.SIZE_Z - 1)
	for y in range(2, 5):
		world.voxels[Integrity.index_of(Vector3i(boundary.x, y, boundary.z))] = Catalog.BlockType.STONE
	_check(world.request_quarry(boundary, Vector3i(9, 3, 9)) == 3, "quarry clips XZ at the 128 x 64 x 128 boundary and includes exactly three downward layers")
	_check(world.request_quarry(boundary, Vector3i(9, 3, 9)) == 3
		and world.get_task_markers().size() == 2 and world.get_node("TaskManager").tasks.is_empty(),
		"overlapping persistent flags coexist without materializing an eager duplicate MINE queue")
	for marker: TaskMarker3D in world.get_task_markers():
		_check(marker.anchor == boundary - Vector3i(2, 0, 2) and marker.volume == Vector3i(3, 3, 3),
			"each persistent quarry normalizes a safe 3x3 preview at the chunk boundary")
	_check(world.request_quarry(Vector3i(0, 0, 0), Vector3i(1, 16, 1)) == 8,
		"depth clips at bottom while minimum 3x3 quarry retains one entrance voxel")
	_check(world.request_quarry(Vector3i(8, 15, 8), Vector3i(3, 3, 3)) == 0, "air creates no MINE")
	_check(world.request_quarry(Vector3i(-1, 4, 4), Vector3i.ONE) == 0, "outside anchor rejected")
	scene.free()


func _test_shape_and_stockpile() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.place_blueprint(ANCHOR, Catalog.BlockType.STAIRS, 0)
	world.commit_build(ANCHOR, Catalog.build_material(Catalog.BlockType.STAIRS))
	await physics_frame
	await physics_frame
	for depth in [0.25, 0.75]:
		var start: Vector3 = world.to_global(Vector3(ANCHOR) + Vector3(0.5, 2, depth))
		var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 3, 2)
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
		_check(not hit.is_empty() and absf(world.to_local(hit.position).y - (6.0 if depth < 0.5 else 5.5)) < 0.001,
			"stair collider has the real tread height")
	var empty_ray := Vector3(ANCHOR) + Vector3(-1, 0.75, 0.75)
	var solid_ray := Vector3(ANCHOR) + Vector3(-1, 0.75, 0.25)
	_check(world._trace_build_cell(empty_ray, Vector3.RIGHT, 3.0) == world.NO_BUILD_HIT, "build ray passes through empty half above low tread")
	_check(world._trace_build_cell(solid_ray, Vector3.RIGHT, 3.0) == ANCHOR + Vector3i.LEFT, "upper stair tread obstructs the build ray")
	world.request_remove_voxel(ANCHOR)
	world._physics_process(0.0)
	world._clear_debris()
	world.place_blueprint(ANCHOR, Catalog.BlockType.STOCKPILE)
	world.commit_build(ANCHOR, Catalog.build_material(Catalog.BlockType.STOCKPILE))
	var body: Node = world.deposit_resource(Catalog.BlockType.STONE, ANCHOR)
	_check(body != null, "completed depot accepts a real deposit")
	if body != null:
		var center: Vector3 = world.to_local(body.global_position)
		_check(center.x - 0.2 >= ANCHOR.x and center.x + 0.2 <= ANCHOR.x + 1
			and center.z - 0.2 >= ANCHOR.z and center.z + 0.2 <= ANCHOR.z + 1, "resource fits entirely on stockpile top")
		for frame in range(120):
			await physics_frame
		_check(body.stored and body.sleeping and world.get_warehouse().total_count() == 1, "Jolt settles delivered stone on physical stockpile without losing storage")
	scene.free()


func _test_built_rack() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	world.place_blueprint(ANCHOR, Catalog.BlockType.WEAPON_RACK, 3)
	world.commit_build(ANCHOR, Catalog.build_material(Catalog.BlockType.WEAPON_RACK))
	_check(world._additional_racks.size() == 1 and world._additional_racks[0].is_available(), "finished rack is usable")
	_check(RackFixture.supply(world, world._additional_racks[0]), "built rack receives one reserved physical sword")
	world._request_rearm()
	_check(worker.state == WorkerAI.State.EQUIPPING, "F sends civilian to constructed rack")
	for frame in range(500):
		world._physics_process(1.0 / 60.0)
		worker._physics_process(1.0 / 60.0)
		if worker.role == WorkerAI.Role.KNIGHT:
			break
	_check(worker.role == WorkerAI.Role.KNIGHT, "civilian equips only after reaching built rack")
	world.request_remove_voxel(ANCHOR)
	world._physics_process(0.0)
	_check(world._additional_racks.is_empty(), "destroyed rack loses functional registration")
	scene.free()
	completed = true
