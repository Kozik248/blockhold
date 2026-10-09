class_name VoxelBuildLine
extends RefCounted
## Center-to-center grid DDA. Ties are crossed one axis at a time, so even
## diagonal lines remain face-connected (compatible with structural BFS).


static func get_voxel_line(start: Vector3i, end: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = [start]
	var cell := start
	var delta := end - start
	var step := Vector3i.ZERO
	var magnitude := delta.abs()
	var crossed := Vector3i.ZERO
	var axes: Array[int] = [0, 1, 2]
	# Reverse tie order when reversing the ray, so the exact same staircase is
	# traversed backwards. Rational comparisons avoid floating-point tie drift.
	for axis in range(3):
		if start[axis] != end[axis]:
			if start[axis] > end[axis]:
				axes.reverse()
			break
	for axis in range(3):
		if delta[axis] != 0:
			step[axis] = 1 if delta[axis] > 0 else -1
	while cell != end:
		var axis := -1
		for candidate in axes:
			if cell[candidate] == end[candidate]:
				continue
			if axis < 0 or (crossed[candidate] * 2 + 1) * magnitude[axis] < (crossed[axis] * 2 + 1) * magnitude[candidate]:
				axis = candidate
		cell[axis] += step[axis]
		crossed[axis] += 1
		result.append(cell)
	return result


static func get_block_line(start: Vector3i, end: Vector3i, dimensions: Vector3i = Vector3i.ONE) -> Array[Vector3i]:
	# Tile a lattice of whole, rotated footprints. A 2x1x1 brick advances two
	# cells along its long axis; negative drags use the same normalized anchors.
	# Truncate towards the start instead of extending the last block past a
	# partially traversed lattice step.
	var stride := dimensions.max(Vector3i.ONE)
	var difference := end - start
	var lattice_end := Vector3i.ZERO
	for axis in range(3):
		var amount := absi(difference[axis]) / stride[axis]
		lattice_end[axis] = amount if difference[axis] >= 0 else -amount
	var result: Array[Vector3i] = []
	for offset: Vector3i in get_voxel_line(Vector3i.ZERO, lattice_end):
		result.append(start + offset * stride)
	return result
