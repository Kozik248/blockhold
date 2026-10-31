extends RefCounted
## Cooperative worker spacing from live step ownership; no persistent claims.
const Orders = preload("res://scripts/combat/unit_order.gd")
const RolePolicy = preload("res://scripts/ai/worker_role.gd")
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
	if not _giving_way and _busy_waiter(actor,false) and actor.unit_order.kind == Orders.Kind.MOVE:
		var deeper := _deeper_goal_mover(actor)
		if deeper != null:
			var blocks_deeper := false
			for index in range(maxi(0,deeper._path_index-1),deeper._path.size()):
				if deeper._path[index] == actor.current_cell: blocks_deeper = true; break
			if not blocks_deeper: return false # Wait in the side lane instead of claiming a shallow final goal first.
			var route := _parking_route(actor,deeper)
			if route.size() > 1:
				_giving_way = true
				actor.traffic_yield_to(route,deeper,actor._path.back())
				_giving_way = false
				return false
			return false # Do not claim the shallow endpoint while its deeper mover is parked.
	var other := blocker(actor, cell)
	if other == null: return true
	var goal: Vector3i = actor._path.back() if not actor._path.is_empty() else cell
	if not _giving_way and allow_courtesy and _can_busy_yield(other,actor):
		var recipient := _chain_traverser(other.current_cell,blocker(other,other._path[other._path_index]))
		var preferred := recipient if recipient != null else actor
		var route := _parking_route(other,preferred)
		if route.size() > 1:
			_giving_way = true
			other.traffic_yield_to(route,preferred)
			_giving_way = false
			return false
	# A lower-ID requester can itself be the tail blocking a descending queue.
	# If the counterpart has no siding, park that tail for the mover whose
	# remaining path actually traverses its cell; never erase its work/order.
	if not _giving_way and allow_courtesy and _busy_waiter(actor):
		var recipient := _chain_traverser(actor.current_cell,other)
		if recipient != null and recipient != actor:
			var route := _parking_route(actor,recipient)
			if route.size() > 1:
				_giving_way = true
				actor.traffic_yield_to(route,recipient)
				_giving_way = false
				return false
	if not _giving_way and (goal == other.current_cell or allow_courtesy) and _can_yield(other, actor):
		var route := _parking_route(other,actor)
		if route.size() > 1:
			_giving_way = true
			if goal == other.current_cell:
				# The requester owns this destination: relinquish the idle stand.
				other.command_direct_move(route.back())
			else:
				# A passing actor only borrows the stand. Resume the idle origin
				# after the crossing instead of inventing a permanent Move order.
				other.traffic_yield_to(route,actor)
			_giving_way = false
			return false
	return false

func _deeper_goal_mover(actor: WorkerAI) -> WorkerAI:
	if actor._path.is_empty(): return null
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	var goal: Vector3i = actor._path.back()
	var id := preload("res://scripts/world/structural_integrity_manager.gd").index_of(goal)
	if not nav.astar.has_point(id) or nav.astar.get_point_connections(id).size() > 2: return null
	for peer: WorkerAI in _world.get_workers():
		if peer == actor or peer.faction_id != actor.faction_id: continue
		var route: Array[Vector3i] = []
		if peer._traffic_resume_goal.x >= 0:
			if peer._traffic_yield_for == _world.get_entity_id(actor) and not peer._traffic_yield_released(): continue
			route = nav.find_path(peer._planning_start(),peer._traffic_resume_goal)
		elif peer.is_moving:
			route = peer._path.slice(maxi(0,peer._path_index-1))
		if route.is_empty() or route.back() == goal or route.back() in actor._path: continue
		for index in range(route.size()-1):
			if route[index] == goal: return peer
	return null

func _can_busy_yield(other: WorkerAI, actor: WorkerAI) -> bool:
	return other.faction_id == actor.faction_id and _busy_waiter(other) \
		and _world.get_entity_id(actor) < _world.get_entity_id(other)

func _busy_waiter(actor: WorkerAI, require_wait: bool = true) -> bool:
	# Explicit military Move borrows the same temporary siding protocol as
	# civilian travel. Paid rearming keeps its rack reservation while giving way.
	# Combat, Defend, Hold and Stop never yield through this gate.
	# A completed courtesy detour returns to its origin in IDLE, with a live
	# route. It must participate in another crossing before reaching that origin.
	var idle_return: bool = actor.state == WorkerAI.State.IDLE and actor.role == WorkerAI.Role.CIVILIAN \
		and actor.autonomy_enabled and actor.unit_order.kind == Orders.Kind.AUTO \
		and actor.current_task.is_empty() and actor.assigned_marker() == null
	return (actor.role == WorkerAI.Role.CIVILIAN or RolePolicy.is_military(actor.role) and actor.unit_order.kind == Orders.Kind.MOVE and actor.state == WorkerAI.State.DIRECT_MOVE) \
		and actor.is_moving and (not require_wait or actor._traffic_waiting) and actor._at_anchor \
		and actor._traffic_resume_goal.x < 0 and actor.unit_order.kind != Orders.Kind.STOP \
		and (idle_return or actor.state in [WorkerAI.State.DIRECT_MOVE,WorkerAI.State.MOVING_TO_TASK,WorkerAI.State.FETCHING_RESOURCE,WorkerAI.State.HAULING,WorkerAI.State.EQUIPPING]) \
		and actor._path_index < actor._path.size()

func _chain_traverser(origin: Vector3i, first: WorkerAI) -> WorkerAI:
	var cursor := first
	var seen: Dictionary = {}
	var recipient: WorkerAI = null
	while cursor != null and not seen.has(cursor.get_instance_id()) and seen.size() < 8:
		seen[cursor.get_instance_id()] = true
		if cursor._traffic_resume_goal.x >= 0 and not cursor.is_moving:
			cursor = _world.resolve_entity(cursor._traffic_yield_for) as WorkerAI
			continue
		if not cursor.is_moving or cursor._path.is_empty(): break
		if cursor.current_cell != origin:
			for index in range(maxi(0,cursor._path_index-1),cursor._path.size()):
				if cursor._path[index] == origin: recipient = cursor; break
		if not cursor._at_anchor or not cursor._traffic_waiting or cursor._path_index >= cursor._path.size(): break
		cursor = blocker(cursor,cursor._path[cursor._path_index])
	return recipient

func _parking_route(other: WorkerAI, requester: WorkerAI) -> Array[Vector3i]:
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	var blocked: Array[Vector3i] = []
	for peer: WorkerAI in _world.get_workers():
		if peer == other: continue
		blocked.append(peer.current_cell)
		if not peer._at_anchor: blocked.append(peer._segment_to)
	var queue: Array[Dictionary] = [{"cell":other.current_cell,"depth":0}]
	var seen: Dictionary = {other.current_cell:true}
	var cursor := 0
	var fallback: Array[Vector3i] = []
	var original_goal: Vector3i = other._path.back() if not other._path.is_empty() else other.current_cell
	var requester_goal: Vector3i = requester._path.back() if not requester._path.is_empty() else requester.current_cell
	while cursor < queue.size():
		var entry: Dictionary = queue[cursor]
		cursor += 1
		if entry.depth >= 4: continue
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy: int in [0,-1,1]:
				var candidate: Vector3i = entry.cell + direction + Vector3i.UP * dy
				if seen.has(candidate) or candidate in blocked or not nav.can_step(entry.cell,candidate,true): continue
				seen[candidate] = true
				queue.append({"cell":candidate,"depth":entry.depth+1})
				var on_requester_path := false
				for index in range(maxi(0,requester._path_index-1),requester._path.size()):
					if requester._path[index] == candidate: on_requester_path = true; break
				if on_requester_path: continue
				var claimed_goal := false
				for peer: WorkerAI in _world.get_workers():
					if peer == other or not peer.is_moving or peer._path.is_empty(): continue
					var peer_goal: Vector3i = peer._traffic_resume_goal if peer._traffic_resume_goal.x >= 0 else peer._path.back()
					if peer_goal == candidate: claimed_goal = true; break
				if claimed_goal: continue
				var route := nav.find_path_avoiding_cells(other.current_cell,candidate,blocked)
				if route.size() > 1 and route.size() <= 5:
					if other.is_moving and nav.find_path_avoiding_cells(candidate,original_goal,[requester_goal]).is_empty(): continue
					if route.size() == 3: return route # Leave the immediate junction free for another retreat.
					if fallback.is_empty(): fallback = route
	return fallback

func _can_yield(other: WorkerAI, actor: WorkerAI) -> bool:
	return other.faction_id == actor.faction_id and other.role == WorkerAI.Role.CIVILIAN and other.autonomy_enabled \
		and other.state == WorkerAI.State.IDLE and not other.is_moving and other._at_anchor \
		and other._traffic_resume_goal.x < 0 and other.current_task.is_empty() and other.unit_order.kind == Orders.Kind.AUTO and other.assigned_marker() == null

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
	# Preserve the active melee target exclusion when friendly traffic replans.
	var enemy: Node3D = actor._knight_target.get_ref() as Node3D if actor._knight_target != null else null
	if actor.state == WorkerAI.State.INTERCEPTING and actor._valid_enemy(enemy):
		blocked.append_array(actor.Targeting.occupied_contact_cells(enemy))
	for peer: WorkerAI in _world.get_workers():
		if peer == actor or peer.state == WorkerAI.State.FALLING: continue
		if peer.current_cell != goal or not peer.is_moving: blocked.append(peer.current_cell)
		if not peer._at_anchor and (peer._segment_to != goal or not peer.is_moving): blocked.append(peer._segment_to)
	return (_world.get_node("VoxelPathfinder") as VoxelPathfinder).find_path_avoiding_cells(actor.current_cell, goal, blocked, blocked_first)
