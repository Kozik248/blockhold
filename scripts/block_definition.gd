@tool
class_name BlockDefinition
extends Node3D
## Root of an editable block prefab. All coordinates use one metre per voxel.
## CollisionShape3D (BoxShape3D, metadata footprint=true, disabled) describes
## reserved cells; enabled additional BoxShape3D children describe real physics.
## MeshInstance3D and any additional mesh children supply the actual visual.
## build_cost/craft_inputs keys are DebrisBlock.ResourceType (0..4), not voxel IDs.

@export var block_name: String = "Nowy blok"
@export_range(BlockCatalog.BlockType.STONE, 255, 1) var block_id: BlockCatalog.BlockType = BlockCatalog.BlockType.CUSTOM
@export var is_functional_entity: bool = false
@export var build_cost: Dictionary = {DebrisBlock.ResourceType.STONE_CHUNK: 1}
## Named costs override the legacy enum palette when non-empty.
@export var build_resource_cost: Dictionary = {}
@export_group("Build Menu")
## Category and section labels shown in the build selector. Empty values use
## the legacy recipe/classification fallback, so older prefabs remain visible.
@export var build_category: String = ""
@export var build_subcategory: String = ""
@export var build_visible := true # Internal state variants remain valid physical definitions.
@export_group("")
## Enable only for a full rectangular cuboid. Catalogue validates this hint.
## Structural cubes enter greedy meshing; other structural meshes are baked.
@export var greedy_cube: bool = false
## Obstacle override for shapes without a known walking profile. Set false for
## ordinary full-height cubes/bridges; functional stations normally stay true.
@export var nav_obstacle: bool = true
## Flat deck height within its single reserved layer. Stairs keep their
## existing directional two-tread profile; stockpiles retain the legacy 0.15 m.
@export_range(0.05, 1.0, 0.05) var walk_surface_height: float = 1.0
## Every listed external grid contact must be rooted independently before this
## object can transmit support. Coordinates use the normalized footprint.
## Empty preserves legacy ANY-contact support; a span can name its two ends.
@export var required_support_cells: Array[Vector3i] = []
@export_group("Crafting (ResourceType keys)")
@export var craft_inputs: Dictionary = {}
@export var craft_resource_inputs: Dictionary = {}
@export var craft_output_key: String = ""
@export_range(-1, 4, 1) var craft_output: int = -1
@export_range(0, 16, 1) var craft_output_count: int = 0
@export_range(0.1, 60.0, 0.1) var craft_seconds: float = 2.0


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	var footprint := find_child("CollisionShape3D", true, false) as CollisionShape3D
	if footprint == null or not footprint.shape is BoxShape3D:
		warnings.append("Add CollisionShape3D with BoxShape3D for the grid footprint.")
	if not find_child("MeshInstance3D", true, false) is MeshInstance3D:
		warnings.append("Add MeshInstance3D for visuals and hologram preview.")
	if block_name.strip_edges().is_empty() or (build_cost.is_empty() and build_resource_cost.is_empty()):
		warnings.append("Set a name and a non-empty ResourceType build_cost recipe.")
	return warnings


const RESOURCE_TO_MATERIAL := BlockCatalog.RESOURCE_TO_MATERIAL


## This extraction never enters SceneTree. It runs only during loading/catalogue
## registration, before tasks and background mesh workers are started.
static func read_scene(scene: PackedScene) -> Dictionary:
	if scene == null:
		return {"error": "PackedScene is null."}
	var root := scene.instantiate()
	if not root is BlockDefinition:
		root.free()
		return {"error": "Root must use BlockDefinition.gd."}
	var result := _read_root(root, scene)
	root.free()
	return result


static func _read_root(root: BlockDefinition, scene: PackedScene) -> Dictionary:
	if not root.transform.is_equal_approx(Transform3D.IDENTITY):
		return {"error": "Root transform must be identity; edit transforms of child meshes/collisions."}
	for child: Node in root.find_children("*", "Node3D", true, false):
		if child.top_level:
			return {"error": "Prefab Node3D descendants must not use top_level."}
	var id := root.block_id
	if id < BlockCatalog.BlockType.STONE or id > 255 \
			or (id > BlockCatalog.BlockType.STONE and id < BlockCatalog.BlockType.LARGE_BLOCK):
		return {"error": "ID must be 2 or 9..255; terrain/resource IDs 1 and 3..8 are reserved."}
	var footprint := root.find_child("CollisionShape3D", true, false) as CollisionShape3D
	var primary := root.find_child("MeshInstance3D", true, false) as MeshInstance3D
	if root.block_name.strip_edges().is_empty() or footprint == null or not footprint.shape is BoxShape3D or primary == null or primary.mesh == null:
		return {"error": "Set a name, MeshInstance3D and CollisionShape3D with BoxShape3D."}
	var shape: BoxShape3D = footprint.shape
	var relative := relative_transform(root, footprint)
	var bounds: AABB = relative * AABB(-shape.size * 0.5, shape.size)
	var dimensions := Vector3i(bounds.size.ceil())
	var offset := -bounds.position
	if not footprint.get_parent() is StaticBody3D or not footprint.disabled or not footprint.get_meta("footprint", false):
		return {"error": "Footprint CollisionShape3D must be disabled, metadata footprint=true, under StaticBody3D."}
	if not _axis_aligned(relative.basis) or not bounds.position.is_equal_approx(bounds.position.round()) or dimensions.x < 1 or dimensions.y < 1 or dimensions.z < 1 or dimensions.x > 64 or dimensions.y > 48 or dimensions.z > 64:
		return {"error": "Footprint must be axis-aligned, have an integer minimum and fit the voxel volume."}
	if id in [BlockCatalog.BlockType.STOCKPILE, BlockCatalog.BlockType.STAIRS,
		BlockCatalog.BlockType.WEAPON_RACK, BlockCatalog.BlockType.CHOPPING_BLOCK,
		BlockCatalog.BlockType.FORGE] and dimensions != Vector3i.ONE:
		return {"error": "Legacy stockpile/stairs/rack/workstation IDs require a one-cell footprint."}
	if (id in [BlockCatalog.BlockType.STONE, BlockCatalog.BlockType.LARGE_BLOCK,
		BlockCatalog.BlockType.STAIRS] and root.is_functional_entity) \
		or (id in [BlockCatalog.BlockType.STOCKPILE, BlockCatalog.BlockType.WEAPON_RACK,
			BlockCatalog.BlockType.CHOPPING_BLOCK, BlockCatalog.BlockType.FORGE] and not root.is_functional_entity):
		return {"error": "Legacy ID has incompatible structural/functional classification."}
	if id >= 16 and BlockCatalog.Economy.key_for_material(int(id)) != "":
		return {"error": "Prefab ID collides with a registered resource bridge ID."}
	var cost := _convert_named_recipe(root.build_resource_cost,BlockCatalog.Economy.MAX_BUILD_INPUTS) if not root.build_resource_cost.is_empty() else _convert_recipe(root.build_cost,BlockCatalog.Economy.MAX_BUILD_INPUTS,BlockCatalog.Economy.MAX_BUILD_INPUTS)
	var input_cost := _convert_named_recipe(root.craft_resource_inputs) if not root.craft_resource_inputs.is_empty() else _convert_recipe(root.craft_inputs)
	if cost.is_empty() or ((not root.craft_inputs.is_empty() or not root.craft_resource_inputs.is_empty()) and input_cost.is_empty()):
		return {"error": "Construction costs require valid resources and total 1..64; legacy craft input entries remain 1..16."}
	var output := root.craft_output
	var output_material: int = BlockCatalog.Economy.material_for_key(root.craft_output_key) if not root.craft_output_key.is_empty() else (RESOURCE_TO_MATERIAL[output] if output >= 0 and output < RESOURCE_TO_MATERIAL.size() else 0)
	var output_count := root.craft_output_count
	if not input_cost.is_empty():
		if not root.is_functional_entity or output_material == 0 or output_count < 1 or output_count > 16 or not is_finite(root.craft_seconds) or root.craft_seconds < 0.1:
			return {"error": "Crafting requires a functional station, valid output/count and positive duration."}
	elif output != -1 or not root.craft_output_key.is_empty() or output_count != 0:
		return {"error": "A craft output requires an input recipe."}
	var boxes: Array[AABB] = []
	for node: Node in root.find_children("*", "CollisionShape3D", true, false):
		var collision := node as CollisionShape3D
		if collision.disabled or collision.get_meta("footprint", false):
			continue
		if not collision.get_parent() is StaticBody3D:
			return {"error": "Physical CollisionShape3D must be a child of StaticBody3D."}
		if not collision.shape is BoxShape3D or not _axis_aligned(relative_transform(root, collision).basis):
			return {"error": "Actual collisions must be axis-aligned BoxShape3D children."}
		var actual: BoxShape3D = collision.shape
		var box: AABB = relative_transform(root, collision) * AABB(-actual.size * 0.5, actual.size)
		box.position += offset
		if not AABB(Vector3.ZERO, Vector3(dimensions)).grow(0.0001).encloses(box):
			return {"error": "Collision extends outside the reserved footprint."}
		boxes.append(box)
	if boxes.is_empty():
		if root.is_functional_entity:
			return {"error": "Functional prefab requires at least one enabled physical BoxShape3D."}
		boxes.append(AABB(Vector3.ZERO, bounds.size))
	if id == BlockCatalog.BlockType.STOCKPILE and (boxes.size() != 1 or not boxes[0].is_equal_approx(AABB(Vector3.ZERO, Vector3(1, BlockCatalog.STOCKPILE_HEIGHT, 1)))):
		return {"error": "Stockpile ID10 requires its 0.15 metre platform collision profile."}
	if id == BlockCatalog.BlockType.STAIRS and (boxes.size() != 2 or not boxes.has(AABB(Vector3.ZERO, Vector3(1, 0.5, 1))) or not boxes.has(AABB(Vector3(0, 0.5, 0), Vector3(1, 0.5, 0.5)))):
		return {"error": "Stairs ID11 requires the existing two-tread 0.5/1 metre collision profile."}
	var height := root.walk_surface_height
	if not is_finite(height) or height < 0.05 or height > 1.0:
		return {"error": "Flat walking height must be finite and within 0.05..1 metre."}
	if id == BlockCatalog.BlockType.STOCKPILE:
		if not is_equal_approx(height,1.0) and not is_equal_approx(height,BlockCatalog.STOCKPILE_HEIGHT):
			return {"error": "Stockpile ID10 retains its legacy platform height."}
		height = BlockCatalog.STOCKPILE_HEIGHT
	elif height < 1.0:
		if dimensions.y != 1 or root.nav_obstacle or root.greedy_cube or id == BlockCatalog.BlockType.STAIRS:
			return {"error": "Low walking decks require one layer, passable navigation and non-greedy geometry."}
		var deck := AABB(Vector3.ZERO,Vector3(dimensions.x,height,dimensions.z))
		if not boxes.has(deck):
			return {"error": "Low walking deck needs a full-footprint collider at the declared height."}
		# Reserve the complete swept corridor, including spaces between grid
		# anchors. A post at a cell boundary must not become an invisible wall.
		var body := AABB(Vector3(0.22,height + 0.001,0.22),Vector3(dimensions.x - 0.44,1.698,dimensions.z - 0.44))
		for box: AABB in boxes:
			if body.intersects(box):
				return {"error": "Walking deck collider intrudes into the actor corridor."}
	var baked := _bake_mesh(root, offset)
	if not root.required_support_cells.is_empty():
		if root.required_support_cells.size() < 2 or root.required_support_cells.size() > 16:
			return {"error": "Required support contacts must contain 2..16 unique external cells."}
		var contacts: Dictionary = {}
		for contact: Vector3i in root.required_support_cells:
			var nearest := contact.clamp(Vector3i.ZERO, dimensions - Vector3i.ONE)
			var delta := contact - nearest
			if contacts.has(contact) or absi(delta.x) + absi(delta.y) + absi(delta.z) != 1:
				return {"error": "Required support contact must touch an external footprint face exactly once."}
			contacts[contact] = true
	if baked.is_empty():
		return {"error": "Visual meshes must contain valid triangles and normals."}
	var mesh: ArrayMesh = baked.mesh
	var mesh_bounds := mesh.get_aabb()
	if not AABB(Vector3.ZERO, Vector3(dimensions)).grow(0.0001).encloses(mesh_bounds):
		return {"error": "Visual extends outside the reserved footprint."}
	if root.greedy_cube and (root.is_functional_entity or boxes.size() != 1 or not boxes[0].is_equal_approx(AABB(Vector3.ZERO, Vector3(dimensions))) or not mesh_bounds.is_equal_approx(boxes[0]) or not _is_full_box_mesh(mesh, boxes[0]) or not baked.simple_material):
		return {"error": "greedy_cube requires a full cuboid, uniform color and simple untextured material."}
	var inputs: Array[int] = []
	for material: int in input_cost:
		for _index in range(int(input_cost[material])):
			inputs.append(material)
	var collision_faces := PackedVector3Array()
	for box: AABB in boxes:
		var primitive := BoxMesh.new()
		primitive.size = box.size
		for vertex: Vector3 in primitive.get_faces():
			collision_faces.append(vertex + box.get_center())
	return {
		"id": id, "name": root.block_name.strip_edges(), "scene_name": str(root.name),
		"is_functional": root.is_functional_entity, "nav_obstacle": root.nav_obstacle,
		"walk_surface_height": height,
		"required_support_cells": root.required_support_cells.duplicate(),
		"greedy_cube": root.greedy_cube, "scene": scene, "cost": cost,
		"build_category": root.build_category.strip_edges(),
		"build_visible": root.build_visible,
		"build_subcategory": root.build_subcategory.strip_edges(),
		"dimensions": dimensions, "footprint_bounds": bounds, "anchor_offset": offset,
		"geometry_boxes": boxes, "mesh": mesh, "surfaces": baked.surfaces,
		"materials": baked.materials, "color": baked.color, "collision_faces": collision_faces,
		"craft_inputs": inputs, "craft_output": output_material,
		"craft_output_count": output_count, "craft_seconds": root.craft_seconds,
	}


static func _convert_recipe(recipe: Dictionary, maximum_entry: int = 16, maximum_total: int = -1) -> Dictionary[BlockCatalog.BlockType, int]:
	var cost: Dictionary[BlockCatalog.BlockType, int] = {}
	var total := 0
	for key: Variant in recipe:
		var value: Variant = recipe[key]
		if typeof(key) != TYPE_INT or int(key) < 0 or int(key) >= RESOURCE_TO_MATERIAL.size() or typeof(value) != TYPE_INT or int(value) < 1 or int(value) > maximum_entry:
			return {}
		cost[RESOURCE_TO_MATERIAL[int(key)] as BlockCatalog.BlockType] = int(value)
		total += int(value)
	if maximum_total >= 0 and total > maximum_total: cost.clear()
	return cost


static func _convert_named_recipe(recipe: Dictionary, maximum: int = 16) -> Dictionary[BlockCatalog.BlockType, int]:
	var cost: Dictionary[BlockCatalog.BlockType, int] = {}
	var total := 0
	for key: Variant in recipe:
		var value: Variant = recipe[key]
		if not key is String or not value is int or value < 1 or value > maximum: return {}
		var material := BlockCatalog.Economy.material_for_key(key)
		if material == 0: return {}
		cost[material as BlockCatalog.BlockType] = value
		total += value
	if total > maximum: cost.clear()
	return cost


static func _axis_aligned(basis: Basis) -> bool:
	for axis in [basis.x, basis.y, basis.z]:
		var nonzero := 0
		for component in range(3):
			if absf(axis[component]) > 0.0001:
				nonzero += 1
		if nonzero != 1:
			return false
	return true


static func relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var transform := Transform3D.IDENTITY
	var current := node
	while current != root:
		transform = current.transform * transform
		current = current.get_parent() as Node3D
		if current == null:
			return Transform3D.IDENTITY
	return transform


static func _simple_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.9
	return material


static func _can_simplify_material(material: StandardMaterial3D) -> bool:
	# A short feature whitelist would lose new engine flags, normal maps, alpha,
	# culling or UV controls. Compare ALL persisted rendering properties instead.
	# Only albedo tint is deliberately moved to vertex colors for greedy cubes.
	if material.get_script() != null:
		return false
	var default := StandardMaterial3D.new()
	default.roughness = 0.9
	for property: Dictionary in material.get_property_list():
		var name: String = str(property.name)
		if (int(property.usage) & PROPERTY_USAGE_STORAGE) == 0 or name.begins_with("resource_") or name == "script" or name == "albedo_color":
			continue
		if material.get(name) != default.get(name):
			return false
	return true


static func _visible_relative_to_root(root: Node3D, visual: Node3D) -> bool:
	# is_visible_in_tree() always reports false for this off-tree extraction.
	var current := visual
	while current != null:
		if not current.visible:
			return false
		if current == root:
			return true
		current = current.get_parent() as Node3D
	return false


static func _bake_mesh(root: Node3D, offset: Vector3) -> Dictionary:
	var groups := {}
	var materials: Array[Material] = []
	var simple_material := true
	var color_hint := Color.TRANSPARENT
	var uniform := true
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var visual := node as MeshInstance3D
		if visual.mesh == null or not _visible_relative_to_root(root, visual):
			continue
		var transform := relative_transform(root, visual)
		transform.origin += offset
		if is_zero_approx(transform.basis.determinant()):
			return {}
		var normal_basis := transform.basis.inverse().transposed()
		for surface_index in range(visual.mesh.get_surface_count()):
			if visual.mesh is ArrayMesh and visual.mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				return {}
			var source: Array = visual.mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
			var colors: PackedColorArray = source[Mesh.ARRAY_COLOR] if source[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var uvs: PackedVector2Array = source[Mesh.ARRAY_TEX_UV] if source[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var uv2s: PackedVector2Array = source[Mesh.ARRAY_TEX_UV2] if source[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
			var tangents: PackedFloat32Array = source[Mesh.ARRAY_TANGENT] if source[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
			var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if vertices.is_empty() or normals.size() != vertices.size():
				return {}
			var material := visual.get_active_material(surface_index)
			var tint := Color.WHITE
			var use_colors := true
			var key := 0
			var resolved: Material
			if material is StandardMaterial3D:
				tint = material.albedo_color
				use_colors = material.vertex_color_use_as_albedo
				var simple := _can_simplify_material(material)
				if simple:
					resolved = _simple_material()
				else:
					key = material.get_instance_id()
					simple_material = false
					resolved = material.duplicate()
					# Preserve the entire authored PBR material. Vertex colors retain
					# their source values/encoding and are not multiplied a second time.
					tint = Color.WHITE
					use_colors = true
			elif material != null:
				key = material.get_instance_id()
				simple_material = false
				resolved = material.duplicate()
			else:
				resolved = _simple_material()
			if not groups.has(key):
				groups[key] = {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "tangents": PackedFloat32Array(), "material_index": materials.size()}
				materials.append(resolved)
			var group: Dictionary = groups[key]
			var count := indices.size() if not indices.is_empty() else vertices.size()
			if count % 3 != 0:
				return {}
			for triangle in range(0, count, 3):
				for corner in range(3):
					var order := 2 - corner if transform.basis.determinant() < 0 else corner
					var index := indices[triangle + order] if not indices.is_empty() else triangle + order
					if index < 0 or index >= vertices.size():
						return {}
					var color := tint * colors[index] if use_colors and colors.size() == vertices.size() else tint
					if color_hint == Color.TRANSPARENT:
						color_hint = color
					uniform = uniform and color_hint.is_equal_approx(color)
					group.vertices.append(transform * vertices[index])
					var normal := (normal_basis * normals[index]).normalized()
					group.normals.append(normal)
					group.colors.append(color)
					group.uv.append(uvs[index] if uvs.size() == vertices.size() else Vector2.ZERO)
					group.uv2.append(uv2s[index] if uv2s.size() == vertices.size() else Vector2.ZERO)
					var tangent: Vector3
					var handedness := 1.0
					if tangents.size() == vertices.size() * 4:
						tangent = transform.basis * Vector3(tangents[index * 4], tangents[index * 4 + 1], tangents[index * 4 + 2])
						handedness = tangents[index * 4 + 3] * signf(transform.basis.determinant())
					else:
						tangent = Vector3.UP.cross(normal) if absf(normal.y) < 0.99 else Vector3.RIGHT
					tangent = (tangent - normal * normal.dot(tangent)).normalized()
					group.tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, handedness]))
	var mesh := ArrayMesh.new()
	var surfaces: Array[Dictionary] = []
	for group: Dictionary in groups.values():
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group.vertices
		arrays[Mesh.ARRAY_NORMAL] = group.normals
		arrays[Mesh.ARRAY_COLOR] = group.colors
		arrays[Mesh.ARRAY_TEX_UV] = group.uv
		arrays[Mesh.ARRAY_TEX_UV2] = group.uv2
		arrays[Mesh.ARRAY_TANGENT] = group.tangents
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials[group.material_index])
		surfaces.append({"arrays": arrays, "material_index": group.material_index})
	return {} if surfaces.is_empty() else {"mesh": mesh, "surfaces": surfaces, "materials": materials, "color": color_hint, "simple_material": simple_material and uniform}


static func _is_full_box_mesh(mesh: ArrayMesh, box: AABB) -> bool:
	var faces := mesh.get_faces()
	var areas := PackedFloat64Array([0, 0, 0, 0, 0, 0])
	for index in range(0, faces.size(), 3):
		var a := faces[index]
		var b := faces[index + 1]
		var c := faces[index + 2]
		var boundary := -1
		for axis in range(3):
			for side in range(2):
				var plane: float = box.position[axis] if side == 0 else box.end[axis]
				if is_equal_approx(a[axis], plane) and is_equal_approx(b[axis], plane) and is_equal_approx(c[axis], plane):
					boundary = axis * 2 + side
		if boundary == -1:
			return false
		areas[boundary] += (b - a).cross(c - a).length() * 0.5
	for axis in range(3):
		var expected: float = box.size[(axis + 1) % 3] * box.size[(axis + 2) % 3]
		if not is_equal_approx(areas[axis * 2], expected) or not is_equal_approx(areas[axis * 2 + 1], expected):
			return false
	return true
