extends SceneTree
## Pure mesher regression: analytical exposed area, chunk seams, clockwise
## winding, palette, special geometry and a real WorkerThreadPool task.

const Mesher = preload("res://scripts/world/voxel_chunk_mesher.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Blocks = preload("res://scripts/economy/block_catalog.gd")
var _checks := 0
var _failures := 0
var _special: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Only the main thread constructs resources; workers receive array copies.
	_special = Blocks.snapshot_mesher_definitions()
	_test_cubes()
	_test_material_checkerboard()
	_test_seams()
	_test_specials()
	_test_thread()
	if _failures == 0:
		print("PASS: pure voxel chunk mesher (%d checks)." % _checks)
	else:
		printerr("FAIL: pure voxel chunk mesher (%d/%d failed)." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _empty() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	return data


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _area(faces: PackedVector3Array) -> float:
	var area := 0.0
	for i in range(0, faces.size(), 3):
		area += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() * 0.5
	return area


func _verify_surfaces(result: Dictionary, label: String) -> void:
	var winding := true
	var indices_valid := true
	var normal_sizes := true
	for surface: Dictionary in result.surfaces:
		var vertices: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = surface.arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = surface.arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX] if surface.arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			for vertex_index in range(vertices.size()):
				indices.append(vertex_index)
		normal_sizes = normal_sizes and normals.size() == vertices.size() and colors.size() == vertices.size()
		indices_valid = indices_valid and indices.size() % 3 == 0
		for i in range(0, indices.size(), 3):
			for j in range(3):
				indices_valid = indices_valid and indices[i + j] >= 0 and indices[i + j] < vertices.size()
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			winding = winding and (b - a).cross(c - a).dot(normals[indices[i]]) < -0.000001
	_check(winding, label + ": clockwise triangles")
	_check(indices_valid and result.faces.size() % 3 == 0, label + ": valid triangle indices")
	_check(normal_sizes, label + ": normal and color per vertex")


func _test_cubes() -> void:
	var data := _empty()
	var result := Mesher.build(data, {}, _special)
	_check(result.surfaces.is_empty() and result.faces.is_empty(), "empty volume has no geometry")
	var cell := Vector3i(5, 6, 7)
	data[Integrity.index_of(cell)] = Blocks.BlockType.DIRT
	var original := data.duplicate()
	result = Mesher.build(data, {}, _special)
	_check(data == original, "mesher never mutates input voxels")
	_check(result.faces.size() == 36 and is_equal_approx(_area(result.faces), 6.0), "single cube has twelve triangles and area six")
	_verify_surfaces(result, "single cube")
	var arrays: Array = result.surfaces[0].arrays
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var palette_correct := true
	for i in range(normals.size()):
		palette_correct = palette_correct and colors[i] == (Blocks.GREEN_LIGHT if normals[i] == Vector3.UP else Blocks.EARTH)
	_check(palette_correct, "dirt retains green top and earth side palette")
	data[Integrity.index_of(cell + Vector3i.RIGHT)] = Blocks.BlockType.DIRT
	result = Mesher.build(data, {}, _special)
	_check(result.faces.size() == 36 and is_equal_approx(_area(result.faces), 10.0), "greedy merges adjacent cubes without hidden faces")
	data[Integrity.index_of(cell + Vector3i.RIGHT)] = Blocks.BlockType.ORE
	result = Mesher.build(data, {}, _special)
	_check(result.surfaces.any(func(surface: Dictionary) -> bool: return surface.material == Blocks.BlockType.ORE),
		"ore has separate metallic material surface")
	_check(is_equal_approx(_area(result.faces), 10.0), "material boundary does not create internal collision faces")
	_verify_surfaces(result, "mixed material pair")
	data = _empty()
	data[Integrity.index_of(Integrity.DIMENSIONS - Vector3i.ONE)] = Blocks.BlockType.STONE
	result = Mesher.build(data, {}, _special)
	_check(result.faces.size() == 36 and is_equal_approx(_area(result.faces), 6.0), "last XYZ cell remains in bounds")


func _test_seams() -> void:
	# Adjacent chunks must read global neighbors, not treat their edge as air.
	for axis in range(3):
		var data := _empty()
		var left := Vector3i(7, 7, 7)
		left[axis] = 15
		var right := left
		right[axis] = 16
		data[Integrity.index_of(left)] = Blocks.BlockType.STONE
		data[Integrity.index_of(right)] = Blocks.BlockType.ORE # A material boundary across the seam.
		var start_a := Vector3i.ZERO
		var end_a := Vector3i(16, 16, 16)
		var start_b := Vector3i.ZERO
		var end_b := Vector3i(16, 16, 16)
		start_b[axis] = 16
		end_b[axis] = 32
		var first := Mesher.build(data, {}, _special, start_a, end_a)
		var second := Mesher.build(data, {}, _special, start_b, end_b)
		_check(is_equal_approx(_area(first.faces), 5.0) and is_equal_approx(_area(second.faces), 5.0), "axis %d seam has no duplicate internal faces" % axis)
		data[Integrity.index_of(right)] = Blocks.BlockType.AIR
		first = Mesher.build(data, {}, _special, start_a, end_a)
		second = Mesher.build(data, {}, _special, start_b, end_b)
		_check(is_equal_approx(_area(first.faces), 6.0) and second.faces.is_empty(), "axis %d seam exposes neighboring face after removal" % axis)


func _coverage(faces: PackedVector3Array) -> Dictionary:
	# Canonical oriented unit-face coverage, independent of how a greedy mesh
	# splits rectangles into triangles. Inclusive diagonal samples are deduped.
	var covered: Dictionary = {}
	for index in range(0, faces.size(), 3):
		var a := faces[index]
		var first := faces[index + 1] - a
		var second := faces[index + 2] - a
		var normal := -first.cross(second).normalized() # Godot clockwise front.
		var axis := 0 if absf(normal.x) > 0.5 else (1 if absf(normal.y) > 0.5 else 2)
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var low := a.min(faces[index + 1]).min(faces[index + 2])
		var high := a.max(faces[index + 1]).max(faces[index + 2])
		var ff := first.dot(first)
		var fs := first.dot(second)
		var ss := second.dot(second)
		var inverse := 1.0 / (ff * ss - fs * fs)
		for j in range(floori(low[v]), ceili(high[v])):
			for i in range(floori(low[u]), ceili(high[u])):
				var point := Vector3.ZERO
				point[axis] = a[axis]
				point[u] = i + 0.5
				point[v] = j + 0.5
				var offset := point - a
				var alpha := (ss * offset.dot(first) - fs * offset.dot(second)) * inverse
				var beta := (ff * offset.dot(second) - fs * offset.dot(first)) * inverse
				if alpha >= -0.000001 and beta >= -0.000001 and alpha + beta <= 1.000001:
					covered["%d:%d:%d:%d:%d" % [axis, roundi(normal[axis]), roundi(a[axis]), i, j]] = true
	return covered


func _test_material_checkerboard() -> void:
	var data := _empty()
	var low := Vector3i(4, 3, 2)
	var high := low + Vector3i(7, 4, 5)
	for y in range(low.y, high.y):
		for z in range(low.z, high.z):
			for x in range(low.x, high.x):
				data[Integrity.index_of(Vector3i(x, y, z))] = [Blocks.BlockType.DIRT, Blocks.BlockType.STONE, Blocks.BlockType.ORE][(x + y + z) % 3]
	var snapshot := data.duplicate()
	var result := Mesher.build(data, {}, _special, Vector3i.ZERO, Vector3i(16, 16, 16))
	var render_faces := Mesher._collision_faces(result.surfaces)
	_check(result.faces.size() == 36, "checkerboard solid box merges all materials into twelve collision triangles")
	_check(render_faces.size() > result.faces.size() and result.surfaces.size() >= 2 \
		and result.surfaces.any(func(surface: Dictionary) -> bool: return surface.material == Blocks.BlockType.ORE),
		"checkerboard renderer still preserves material boundaries and metallic ore surface")
	_check(is_equal_approx(_area(result.faces), 166.0) and is_equal_approx(_area(render_faces), 166.0),
		"merged collider and renderer retain analytical box area")
	var expected: Dictionary = {}
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sign_value in [-1, 1]:
			var plane := low[axis] if sign_value < 0 else high[axis]
			for j in range(low[v], high[v]):
				for i in range(low[u], high[u]):
					expected["%d:%d:%d:%d:%d" % [axis, sign_value, plane, i, j]] = true
	_check(_coverage(result.faces) == expected, "merged collider covers every outer unit face with all six outward orientations")
	_check(_coverage(render_faces) == expected, "renderer covers the same oriented faces despite finer triangles")
	_check(data == snapshot, "collision normalization never changes the source materials")
	_verify_surfaces(result, "checkerboard renderer")


func _test_specials() -> void:
	for id: Blocks.BlockType in Blocks.buildable_ids():
		if bool(_special[id].greedy_cube):
			continue
		for rotation in range(4):
			var data := _empty()
			var cell := Vector3i(4, 5, 6)
			data[Integrity.index_of(cell)] = id
			var rotations := {cell: rotation}
			var result := Mesher.build(data, rotations, _special)
			if Blocks.is_functional(id):
				_check(result.surfaces.is_empty(), "functional ID%d rotation%d has no duplicate chunk rendering" % [id, rotation])
				_check(result.faces.is_empty(), "functional ID%d rotation%d has no duplicate chunk collider" % [id, rotation])
				_check(Blocks.create_mesh(id).get_surface_count() > 0 and not Blocks.geometry_boxes(id).is_empty(),
					"functional ID%d keeps authored prefab visual and collision geometry" % id)
				continue
			var source: Array = _special[id].surfaces[0].arrays
			var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
			var output: PackedVector3Array = result.surfaces[0].arrays[Mesh.ARRAY_VERTEX]
			var placement := Blocks.placement_transform(id, rotation, cell)
			var matches := output.size() == points.size()
			for i in range(points.size()):
				matches = matches and output[i].is_equal_approx(placement * points[i])
			_check(matches, "special ID%d rotation%d matches catalog geometry" % [id, rotation])
			var reference := PackedVector3Array()
			for point: Vector3 in _special[id].collision_faces:
				reference.append(placement * point)
			_check(result.faces == reference, "structural shaped ID%d rotation%d collision follows authored physical boxes" % [id, rotation])
	# The station's physical prefab owns its collider, not the chunk. Nearby
	# terrain must still have visible/collidable outer geometry.
	var adjacent := _empty()
	adjacent[Integrity.index_of(Vector3i(4, 5, 6))] = Blocks.BlockType.FORGE
	adjacent[Integrity.index_of(Vector3i(5, 5, 6))] = Blocks.BlockType.STONE
	var pair := Mesher.build(adjacent, {}, _special)
	var contains_station_geometry := false
	for vertex: Vector3 in pair.faces:
		contains_station_geometry = contains_station_geometry or vertex.x < 4.99999
	_check(not contains_station_geometry, "functional workstation never appears in the neighboring chunk collider")
	_check(is_equal_approx(_area(pair.faces), 6.0),
		"neighbor terrain retains its outer collision surfaces beside the functional prefab")


func _test_thread() -> void:
	var snapshot := _empty()
	snapshot[Integrity.index_of(Vector3i(4, 4, 4))] = Blocks.BlockType.STAIRS
	snapshot[Integrity.index_of(Vector3i(5, 4, 4))] = Blocks.BlockType.ORE
	var rotations := {Vector3i(4, 4, 4): 2}
	var expected := Mesher.build(snapshot, rotations, _special, Vector3i.ZERO, Vector3i(16, 16, 16))
	var output := {"result": {}}
	var task_id := WorkerThreadPool.add_task(func() -> void:
		output.result = Mesher.build(snapshot, rotations, _special, Vector3i.ZERO, Vector3i(16, 16, 16)),
		false, "pure mesher regression")
	var error := WorkerThreadPool.wait_for_task_completion(task_id)
	_check(error == OK and output.result.faces == expected.faces, "background task produces same collision faces")
	_check(output.result.surfaces == expected.surfaces, "background task produces deterministic render arrays")
