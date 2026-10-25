extends RefCounted
## Whole-prefab lattices. Shape planning is bounded before any preview nodes exist.
const Line = preload("res://scripts/system/voxel_build_line.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const MAX_BLOCKS := 512
const MAX_CELLS := 4096
enum Shape { LINE, LAYER, WALL, PERIMETER }

static func generate(start: Vector3i, finish: Vector3i, dimensions: Vector3i, shape: int, layers: int) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	if shape < Shape.LAYER or shape > Shape.PERIMETER or layers < 1 or layers > 16: return cells
	if not Integrity.contains(start) or not Integrity.contains(finish) or dimensions.x < 1 or dimensions.y < 1 or dimensions.z < 1 or dimensions != dimensions.min(Integrity.DIMENSIONS): return cells
	var stride := dimensions.max(Vector3i.ONE)
	var footprint := stride.x * stride.y * stride.z
	if footprint > MAX_CELLS: return cells
	var delta := finish - start
	var end := Vector3i(delta.x / stride.x, 0, delta.z / stride.z)
	var width := absi(end.x) + 1
	var length := absi(end.z) + 1
	var base_count := width * length
	if shape == Shape.PERIMETER and width > 1 and length > 1: base_count = 2 * width + 2 * length - 4
	elif shape == Shape.WALL: base_count = absi(end.x) + absi(end.z) + 1
	if base_count * layers > MAX_BLOCKS or base_count * layers * footprint > MAX_CELLS: return cells
	var base: Array[Vector3i] = []
	if shape == Shape.WALL:
		for offset: Vector3i in Line.get_voxel_line(Vector3i.ZERO, end): base.append(start + offset * stride)
	else:
		for z in range(mini(0, end.z), maxi(0, end.z) + 1):
			for x in range(mini(0, end.x), maxi(0, end.x) + 1):
				if shape == Shape.PERIMETER and x != mini(0, end.x) and x != maxi(0, end.x) and z != mini(0, end.z) and z != maxi(0, end.z): continue
				base.append(start + Vector3i(x, 0, z) * stride)
	for layer in range(layers):
		for anchor: Vector3i in base: cells.append(anchor + Vector3i.UP * layer * stride.y)
	return cells

static func entries(cells: Array[Vector3i], block: int, rotation: int) -> Array:
	var result: Array = []
	for cell: Vector3i in cells: result.append({"cell": cell, "block": block, "rotation": rotation})
	return preload("res://scripts/system/blueprint_library.gd").normalized(result)

static func origin(cells: Array[Vector3i]) -> Vector3i:
	if cells.is_empty(): return Vector3i.ZERO
	var low := cells[0]
	for cell: Vector3i in cells: low = low.min(cell)
	return low
