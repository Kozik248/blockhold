class_name VoxelChunkMesher
extends RefCounted
## Pure geometry generation. The caller owns immutable snapshots; this code
## creates no Nodes, Mesh resources, Shape resources or server objects.
## Mesh creation and PhysicsServer3D RID uploads happen later on the main
## thread. Full-world data supplies neighbors across chunk seams.

const Biome=preload("res://scripts/system/map_biome.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Blocks = preload("res://scripts/economy/block_catalog.gd")
const DIMENSIONS := Integrity.DIMENSIONS
const VOLUME := Integrity.VOLUME
const SPECIAL_IDS := [Blocks.BlockType.STOCKPILE, Blocks.BlockType.STAIRS, Blocks.BlockType.WEAPON_RACK,
	Blocks.BlockType.CHOPPING_BLOCK, Blocks.BlockType.FORGE]
# Greedy mask encodes positive/negative BlockType IDs as opposite face normals.
# It therefore stores signed int values, never enum values or voxel bytes.
const EMPTY_FACE := 0


static func build(data: PackedByteArray, rotations: Dictionary,
		special_arrays: Dictionary, region_from := Vector3i.ZERO,
		region_to := DIMENSIONS) -> Dictionary:
	var surfaces := build_arrays(data, rotations, special_arrays, false, region_from, region_to)
	# Rendering preserves Dirt/Stone/Ore boundaries and their palettes. Physics
	# needs only the outer solid surface: merge cube faces across materials to
	# reduce Jolt's triangle/BVH input. Structural non-cubes keep authored
	# geometry. Functional placeholders are omitted: their prefab owns physics.
	var collision_surfaces := build_arrays(data, rotations, special_arrays, true, region_from, region_to)
	return {"surfaces": surfaces, "faces": _collision_faces(collision_surfaces)}


static func build_arrays(data: PackedByteArray, rotations: Dictionary,
		special_arrays: Dictionary, for_collision: bool = false,
		region_from := Vector3i.ZERO, region_to := DIMENSIONS) -> Array[Dictionary]:
	assert(data.size() == VOLUME)
	assert(region_from.x >= 0 and region_from.y >= 0 and region_from.z >= 0)
	assert(region_to.x <= DIMENSIONS.x and region_to.y <= DIMENSIONS.y and region_to.z <= DIMENSIONS.z)
	if region_from == Vector3i.ZERO and region_to == DIMENSIONS:
		# Legacy previews and pending debris often occupy only a tiny volume.
		var found := false
		var low := DIMENSIONS
		var high := Vector3i.ZERO
		for id in range(VOLUME):
			if data[id] == Blocks.BlockType.AIR:
				continue
			var cell := Integrity.cell_of(id)
			low = low.min(cell)
			high = high.max(cell)
			found = true
		if not found:
			return []
		region_from = low
		region_to = high + Vector3i.ONE
	if region_from.x >= region_to.x or region_from.y >= region_to.y or region_from.z >= region_to.z:
		return []
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var ore_indices := PackedInt32Array()
	var authored_groups: Dictionary = {}
	var owners: Dictionary = rotations.get("__owners", {})
	var fragments: bool = rotations.get("__fragments", false)
	var mask := PackedInt32Array()
	var strides := Vector3i(1, Integrity.SIZE_X * Integrity.SIZE_Z, Integrity.SIZE_X)
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var width_limit := region_to[u] - region_from[u]
		var height_limit := region_to[v] - region_from[v]
		mask.resize(width_limit * height_limit)
		for plane in range(region_from[axis], region_to[axis] + 1):
			for j in range(height_limit):
				for i in range(width_limit):
					var offset := (plane - 1) * strides[axis] + (i + region_from[u]) * strides[u] + (j + region_from[v]) * strides[v]
					var a: Blocks.BlockType = data[offset] as Blocks.BlockType if plane > 0 else Blocks.BlockType.AIR
					var b: Blocks.BlockType = data[offset + strides[axis]] as Blocks.BlockType if plane < DIMENSIONS[axis] else Blocks.BlockType.AIR
					a = _cube_id(a, offset, special_arrays, owners, fragments)
					b = _cube_id(b, offset + strides[axis], special_arrays, owners, fragments)
					if for_collision:
						# Special geometry was already excluded above. Ordinary cubes
						# and full-height workstations can merge regardless of color.
						# Signed masks still retain all six outward face directions.
						a = Blocks.BlockType.STONE if a != Blocks.BlockType.AIR else Blocks.BlockType.AIR
						b = Blocks.BlockType.STONE if b != Blocks.BlockType.AIR else Blocks.BlockType.AIR
					var face: int = EMPTY_FACE
					# Emit only faces owned by this region. Neighbor samples remain
					# global, preventing invisible internal faces on chunk borders.
					if a != Blocks.BlockType.AIR and b == Blocks.BlockType.AIR and plane > region_from[axis]:
						face = a
					elif a == Blocks.BlockType.AIR and b != Blocks.BlockType.AIR and plane < region_to[axis]:
						face = -b
					mask[i + j * width_limit] = face
			for j in range(height_limit):
				var i := 0
				while i < width_limit:
					var face := mask[i + j * width_limit]
					if face == EMPTY_FACE:
						i += 1
						continue
					var width := 1
					while i + width < width_limit and mask[i + width + j * width_limit] == face:
						width += 1
					var height := 1
					var extend := true
					while j + height < height_limit and extend:
						for k in range(width):
							if mask[i + k + (j + height) * width_limit] != face:
								extend = false
								break
						if extend:
							height += 1
					var origin := Vector3.ZERO
					origin[axis] = plane
					origin[u] = i + region_from[u]
					origin[v] = j + region_from[v]
					var du := Vector3.ZERO
					var dv := Vector3.ZERO
					du[u] = width
					dv[v] = height
					var normal := Vector3.ZERO
					normal[axis] = 1.0 if face > 0 else -1.0
					var base := vertices.size()
					vertices.append_array([origin, origin + du, origin + du + dv, origin + dv])
					var definition: Dictionary = special_arrays.get(absi(face), {})
					var color: Color = definition.get("color", _terrain_color(absi(face) as Blocks.BlockType))
					if absi(face) == Blocks.BlockType.DIRT and normal == Vector3.UP:
						color = Biome.top_color(rotations.get("__biome",Biome.DEFAULT))
					for k in range(4):
						normals.append(normal)
						colors.append(color)
					# Godot front faces use clockwise winding when viewed outside.
					var order := [0, 2, 1, 0, 3, 2] if face > 0 else [0, 1, 2, 0, 2, 3]
					for k: int in order:
						if absi(face) == Blocks.BlockType.ORE:
							ore_indices.append(base + k)
						else:
							indices.append(base + k)
					for y in range(height):
						for x in range(width):
							mask[i + x + (j + y) * width_limit] = EMPTY_FACE
					i += width
	# Special geometry was copied from cached Mesh resources by the main thread.
	# Rotations also come from a snapshot, never from mutable world ownership.
	for y in range(region_from.y, region_to.y):
		for z in range(region_from.z, region_to.z):
			for x in range(region_from.x, region_to.x):
				var cell := Vector3i(x, y, z)
				var block_type: Blocks.BlockType = data[Integrity.index_of(cell)] as Blocks.BlockType
				var definition: Dictionary = special_arrays.get(block_type, {})
				if fragments or definition.is_empty() or definition.is_functional or definition.greedy_cube:
					continue
				var point_id := Integrity.index_of(cell)
				if block_type == Blocks.BlockType.STONE and not owners.has(point_id):
					continue # Natural rock remains a unit cube, independent of a build prefab.
				if owners.has(point_id) and owners[point_id] != cell:
					continue
				var transform := _placement_transform(definition.dimensions, int(rotations.get(cell, 0)), cell)
				if for_collision:
					# Actual authored BoxShape triangles, not decorative mesh triangles.
					var faces: PackedVector3Array = definition.collision_faces
					var base := vertices.size()
					for triangle in range(0, faces.size(), 3):
						var normal := -(faces[triangle + 1] - faces[triangle]).cross(faces[triangle + 2] - faces[triangle]).normalized()
						for corner in range(3):
							vertices.append(transform * faces[triangle + corner])
							normals.append(transform.basis * normal)
							colors.append(Color.WHITE)
							indices.append(base + triangle + corner)
				else:
					for source: Dictionary in definition.surfaces:
						var arrays: Array = source.arrays.duplicate()
						var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
						var source_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
						var placed := PackedVector3Array()
						var placed_normals := PackedVector3Array()
						for index in range(points.size()):
							placed.append(transform * points[index])
							placed_normals.append(transform.basis * source_normals[index])
						arrays[Mesh.ARRAY_VERTEX] = placed
						arrays[Mesh.ARRAY_NORMAL] = placed_normals
						if arrays[Mesh.ARRAY_TANGENT] != null:
							var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT].duplicate()
							for index in range(0, tangents.size(), 4):
								var direction := transform.basis * Vector3(tangents[index], tangents[index + 1], tangents[index + 2])
								tangents[index] = direction.x
								tangents[index + 1] = direction.y
								tangents[index + 2] = direction.z
							arrays[Mesh.ARRAY_TANGENT] = tangents
						# Kolejne schody/ozdobne cegły nie tworzą osobnych draw calli.
						# Każdy materiał danego typu bloku ma jedną powierzchnię/chunk.
						_append_authored_surface(authored_groups, block_type, source.material_index, arrays)
	var surfaces: Array[Dictionary] = []
	if not indices.is_empty():
		surfaces.append({"arrays": _surface_arrays(vertices, normals, colors, indices), "material": Blocks.BlockType.STONE})
	if not ore_indices.is_empty():
		surfaces.append({"arrays": _surface_arrays(vertices, normals, colors, ore_indices), "material": Blocks.BlockType.ORE})
	for group: Dictionary in authored_groups.values():
		surfaces.append(group)
	return surfaces


static func _append_authored_surface(groups: Dictionary, block_type: Blocks.BlockType,
		material_index: int, arrays: Array) -> void:
	var key := Vector2i(block_type, material_index)
	if not groups.has(key):
		# UVs/colors still refer to the immutable prefab snapshot. Packed arrays
		# inside a Variant can share storage: appending a second stair must not
		# grow the source attributes used by the next instance or worker job.
		var owned: Array = arrays.duplicate()
		for attribute in range(Mesh.ARRAY_MAX):
			if arrays[attribute] != null:
				owned[attribute] = arrays[attribute].duplicate()
		groups[key] = {"arrays": owned, "material": Blocks.BlockType.STONE,
			"block_id": block_type, "material_index": material_index}
		return
	var combined: Array = groups[key].arrays
	var vertex_offset: int = combined[Mesh.ARRAY_VERTEX].size()
	for attribute in range(Mesh.ARRAY_MAX):
		if arrays[attribute] == null:
			continue
		if attribute == Mesh.ARRAY_INDEX:
			var indices: PackedInt32Array = combined[attribute]
			for index: int in arrays[attribute]:
				indices.append(vertex_offset + index)
			combined[attribute] = indices
		else:
			var values: Variant = combined[attribute]
			values.append_array(arrays[attribute])
			combined[attribute] = values


static func _surface_arrays(vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, indices: PackedInt32Array) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


static func _collision_faces(surfaces: Array[Dictionary]) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for surface: Dictionary in surfaces:
		var vertices: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX] if surface.arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			faces.append_array(vertices)
		else:
			for index in indices:
				faces.append(vertices[index])
	return faces


static func _cube_id(block_type: Blocks.BlockType, point_id: int, definitions: Dictionary, owners: Dictionary,
		fragments: bool = false) -> Blocks.BlockType:
	var entry: Dictionary = definitions.get(block_type, {})
	if fragments:
		return Blocks.BlockType.AIR if entry.get("is_functional", false) else block_type
	if entry.is_empty() or entry.get("greedy_cube", false):
		return block_type
	if entry.is_functional:
		return Blocks.BlockType.AIR # Partial platforms must not hide neighboring cube faces.
	if block_type == Blocks.BlockType.STONE and not owners.has(point_id):
		return block_type
	return Blocks.BlockType.AIR


static func _terrain_color(block_type: Blocks.BlockType) -> Color:
	match block_type:
		Blocks.BlockType.DIRT: return Blocks.EARTH
		Blocks.BlockType.STONE: return Blocks.STONE
		Blocks.BlockType.ORE: return Blocks.ORE
		Blocks.BlockType.GOLD: return Blocks.GOLD
		Blocks.BlockType.FUEL_CRYSTAL: return Blocks.FUEL
		Blocks.BlockType.ORANGE_CRYSTAL: return Blocks.ORANGE_CRYSTAL_COLOR
		Blocks.BlockType.WOOD_LOG: return Blocks.WOOD
		Blocks.BlockType.WOOD_PLANK: return Blocks.PLANK
		Blocks.BlockType.SWORD: return Blocks.METAL
	return Color.TRANSPARENT


static func _placement_transform(dimensions: Vector3i, rotation: int, cell: Vector3i) -> Transform3D:
	var orientation := Basis.IDENTITY
	match posmod(rotation, 4):
		1: orientation = Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT)
		2: orientation = Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
		3: orientation = Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
	var minimum := Vector3.ZERO
	for x in range(2):
		for y in range(2):
			for z in range(2):
				minimum = minimum.min(orientation * (Vector3(x, y, z) * Vector3(dimensions)))
	return Transform3D(orientation, Vector3(cell) - minimum)


