extends RefCounted
## One exact occupied-start route, yielding between native AStar calls.
var complete := false
var route: Array[Vector3i] = []
var _from: Vector3i
var _goal: Vector3i
var _occupied := false
var _candidates: Array[Vector3i] = []
var _cursor := 0
var _avoid: Array[Vector3i] = []
var _restricted := false
var _best_cost := INF

func configure(nav: VoxelPathfinder, from_cell: Vector3i, goal: Vector3i, avoid: Array[Vector3i] = []) -> void:
	_avoid = avoid.duplicate()
	_restricted = not _avoid.is_empty()
	_from = from_cell
	_goal = goal
	_occupied = nav.is_stockpile_blocked(from_cell)
	if not _occupied:
		_candidates.append(from_cell)
	elif nav._is_walkable_support(from_cell) and nav.is_walkable(goal):
		for direction: Vector3i in nav.CARDINAL:
			for step_y in range(-1, 2):
				var neighbor := from_cell + direction + Vector3i.UP * step_y
				if nav.can_step(from_cell, neighbor, true): _candidates.append(neighbor)
	complete = _candidates.is_empty()

func advance(nav: VoxelPathfinder) -> int:
	if complete: return 0
	var start: Vector3i = _candidates[_cursor]
	var candidate: Array[Vector3i] = []
	if not _restricted: candidate = nav.find_path(start, _goal)
	elif start not in _avoid: candidate = nav.find_path_avoiding_cells(start, _goal, _avoid)
	_cursor += 1
	if not _occupied:
		route = candidate
	elif not candidate.is_empty():
		var cost := nav.surface_position(_from).distance_to(nav.surface_position(start))
		for index in range(1, candidate.size()):
			cost += nav.surface_position(candidate[index - 1]).distance_to(nav.surface_position(candidate[index]))
		if cost < _best_cost:
			_best_cost = cost
			route = candidate
			route.push_front(_from)
	if _cursor == _candidates.size():
		if route.is_empty() and _restricted:
			_restricted = false
			_cursor = 0 # Retry all escape candidates only if every access route failed.
		else: complete = true
	return 1 # Includes cache hits: conservative work cap, never more native queries.
