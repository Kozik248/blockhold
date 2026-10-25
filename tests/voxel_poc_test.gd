extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Headless regression suite: run with --headless --path . --script res://tests/voxel_poc_test.gd
## Checks topology and exposed geometry independently of the demonstration scene.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const World = preload("res://scripts/world/voxel_world_manager.gd")
const SIZE_X: int = Integrity.SIZE_X
const SIZE_Y: int = Integrity.SIZE_Y
const SIZE_Z: int = Integrity.SIZE_Z
const VOLUME: int = Integrity.VOLUME
const MAX_CELL := Vector3i(SIZE_X - 1, SIZE_Y - 1, SIZE_Z - 1)

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var integrity = Integrity.new()
	var world = World.new()
	world.generate_on_ready = false
	world.enable_controls = false
	world.preset = 0
	_test_indexing()
	_test_connectivity(integrity)
	_test_meshes(world)
	world.free()
	integrity.free()
	await _test_integration()
	if _failures == 0:
		print("PASS: voxel PoC regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: voxel PoC regression suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _empty_data() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(VOLUME)
	data.fill(Catalog.BlockType.AIR)
	return data


func _data_for(cells: Array[Vector3i]) -> PackedByteArray:
	var data := _empty_data()
	for cell in cells:
		data[Integrity.index_of(cell)] = Catalog.BlockType.DIRT
	return data


func _check_detached(integrity: Node, data: PackedByteArray, expected: Array[Vector3i], label: String) -> void:
	var original := data.duplicate()
	var actual: Array[Vector3i] = integrity.find_detached(data)
	_check(actual.size() == expected.size(), "%s: detached count (%d, expected %d)" % [label, actual.size(), expected.size()])
	var actual_set: Dictionary = {}
	for cell in actual:
		actual_set[cell] = true
	_check(actual_set.size() == actual.size(), label + ": no duplicate detached cells")
	for cell in expected:
		_check(actual_set.has(cell), "%s: contains %s" % [label, cell])
	_check(data == original, label + ": BFS does not mutate voxel ownership")


func _test_indexing() -> void:
	_check(Integrity.DIMENSIONS == Vector3i(128, 64, 128) and VOLUME == 1048576, "world has independent 128 x 64 x 128 dimensions")
	_check(Integrity.index_of(Vector3i(0, 0, 0)) == 0, "first cell index")
	_check(Integrity.index_of(Vector3i(1, 0, 0)) == 1, "x index stride")
	_check(Integrity.index_of(Vector3i(0, 0, 1)) == SIZE_X, "z index stride")
	_check(Integrity.index_of(Vector3i(0, 1, 0)) == SIZE_X * SIZE_Z, "y index stride")
	_check(Integrity.index_of(MAX_CELL) == VOLUME - 1, "last cell index")
	_check(Integrity.contains(Vector3i.ZERO), "origin is in bounds")
	_check(Integrity.contains(MAX_CELL), "maximum cell is in bounds")
	for cell in [Vector3i(-1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 0, -1), Vector3i(SIZE_X, 0, 0), Vector3i(0, SIZE_Y, 0), Vector3i(0, 0, SIZE_Z)]:
		_check(not Integrity.contains(cell), "reject out-of-bounds cell %s" % cell)


func _test_connectivity(integrity: Node) -> void:
	_check_detached(integrity, _empty_data(), [], "empty chunk")
	_check_detached(integrity, _data_for([Vector3i.ZERO]), [], "single ground block")
	_check_detached(integrity, _data_for([Vector3i(4, 4, 4)]), [Vector3i(4, 4, 4)], "single floating block")
	var full := _empty_data()
	full.fill(Catalog.BlockType.DIRT)
	_check_detached(integrity, full, [], "full grounded chunk")

	var tower: Array[Vector3i] = []
	for y in range(8):
		tower.append(Vector3i(7, y, 7))
	var data := _data_for(tower)
	_check_detached(integrity, data, [], "intact tower")
	data[Integrity.index_of(tower[0])] = Catalog.BlockType.AIR
	tower.remove_at(0)
	_check_detached(integrity, data, tower, "tower after base removal")

	# Two independent supports: one deletion must not collapse the bridge.
	var bridge: Array[Vector3i] = []
	for x in range(2, 7):
		bridge.append(Vector3i(x, 3, 4))
	for y in range(3):
		bridge.append(Vector3i(2, y, 4))
		bridge.append(Vector3i(6, y, 4))
	data = _data_for(bridge)
	data[Integrity.index_of(Vector3i(2, 0, 4))] = Catalog.BlockType.AIR
	_check_detached(integrity, data, [], "bridge retains second ground support")
	data[Integrity.index_of(Vector3i(6, 0, 4))] = Catalog.BlockType.AIR
	bridge.erase(Vector3i(2, 0, 4))
	bridge.erase(Vector3i(6, 0, 4))
	_check_detached(integrity, data, bridge, "bridge loses both ground supports")

	# A path may first go upward, then sideways, then DOWNWARD.
	var hook: Array[Vector3i] = [Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(1, 2, 1), Vector3i(2, 2, 1), Vector3i(3, 2, 1), Vector3i(3, 1, 1)]
	_check_detached(integrity, _data_for(hook), [], "hanging hook requires downward BFS traversal")
	data = _data_for(hook)
	data[Integrity.index_of(hook[0])] = Catalog.BlockType.AIR
	hook.remove_at(0)
	_check_detached(integrity, data, hook, "hanging hook loses anchor")

	_check_detached(integrity, _data_for([Vector3i.ZERO, Vector3i(1, 1, 0), Vector3i(2, 2, 1)]), [Vector3i(1, 1, 0), Vector3i(2, 2, 1)], "edge/corner contact supplies no support")
	_check_detached(integrity, _data_for([Vector3i(SIZE_X - 1, 0, SIZE_Z - 1), Vector3i(SIZE_X - 1, 1, SIZE_Z - 1), Vector3i(0, 1, 0), MAX_CELL]), [Vector3i(0, 1, 0), MAX_CELL], "world boundary connectivity")
	_check_detached(integrity, _data_for([Vector3i(SIZE_X - 1, 0, 0), Vector3i(SIZE_X - 1, 1, 0), Vector3i(0, 1, 1)]), [Vector3i(0, 1, 1)], "x boundary must not wrap linear index")
	_check_detached(integrity, _data_for([Vector3i(0, 0, SIZE_Z - 1), Vector3i(0, 1, 0)]), [Vector3i(0, 1, 0)], "z boundary must not wrap into next y layer")


func _test_meshes(world: Node) -> void:
	_check(world._build_mesh(_empty_data()) == null, "empty chunk has no mesh")
	var full := _empty_data()
	full.fill(Catalog.BlockType.DIRT)
	var exterior_area := 2.0 * (SIZE_X * SIZE_Y + SIZE_X * SIZE_Z + SIZE_Y * SIZE_Z)
	_check_mesh(world._build_mesh(full), full, 12, exterior_area, "full world volume")
	var cavity := full.duplicate()
	cavity[Integrity.index_of(Vector3i(7, 7, 7))] = Catalog.BlockType.AIR
	_check_mesh(world._build_mesh(cavity), cavity, 24, exterior_area + 6.0, "internal cavity")
	var single := _data_for([Vector3i(5, 6, 7)])
	_check_mesh(world._build_mesh(single), single, 12, 6.0, "single block")
	var pair := _data_for([Vector3i(5, 6, 7), Vector3i(6, 6, 7)])
	_check_mesh(world._build_mesh(pair), pair, 12, 10.0, "two adjacent blocks")
	pair[Integrity.index_of(Vector3i(6, 6, 7))] = Catalog.BlockType.STONE
	_check_mesh(world._build_mesh(pair), pair, 20, 10.0, "adjacent material boundary remains visible without internal faces")
	var separated := _data_for([Vector3i(1, 1, 1), Vector3i(3, 3, 3)])
	_check_mesh(world._build_mesh(separated), separated, 24, 12.0, "two disconnected blocks")


func _occupied(data: PackedByteArray, point: Vector3) -> bool:
	var cell := Vector3i(floori(point.x), floori(point.y), floori(point.z))
	return Integrity.contains(cell) and data[Integrity.index_of(cell)] != Catalog.BlockType.AIR


func _check_mesh(mesh: ArrayMesh, data: PackedByteArray, expected_triangles: int, expected_area: float, label: String) -> void:
	_check(mesh != null, label + ": mesh exists")
	if mesh == null:
		return
	var total_triangles: int = 0
	var total_area: float = 0.0
	var all_normals_valid: bool = true
	var all_winding_valid: bool = true
	var all_faces_exposed: bool = true
	var all_vertices_in_bounds: bool = true
	for surface in range(mesh.get_surface_count()):
		_check(mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES, label + ": triangle primitive")
		var arrays: Array = mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices.resize(vertices.size())
			for vertex_index in range(vertices.size()):
				indices[vertex_index] = vertex_index
		_check(normals.size() == vertices.size(), label + ": one normal per vertex")
		_check(indices.size() % 3 == 0, label + ": complete triangles")
		if normals.size() != vertices.size():
			return
		for vertex in vertices:
			all_vertices_in_bounds = all_vertices_in_bounds and vertex.x >= 0.0 and vertex.y >= 0.0 and vertex.z >= 0.0 and vertex.x <= SIZE_X and vertex.y <= SIZE_Y and vertex.z <= SIZE_Z
		for index in range(0, indices.size(), 3):
			var a: Vector3 = vertices[indices[index]]
			var b: Vector3 = vertices[indices[index + 1]]
			var c: Vector3 = vertices[indices[index + 2]]
			var normal: Vector3 = normals[indices[index]]
			var cross_product := (b - a).cross(c - a)
			total_area += cross_product.length() * 0.5
			total_triangles += 1
			all_normals_valid = all_normals_valid and is_equal_approx(normal.length(), 1.0) and normal.is_equal_approx(normals[indices[index + 1]]) and normal.is_equal_approx(normals[indices[index + 2]])
			# Godot front faces use clockwise winding, opposite to the usual cross-product normal.
			all_winding_valid = all_winding_valid and cross_product.dot(normal) < -0.0001
			var center := (a + b + c) / 3.0
			all_faces_exposed = all_faces_exposed and _occupied(data, center - normal * 0.01) and not _occupied(data, center + normal * 0.01)
	_check(total_triangles == expected_triangles, "%s: greedy triangle count %d (expected %d)" % [label, total_triangles, expected_triangles])
	_check(is_equal_approx(total_area, expected_area), "%s: exposed area %.3f (expected %.3f)" % [label, total_area, expected_area])
	_check(all_normals_valid, label + ": flat unit normals")
	_check(all_winding_valid, label + ": outward clockwise triangles without degenerates")
	_check(all_faces_exposed, label + ": every face separates occupied space from air")
	_check(all_vertices_in_bounds, label + ": all vertices stay in chunk bounds")


func _find_world(node: Node) -> Node:
	if node.get_script() == World:
		return node
	for child in node.get_children():
		var result: Node = _find_world(child)
		if result != null:
			return result
	return null


func _occupied_count(data: PackedByteArray) -> int:
	var count: int = 0
	for value in data:
		if value != Catalog.BlockType.AIR:
			count += 1
	return count


func _test_integration() -> void:
	const SCENE_PATH: String = "res://scenes/main.tscn"
	_check(ResourceLoader.exists(SCENE_PATH), "demonstration scene exists")
	if not ResourceLoader.exists(SCENE_PATH):
		return
	var packed: PackedScene = load(SCENE_PATH)
	var scene: Node = packed.instantiate()
	var world: Node = _find_world(scene)
	_check(world != null, "demonstration scene contains VoxelWorldManager")
	if world == null:
		scene.free()
		return
	world.enable_controls = false
	world.preset = 0 # Weryfikacja wieży niezależnie od domyślnego demonstratora.
	# Manual manager ticks expose the precise transaction boundaries. The actual
	# Jolt physics world still advances normally once all waves are committed.
	world.set_physics_process(false)
	root.add_child(scene)
	var debris: Node = world.get_node("Debris")
	var arrivals: Dictionary = {}
	debris.child_entered_tree.connect(func(body: Node3D) -> void:
		arrivals[body.get_instance_id()] = body.global_transform)
	_check(_occupied_count(world.voxels) == 35, "demo starts with 35 static voxels")
	_check(debris.get_child_count() == 0, "demo starts without rigid-body block nodes")
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world.request_remove_voxel(Vector3i(8, 0, 8))
	_check(_occupied_count(world.voxels) == 35, "removal API queues changes until safe commit")
	world._physics_process(0.0)
	_check(_occupied_count(world.voxels) == 0, "all disconnected cells leave static ownership together")
	_check(world.get_node("Chunk/MeshInstance3D").mesh == null, "detached tower has no stale static mesh")
	_check(world.get_node("Chunk/StaticBody3D/CollisionShape3D").shape == null, "detached tower has no stale static collider")
	_check(debris.get_child_count() + world.get_debris_pool().pending_count() == 25,
		"first collapse wave preserves 24 detached bodies plus one mined resource as active or queued drops")
	_check(debris.get_child_count() <= 8,
		"first collapse wave cannot activate more than eight bodies in one physics interval")
	_check(_occupied_count(world.pending_voxels) == 10, "10 disconnected cells remain pending after first wave")
	_check(world.get_node("PendingMesh").mesh != null, "pending cells retain visible geometry")
	world._physics_process(0.05)
	_check(debris.get_child_count() + world.get_debris_pool().pending_count() == 35,
		"second collapse wave preserves all 34 detached blocks plus one mined resource")
	_check(_occupied_count(world.pending_voxels) == 0, "pending ownership is empty after final wave")
	_check(world.get_node("PendingMesh").mesh == null, "pending mesh is cleared after final wave")
	await _drain_pool(world)
	_check(debris.get_child_count() == 35, "time-sliced activation materializes exactly all 35 preserved resources")
	_check_rubble_transforms(world, debris, "default world", arrivals)
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world._physics_process(0.0)
	_check(debris.get_child_count() == 35, "repeated removal never duplicates rubble or mined resource")
	var initial_mean_y: float = _mean_height(debris)
	# Ten seconds allow the real solver to settle this small stack; the test
	# checks sleeping itself, not an implementation-specific timer or velocity.
	for frame in range(600):
		await physics_frame
	_check(debris.get_child_count() == 35, "all rubble and mined resource survive floor contact")
	_check(_mean_height(debris) < initial_mean_y - 1.0, "gravity moves detached blocks downward")
	var all_sleeping: bool = true
	var above_floor: bool = true
	for body: RigidBody3D in debris.get_children():
		all_sleeping = all_sleeping and body.sleeping
		if not body.sleeping:
			printerr("AWAKE: position=%s linear=%s angular=%s" % [
				body.global_position, body.linear_velocity, body.angular_velocity])
		# Mined resources are 0.4 m cubes; collapsed blocks remain full-size.
		var box: BoxShape3D = body.get_node("CollisionShape3D").shape
		var minimum_center_height := 0.15 if box.size.y < 0.5 else 0.3
		above_floor = above_floor and body.global_position.y > minimum_center_height
	_check(all_sleeping, "Jolt settles all rubble into sleeping state")
	_check(above_floor, "rubble does not pass through the floor")
	if debris.get_child_count() > 0:
		var body: RigidBody3D = debris.get_child(0)
		body.apply_central_impulse(Vector3.UP * 8.0)
		for frame in range(3):
			await physics_frame
		_check(not body.sleeping and not body.freeze, "sleeping rubble wakes after an impulse")
	scene.free()
	# A separate scene checks rotation and translation without changing the
	# physical floor assumptions of the settled-stack test above.
	scene = packed.instantiate()
	world = _find_world(scene)
	world.enable_controls = false
	world.preset = 0
	world.set_physics_process(false)
	world.transform = Transform3D(Basis(Vector3.UP, 0.47), Vector3(3.0, 0.0, -2.0))
	root.add_child(scene)
	arrivals = {}
	world.get_node("Debris").child_entered_tree.connect(func(body: Node3D) -> void:
		arrivals[body.get_instance_id()] = body.global_transform)
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world._physics_process(0.0)
	world._physics_process(0.05)
	await _drain_pool(world)
	_check_rubble_transforms(world, world.get_node("Debris"), "translated and rotated world", arrivals)
	scene.free()


func _mean_height(debris: Node) -> float:
	var total: float = 0.0
	for body: Node3D in debris.get_children():
		total += body.global_position.y
	return total / maxf(1.0, float(debris.get_child_count()))


func _drain_pool(world: Node) -> void:
	for frame in range(120):
		if world.get_debris_pool().pending_count() == 0:
			return
		await physics_frame
		await process_frame
		world.get_debris_pool()._process(0.0)
	_check(false, "queued debris finishes within the bounded physics-frame activation budget")


func _check_rubble_transforms(world: Node3D, debris: Node, label: String, arrivals: Dictionary = {}) -> void:
	var positions: Dictionary = {}
	var exact_centers: bool = true
	var exact_bases: bool = true
	var valid_physics: bool = true
	for body: RigidBody3D in debris.get_children():
		# The physics solver may move earlier bodies while later batches wait.
		# Verify exact placement at creation, independently of subsequent gravity.
		var placed: Transform3D = arrivals.get(body.get_instance_id(), body.global_transform)
		var local_origin: Vector3 = world.to_local(placed.origin)
		var cell := Vector3i((local_origin - Vector3.ONE * 0.5).round())
		positions[cell] = true
		exact_centers = exact_centers and local_origin.is_equal_approx(Vector3(cell) + Vector3.ONE * 0.5)
		exact_bases = exact_bases and placed.basis.is_equal_approx(world.global_basis)
		valid_physics = valid_physics and body.can_sleep and not body.freeze and body.get_child_count() == 2 and body.get_node("CollisionShape3D").shape is BoxShape3D
	_check(debris.get_child_count() == 35 and positions.size() == 35, label + ": one distinct body per removed cell, mined or detached")
	_check(positions.has(Vector3i(8, 0, 8)), label + ": mined base produces exactly one physical resource")
	_check(exact_centers, label + ": rubble occupies exact former voxel centers")
	_check(exact_bases, label + ": rubble retains the exact voxel-world orientation")
	_check(valid_physics, label + ": moving rubble has box collision, shared visual, and sleeping enabled")
