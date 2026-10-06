class_name VoxelChunkMesher
extends RefCounted
## Pure geometry generation. The caller owns immutable snapshots; this code
## creates no Nodes, Mesh resources, Shape resources or server objects.
## Mesh creation and PhysicsServer3D RID uploads happen later on the main
## thread. Full-world data supplies neighbors across chunk seams.

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Blocks = preload("res://scripts/block_catalog.gd")
const DIMENSIONS := Integrity.DIMENSIONS
const VOLUME := Integrity.VOLUME
const SPECIAL_IDS := [Blocks.STOCKPILE, Blocks.STAIRS, Blocks.WEAPON_RACK,
	Blocks.CHOPPING_BLOCK, Blocks.FORGE]


static func build(data: PackedByteArray, rotations: Dictionary,
		special_arrays: Dictionary, region_from := Vector3i.ZERO,
		region_to := DIMENSIONS) -> Dictionary:
	var surfaces := build_arrays(data, rotations, special_arrays, false, region_from, region_to)
	# Rendering preserves Dirt/Stone/Ore boundaries and their palettes. Physics
	# needs only the outer solid surface: merge cube faces across materials to
	# reduce Jolt's triangle/BVH input. Workstations reserve full cubes; other
	# special blocks keep their actual stairs/platform/rack geometry.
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
			if data[id] == 0:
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
					var a: int = data[offset] if plane > 0 else 0
					var b: int = data[offset + strides[axis]] if plane < DIMENSIONS[axis] else 0
					if a >= Blocks.STOCKPILE and a <= Blocks.FORGE and (not for_collision or a < Blocks.CHOPPING_BLOCK):
						a = 0
					if b >= Blocks.STOCKPILE and b <= Blocks.FORGE and (not for_collision or b < Blocks.CHOPPING_BLOCK):
						b = 0
					if for_collision:
						# Special geometry was already excluded above. Ordinary cubes
						# and full-height workstations can merge regardless of color.
						# Signed masks still retain all six outward face directions.
						a = Blocks.SMALL if a != 0 else 0
						b = Blocks.SMALL if b != 0 else 0
					var face := 0
					# Emit only faces owned by this region. Neighbor samples remain
					# global, preventing invisible internal faces on chunk borders.
					if a != 0 and b == 0 and plane > region_from[axis]:
						face = a
					elif a == 0 and b != 0 and plane < region_to[axis]:
						face = -b
					mask[i + j * width_limit] = face
			for j in range(height_limit):
				var i := 0
				while i < width_limit:
					var face := mask[i + j * width_limit]
					if face == 0:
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
					var color := Blocks.terrain_color(Blocks.resource_material(absi(face)))
					if absi(face) == 1 and normal == Vector3.UP:
						color = Blocks.GREEN_LIGHT
					for k in range(4):
						normals.append(normal)
						colors.append(color)
					# Godot front faces use clockwise winding when viewed outside.
					var order := [0, 2, 1, 0, 3, 2] if face > 0 else [0, 1, 2, 0, 2, 3]
					for k: int in order:
						if absi(face) == 3:
							ore_indices.append(base + k)
						else:
							indices.append(base + k)
					for y in range(height):
						for x in range(width):
							mask[i + x + (j + y) * width_limit] = 0
					i += width
	# Special geometry was copied from cached Mesh resources by the main thread.
	# Rotations also come from a snapshot, never from mutable world ownership.
	for y in range(region_from.y, region_to.y):
		for z in range(region_from.z, region_to.z):
			for x in range(region_from.x, region_to.x):
				var cell := Vector3i(x, y, z)
				var block_id: int = data[Integrity.index_of(cell)]
				if block_id not in SPECIAL_IDS:
					continue
				if for_collision and block_id in [Blocks.CHOPPING_BLOCK, Blocks.FORGE]:
					continue
				assert(special_arrays.has(block_id))
				var transform := Blocks.placement_transform(block_id, int(rotations.get(cell, 0)), cell)
				var source: Array = special_arrays[block_id]
				var base := vertices.size()
				var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
				var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
				var source_colors: PackedColorArray = source[Mesh.ARRAY_COLOR]
				for i in range(points.size()):
					vertices.append(transform * points[i])
					normals.append(transform.basis * source_normals[i])
					colors.append(source_colors[i])
				var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if source_indices.is_empty():
					for i in range(points.size()):
						indices.append(base + i)
				else:
					for i in source_indices:
						indices.append(base + i)
	var surfaces: Array[Dictionary] = []
	if not indices.is_empty():
		surfaces.append({"arrays": _surface_arrays(vertices, normals, colors, indices), "material": 2})
	if not ore_indices.is_empty():
		surfaces.append({"arrays": _surface_arrays(vertices, normals, colors, ore_indices), "material": 3})
	return surfaces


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
	var count := 0
	for surface: Dictionary in surfaces:
		var indices: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX]
		count += indices.size()
	var faces := PackedVector3Array()
	faces.resize(count)
	var cursor := 0
	for surface: Dictionary in surfaces:
		var vertices: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX]
		for index in indices:
			faces[cursor] = vertices[index]
			cursor += 1
	return faces


