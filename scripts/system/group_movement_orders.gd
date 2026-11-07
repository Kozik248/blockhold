extends RefCounted
## Persistent goals waiting for coherent navigation; no paths or reservations saved.
const Orders = preload("res://scripts/combat/unit_order.gd")
const Commands = preload("res://scripts/system/game_command.gd")
const Planner = preload("res://scripts/system/group_destinations.gd")
const MAX_REQUESTS := 64
const IMMEDIATE_LIMIT := 4
const QUERY_BUDGET := 8
const ACCESS_BUDGET := 128
const Cohort = preload("res://scripts/system/group_arrival_cohort.gd")
var _formations: Array = []
var _arrival_members: Dictionary = {}
var _arrival_cells: Dictionary = {}
const Plan = preload("res://scripts/system/group_order_plan.gd")
var _jobs: Array = []
var _retries: Array[float] = []
var last_advance_searches := 0
var last_advance_access_nodes := 0
var requests: Array[Dictionary] = []
var _world: VoxelWorldManager
var _retry := 0.0
var _cursor := 0
var _reasons: Dictionary = {}

func configure(world: VoxelWorldManager) -> void:
	_world = world

static func valid(record: Variant) -> bool:
	if record is Dictionary and record.get("version") in [3, 4]: return Cohort.valid(record)
	if not record is Dictionary or not record.get("version") is int or record.version not in [1, 2] \
			or record.size() != (4 if record.version == 1 else 5) \
			or record.version == 2 and not record.get("spread") is bool \
			or not record.get("kind") is int or record.kind not in [Commands.Kind.MOVE, Commands.Kind.DEFEND, Commands.Kind.ATTACK_MOVE] \
			or not record.get("cell") is Vector3i or not record.get("actors") is Array \
			or record.actors.is_empty() or record.actors.size() > Planner.MAX_ACTORS: return false
	var seen: Dictionary = {}
	for id: Variant in record.actors:
		if not id is int or id <= 0 or id >= Commands.MAX_ID or seen.has(id): return false
		seen[id] = true
	return true

func clear() -> void:
	requests.clear()
	_formations.clear()
	_arrival_members.clear()
	_arrival_cells.clear()
	_jobs.clear()
	_retries.clear()
	_reasons.clear()
	_retry = 0.0
	_cursor = 0

func serialize() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for request: Dictionary in requests:
		var kept: Array[int] = []
		for id: int in request.actors:
			var worker := _world.resolve_entity(id) as WorkerAI
			if is_instance_valid(worker) and worker.is_alive() and worker.faction_id == Faction.Id.PLAYER \
					and (request.kind == Commands.Kind.MOVE or WorkerRole.is_military(worker.role)):
				kept.append(id)
		if kept.is_empty(): continue
		var record: Dictionary = Cohort.filtered(request, kept) if request.version >= 3 else request.duplicate(true)
		record.actors = kept
		result.append(record)
	var assigned: Dictionary = {}
	for item: Dictionary in result:
		for id: int in item.actors: assigned[id] = true
	for formation: Variant in _formations:
		var kept: Array[int] = []
		for id: int in formation.record.actors:
			var worker := _world.resolve_entity(id) as WorkerAI
			if not assigned.has(id) and is_instance_valid(worker) and worker.is_alive() \
					and worker.faction_id == Faction.Id.PLAYER and worker.unit_order.kind == Orders.Kind.MOVE \
					and worker.unit_order.cell == formation.record.destinations[id]: kept.append(id)
		if not kept.is_empty(): result.append(Cohort.filtered(formation.record, kept))
	return result

func deserialize(records: Array) -> void:
	clear()
	requests.assign(records.duplicate(true))
	_jobs.resize(requests.size())
	_retries.resize(requests.size())
	for request: Dictionary in requests:
		for id: int in request.actors:
			var worker := _world.resolve_entity(id) as WorkerAI
			if is_instance_valid(worker): worker._command_group_stop()

func cancel(actor_ids: Array) -> void:
	for index in range(requests.size() - 1, -1, -1):
		var kept: Array[int] = []
		for id: int in requests[index].actors:
			if id not in actor_ids: kept.append(id)
		if kept != requests[index].actors:
			_jobs[index] = null
			_retries[index] = 0.0
		if requests[index].version >= 3:
			var filtered := Cohort.filtered(requests[index], kept)
			requests[index].destinations = filtered.destinations
			if requests[index].version == 3: requests[index].layers = filtered.layers
			else: requests[index].dependencies = filtered.dependencies
		requests[index].actors = kept
		if kept.is_empty():
			requests.remove_at(index)
			_jobs.remove_at(index)
			_retries.remove_at(index)
	for index in range(_formations.size() - 1, -1, -1):
		var formation: Variant = _formations[index]
		var kept: Array[int] = []
		for id: int in formation.record.actors:
			if id not in actor_ids: kept.append(id)
		formation.record = Cohort.filtered(formation.record, kept)
		if kept.is_empty(): _formations.remove_at(index)
		else: formation.refresh_active(_world)
	_reindex_arrivals()
	for id: int in actor_ids: _reasons.erase(id)

func enqueue(command: Dictionary, actors: Array[WorkerAI]) -> bool:
	if actors.size() > Planner.MAX_ACTORS: return false
	var remaining := 0
	for request: Dictionary in requests:
		if request.actors.any(func(id: int): return id not in command.actors): remaining += 1
	for formation: Variant in _formations:
		if formation.record.actors.any(func(id: int): return id not in command.actors): remaining += 1
	if remaining >= MAX_REQUESTS: return false
	for worker: WorkerAI in actors:
		if worker.state == WorkerAI.State.FALLING: return false
	cancel(command.actors)
	requests.append({"version": 2, "kind": command.kind, "cell": command.cell, "actors": command.actors.duplicate(),
		"spread": command.actors.size() > 1 and command.payload.get("spread", true)})
	_jobs.append(null)
	_retries.append(0.0)
	var request: Dictionary = requests.back()
	for worker: WorkerAI in actors:
		if not is_instance_valid(worker): continue
		var id := _world.get_entity_id(worker)
		var current := func(): return _request_current(request, id)
		if not current.call(): continue
		worker._command_group_stop(current)
		if current.call(): worker.status_changed.emit("Czekam na bezpieczne przygotowanie rozkazu grupy.")
	_retry = 0.0
	return true

func _request_current(request: Dictionary, id: int) -> bool:
	if not is_instance_valid(_world) or _world.is_queued_for_deletion(): return false
	var worker := _world.resolve_entity(id) as WorkerAI
	return is_instance_valid(worker) and not worker.is_queued_for_deletion() and worker.is_alive() \
		and worker.faction_id == Faction.Id.PLAYER and id in request.actors \
		and requests.any(func(item: Dictionary): return is_same(item, request))

func advance(delta: float) -> void:
	last_advance_searches = 0
	last_advance_access_nodes = 0
	_refresh_formations()
	if requests.is_empty() or not _world.can_issue_orders(): return
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	if nav._ordinary_pending: return
	if _world.game_session.active and _world.game_session.status != _world.GameSession.Status.RUNNING: return
	var before := nav.ordinary_path_search_count
	for index in range(_retries.size()): _retries[index] = maxf(0.0, _retries[index] - delta)
	var budget := QUERY_BUDGET
	var access_left := ACCESS_BUDGET
	var examined := 0
	var limit := mini(8, requests.size())
	while not requests.is_empty() and examined < limit and budget > 0 and access_left > 0:
		_cursor %= requests.size()
		var request: Dictionary = requests[_cursor]
		examined += 1
		if _retries[_cursor] > 0.0:
			_cursor += 1
			continue
		var actors: Array[WorkerAI] = []
		var removed: Array[int] = []
		for id: int in request.actors:
			var worker := _world.resolve_entity(id) as WorkerAI
			if not is_instance_valid(worker) or not worker.is_alive() or worker.faction_id != Faction.Id.PLAYER \
					or request.kind != Commands.Kind.MOVE and not WorkerRole.is_military(worker.role): removed.append(id)
			else: actors.append(worker)
		if not removed.is_empty(): cancel(removed)
		if actors.is_empty(): continue
		var job: Variant = _jobs[_cursor]
		if job == null or not job.matches(_world, actors):
			job = Plan.new()
			job.configure(_world, actors, request)
			_jobs[_cursor] = job
		budget -= job.advance(_world, actors, budget, access_left)
		access_left -= job.last_access_nodes
		if job.reason != "":
			for worker: WorkerAI in actors: _reasons[_world.get_entity_id(worker)] = job.reason
			_jobs[_cursor] = null
			_retries[_cursor] = 0.5
			_cursor += 1
		elif job.done and job.matches(_world, actors):
			var commit_cohort: Variant = null
			if request.kind == Commands.Kind.MOVE and request.get("spread", true) and (request.version >= 3 or actors.size() > IMMEDIATE_LIMIT):
				var ids: Array[int] = []
				for worker: WorkerAI in actors: ids.append(_world.get_entity_id(worker))
				var formation: Variant = Cohort.new()
				formation.configure(_world, request, job.cells, ids, job.cohort_dependencies)
				# Publish fixed intent before callbacks can save the batch.
				request.version = 4
				request.destinations = formation.record.destinations.duplicate(true)
				request.erase("layers")
				request.dependencies = formation.record.dependencies.duplicate(true)
				commit_cohort = formation
				_formations.append(formation)
				_reindex_arrivals()
			var applied: Array[int] = []
			var interrupted := false
			for worker: WorkerAI in actors:
				if not is_instance_valid(worker) or not worker.is_alive() or worker.is_queued_for_deletion(): continue
				var id := _world.get_entity_id(worker)
				if not _request_current(request, id): continue
				var still_current := func(): return _request_current(request, id)
				var kind := Orders.Kind.MOVE if request.kind == Commands.Kind.MOVE else (Orders.Kind.DEFEND if request.kind == Commands.Kind.DEFEND else Orders.Kind.ATTACK_MOVE)
				if worker._command_prepared_group_order(kind, job.cells[id], job.routes[id], job.revision,
						job.starts[id], job.route_hashes[id], still_current): applied.append(id)
				else:
					interrupted = true
					break
			if interrupted:
				# No physical step has started: keep the entire surviving intent.
				for id: int in applied:
					var current := func(): return _request_current(request, id)
					if current.call():
						var worker := _world.resolve_entity(id) as WorkerAI
						if worker.unit_order.kind == Orders.Kind.MOVE and worker.unit_order.cell == job.cells[id]: worker._command_group_stop(current)
				if commit_cohort != null: _formations.erase(commit_cohort)
				_reindex_arrivals()
				for index in range(requests.size()):
					if is_same(requests[index], request): _jobs[index] = null; _retries[index] = 0.0; break
			else: _retire_request(request, applied)
			_cursor = 0
		else:
			for worker: WorkerAI in actors: _reasons[_world.get_entity_id(worker)] = "planning_pending"
			_cursor += 1
	last_advance_searches = nav.ordinary_path_search_count - before
	last_advance_access_nodes = ACCESS_BUDGET - access_left

func reason_for(actor_id: int) -> String:
	for request: Dictionary in requests:
		if actor_id not in request.actors: continue
		match String(_reasons.get(actor_id, "navigation_pending")):
			"planning_pending": return "Grupa przygotowuje bezpieczne trasy. Rozkaz rozpocznie się po sprawdzeniu całej grupy."
			"path": return "Grupa czeka na bezpieczną drogę do celu. Udrożnij przejście lub wydaj nowy rozkaz."
			"target", "formation_capacity": return "Grupa czeka na dostępne miejsca wokół celu. Zwolnij teren lub wybierz inny punkt."
			"state": return "Grupa czeka, aż wszyscy członkowie odzyskają bezpieczne podparcie."
		return "Grupa czeka na spójny graf nawigacji. Ruch wznowi się automatycznie."
	var formation: Variant = _arrival_members.get(actor_id)
	if formation != null:
		if formation.arrived(_world, actor_id): return "Jestem na miejscu. Czekam na pozostałych członków grupy."
		var worker := _world.resolve_entity(actor_id) as WorkerAI
		if is_instance_valid(worker) and arrival_waiting(worker): return "Czekam na wolne przejście dla grupy. Nowy rozkaz przerywa ten ruch."
	return ""


func _retire_request(request: Dictionary, actor_ids: Array[int]) -> void:
	# A callback may have issued a newer queued command for an applied actor.
	# Retire only this exact request; never cancel the actor globally here.
	for index in range(requests.size()):
		if not is_same(requests[index], request): continue
		var kept: Array[int] = []
		for id: int in request.actors:
			if id not in actor_ids: kept.append(id)
		if kept.is_empty():
			requests.remove_at(index)
			_jobs.remove_at(index)
			_retries.remove_at(index)
		else:
			requests[index] = Cohort.filtered(request, kept) if request.version >= 3 else request
			requests[index].actors = kept
			_jobs[index] = null
			_retries[index] = 0.0
		break

func _reindex_arrivals() -> void:
	_arrival_members.clear()
	_arrival_cells.clear()
	for formation: Variant in _formations:
		for id: int in formation.record.actors:
			_arrival_members[id] = formation
			_arrival_cells[formation.record.destinations[id]] = true

func _refresh_formations() -> void:
	for index in range(_formations.size() - 1, -1, -1):
		var formation: Variant = _formations[index]
		formation.refresh(_world)
		if formation.done:
			for id: int in formation.record.actors:
				var worker := _world.resolve_entity(id) as WorkerAI
				if is_instance_valid(worker) and worker.unit_order.kind == Orders.Kind.MOVE \
						and worker.unit_order.cell == formation.record.destinations[id]:
					worker.unit_order = Orders.create()
					worker._poll_time = 0.5
			_formations.remove_at(index)
	_reindex_arrivals()

func keeps_move_goal(id: int, cell: Vector3i) -> bool:
	var formation: Variant = _arrival_members.get(id)
	return formation != null and formation.record.destinations.get(id) == cell

func arrival_waiting(worker: WorkerAI) -> bool:
	if worker._traffic_resume_goal.x >= 0: return false
	var id := _world.get_entity_id(worker)
	var formation: Variant = _arrival_members.get(id)
	if formation == null or formation.active_ids.has(id): return false
	# All members may approach together; hold only entry into final slots.
	# This avoids multiplying the entire journey by the number of layers.
	var next: Vector3i = worker._path[worker._path_index] if worker._path_index < worker._path.size() else worker.unit_order.cell
	return formation.goal_cells.has(next)

func same_arrival_cohort(actor: WorkerAI, other: WorkerAI) -> bool:
	var formation: Variant = _arrival_members.get(_world.get_entity_id(actor))
	return formation != null and _arrival_members.get(_world.get_entity_id(other)) == formation

func arrival_has_other_movers(actor: WorkerAI, other: WorkerAI) -> bool:
	var actor_id := _world.get_entity_id(actor)
	var other_id := _world.get_entity_id(other)
	var formation: Variant = _arrival_members.get(actor_id)
	if formation == null or _arrival_members.get(other_id) != formation:
		return true
	for id: int in formation.record.actors:
		if id != actor_id and id != other_id and not formation.arrived(_world, id):
			return true
	return false

func _arrival_rank(worker: WorkerAI, formation: Variant) -> Array[int]:
	var original := _world.get_entity_id(worker)
	var best := 0
	var best_depth := 0
	var depth := 0
	var seen: Dictionary = {}
	while is_instance_valid(worker) and depth < Planner.MAX_ACTORS:
		var id := _world.get_entity_id(worker)
		if seen.has(id) or _arrival_members.get(id) != formation: break
		seen[id] = true
		if formation.active_ids.has(id) and (best == 0 or id < best): best = id; best_depth = depth
		if worker._traffic_resume_goal.x < 0: break
		worker = _world.resolve_entity(worker._traffic_yield_for) as WorkerAI
		depth += 1
	var rank: Array[int] = []
	if best != 0: rank.assign([best, best_depth, original])
	return rank

func arrival_priority(actor: WorkerAI, other: WorkerAI) -> bool:
	if actor.faction_id != other.faction_id: return false
	var id := _world.get_entity_id(actor)
	var peer_id := _world.get_entity_id(other)
	var formation: Variant = _arrival_members.get(id)
	if formation == null or _arrival_members.get(peer_id) != formation or formation.arrived(_world, peer_id): return false
	if not in_arrival_area(actor) and not in_arrival_area(other): return id < peer_id
	var left := _arrival_rank(actor, formation)
	var right := _arrival_rank(other, formation)
	if left.is_empty(): return right.is_empty() and id < peer_id
	if right.is_empty(): return true
	for index in range(3):
		if left[index] != right[index]: return left[index] < right[index]
	return false

func arrival_goal_claimed(cell: Vector3i) -> bool:
	return _arrival_cells.has(cell)

func in_arrival_area(worker: WorkerAI) -> bool:
	var formation: Variant = _arrival_members.get(_world.get_entity_id(worker))
	if formation == null: return false
	if formation.goal_cells.has(worker.current_cell) or formation.goal_cells.has(worker._segment_to): return true
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		if formation.goal_cells.has(worker.current_cell + direction): return true
	return false

func arrival_exclusions(worker: WorkerAI, resuming: bool = false) -> Array[Vector3i]:
	var none: Array[Vector3i] = []
	var id := _world.get_entity_id(worker)
	var formation: Variant = _arrival_members.get(id)
	if formation == null or worker._traffic_resume_goal.x >= 0 and not resuming: return none
	return formation.exclusions_for(id)

func has_arrival_cohort(worker: WorkerAI) -> bool:
	return _arrival_members.has(_world.get_entity_id(worker))

func prepared_goal_cells(excluded_ids: Dictionary = {}) -> Dictionary:
	var claimed: Dictionary = {}
	# Restored fixed goals exist before their ephemeral jobs are reconstructed.
	for request: Dictionary in requests:
		if request.version < 3: continue
		for id: int in request.actors:
			if not excluded_ids.has(id): claimed[request.destinations[id]] = true
	for job: Variant in _jobs:
		if job == null: continue
		for id: int in job.cells:
			if not excluded_ids.has(id): claimed[job.cells[id]] = true
	return claimed
