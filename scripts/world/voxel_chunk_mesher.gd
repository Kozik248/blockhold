class_name VoxelChunkMesher
extends RefCounted
## Pure geometry generation. The caller owns immutable snapshots; this code
## creates no Nodes, Mesh resources, Shape resources or server objects.
## Mesh creation and PhysicsServer3D RID uploads happen later on the main
## thread. Full-world data supplies neighbors across chunk seams.
##
## A world is mostly open air and solid rock. Each row of cells becomes one
## integer with a bit per occupied cell, so a few bit operations find the faces
## of a whole row, and only cells with a visible face cost any further work.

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
const SLAB := 32 # Cells of a row handled together; a neighbor on each side still fits in one integer.
const LOW_BITS := 0x7f7f7f7f7f7f7f7f
const LAST_BITS := 0x0101010101010101
const GATHER_BITS := 0x0102040810204080 # Collects the last bits of eight bytes in the top byte.
const BIT_SEQUENCE := 0x022fdd63cc95386d # De Bruijn sequence: its 6-bit windows are all different.
static var _bit_index := _make_bit_index()


## Visible cube faces of one region and the cells that use authored prefab geometry.
class Region:
	var from := Vector3i.ZERO
	var size := Vector3i.ZERO
	# One entry per axis. Masks hold a signed BlockType per face, first column, then row, then plane.
	# Rows count the faces left in every mask row, so empty rows cost a single comparison.
	var masks: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var rows: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var authored: Array[Vector3i] = [] # In order of y, z, x.
	var authored_types := PackedInt32Array()


static func build(data: PackedByteArray, rotations: Dictionary,
		special_arrays: Dictionary, region_from := Vector3i.ZERO,
		region_to := DIMENSIONS) -> Dictionary:
	var region := _read_region(data, rotations, special_arrays, region_from, region_to)
	if region == null:
		var none: Array[Dictionary] = []
		return {"surfaces": none, "faces": PackedVector3Array()}
	# Rendering preserves Dirt/Stone/Ore boundaries and their palettes. Physics
	# needs only the outer solid surface: merge cube faces across materials to
	# reduce Jolt's triangle/BVH input. Structural non-cubes keep authored
	# geometry. Functional placeholders are omitted: their prefab owns physics.
	var solid := _without_materials(region)
	return {"surfaces": _surfaces(region, rotations, special_arrays, false),
		"faces": _solid_faces(solid, rotations, special_arrays)}


static func build_arrays(data: PackedByteArray, rotations: Dictionary,
		special_arrays: Dictionary, for_collision: bool = false,
		region_from := Vector3i.ZERO, region_to := DIMENSIONS) -> Array[Dictionary]:
	var region := _read_region(data, rotations, special_arrays, region_from, region_to)
	if region == null:
		return []
	return _surfaces(_without_materials(region) if for_collision else region, rotations, special_arrays, for_collision)


static func _make_bit_index() -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(64)
	for bit in range(64):
		result[((1 << bit) * BIT_SEQUENCE) >> 58 & 63] = bit
	return result


# Legacy previews and pending debris often occupy only a tiny volume of the world.
static func _occupied_bounds(data: PackedByteArray) -> Array[Vector3i]:
	var low := DIMENSIONS
	var high := -Vector3i.ONE
	var layer := DIMENSIONS.x * DIMENSIONS.z
	for y in range(DIMENSIONS.y):
		if data.slice(y * layer, (y + 1) * layer).count(Blocks.BlockType.AIR) == layer:
			continue
		low.y = mini(low.y, y)
		high.y = y
		for z in range(DIMENSIONS.z):
			var start := y * layer + z * DIMENSIONS.x
			var row := data.slice(start, start + DIMENSIONS.x)
			if row.count(Blocks.BlockType.AIR) == DIMENSIONS.x:
				continue
			low.z = mini(low.z, z)
			high.z = maxi(high.z, z)
			for x in range(low.x):
				if row[x] != Blocks.BlockType.AIR:
					low.x = x
					break
			for x in range(DIMENSIONS.x - 1, high.x, -1):
				if row[x] != Blocks.BlockType.AIR:
					high.x = x
					break
	return [low, high + Vector3i.ONE]


static func _read_region(data: PackedByteArray, rotations: Dictionary, special_arrays: Dictionary,
		region_from: Vector3i, region_to: Vector3i) -> Region:
	assert(data.size() == VOLUME)
	assert(region_from.x >= 0 and region_from.y >= 0 and region_from.z >= 0)
	assert(region_to.x <= DIMENSIONS.x and region_to.y <= DIMENSIONS.y and region_to.z <= DIMENSIONS.z)
	if region_from == Vector3i.ZERO and region_to == DIMENSIONS:
		var bounds := _occupied_bounds(data)
		region_from = bounds[0]
		region_to = bounds[1]
	if region_from.x >= region_to.x or region_from.y >= region_to.y or region_from.z >= region_to.z:
		return null
	var region := Region.new()
	region.from = region_from
	region.size = region_to - region_from
	var size := region.size
	# Private copy of the region with a border of one cell. Neighbor samples stay
	# global, preventing invisible internal faces on chunk borders.
	var stride := size.x + 2
	var depth := size.z + 2
	var ids := PackedByteArray()
	var outside := PackedByteArray()
	outside.resize(stride)
	outside.fill(Blocks.BlockType.AIR)
	var first_x := maxi(region_from.x - 1, 0)
	var last_x := mini(region_to.x + 1, DIMENSIONS.x)
	for y in range(region_from.y - 1, region_to.y + 1):
		for z in range(region_from.z - 1, region_to.z + 1):
			if y < 0 or z < 0 or y >= DIMENSIONS.y or z >= DIMENSIONS.z:
				ids.append_array(outside)
				continue
			var start := DIMENSIONS.x * (z + DIMENSIONS.z * y)
			if first_x == region_from.x:
				ids.append(Blocks.BlockType.AIR)
			ids.append_array(data.slice(start + first_x, start + last_x))
			if last_x == region_to.x:
				ids.append(Blocks.BlockType.AIR)
	if ids.count(Blocks.BlockType.AIR) == ids.size():
		return null
	_take_special_cells(ids, region, rotations, special_arrays)
	for index in range(8): # Rows are read eight bytes at a time.
		ids.append(Blocks.BlockType.AIR)
	_find_faces(ids, region)
	return region


# Leaves only unit cubes in the copied IDs. Cells with other geometry become
# AIR there, because partial platforms must not hide neighboring cube faces.
static func _take_special_cells(ids: PackedByteArray, region: Region, rotations: Dictionary,
		special_arrays: Dictionary) -> void:
	var owners: Dictionary = rotations.get("__owners", {})
	var fragments: bool = rotations.get("__fragments", false)
	var stride := region.size.x + 2
	var depth := region.size.z + 2
	var corner := region.from - Vector3i.ONE
	var authored := PackedInt32Array()
	for block_type: int in special_arrays:
		var definition: Dictionary = special_arrays[block_type]
		var functional: bool = definition.get("is_functional", false)
		if block_type == Blocks.BlockType.AIR or (not functional if fragments else definition.is_empty() or definition.get("greedy_cube", false)):
			continue
		# Natural rock remains a unit cube, independent of a build prefab.
		var built_only := block_type == Blocks.BlockType.STONE and not functional
		if built_only and owners.is_empty():
			continue
		var index := ids.find(block_type)
		while index >= 0:
			if not built_only or owners.has(Integrity.index_of(corner + _cell_in(index, stride, depth))):
				ids[index] = Blocks.BlockType.AIR
				if not functional:
					authored.append(index << 8 | block_type)
			index = ids.find(block_type, index + 1)
	authored.sort()
	var last := region.from + region.size - Vector3i.ONE
	for entry in authored:
		var cell := corner + _cell_in(entry >> 8, stride, depth)
		# The border belongs to other regions, and a large prefab is drawn once, at its anchor.
		if cell.clamp(region.from, last) == cell and owners.get(Integrity.index_of(cell), cell) == cell:
			region.authored.append(cell)
			region.authored_types.append(entry & 0xff)


@warning_ignore("integer_division")
static func _cell_in(index: int, stride: int, depth: int) -> Vector3i:
	return Vector3i(index % stride, index / (stride * depth), (index / stride) % depth)


static func _find_faces(ids: PackedByteArray, region: Region) -> void:
	var size := region.size
	var stride := size.x + 2
	var depth := size.z + 2
	var area_x := size.y * size.z
	var area_y := size.z * size.x
	var area_z := size.x * size.y
	var mask_x := region.masks[0]
	var mask_y := region.masks[1]
	var mask_z := region.masks[2]
	var rows_x := region.rows[0]
	var rows_y := region.rows[1]
	var rows_z := region.rows[2]
	mask_x.resize((size.x + 1) * area_x)
	mask_y.resize((size.y + 1) * area_y)
	mask_z.resize((size.z + 1) * area_z)
	rows_x.resize((size.x + 1) * size.z)
	rows_y.resize((size.y + 1) * size.x)
	rows_z.resize((size.z + 1) * size.y)
	for array: PackedInt32Array in [mask_x, mask_y, mask_z, rows_x, rows_y, rows_z]:
		array.fill(EMPTY_FACE)
	var occupied := PackedInt64Array()
	occupied.resize(depth * (size.y + 2))
	for slab in range(0, size.x, SLAB):
		# Bit 0 and the last bit are the neighbors of this slab.
		var cells := mini(SLAB, size.x - slab)
		var inside := ((1 << cells) - 1) << 1
		for row in range(occupied.size()):
			var offset := row * stride + slab
			var bits := 0
			for shift in range(0, cells + 2, 8):
				var eight := ids.decode_u64(offset + shift)
				if eight != 0:
					bits |= (((((eight & LOW_BITS) + LOW_BITS | eight) >> 7 & LAST_BITS) * GATHER_BITS) >> 56 & 0xff) << shift
			occupied[row] = bits
		for y in range(size.y):
			for z in range(size.z):
				var row := z + 1 + depth * (y + 1)
				var bits := occupied[row]
				var solid := bits & inside
				if solid == 0:
					continue
				var right := solid & ~(bits >> 1)
				var left := solid & ~(bits << 1)
				var above := solid & ~occupied[row + depth]
				var below := solid & ~occupied[row - depth]
				var back := solid & ~occupied[row + 1]
				var front := solid & ~occupied[row - 1]
				var exposed := right | left | above | below | back | front
				while exposed != 0:
					var bit := exposed & -exposed
					exposed ^= bit
					var x := slab + _bit_index[(bit * BIT_SEQUENCE) >> 58 & 63] - 1
					var block_type := ids[row * stride + x + 1]
					# A plane holds outward faces of the cells before it and, with
					# a negative ID, those of the cells behind it.
					if right & bit:
						mask_x[(x + 1) * area_x + y + z * size.y] = block_type
						rows_x[(x + 1) * size.z + z] += 1
					if left & bit:
						mask_x[x * area_x + y + z * size.y] = -block_type
						rows_x[x * size.z + z] += 1
					if above & bit:
						mask_y[(y + 1) * area_y + z + x * size.z] = block_type
						rows_y[(y + 1) * size.x + x] += 1
					if below & bit:
						mask_y[y * area_y + z + x * size.z] = -block_type
						rows_y[y * size.x + x] += 1
					if back & bit:
						mask_z[(z + 1) * area_z + x + y * size.x] = block_type
						rows_z[(z + 1) * size.y + y] += 1
					if front & bit:
						mask_z[z * area_z + x + y * size.x] = -block_type
						rows_z[z * size.y + y] += 1


# Ordinary cubes merge regardless of color. Signed masks retain all six outward face directions.
static func _without_materials(region: Region) -> Region:
	var result := Region.new()
	result.from = region.from
	result.size = region.size
	result.authored = region.authored
	result.authored_types = region.authored_types
	for axis in range(3):
		var mask := region.masks[axis].duplicate()
		var rows := region.rows[axis].duplicate()
		@warning_ignore("integer_division")
		var width := mask.size() / rows.size()
		for row in range(rows.size()):
			if rows[row] == 0:
				continue
			for index in range(row * width, (row + 1) * width):
				if mask[index] != EMPTY_FACE:
					mask[index] = Blocks.BlockType.STONE if mask[index] > 0 else -Blocks.BlockType.STONE
		result.masks[axis] = mask
		result.rows[axis] = rows
	return result


# Greedy rectangles of equal faces as [plane, column, row, width, height, face]. Empties the mask.
static func _merge_faces(region: Region, axis: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var mask := region.masks[axis]
	var rows := region.rows[axis]
	var width_limit := region.size[(axis + 1) % 3]
	var height_limit := region.size[(axis + 2) % 3]
	for row in range(rows.size()):
		var start := row * width_limit
		var j := row % height_limit
		var i := 0
		while rows[row] > 0:
			var face := mask[start + i]
			if face == EMPTY_FACE:
				i += 1
				continue
			var width := 1
			while i + width < width_limit and mask[start + i + width] == face:
				width += 1
			var height := 1
			var extend := true
			while extend and j + height < height_limit and rows[row + height] >= width:
				var other := start + height * width_limit + i
				for index in range(other, other + width):
					if mask[index] != face:
						extend = false
						break
				if extend:
					height += 1
			for y in range(height):
				var other := start + y * width_limit + i
				for index in range(other, other + width):
					mask[index] = EMPTY_FACE
				rows[row + y] -= width
			@warning_ignore("integer_division")
			result.append(row / height_limit)
			result.append(i)
			result.append(j)
			result.append(width)
			result.append(height)
			result.append(face)
			i += width
	return result


static func _solid_faces(region: Region, rotations: Dictionary, special_arrays: Dictionary) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var quads := _merge_faces(region, axis)
		for index in range(0, quads.size(), 6):
			var origin := Vector3.ZERO
			origin[axis] = quads[index] + region.from[axis]
			origin[u] = quads[index + 1] + region.from[u]
			origin[v] = quads[index + 2] + region.from[v]
			var du := Vector3.ZERO
			var dv := Vector3.ZERO
			du[u] = quads[index + 3]
			dv[v] = quads[index + 4]
			# Godot front faces use clockwise winding when viewed outside.
			var outward := quads[index + 5] > 0
			var opposite := origin + du + dv
			faces.append(origin)
			faces.append(opposite if outward else origin + du)
			faces.append(origin + du if outward else opposite)
			faces.append(origin)
			faces.append(origin + dv if outward else opposite)
			faces.append(opposite if outward else origin + dv)
	for index in range(region.authored.size()):
		# Actual authored BoxShape triangles, not decorative mesh triangles.
		var cell := region.authored[index]
		var definition: Dictionary = special_arrays[region.authored_types[index]]
		var triangles: PackedVector3Array = definition.collision_faces
		faces.append_array(_placement_transform(definition.dimensions, int(rotations.get(cell, 0)), cell) * triangles)
	return faces


static func _surfaces(region: Region, rotations: Dictionary, special_arrays: Dictionary,
		for_collision: bool) -> Array[Dictionary]:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var ore_indices := PackedInt32Array()
	var authored_groups: Dictionary = {}
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var quads := _merge_faces(region, axis)
		for index in range(0, quads.size(), 6):
			var face := quads[index + 5]
			var block_type := absi(face) as Blocks.BlockType
			var origin := Vector3.ZERO
			origin[axis] = quads[index] + region.from[axis]
			origin[u] = quads[index + 1] + region.from[u]
			origin[v] = quads[index + 2] + region.from[v]
			var du := Vector3.ZERO
			var dv := Vector3.ZERO
			du[u] = quads[index + 3]
			dv[v] = quads[index + 4]
			var normal := Vector3.ZERO
			normal[axis] = 1.0 if face > 0 else -1.0
			var base := vertices.size()
			vertices.append(origin)
			vertices.append(origin + du)
			vertices.append(origin + du + dv)
			vertices.append(origin + dv)
			var definition: Dictionary = special_arrays.get(block_type, {})
			var color: Color = definition.get("color", _terrain_color(block_type))
			if block_type == Blocks.BlockType.DIRT and normal == Vector3.UP:
				color = Biome.top_color(rotations.get("__biome",Biome.DEFAULT))
			for k in range(4):
				normals.append(normal)
				colors.append(color)
			# Godot front faces use clockwise winding when viewed outside.
			var order := [0, 2, 1, 0, 3, 2] if face > 0 else [0, 1, 2, 0, 2, 3]
			for k: int in order:
				if block_type == Blocks.BlockType.ORE:
					ore_indices.append(base + k)
				else:
					indices.append(base + k)
	# Special geometry was copied from cached Mesh resources by the main thread.
	# Rotations also come from a snapshot, never from mutable world ownership.
	for index in range(region.authored.size()):
		var cell := region.authored[index]
		var block_type := region.authored_types[index] as Blocks.BlockType
		var definition: Dictionary = special_arrays[block_type]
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
				for point in range(points.size()):
					placed.append(transform * points[point])
					placed_normals.append(transform.basis * source_normals[point])
				arrays[Mesh.ARRAY_VERTEX] = placed
				arrays[Mesh.ARRAY_NORMAL] = placed_normals
				if arrays[Mesh.ARRAY_TANGENT] != null:
					var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT].duplicate()
					for tangent in range(0, tangents.size(), 4):
						var direction := transform.basis * Vector3(tangents[tangent], tangents[tangent + 1], tangents[tangent + 2])
						tangents[tangent] = direction.x
						tangents[tangent + 1] = direction.y
						tangents[tangent + 2] = direction.z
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


