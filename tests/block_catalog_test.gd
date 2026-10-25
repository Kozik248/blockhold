extends SceneTree
## Geometry/placement invariants shared by world rendering and build previews.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const UNKNOWN_BLOCK: Catalog.BlockType = 255 as Catalog.BlockType
const Debris = preload("res://scripts/economy/debris_block.gd")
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
	_check(Catalog.BUILDABLE_IDS.size() == 15, "fifteen supported menu types include loom, workbench, furnace and gate and exclude internal open variant")
	for block_id: Catalog.BlockType in Catalog.BUILDABLE_IDS:
		_check(Catalog.is_buildable(block_id), "menu ID is buildable")
		_check(not Catalog.display_name(block_id).is_empty(), "menu ID has a display name")
		_check(Catalog.resource_material(block_id) == Catalog.build_material(block_id), "built object salvages its recipe material")
	for material_index in range(Catalog.BlockType.DIRT, Catalog.BlockType.SWORD + 1):
		var material := material_index as Catalog.BlockType
		_check(Catalog.resource_material(material) == material, "raw resource keeps its material")
	_check(not Catalog.is_buildable(Catalog.BlockType.AIR) and not Catalog.is_buildable(UNKNOWN_BLOCK), "invalid IDs cannot be built")
	_check(Catalog.resource_material(Catalog.BlockType.AIR) == Catalog.BlockType.AIR and Catalog.resource_material(UNKNOWN_BLOCK) == Catalog.BlockType.AIR,
		"unknown objects cannot invent resources")
	_check(Catalog.footprint(UNKNOWN_BLOCK).is_empty() and Catalog.geometry_boxes(UNKNOWN_BLOCK).is_empty(),
		"unknown objects occupy no cells or collision")
	_check(Catalog.create_mesh(UNKNOWN_BLOCK).get_surface_count() == 0, "unknown object has an empty mesh")


func _test_rotation_and_footprints() -> void:
	var anchor := Vector3i(3, -5, 7)
	for block_id: Catalog.BlockType in Catalog.BUILDABLE_IDS:
		for rotation in range(-4, 8):
			var cells: Array[Vector3i] = Catalog.footprint(block_id, rotation)
			var placement: Transform3D = Catalog.placement_transform(block_id, rotation, anchor)
			var expected_count := 3 if block_id == Catalog.BlockType.ROPE_BRIDGE else (2 if block_id in [Catalog.BlockType.LARGE_BLOCK, Catalog.BlockType.GATE] else 1)
			_check(cells.size() == expected_count, "rotation preserves occupied cell count")
			_check(placement.basis.is_equal_approx(placement.basis.orthonormalized())
				and is_equal_approx(placement.basis.determinant(), 1.0), "rotation has no reflection or scale")
			var transformed_centers: Array[Vector3i] = []
			for x in range(expected_count):
				var center := placement * (Vector3(0.5, x + 0.5, 0.5) if block_id == Catalog.BlockType.GATE else Vector3(x + 0.5, 0.5, 0.5))
				transformed_centers.append(Vector3i(center.floor()) - anchor)
			for cell: Vector3i in cells:
				_check(cell.x >= 0 and cell.y >= 0 and cell.y <= (1 if block_id == Catalog.BlockType.GATE else 0) and cell.z >= 0, "footprint stays positive and anchored")
				_check(cell in transformed_centers, "rendered voxel center agrees with logical footprint")
			var rotated_bounds := placement * Catalog.create_mesh(block_id).get_aabb()
			_check(rotated_bounds.position.is_equal_approx(Vector3(anchor)), "rotated mesh minimum equals anchor")
			_check(Catalog.footprint(block_id, rotation) == Catalog.footprint(block_id, rotation + 4),
				"four rotations restore exactly the same footprint")
	_check(Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, 0).has(Vector3i.RIGHT), "unrotated brick spans X")
	_check(Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, 1).has(Vector3i.BACK), "quarter-turned brick spans Z")


func _test_mesh_geometry() -> void:
	for block_id: Catalog.BlockType in Catalog.BUILDABLE_IDS:
		var mesh: ArrayMesh = Catalog.create_mesh(block_id)
		_check(mesh.get_surface_count() == (2 if block_id in [Catalog.BlockType.GATE, Catalog.BlockType.LOOM, Catalog.BlockType.WORKBENCH, Catalog.BlockType.FURNACE, Catalog.BlockType.ANVIL, Catalog.BlockType.MACHINE_SHOP, Catalog.BlockType.LABORATORY] else 1), "gate, loom, workbench, furnace, anvil and machine shop distinguish their materials while legacy meshes retain one surface")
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
		var expected_size := Vector3(2.0, 1.0, 1.0) if block_id == Catalog.BlockType.LARGE_BLOCK else Vector3.ONE
		if block_id == Catalog.BlockType.GATE: expected_size = Vector3(1, 2, 1)
		if block_id == Catalog.BlockType.ROPE_BRIDGE: expected_size = Vector3(3, 1, 1)
		if block_id == Catalog.BlockType.STOCKPILE:
			expected_size.y = Catalog.STOCKPILE_HEIGHT
		_check(mesh.get_aabb().position.is_equal_approx(Vector3.ZERO)
			and mesh.get_aabb().size.is_equal_approx(expected_size), "mesh bounds match the block's physical shape")
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		_check(material != null and material.vertex_color_use_as_albedo, "standalone previews display block tints")
		for surface in range(1, mesh.get_surface_count()):
			var extra: Array = mesh.surface_get_arrays(surface)
			var extra_vertices: PackedVector3Array = extra[Mesh.ARRAY_VERTEX]
			var extra_normals: PackedVector3Array = extra[Mesh.ARRAY_NORMAL]
			var extra_colors: PackedColorArray = extra[Mesh.ARRAY_COLOR]
			_check(extra_vertices.size() == extra_normals.size() and extra_vertices.size() == extra_colors.size(), "additional panel surface has normals and tints for every vertex")
			var extra_winding := true
			for index in range(0, extra_vertices.size(), 3):
				extra_winding = extra_winding and (extra_vertices[index + 1] - extra_vertices[index]).cross(extra_vertices[index + 2] - extra_vertices[index]).dot(extra_normals[index]) < -0.000001
			_check(extra_winding, "additional panel triangles have outward winding")


func _test_stair_collision() -> void:
	var boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.BlockType.STAIRS)
	_check(boxes.size() == 2, "stairs use exactly two step collision volumes")
	var total_volume := 0.0
	for box: AABB in boxes:
		total_volume += box.get_volume()
	_check(is_equal_approx(total_volume, 0.75), "stairs retain open space above the low tread")
	_check(_inside_boxes(Vector3(0.5, 0.25, 0.75), boxes), "lower +Z tread is solid")
	_check(not _inside_boxes(Vector3(0.5, 0.75, 0.75), boxes), "lower +Z tread has open headroom")
	_check(_inside_boxes(Vector3(0.5, 0.75, 0.25), boxes), "stairs climb toward -Z")
	var rack_boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.BlockType.WEAPON_RACK)
	_check(rack_boxes.size() == 1 and rack_boxes[0] == AABB(Vector3.ZERO, Vector3.ONE),
		"weapon rack keeps a solid unit-cube collision top")
	var station_boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.BlockType.CHOPPING_BLOCK)
	_check(station_boxes.size() == 1 and station_boxes[0] == AABB(Vector3.ZERO, Vector3.ONE),
		"chopping station reserves a solid unit-cube collision")
	var forge_boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.BlockType.FORGE)
	_check(forge_boxes.size() == 1 and forge_boxes[0] == AABB(Vector3.ZERO, Vector3.ONE),
		"forge's hot work area reserves a solid unit-cube collision")
	var rack_colors: PackedColorArray = Catalog.create_mesh(Catalog.BlockType.WEAPON_RACK).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	_check(not rack_colors.has(Catalog.METAL) and not rack_colors.has(Catalog.GOLD),
		"an empty rack has no decorative weapons that could imply available equipment")


func _test_stockpile_plate() -> void:
	var anchor := Vector3i(3, -5, 7)
	var mesh: ArrayMesh = Catalog.create_mesh(Catalog.BlockType.STOCKPILE)
	var boxes: Array[AABB] = Catalog.geometry_boxes(Catalog.BlockType.STOCKPILE)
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
		var placement := Catalog.placement_transform(Catalog.BlockType.STOCKPILE, rotation, anchor)
		var mesh_bounds := placement * mesh.get_aabb()
		var collision_bounds := placement * boxes[0]
		_check(mesh_bounds.position.is_equal_approx(Vector3(anchor))
			and mesh_bounds.size.is_equal_approx(plate_size), "rotated stockpile mesh stays anchored and 15 cm high")
		_check(collision_bounds.position.is_equal_approx(mesh_bounds.position)
			and collision_bounds.size.is_equal_approx(mesh_bounds.size), "rotated stockpile collision matches its visible plate")
		_check(Catalog.footprint(Catalog.BlockType.STOCKPILE, rotation) == [Vector3i.ZERO],
			"flat stockpile still reserves exactly one logical grid cell")


func _inside_boxes(point: Vector3, boxes: Array[AABB]) -> bool:
	for box: AABB in boxes:
		if box.has_point(point):
			return true
	return false


func _test_recipes_and_resources() -> void:
	var expected := {Catalog.BlockType.STONE: Catalog.BlockType.STONE, Catalog.BlockType.LARGE_BLOCK: Catalog.BlockType.STONE, Catalog.BlockType.STOCKPILE: Catalog.BlockType.WOOD_PLANK, Catalog.BlockType.STAIRS: Catalog.BlockType.WOOD_PLANK, Catalog.BlockType.WEAPON_RACK: Catalog.BlockType.WOOD_PLANK, Catalog.BlockType.CHOPPING_BLOCK: Catalog.BlockType.STONE, Catalog.BlockType.FORGE: Catalog.BlockType.STONE}
	for block_id: Catalog.BlockType in expected:
		_check(Catalog.build_material(block_id) == expected[block_id], "blueprint requires the exact recipe material")
		var cost := Catalog.build_cost(block_id)
		var quantity := 2 if block_id == Catalog.BlockType.FORGE else 1
		_check(cost.size() == 1 and int(cost.get(expected[block_id], 0)) == quantity,
			"blueprint cost preserves the number of required physical resources")
		_check(Catalog.build_materials(block_id).size() == quantity,
			"pickup list represents each consumed resource separately")
		cost.clear()
		_check(not Catalog.build_cost(block_id).is_empty(), "caller cannot mutate the shared recipe")
		_check(Catalog.cost_text(block_id) == "%d × %s" % [quantity, "kamień" if expected[block_id] == Catalog.BlockType.STONE else "deska"],
			"UI cost text agrees with the consumed material")
	_check(Catalog.build_cost(UNKNOWN_BLOCK).is_empty() and Catalog.build_material(UNKNOWN_BLOCK) == Catalog.BlockType.AIR,
		"unknown structures cannot acquire a free or arbitrary recipe")
	_check(Catalog.is_resource_material(Catalog.BlockType.WOOD_PLANK) and not Catalog.is_buildable(Catalog.BlockType.WOOD_PLANK),
		"plank is a transportable resource, never a standalone voxel blueprint")
	var plank_mesh := Catalog.resource_mesh(Catalog.BlockType.WOOD_PLANK)
	var plank_shape := Catalog.resource_shape(Catalog.BlockType.WOOD_PLANK) as BoxShape3D
	_check(plank_mesh.get_aabb().size.is_equal_approx(Vector3(0.38, 0.12, 0.38))
		and plank_shape.size.is_equal_approx(plank_mesh.get_aabb().size),
		"plank has matching flat mesh/collision and fits warehouse slots")
	_check(Catalog.resource_visual_material(Catalog.BlockType.WOOD_PLANK).albedo_color != Catalog.resource_visual_material(Catalog.BlockType.WOOD_LOG).albedo_color,
		"crafted plank is visibly different from a raw log")
	_check(Catalog.build_materials(Catalog.BlockType.FORGE) == [Catalog.BlockType.STONE, Catalog.BlockType.STONE], "forge reserves two stone bodies")
	_check(Catalog.craft_inputs(Catalog.BlockType.FORGE) == [Catalog.BlockType.ORE, Catalog.BlockType.WOOD_PLANK], "sword recipe fetches ore first and plank second")
	var inputs := Catalog.craft_inputs(Catalog.BlockType.FORGE)
	inputs.clear()
	_check(Catalog.craft_inputs(Catalog.BlockType.FORGE) == [Catalog.BlockType.ORE, Catalog.BlockType.WOOD_PLANK], "a worker cannot mutate the global crafting recipe")
	_check(Catalog.craft_output_material(Catalog.BlockType.FORGE) == Catalog.BlockType.SWORD
		and Catalog.craft_output_count(Catalog.BlockType.FORGE) == 1
		and is_equal_approx(Catalog.craft_seconds(Catalog.BlockType.FORGE), 2.0), "one sword requires a full two-second forging cycle")
	_check(Catalog.craft_inputs(Catalog.BlockType.CHOPPING_BLOCK) == [Catalog.BlockType.WOOD_LOG]
		and Catalog.craft_output_material(Catalog.BlockType.CHOPPING_BLOCK) == Catalog.BlockType.WOOD_PLANK
		and Catalog.craft_output_count(Catalog.BlockType.CHOPPING_BLOCK) == 2, "plank recipe remains one log to two planks")
	_check(Catalog.craft_inputs(Catalog.BlockType.STOCKPILE).is_empty()
		and Catalog.craft_output_material(Catalog.BlockType.STOCKPILE) == Catalog.BlockType.AIR
		and Catalog.craft_output_count(Catalog.BlockType.STOCKPILE) == 0, "ordinary structures cannot produce resources")
	_check(Catalog.is_resource_material(Catalog.BlockType.SWORD) and not Catalog.is_buildable(Catalog.BlockType.SWORD),
		"sword is physical equipment rather than a buildable voxel")
	var sword_mesh := Catalog.resource_mesh(Catalog.BlockType.SWORD)
	var sword_shape := Catalog.resource_shape(Catalog.BlockType.SWORD) as BoxShape3D
	var collider_bounds := AABB(-sword_shape.size * 0.5, sword_shape.size)
	_check(collider_bounds.encloses(sword_mesh.get_aabb())
		and sword_shape.size.length() < 0.57, "sword silhouette is enclosed by its warehouse-sized collision")
	var sword_colors: PackedColorArray = sword_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	_check(sword_colors.has(Catalog.METAL) and sword_colors.has(Catalog.WOOD),
		"physical sword has visibly separate steel blade and wooden grip")
	_check(sword_mesh == Catalog.resource_mesh(Catalog.BlockType.SWORD)
		and sword_shape == Catalog.resource_shape(Catalog.BlockType.SWORD), "debris and carried sword share mesh and collider resources")
	var sword_body := Debris.new()
	sword_body.configure(Catalog.resource_mesh(Catalog.BlockType.STONE), Catalog.resource_shape(Catalog.BlockType.STONE))
	sword_body.configure_resource(null, null, Catalog.BlockType.SWORD)
	_check(sword_body.resource_type == Debris.ResourceType.SWORD and sword_body.material_id == Catalog.BlockType.SWORD,
		"physical sword keeps its equipment type instead of falling back to stone")
	_check(sword_body.get_node("MeshInstance3D").mesh == sword_mesh
		and sword_body.get_node("CollisionShape3D").shape == sword_shape,
		"configuring sword debris installs its correct shared geometry")
	sword_body.free()
