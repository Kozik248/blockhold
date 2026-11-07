extends RefCounted
## Read-only preflight of distinct group goals on the current navigation graph.
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const RADIUS := 8
const HEIGHT := 2
const MAX_CANDIDATES := 1024
const MAX_ACTORS := 256

static func plan(world: VoxelWorldManager, actors: Array[WorkerAI], center: Vector3i, spread: bool = true) -> Dictionary:
	var result := {"cells": {}, "reason": ""}
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	if nav._ordinary_pending:
		result.reason = "navigation_pending"
		return result
	if actors.is_empty() or actors.size() > MAX_ACTORS:
		result.reason = "formation_capacity"
		return result
	if not Integrity.contains(center) or not nav.is_walkable(center):
		result.reason = "target"
		return result
	var travel: Dictionary = {}
	var ordered: Array[WorkerAI] = actors.duplicate()
	for worker: WorkerAI in ordered:
		if not is_instance_valid(worker) or not worker.is_alive() or worker.state == WorkerAI.State.FALLING:
			result.reason = "state"
			return result
		var route_size := nav.find_path_point_count_from_occupied_start(worker._planning_start(), center)
		if route_size == 0:
			result.reason = "path"
			return result
		travel[world.get_entity_id(worker)] = route_size
	return assign_with_travel(world, actors, center, spread, travel, world.group_orders.prepared_goal_cells(travel))

static func assign_with_travel(world: VoxelWorldManager, actors: Array[WorkerAI], center: Vector3i,
		spread: bool, travel: Dictionary, prepared_claims: Dictionary = {}) -> Dictionary:
	var result := {"cells": {}, "reason": ""}
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var selected: Dictionary = {}
	var origin := Vector3.ZERO
	var ordered: Array[WorkerAI] = actors.duplicate()
	for worker: WorkerAI in ordered:
		selected[world.get_entity_id(worker)] = true
		origin += Vector3(worker._planning_start())
	if not spread:
		for worker: WorkerAI in ordered: result.cells[world.get_entity_id(worker)] = center
		return result
	ordered.sort_custom(func(a: WorkerAI, b: WorkerAI):
		var a_id := world.get_entity_id(a)
		var b_id := world.get_entity_id(b)
		return a_id < b_id if travel[a_id] == travel[b_id] else travel[a_id] < travel[b_id])
	var occupied: Dictionary = prepared_claims.duplicate()
	for worker: WorkerAI in world.get_workers():
		if selected.has(world.get_entity_id(worker)): continue
		occupied[worker.current_cell] = true
		occupied[worker._planning_start()] = true
		if worker.unit_order.kind in [Orders.Kind.MOVE, Orders.Kind.DEFEND, Orders.Kind.ATTACK_MOVE]:
			occupied[worker.unit_order.cell] = true
	var candidates := _connected_candidates(nav, center, occupied)
	var heading := Vector3(center) - origin / float(ordered.size())
	heading.y = 0.0
	candidates.sort_custom(func(a: Vector3i, b: Vector3i):
		var a_distance := (a - center).length_squared()
		var b_distance := (b - center).length_squared()
		if a_distance != b_distance: return a_distance < b_distance
		return Vector3(a - center).dot(heading) > Vector3(b - center).dot(heading))
	if candidates.size() < ordered.size():
		result.reason = "formation_capacity"
		return result
	candidates.resize(ordered.size())
	# Frontmost/closest arrivals occupy deeper slots so they do not seal a corridor.
	candidates.sort_custom(func(a: Vector3i, b: Vector3i): return Vector3(a - center).dot(heading) > Vector3(b - center).dot(heading))
	for index in range(ordered.size()):
		result.cells[world.get_entity_id(ordered[index])] = candidates[index]
	return result

static func _connected_candidates(nav: VoxelPathfinder, center: Vector3i, occupied: Dictionary) -> Array[Vector3i]:
	var candidates: Array[Vector3i] = []
	var queue: Array[int] = [Integrity.index_of(center)]
	var seen: Dictionary = {queue[0]: true}
	var cursor := 0
	while cursor < queue.size() and cursor < MAX_CANDIDATES:
		var id: int = queue[cursor]
		cursor += 1
		if not nav.astar.has_point(id): continue
		var cell := nav._cell_from_id(id)
		if not occupied.has(cell) and nav.is_walkable(cell): candidates.append(cell)
		var connections := nav.astar.get_point_connections(id)
		connections.sort()
		for neighbor: int in connections:
			if seen.has(neighbor): continue
			var other := nav._cell_from_id(neighbor)
			var offset := other - center
			if absi(offset.x) > RADIUS or absi(offset.z) > RADIUS or absi(offset.y) > HEIGHT: continue
			seen[neighbor] = true
			queue.append(neighbor)
	candidates.sort_custom(func(a: Vector3i, b: Vector3i):
		var a_distance := (a - center).length_squared()
		var b_distance := (b - center).length_squared()
		if a_distance != b_distance: return a_distance < b_distance
		if a.y != b.y: return a.y < b.y
		if a.z != b.z: return a.z < b.z
		return a.x < b.x)
	return candidates
