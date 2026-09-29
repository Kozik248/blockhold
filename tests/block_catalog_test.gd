extends SceneTree
## Geometry/placement invariants shared by world rendering and build previews.

const Catalog = preload("res://scripts/block_catalog.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_catalog()
	_test_rotation_and_footprints()
	_test_mesh_geometry()
	_test_stair_collision()
	_test_stockpile_plate()
	_test_recipes_and_resources()
	if _failures == 0:
		print("PASS: block catalog (%d checks)." % _checks)
	else:
		printerr("FAIL: block catalog: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _test_catalog() -> void:
	_check(Catalog.BUILDABLE_IDS.size() == 6, "six supported menu block types")
	for block_id: int in Catalog.BUILDABLE_IDS:
		_check(Catalog.is_buildable(block_id), "menu ID is buildable")
		_check(not Catalog.display_name(block_id).is_empty(), "menu ID has a display name")
		_check(Catalog.resource_material(block_id) == Catalog.build_material(block_id), "built object salvages its recipe material")
	for material in range(1, 7):
		_check(Catalog.resource_material(material) == material, "raw resource keeps its material")
	_check(not Catalog.is_buildable(0) and not Catalog.is_buildable(255), "invalid IDs cannot be built")
	_check(Catalog.resource_material(0) == 0 and Catalog.resource_material(255) == 0,
		"unknown objects cannot invent resources")
	_check(Catalog.footprint(255).is_empty() and Catalog.geometry_boxes(255).is_empty(),
		"unknown objects occupy no cells or collision")
	_check(Catalog.create_mesh(255).get_surface_count() == 0, "unknown object has an empty mesh")


func _test_rotation_and_footprints() -> void:
	var anchor := Vector3i(3, -5, 7)
	for block_id: int in Catalog.BUILDABLE_IDS:
		for rotation in range(-4, 8):
			var cells: Array[Vector3i] = Catalog.footprint(block_id, rotation)
			var placement: Transform3D = Catalog.placement_transform(block_id, rotation, anchor)
			var expected_count := 2 if block_id == Catalog.BRICK else 1
			_check(cells.size() == expected_count, "rotation preserves occupied cell count")
			_check(placement.basis.is_equal_approx(placement.basis.orthonormalized())
				and is_equal_approx(placement.basis.determinant(), 1.0), "rotation has no reflection or scale")
			var transformed_centers: Array[Vector3i] = []
			for x in range(expected_count):
				var center := placement * Vector3(x + 0.5, 0.5, 0.5)
				transformed_centers.append(Vector3i(center.floor()) - anchor)
			for cell: Vector3i in cells:
				_check(cell.x >= 0 and cell.y == 0 and cell.z >= 0, "footprint stays positive and anchored")
				_check(cell in transformed_centers, "rendered voxel center agrees with logical footprint")
			var rotated_bounds := placement * Catalog.create_mesh(block_id).get_aabb()
			_check(rotated_bounds.position.is_equal_approx(Vector3(anchor)), "rotated mesh minimum equals anchor")
			_check(Catalog.footprint(block_id, rotation) == Catalog.footprint(block_id, rotation + 4),
				"four rotations restore exactly the same footprint")
	_check(Catalog.footprint(Catalog.BRICK, 0).has(Vector3i.RIGHT), "unrotated brick spans X")
	_check(Catalog.footprint(Catalog.BRICK, 1).has(Vector3i.BACK), "quarter-turned brick spans Z")


func _test_mesh_geometry() -> void:
	for block_id: int in Catalog.BUILDABLE_IDS:
		var mesh: ArrayMesh = Catalog.create_mesh(block_id)
		_check(mesh.get_surface_count() == 1, "catalog mesh uses one colored surface")
		var arrays: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		_check(vertices.size() == normals.size() and vertices.size() == colors.size(),
			"every vertex has a normal and tint")
		var correct_winding := true
		for index in range(0, vertices.size(), 3):
			var normal := (vertices[index + 1] - vertices[index]).cross(vertices[index + 2] - vertices[index])
			correct_winding = correct_winding and normal.dot(normals[index]) < -0.000001
		_check(correct_winding, "all triangles wind clockwise around outward normals")
		var expected_size := Vector3(2.0, 1.0, 1.0) if block_id == Catalog.BRICK else Vector3.ONE
		if block_id == Catalog.STOCKPILE:
			expected_size.y = Catalog.STOCKPILE_HEIGHT
		_check(mesh.get_aabb().position.is_equal_approx(Vector3.ZERO)
			and mesh.get_aabb().size.is_equal_approx(expected_size), "mesh bounds match the block's physical shape")
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		_check(material != null and material.vertex_color_use_as_albedo, "standalone previews display block tints")


func _test_stair_collision() -> void:
	var boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.STAIRS)
	_check(boxes.size() == 2, "stairs use exactly two step collision volumes")
	var total_volume := 0.0
	for box: AABB in boxes:
		total_volume += box.get_volume()
	_check(is_equal_approx(total_volume, 0.75), "stairs retain open space above the low tread")
	_check(_inside_boxes(Vector3(0.5, 0.25, 0.75), boxes), "lower +Z tread is solid")
	_check(not _inside_boxes(Vector3(0.5, 0.75, 0.75), boxes), "lower +Z tread has open headroom")
	_check(_inside_boxes(Vector3(0.5, 0.75, 0.25), boxes), "stairs climb toward -Z")
	var rack_boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.WEAPON_RACK)
	_check(rack_boxes.size() == 1 and rack_boxes[0] == AABB(Vector3.ZERO, Vector3.ONE),
		"weapon rack keeps a solid unit-cube collision top")
	var station_boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.CHOPPING_BLOCK)
	_check(station_boxes.size() == 1 and station_boxes[0] == AABB(Vector3.ZERO, Vector3.ONE),
		"chopping station reserves a solid unit-cube collision")


func _test_stockpile_plate() -> void:
	var anchor := Vector3i(3, -5, 7)
	var mesh: ArrayMesh = Catalog.create_mesh(Catalog.STOCKPILE)
	var boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.STOCKPILE)
	var plate_size := Vector3(1.0, 0.15, 1.0)
	_check(is_equal_approx(Catalog.STOCKPILE_HEIGHT, 0.15), "stockpile's physical height is 15 cm")
	_check(boxes.size() == 1 and boxes[0].position.is_equal_approx(Vector3.ZERO)
		and boxes[0].size.is_equal_approx(plate_size), "stockpile collision is a single flat platform")
	_check(_inside_boxes(Vector3(0.5, 0.1, 0.5), boxes)
		and not _inside_boxes(Vector3(0.5, 0.2, 0.5), boxes), "empty stockpile leaves space above the plate clear")
	var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var all_green := true
	for color: Color in colors:
		all_green = all_green and color.is_equal_approx(Catalog.GREEN)
	_check(all_green, "empty stockpile mesh shows only the green platform, without decorative inventory")
	for rotation in range(-4, 8):
		var placement := Catalog.placement_transform(Catalog.STOCKPILE, rotation, anchor)
		var mesh_bounds := placement * mesh.get_aabb()
		var collision_bounds := placement * boxes[0]
		_check(mesh_bounds.position.is_equal_approx(Vector3(anchor))
			and mesh_bounds.size.is_equal_approx(plate_size), "rotated stockpile mesh stays anchored and 15 cm high")
		_check(collision_bounds.position.is_equal_approx(mesh_bounds.position)
			and collision_bounds.size.is_equal_approx(mesh_bounds.size), "rotated stockpile collision matches its visible plate")
		_check(Catalog.footprint(Catalog.STOCKPILE, rotation) == [Vector3i.ZERO],
			"flat stockpile still reserves exactly one logical grid cell")


func _inside_boxes(point: Vector3, boxes: Array[AABB]) -> bool:
	for box: AABB in boxes:
		if box.has_point(point):
			return true
	return false


func _test_recipes_and_resources() -> void:
	var expected := {2: 2, 9: 2, 10: 6, 11: 6, 12: 6, 13: 2}
	for block_id: int in expected:
		_check(Catalog.build_material(block_id) == expected[block_id], "blueprint requires the exact recipe material")
		var cost := Catalog.build_cost(block_id)
		_check(cost.size() == 1 and int(cost.get(expected[block_id], 0)) == 1,
			"one complete blueprint costs exactly one physical resource")
		cost.clear()
		_check(not Catalog.build_cost(block_id).is_empty(), "caller cannot mutate the shared recipe")
		_check(Catalog.cost_text(block_id) == ("1 × kamień" if expected[block_id] == 2 else "1 × deska"),
			"UI cost text agrees with the consumed material")
	_check(Catalog.build_cost(255).is_empty() and Catalog.build_material(255) == 0,
		"unknown structures cannot acquire a free or arbitrary recipe")
	_check(Catalog.is_resource_material(Catalog.WOOD_PLANK) and not Catalog.is_buildable(Catalog.WOOD_PLANK),
		"plank is a transportable resource, never a standalone voxel blueprint")
	var plank_mesh := Catalog.resource_mesh(Catalog.WOOD_PLANK)
	var plank_shape := Catalog.resource_shape(Catalog.WOOD_PLANK) as BoxShape3D
	_check(plank_mesh.get_aabb().size.is_equal_approx(Vector3(0.38, 0.12, 0.38))
		and plank_shape.size.is_equal_approx(plank_mesh.get_aabb().size),
		"plank has matching flat mesh/collision and fits warehouse slots")
	_check(Catalog.resource_visual_material(Catalog.WOOD_PLANK).albedo_color != Catalog.resource_visual_material(Catalog.WOOD_LOG).albedo_color,
		"crafted plank is visibly different from a raw log")
