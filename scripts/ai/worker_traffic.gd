extends RefCounted
## Cooperative worker spacing from live step ownership; no persistent claims.
const Orders = preload("res://scripts/combat/unit_order.gd")
const RolePolicy = preload("res://scripts/ai/worker_role.gd")
var _world: VoxelWorldManager
var _giving_way := false

func configure(world: VoxelWorldManager) -> void:
	_world = world

func blocker(actor: WorkerAI, cell: Vector3i) -> WorkerAI:
	if not _world.is_inside_tree(): return null
	for node in _world.get_tree().get_nodes_in_group("voxel_workers"):
		var other := node as WorkerAI
		if other == null or other == actor: continue
		if other.current_cell != cell and (other._at_anchor or other._segment_to != cell): continue
		if other._world != _world or other.state == WorkerAI.State.FALLING: continue
		if other.is_inside_tree() and not other.is_queued_for_deletion() and other.is_alive():
			return other
	return null

func request_step(actor: WorkerAI, cell: Vector3i, allow_courtesy: bool = false) -> bool:
	if not _giving_way and _world.group_orders.arrival_waiting(actor): return false
	if not _giving_way and _busy_waiter(actor,false) and actor.unit_order.kind == Orders.Kind.MOVE and not _world.group_orders.has_arrival_cohort(actor):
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
	if not _giving_way and allow_courtesy and _world.group_orders.arrival_priority(actor, other):
		if other._at_anchor and other.unit_order.kind == Orders.Kind.MOVE \
				and other.current_task.is_empty() and other.assigned_marker() == null:
			var parking := _parking_route(other, actor)
			if parking.size() > 1:
				_giving_way = true
				if other._traffic_resume_goal.x >= 0: other._follow_traffic_route(parking)
				else: other.traffic_yield_to(parking, actor)
				_giving_way = false
				return false
			if _shift_arrival_chain(other, actor): return false
			# The requester can itself occupy the only exit from its goal.
			# Clear that crossing temporarily; keep both original destinations.
			if goal == other.current_cell and actor._traffic_resume_goal.x < 0:
				var retreat: Array[Vector3i] = _parking_route(actor, other)
				if retreat.size() > 1:
					_giving_way = true
					actor.traffic_yield_to(retreat, other)
					_giving_way = false
		return false # Completed goals never yield through this gate.
	if not _giving_way and allow_courtesy and _can_busy_yield(other,actor):
		var recipient := _chain_traverser(other.current_cell,blocker(other,other._path[other._path_index]))
		var preferred := actor if _world.group_orders.arrival_priority(actor, other) else (recipient if recipient != null else actor)
		var route := _parking_route(other,preferred)
		if route.size() < 2 and _shift_arrival_chain(other, preferred): return false
		if route.size() > 1:
			_giving_way = true
			other.traffic_yield_to(route,preferred)
			_giving_way = false
			return false
	# The reserved rack stand can be the only passage back to an idle
	# civilian's old position. That return is optional, unlike a work order.
	if not _giving_way and actor.state == WorkerAI.State.EQUIPPING \
			and actor._traffic_resume_goal.x < 0 and goal == other.current_cell \
			and actor.faction_id == other.faction_id and _busy_waiter(other, false) and _idle_return(other) \
			and other._path[other._path_index] == actor.current_cell and other.carried_material == 0:
		var siding := _parking_route(other, actor, false)
		if siding.size() > 1:
			_giving_way = true
			other._follow_traffic_route(siding)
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
			if goal == other.current_cell and actor._traffic_resume_goal.x < 0:
				# A borrowed siding never permanently owns another worker's stand.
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
		if _world.group_orders.arrival_priority(actor, peer): continue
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
	if other.faction_id != actor.faction_id or not _busy_waiter(other): return false
	if _world.group_orders.same_arrival_cohort(actor, other): return _world.group_orders.arrival_priority(actor, other)
	return _world.get_entity_id(actor) < _world.get_entity_id(other)

func idle_return_blocked_by_guard(actor: WorkerAI, peer: WorkerAI) -> bool:
	# A final stand occupied by a newly equipped guard is no longer a
	# crossing. Only discard a courtesy return, never cargo or a command.
	return peer != null and peer.faction_id == actor.faction_id and not peer.is_moving \
		and peer.state == WorkerAI.State.GUARDING and RolePolicy.is_military(peer.role) \
		and actor._traffic_resume_goal.x < 0 and actor.carried_material == 0 and _idle_return(actor)

func _idle_return(actor: WorkerAI) -> bool:
	return actor.state == WorkerAI.State.IDLE and actor.role == WorkerAI.Role.CIVILIAN \
		and actor.autonomy_enabled and actor.unit_order.kind == Orders.Kind.AUTO \
		and actor.current_task.is_empty() and actor.assigned_marker() == null

func _busy_waiter(actor: WorkerAI, require_wait: bool = true) -> bool:
	# Explicit military Move borrows the same temporary siding protocol as
	# civilian travel. Paid rearming keeps its rack reservation while giving way.
	# Combat, Defend, Hold and Stop never yield through this gate.
	# A completed courtesy detour returns to its origin in IDLE, with a live
	# route. It must participate in another crossing before reaching that origin.
	return (actor.role == WorkerAI.Role.CIVILIAN or RolePolicy.is_military(actor.role) and actor.unit_order.kind == Orders.Kind.MOVE and actor.state == WorkerAI.State.DIRECT_MOVE) \
		and actor.is_moving and (not require_wait or actor._traffic_waiting) and actor._at_anchor \
		and actor._traffic_resume_goal.x < 0 and actor.unit_order.kind != Orders.Kind.STOP \
		and (_idle_return(actor) or actor.state in [WorkerAI.State.DIRECT_MOVE,WorkerAI.State.MOVING_TO_TASK,WorkerAI.State.FETCHING_RESOURCE,WorkerAI.State.HAULING,WorkerAI.State.EQUIPPING]) \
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

func _parking_route(other: WorkerAI, requester: WorkerAI, require_return := true) -> Array[Vector3i]:
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	var blocked: Array[Vector3i] = []
	var blocked_set: Dictionary = {}
	var claimed: Dictionary = {}
	for peer: WorkerAI in _world.get_workers():
		if peer == other: continue
		var negotiable: bool = peer._at_anchor and peer.unit_order.kind == Orders.Kind.MOVE \
			and peer.current_task.is_empty() and peer.assigned_marker() == null \
			and _world.group_orders.arrival_priority(requester, peer)
		if not negotiable:
			blocked.append(peer.current_cell)
			blocked_set[peer.current_cell] = true
			if not peer._at_anchor:
				blocked.append(peer._segment_to)
				blocked_set[peer._segment_to] = true
		if peer.is_moving and not peer._path.is_empty():
			claimed[peer._traffic_resume_goal if peer._traffic_resume_goal.x >= 0 else peer._path.back()] = true
	var requester_path: Dictionary = {}
	for index in range(maxi(0, requester._path_index - 1), requester._path.size()): requester_path[requester._path[index]] = true
	var same_cohort := _world.group_orders.same_arrival_cohort(other, requester)
	var depth_limit := 10 if same_cohort else 4
	var final_pair := same_cohort and not _world.group_orders.arrival_has_other_movers(other, requester)
	var queue: Array[Dictionary] = [{"cell": other.current_cell, "depth": 0}]
	var seen: Dictionary = {other.current_cell: true}
	var cursor := 0
	var fallback: Array[Vector3i] = []
	var original_goal: Vector3i = other._traffic_resume_goal if other._traffic_resume_goal.x >= 0 else (other._path.back() if not other._path.is_empty() else other.current_cell)
	var requester_goal: Vector3i = requester._path.back() if not requester._path.is_empty() else requester.current_cell
	while cursor < queue.size() and cursor < 1024:
		var entry: Dictionary = queue[cursor]
		cursor += 1
		if entry.depth >= depth_limit: continue
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy: int in [0, -1, 1]:
				var candidate: Vector3i = entry.cell + direction + Vector3i.UP * dy
				if seen.has(candidate) or blocked_set.has(candidate) or not nav.can_step(entry.cell, candidate, true): continue
				seen[candidate] = true
				queue.append({"cell": candidate, "depth": entry.depth + 1})
				if requester_path.has(candidate) or claimed.has(candidate) or _world.group_orders.arrival_goal_claimed(candidate): continue
				# Once a fallback exists, only a two-step route can replace it.
				var offset := candidate - other.current_cell
				if not fallback.is_empty() and absi(offset.x) + absi(offset.z) > 2: continue
				var route := nav.find_path_avoiding_cells(other.current_cell, candidate, blocked)
				if route.size() > 1 and route.size() <= depth_limit + 1:
					if not fallback.is_empty() and route.size() != 3: continue
					if require_return and other.is_moving and nav.find_path_avoiding_cells(candidate, original_goal, [requester_goal]).is_empty(): continue
					if route.size() == 3 or (final_pair and route.size() == 2): return route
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
		var other_priority := _world.group_orders.arrival_priority(other, actor) if _world.group_orders.same_arrival_cohort(actor, other) else _world.get_entity_id(actor) > _world.get_entity_id(other)
		if other_priority and other._path.back() != actor.current_cell:
			# The preferred side may be enclosed by other waiting civilians.
			# Give the opposite mover a turn if the preferred detour has no route.
			if _detour_route(other, other._path.back(), actor.current_cell).size() > 1: return none
	return _detour_route(actor, goal, blocked_first)

func _detour_route(actor: WorkerAI, goal: Vector3i, blocked_first: Vector3i) -> Array[Vector3i]:
	var blocked: Array[Vector3i] = []
	# A temporary detour keeps the same access corridor as prepared movement.
	blocked.append_array(_world.group_orders.arrival_exclusions(actor))
	# Preserve the active melee target exclusion when friendly traffic replans.
	var enemy: Node3D = actor._knight_target.get_ref() as Node3D if actor._knight_target != null else null
	if actor.state == WorkerAI.State.INTERCEPTING and actor._valid_enemy(enemy):
		blocked.append_array(actor.Targeting.occupied_contact_cells(enemy))
	for peer: WorkerAI in _world.get_workers():
		if peer == actor or peer.state == WorkerAI.State.FALLING: continue
		# A willing lower-priority cohort member is a negotiable step, not a
		# permanent wall. Plan up to it so request_step can actually ask it
		# to clear the only exit instead of retrying a completed neighbor.
		if peer._at_anchor and peer.unit_order.kind == Orders.Kind.MOVE and (_world.group_orders.in_arrival_area(actor) or _world.group_orders.in_arrival_area(peer)) and _world.group_orders.arrival_priority(actor, peer): continue
		if peer.current_cell != goal or not peer.is_moving: blocked.append(peer.current_cell)
		if not peer._at_anchor and (peer._segment_to != goal or not peer.is_moving): blocked.append(peer._segment_to)
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	var route := nav.find_path_avoiding_cells(actor.current_cell, goal, blocked, blocked_first)
	if not route.is_empty() or actor.state != WorkerAI.State.EQUIPPING or actor._traffic_resume_goal.x >= 0:
		return route
	# A reservation belongs to the rack, not a particular side. If the
	# original approach is cut off, keep the same paid item and walk to
	# another reachable face. Equipment still transfers only on arrival.
	var rack := actor._equip_rack.get_ref() as WeaponRack if actor._equip_rack != null else null
	if not is_instance_valid(rack) or not rack.built_block or not rack.is_available(): return route
	for stand in rack.access_candidates():
		if stand == goal or stand in blocked or not rack.can_access_from(stand) or not stand_available(actor, stand): continue
		var candidate := nav.find_path_avoiding_cells(actor.current_cell, stand, blocked, blocked_first)
		if candidate.size() > 1 and (route.is_empty() or candidate.size() < route.size()):
			route = candidate
	return route


func _shift_arrival_chain(other: WorkerAI, requester: WorkerAI) -> bool:
	if not _world.group_orders.arrival_priority(requester, other): return false
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	var occupied: Dictionary = {}
	var willing: Dictionary = {}
	for peer: WorkerAI in _world.get_workers():
		if peer == other: continue
		occupied[peer.current_cell] = peer
		if not peer._at_anchor: occupied[peer._segment_to] = peer
		if _world.group_orders.arrival_priority(requester, peer) and peer._at_anchor \
				and peer.unit_order.kind == Orders.Kind.MOVE and peer.current_task.is_empty() \
				and peer.assigned_marker() == null: willing[peer.current_cell] = peer
	var avoided: Dictionary = {}
	for index in range(maxi(0, requester._path_index - 1), requester._path.size()): avoided[requester._path[index]] = true
	var queue: Array[Vector3i] = [other.current_cell]
	var parents: Dictionary = {other.current_cell: other.current_cell}
	var depths: Dictionary = {other.current_cell: 0}
	var cursor := 0
	var target := Vector3i(-1, -1, -1)
	while cursor < queue.size() and cursor < 512 and target.x < 0:
		var cell: Vector3i = queue[cursor]
		cursor += 1
		if int(depths[cell]) >= 8: continue
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy: int in [0, -1, 1]:
				var candidate := cell + direction + Vector3i.UP * dy
				if parents.has(candidate) or avoided.has(candidate) or not nav.can_step(cell, candidate, true): continue
				if occupied.has(candidate) and not willing.has(candidate): continue
				if not occupied.has(candidate) and _world.group_orders.arrival_goal_claimed(candidate): continue
				parents[candidate] = cell
				depths[candidate] = int(depths[cell]) + 1
				if not occupied.has(candidate): target = candidate; break
				queue.append(candidate)
			if target.x >= 0: break
	if target.x < 0: return false
	var cells: Array[Vector3i] = [target]
	while cells[0] != other.current_cell: cells.push_front(parents[cells[0]])
	var chain: Array[WorkerAI] = [other]
	for index in range(1, cells.size() - 1): chain.append(willing[cells[index]])
	_giving_way = true
	for index in range(chain.size() - 1, -1, -1):
		var peer: WorkerAI = chain[index]
		var route: Array[Vector3i] = [cells[index], cells[index + 1]]
		if peer._traffic_resume_goal.x >= 0: peer._follow_traffic_route(route)
		else:
			var inner: WorkerAI = requester if index == 0 else chain[index - 1]
			peer.traffic_yield_to(route, inner, cells[index])
	_giving_way = false
	return true
