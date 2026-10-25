extends RefCounted
## Bounded supercover traversal plus exact logical collision, independent of mesh uploads.
const C = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Geometry = preload("res://scripts/world/segment_geometry.gd")
const CONTACT_HEIGHT := 0.85
static func visible(observer: Node3D, target: Node3D) -> bool:
	if not CombatRules.valid_target(observer,target): return false
	var world: Node3D = observer.get("_world")
	return clear_segment(world,world.to_local(observer.global_position)+Vector3.UP*CONTACT_HEIGHT,world.to_local(target.global_position)+Vector3.UP*CONTACT_HEIGHT)

static func _boundary_mask(point: Vector3) -> int:
	var result := 0
	for axis in range(3):
		if point[axis] == floorf(point[axis]): result |= 1 << axis
	return result

static func _blocked(world: Node3D, cell: Vector3i, start: Vector3, finish: Vector3, seen: Dictionary, metrics: Dictionary, result: Dictionary, any_hit: bool) -> bool:
	if not Integrity.contains(cell): return false
	if metrics.has("cells"): metrics.cells += 1
	if world.get_voxel_material(cell) == C.BlockType.AIR: return false
	var state: Dictionary = world.get_block_state(cell)
	var anchor: Vector3i = state.anchor
	if seen.has(anchor): return false
	seen[anchor] = true
	if metrics.has("anchors"): metrics.anchors += 1
	var boxes: Array[AABB] = world.get_cell_collision_boxes(cell)
	for index in range(boxes.size()):
		var t := Geometry.box_entry(start,finish,boxes[index])
		if t < 0.0: continue
		if not result.hit or t < result.t or (t == result.t and _before(anchor,index,result.anchor,result.box_index)):
			result.hit = true
			result.t = t
			result.point = start.lerp(finish,t)
			result.anchor = anchor
			result.box_index = index
		if any_hit: return true
	return false

static func _before(anchor: Vector3i, index: int, other: Vector3i, other_index: int) -> bool:
	for axis in range(3):
		if anchor[axis] != other[axis]: return anchor[axis] < other[axis]
	return index < other_index

static func _visit(world: Node3D, cell: Vector3i, parallel_mask: int, start: Vector3, finish: Vector3, seen: Dictionary, metrics: Dictionary, result: Dictionary, any_hit: bool) -> bool:
	if parallel_mask == 0: return _blocked(world,cell,start,finish,seen,metrics,result,any_hit)
	for subset in range(8):
		if (subset & parallel_mask) != subset: continue
		var adjacent := cell
		for axis in range(3):
			if (subset & (1 << axis)) != 0: adjacent[axis] -= 1
		if _blocked(world,adjacent,start,finish,seen,metrics,result,any_hit): return true
	return false

static func clear_segment(world: Node3D, start: Vector3, finish: Vector3, metrics: Dictionary = {}) -> bool:
	var result := _trace(world,start,finish,metrics,true)
	return result.valid and not result.hit

static func first_contact(world: Node3D, start: Vector3, finish: Vector3, metrics: Dictionary = {}) -> Dictionary:
	return _trace(world,start,finish,metrics,false)

static func _trace(world: Node3D, start: Vector3, finish: Vector3, metrics: Dictionary, any_hit: bool) -> Dictionary:
	var result := {"valid":false,"hit":false,"t":-1.0,"point":Vector3.ZERO,"anchor":Vector3i.ZERO,"box_index":-1}
	if not is_instance_valid(world) or not start.is_finite() or not finish.is_finite(): return result
	var low := start.min(finish)
	var high := start.max(finish)
	if low.x < 0.0 or low.y < 0.0 or low.z < 0.0 or high.x >= Integrity.SIZE_X or high.y >= Integrity.SIZE_Y or high.z >= Integrity.SIZE_Z: return result
	var current := Vector3i(start.floor())
	var goal := Vector3i(finish.floor())
	if not Integrity.contains(current) or not Integrity.contains(goal): return result
	result.valid = true
	var seen: Dictionary = {}
	if _visit(world,current,_boundary_mask(start),start,finish,seen,metrics,result,any_hit) or _visit(world,goal,_boundary_mask(finish),start,finish,seen,metrics,result,any_hit): return result
	var direction: Array[float] = [float(finish.x)-float(start.x),float(finish.y)-float(start.y),float(finish.z)-float(start.z)]
	var step := Vector3i.ZERO
	var t_max: Array[float] = [INF,INF,INF]
	var t_delta: Array[float] = [INF,INF,INF]
	var parallel_mask := 0
	for axis in range(3):
		if direction[axis] == 0.0:
			if start[axis] == floorf(start[axis]): parallel_mask |= 1 << axis
		else:
			step[axis] = 1 if direction[axis] > 0.0 else -1
			t_delta[axis] = 1.0/absf(direction[axis])
			t_max[axis] = (float(current[axis]+(1 if step[axis] > 0 else 0))-start[axis])/direction[axis]
	var maximum_steps := absi(goal.x-current.x)+absi(goal.y-current.y)+absi(goal.z-current.z)+1
	for iteration in range(maximum_steps):
		if current == goal: return result
		var next_time := minf(t_max[0],minf(t_max[1],t_max[2]))
		if next_time >= 1.0-0.000000000001: return result
		var crossing := 0
		for axis in range(3):
			if absf(t_max[axis]-next_time) <= 0.000000001: crossing |= 1 << axis
		if crossing in [1,2,4]:
			var axis := 0 if crossing == 1 else (1 if crossing == 2 else 2)
			current[axis] += step[axis]
			t_max[axis] += t_delta[axis]
			if _blocked(world,current,start,finish,seen,metrics,result,any_hit) if parallel_mask == 0 else _visit(world,current,parallel_mask,start,finish,seen,metrics,result,any_hit): return result
			continue
		for subset in range(1,8):
			if (subset & crossing) != subset: continue
			var adjacent := current
			for axis in range(3):
				if (subset & (1 << axis)) != 0: adjacent[axis] += step[axis]
			if _visit(world,adjacent,parallel_mask,start,finish,seen,metrics,result,any_hit): return result
		for axis in range(3):
			if (crossing & (1 << axis)) != 0:
				current[axis] += step[axis]
				t_max[axis] += t_delta[axis]
	return result
