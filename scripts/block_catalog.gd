class_name BlockCatalog
extends RefCounted
## Shared definitions for build previews, committed blocks and their collision.
## Mesh coordinates are positive: [0, size]. A placement anchor is always the
## minimum occupied voxel, even after rotation. Stairs rise toward local -Z.

const SMALL := 2
const BRICK := 9
const STOCKPILE := 10
const STOCKPILE_HEIGHT := 0.15
const STAIRS := 11
const WEAPON_RACK := 12
const CHOPPING_BLOCK := 13
const WOOD_LOG := 5 # Resource only: trees never occupy the voxel array.
const WOOD_PLANK := 6 # Crafted resource only: one log produces two planks.
const BUILDABLE_IDS: Array[int] = [SMALL, BRICK, STAIRS, STOCKPILE, WEAPON_RACK, CHOPPING_BLOCK]
# Costs refer to DebrisBlock.material_id, never the separate ResourceType enum.
# One blueprint reserves one physical resource, including a two-cell brick.
const BUILD_COSTS := {
	SMALL: {SMALL: 1},
	BRICK: {SMALL: 1},
	STOCKPILE: {WOOD_PLANK: 1},
	STAIRS: {WOOD_PLANK: 1},
	WEAPON_RACK: {WOOD_PLANK: 1},
	CHOPPING_BLOCK: {SMALL: 1},
}

const STONE := Color("8cabb5")
const STONE_LIGHT := Color("afc8cc")
const GREEN := Color("426950")
const GREEN_LIGHT := Color("60845a")
const WOOD := Color("714b32")
const WOOD_LIGHT := Color("a3794a")
const METAL := Color("ccdadd")
const GOLD := Color("d4af61")
const EARTH := Color("8c7950")
const ORE := Color("bf8952")
const PLANK := Color("dbb77e")

static var _terrain_materials: Dictionary = {}
static var _resource_materials: Dictionary = {}
static var _resource_meshes: Dictionary = {}
static var _resource_shapes: Dictionary = {}


static func is_buildable(block_id: int) -> bool:
	return block_id in BUILDABLE_IDS


static func display_name(block_id: int) -> String:
	match block_id:
		SMALL:
			return "Mały Klocek"
		BRICK:
			return "Duży Klocek (Cegła)"
		STOCKPILE:
			return "Magazyn"
		STAIRS:
			return "Schody"
		WEAPON_RACK:
			return "Stojak na Broń"
		CHOPPING_BLOCK:
			return "Pień Cieśli"
	return "Nieznany blok"


static func build_cost(block_id: int) -> Dictionary:
	# Return a copy so menus and reservations cannot mutate global recipes.
	return (BUILD_COSTS.get(block_id, {}) as Dictionary).duplicate()


static func build_material(block_id: int) -> int:
	var cost := build_cost(block_id)
	return int(cost.keys()[0]) if not cost.is_empty() else 0


static func cost_text(block_id: int) -> String:
	match build_material(block_id):
		SMALL: return "1 × kamień"
		WOOD_PLANK: return "1 × deska"
	return "Brak receptury"


static func resource_material(block_id: int) -> int:
	# Functional IDs describe an object, not an index in the raw-resource palette.
	if block_id >= 1 and block_id <= WOOD_PLANK:
		return block_id
	return build_material(block_id)


static func is_resource_material(material_id: int) -> bool:
	# IDs 1/4 remain valid for old PoC fixtures. Natural island drops are 2/3/5.
	return material_id >= 1 and material_id <= WOOD_PLANK


static func terrain_color(material_id: int) -> Color:
	match material_id:
		1: return EARTH
		2: return STONE
		3: return ORE
		4: return GOLD
		WOOD_LOG: return WOOD
		WOOD_PLANK: return PLANK
	return Color.TRANSPARENT


static func terrain_material(material_id: int) -> StandardMaterial3D:
	# Separate ore surfaces retain metalness even when a chunk uses vertex colors.
	if not _terrain_materials.has(material_id):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.28 if material_id == 3 else 0.9
		material.metallic = 0.72 if material_id == 3 else 0.0
		_terrain_materials[material_id] = material
	return _terrain_materials[material_id]


static func resource_visual_material(material_id: int) -> StandardMaterial3D:
	if not _resource_materials.has(material_id):
		var material := StandardMaterial3D.new()
		material.albedo_color = terrain_color(material_id)
		material.roughness = 0.27 if material_id in [3, 4] else 0.82
		material.metallic = 0.8 if material_id in [3, 4] else 0.0
		_resource_materials[material_id] = material
	return _resource_materials[material_id]


static func resource_mesh(material_id: int) -> Mesh:
	if _resource_meshes.has(material_id):
		return _resource_meshes[material_id]
	var mesh: Mesh
	if material_id == WOOD_LOG:
		mesh = _create_log_mesh()
	elif material_id == WOOD_PLANK:
		var plank := BoxMesh.new()
		plank.size = Vector3(0.38, 0.12, 0.38)
		plank.material = resource_visual_material(material_id)
		mesh = plank
	elif material_id in [3, 4]:
		var ore := SphereMesh.new()
		ore.radius = 0.2
		ore.height = 0.4
		ore.radial_segments = 6
		ore.rings = 3
		ore.material = resource_visual_material(material_id)
		mesh = ore
	else:
		var stone := BoxMesh.new()
		stone.size = Vector3.ONE * 0.4
		stone.material = resource_visual_material(material_id)
		mesh = stone
	_resource_meshes[material_id] = mesh
	return mesh


static func resource_shape(material_id: int) -> Shape3D:
	if not _resource_shapes.has(material_id):
		var shape := BoxShape3D.new()
		# Conservative boxes prevent rolling logs from endlessly waking stockpiles.
		# All orientations remain inside the existing 0.44 m warehouse slots.
		shape.size = Vector3(0.38, 0.24, 0.38) if material_id == WOOD_LOG else Vector3.ONE * 0.4
		if material_id == WOOD_PLANK:
			shape.size = Vector3(0.38, 0.12, 0.38)
		_resource_shapes[material_id] = shape
	return _resource_shapes[material_id]


static func _create_log_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var bark := CylinderMesh.new()
	bark.top_radius = 0.12
	bark.bottom_radius = 0.12
	bark.height = 0.38
	bark.radial_segments = 8
	bark.cap_top = false
	bark.cap_bottom = false
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The primitive's Y axis becomes horizontal Z, centered on its body origin.
	surface.append_from(bark, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	surface.set_material(resource_visual_material(WOOD_LOG))
	surface.commit(mesh)
	var cut := CylinderMesh.new()
	cut.top_radius = 0.12
	cut.bottom_radius = 0.12
	cut.height = 0.001
	cut.radial_segments = 8
	var end_material := StandardMaterial3D.new()
	end_material.albedo_color = Color("cfac75")
	end_material.roughness = 0.9
	var ends := SurfaceTool.new()
	ends.begin(Mesh.PRIMITIVE_TRIANGLES)
	for direction in [-1.0, 1.0]:
		ends.append_from(cut, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, direction * 0.1895)))
	ends.set_material(end_material)
	ends.commit(mesh)
	return mesh


static func footprint(block_id: int, rotation: int = 0) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if not is_buildable(block_id):
		return result
	var dimensions := _dimensions(block_id)
	var minimum := Vector3i.ZERO
	for x in range(dimensions.x):
		for y in range(dimensions.y):
			for z in range(dimensions.z):
				var offset := _rotate_cell(Vector3i(x, y, z), rotation)
				minimum = minimum.min(offset)
				result.append(offset)
	for index in range(result.size()):
		result[index] -= minimum
	return result


static func placement_transform(block_id: int, rotation: int, cell: Vector3i) -> Transform3D:
	var orientation := _rotation_basis(rotation)
	var dimensions := Vector3(_dimensions(block_id))
	var minimum := Vector3.ZERO
	# Rotate the eight geometric corners, not the cell indices. A voxel rotated
	# 90 degrees around its origin also needs its one-unit width translated.
	for x in range(2):
		for y in range(2):
			for z in range(2):
				var corner := orientation * (Vector3(x, y, z) * dimensions)
				minimum = minimum.min(corner)
	return Transform3D(orientation, Vector3(cell) - minimum)


static func geometry_boxes(block_id: int) -> Array[AABB]:
	var result: Array[AABB] = []
	if not is_buildable(block_id):
		return result
	if block_id == STAIRS:
		# Two non-overlapping volumes: lower tread at +Z, upper tread at -Z.
		result.append(AABB(Vector3.ZERO, Vector3(1.0, 0.5, 1.0)))
		result.append(AABB(Vector3(0.0, 0.5, 0.0), Vector3(1.0, 0.5, 0.5)))
	elif block_id == STOCKPILE:
		# Storage owns one grid cell, but its empty physical platform is flat.
		result.append(AABB(Vector3.ZERO, Vector3(1.0, STOCKPILE_HEIGHT, 1.0)))
	else:
		result.append(AABB(Vector3.ZERO, Vector3(_dimensions(block_id))))
	return result


static func create_mesh(block_id: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match block_id:
		SMALL, BRICK:
			_append_box(surface, AABB(Vector3.ZERO, Vector3(_dimensions(block_id))), STONE)
		STAIRS:
			for box: AABB in geometry_boxes(block_id):
				_append_box(surface, box, STONE_LIGHT)
		STOCKPILE:
			_append_stockpile(surface)
		WEAPON_RACK:
			_append_weapon_rack(surface)
		CHOPPING_BLOCK:
			_append_chopping_block(surface)
		_:
			return ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	surface.set_material(material)
	return surface.commit()


static func _dimensions(block_id: int) -> Vector3i:
	return Vector3i(2, 1, 1) if block_id == BRICK else Vector3i.ONE


static func _rotate_cell(cell: Vector3i, rotation: int) -> Vector3i:
	match wrapi(rotation, 0, 4):
		1:
			return Vector3i(cell.z, cell.y, -cell.x)
		2:
			return Vector3i(-cell.x, cell.y, -cell.z)
		3:
			return Vector3i(-cell.z, cell.y, cell.x)
	return cell


static func _rotation_basis(rotation: int) -> Basis:
	# Integer axes keep quarter turns exact; no tiny sin/cos residue at borders.
	return Basis(Vector3(_rotate_cell(Vector3i.RIGHT, rotation)), Vector3.UP,
		Vector3(_rotate_cell(Vector3i.BACK, rotation)))


static func _append_box(surface: SurfaceTool, box: AABB, color: Color) -> void:
	var primitive := BoxMesh.new()
	primitive.size = box.size
	var arrays: Array = primitive.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var center := box.get_center()
	# Reuse Godot's outward normals and clockwise face winding.
	for index: int in indices:
		surface.set_color(color)
		surface.set_normal(normals[index])
		surface.add_vertex(vertices[index] + center)


static func _append_stockpile(surface: SurfaceTool) -> void:
	# Only real stored resources appear above this platform. Decorative rocks
	# would imply inventory and obstruct the walkable empty storage surface.
	_append_box(surface, AABB(Vector3.ZERO, Vector3(1.0, STOCKPILE_HEIGHT, 1.0)), GREEN)


static func _append_weapon_rack(surface: SurfaceTool) -> void:
	# Keep the detail inside the occupied voxel, with a slightly recessed front.
	_append_box(surface, AABB(Vector3.ZERO, Vector3(1.0, 1.0, 0.96)), WOOD)
	_append_box(surface, AABB(Vector3(0.0, 0.12, 0.96), Vector3(1.0, 0.1, 0.02)), WOOD_LIGHT)
	_append_box(surface, AABB(Vector3(0.0, 0.76, 0.96), Vector3(1.0, 0.1, 0.02)), WOOD_LIGHT)
	for x in [0.28, 0.72]:
		_append_box(surface, AABB(Vector3(x - 0.035, 0.34, 0.98), Vector3(0.07, 0.6, 0.02)), METAL)
		_append_box(surface, AABB(Vector3(x - 0.025, 0.13, 0.98), Vector3(0.05, 0.19, 0.02)), GOLD)
		_append_box(surface, AABB(Vector3(x - 0.13, 0.3, 0.98), Vector3(0.26, 0.04, 0.02)), GOLD)


static func _append_chopping_block(surface: SurfaceTool) -> void:
	# A full-cell collision reserves the whole workstation. Decorative geometry
	# stays inside that cell, so previews, selection and solid occupancy agree.
	_append_box(surface, AABB(Vector3.ZERO, Vector3(1.0, 0.12, 1.0)), STONE)
	_append_box(surface, AABB(Vector3(0.1, 0.12, 0.1), Vector3(0.8, 0.57, 0.8)), WOOD)
	_append_box(surface, AABB(Vector3(0.08, 0.69, 0.08), Vector3(0.84, 0.06, 0.84)), PLANK)
	# Embedded axe: short handle and silver head, capped at one block high.
	_append_box(surface, AABB(Vector3(0.53, 0.75, 0.45), Vector3(0.07, 0.25, 0.07)), WOOD_LIGHT)
	_append_box(surface, AABB(Vector3(0.38, 0.81, 0.44), Vector3(0.16, 0.14, 0.09)), METAL)
