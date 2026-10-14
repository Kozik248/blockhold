extends RefCounted
## Cooperative worker spacing from live step ownership; no persistent claims.
const Orders = preload("res://scripts/unit_order.gd")
var _world: VoxelWorldManager
var _giving_way := false

func configure(world: VoxelWorldManager) -> void:
	_world = world

func blocker(actor: WorkerAI, cell: Vector3i) -> WorkerAI:
	for other: WorkerAI in _world.get_workers():
		if other == actor or other.state == WorkerAI.State.FALLING: continue
		if other.current_cell == cell or not other._at_anchor and other._segment_to == cell: return other
	return null

func request_step(actor: WorkerAI, cell: Vector3i, allow_courtesy: bool = false) -> bool:
	var other := blocker(actor, cell)
	if other == null: return true
	var goal: Vector3i = actor._path.back() if not actor._path.is_empty() else cell
	if not _giving_way and (goal == other.current_cell or allow_courtesy) and _can_yield(other, actor):
		var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
		var heading := cell - actor.current_cell
		var directions := VoxelPathfinder.CARDINAL.duplicate()
		directions.sort_custom(func(a: Vector3i, b: Vector3i): return abs(Vector3(a).dot(Vector3(heading))) < abs(Vector3(b).dot(Vector3(heading))))
		for direction: Vector3i in directions:
			for dy: int in [0, -1, 1]:
				var target: Vector3i = other.current_cell + direction + Vector3i.UP * dy
				if blocker(other, target) != null or not nav.can_step(other.current_cell, target, true): continue
				_giving_way = true
				other.command_direct_move(target)
				_giving_way = false
				return false
	return false

func _can_yield(other: WorkerAI, actor: WorkerAI) -> bool:
	return other.faction_id == actor.faction_id and other.role == WorkerAI.Role.CIVILIAN and other.autonomy_enabled \
		and other.state == WorkerAI.State.IDLE and not other.is_moving and other._at_anchor \
		and other.current_task.is_empty() and other.unit_order.kind == Orders.Kind.AUTO and other.assigned_marker() == null

func stand_available(actor: WorkerAI, cell: Vector3i) -> bool:
	var other := blocker(actor, cell)
	if other != null and not _can_yield(other, actor): return false
	for peer: WorkerAI in _world.get_workers():
		if peer != actor and peer.is_moving and not peer._path.is_empty() and peer._path.back() == cell: return false
	return true

func detour(actor: WorkerAI, goal: Vector3i, blocked_first: Vector3i) -> Array[Vector3i]:
	var none: Array[Vector3i] = []
	var other := blocker(actor, blocked_first)
	if other == null: return none
	if other.is_moving:
		# Follow a leader that is physically progressing. A stopped chain can
		# contain a directed cycle of more than two workers; allow an escape.
		if not other._at_anchor or other._path.is_empty() or other._path_index >= other._path.size(): return none
		if other._path[other._path_index] != actor.current_cell and not other._traffic_waiting: return none
		# Stable ID resolves ordinary head-on traffic. If the winning actor's
		# destination is exactly this actor's cell, it cannot detour around its
		# occupied goal. Let this actor clear that goal while keeping its task.
		if _world.get_entity_id(actor) > _world.get_entity_id(other) and other._path.back() != actor.current_cell:
			# The preferred side may be enclosed by other waiting civilians.
			# Give the opposite mover a turn if the preferred detour has no route.
			if _detour_route(other, other._path.back(), actor.current_cell).size() > 1: return none
	return _detour_route(actor, goal, blocked_first)

func _detour_route(actor: WorkerAI, goal: Vector3i, blocked_first: Vector3i) -> Array[Vector3i]:
	var blocked: Array[Vector3i] = []
	for peer: WorkerAI in _world.get_workers():
		if peer == actor or peer.state == WorkerAI.State.FALLING: continue
		if peer.current_cell != goal or not peer.is_moving: blocked.append(peer.current_cell)
		if not peer._at_anchor and (peer._segment_to != goal or not peer.is_moving): blocked.append(peer._segment_to)
	return (_world.get_node("VoxelPathfinder") as VoxelPathfinder).find_path_avoiding_cells(actor.current_cell, goal, blocked, blocked_first)
