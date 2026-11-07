extends RefCounted
## Exact saved targets and an acyclic access forest; no paths/native handles.
## Version3 layered prototypes remain readable. Version4 opens independent
## branches concurrently instead of holding a whole ring for one slow actor.
const Cmd = preload("res://scripts/system/game_command.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
var record: Dictionary = {}
var active_ids: Dictionary = {}
var goal_cells: Dictionary = {}
var done := false
var _indexed_record: Dictionary = {}
var _parents: Dictionary = {}
var _exclusions: Dictionary = {}

static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 7 or not value.get("version") is int or value.version not in [3, 4] \
			or value.get("kind") != Cmd.Kind.MOVE or not value.get("kind") is int \
			or not value.get("cell") is Vector3i or not value.get("spread") is bool or not value.spread \
			or not value.get("actors") is Array or value.actors.is_empty() or value.actors.size() > 256 \
			or not value.get("destinations") is Dictionary or value.destinations.size() != value.actors.size(): return false
	var ids: Dictionary = {}
	var cells: Dictionary = {}
	for id: Variant in value.actors:
		if not id is int or id <= 0 or id >= Cmd.MAX_ID or ids.has(id) \
				or not value.destinations.get(id) is Vector3i or cells.has(value.destinations[id]): return false
		ids[id] = true
		cells[value.destinations[id]] = true
	if value.version == 3:
		if not value.get("layers") is Array or value.layers.is_empty() or value.layers.size() > ids.size(): return false
		var layered: Dictionary = {}
		for layer: Variant in value.layers:
			if not layer is Array or layer.is_empty() or layer.size() > ids.size(): return false
			for id: Variant in layer:
				if not id is int or not ids.has(id) or layered.has(id): return false
				layered[id] = true
		return layered.size() == ids.size()
	if not value.get("dependencies") is Dictionary or value.dependencies.size() != ids.size(): return false
	var parent: Dictionary = {}
	var pending: Dictionary = {}
	var ready: Array[int] = []
	for id: int in value.actors:
		var children: Variant = value.dependencies.get(id)
		if not children is Array or children.size() >= ids.size(): return false
		pending[id] = children.size()
		if children.is_empty(): ready.append(id)
		for child: Variant in children:
			if not child is int or child == id or not ids.has(child) or parent.has(child): return false
			parent[child] = id
	var cursor := 0
	while cursor < ready.size():
		var id: int = ready[cursor]
		cursor += 1
		if parent.has(id):
			var owner: int = parent[id]
			pending[owner] -= 1
			if pending[owner] == 0: ready.append(owner)
	return ready.size() == ids.size() # Reject cycles before world teardown.

static func filtered(value: Dictionary, ids: Array) -> Dictionary:
	var result := value.duplicate(true)
	result.actors = ids.duplicate()
	result.destinations = {}
	for id: int in ids: result.destinations[id] = value.destinations[id]
	if value.version == 3:
		result.layers = []
		for layer: Array in value.layers:
			var kept: Array[int] = []
			for id: int in layer:
				if id in ids: kept.append(id)
			if not kept.is_empty(): result.layers.append(kept)
	else:
		result.dependencies = {}
		for id: int in ids:
			var kept: Array[int] = []
			for child: int in value.dependencies[id]:
				if child in ids: kept.append(child)
			result.dependencies[id] = kept
	return result

func configure(world: VoxelWorldManager, request: Dictionary, cells: Dictionary, ids: Array[int], prepared_dependencies: Dictionary = {}) -> void:
	if request.version == 4: record = filtered(request, ids)
	else:
		var destinations: Dictionary = {}
		for id: int in ids: destinations[id] = request.destinations[id] if request.version == 3 else cells[id]
		record = {"version": 4, "kind": Cmd.Kind.MOVE, "cell": request.cell,
			"actors": ids.duplicate(), "spread": true, "destinations": destinations,
			"dependencies": prepared_dependencies.duplicate(true) if not prepared_dependencies.is_empty() else _dependencies(world, destinations, ids)}
	refresh_active(world)

static func _dependencies(world: VoxelWorldManager, destinations: Dictionary, ids: Array[int], reachable_outside: Variant = null) -> Dictionary:
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var goals: Dictionary = {}
	var origin := Vector3.ZERO
	for id: int in ids:
		goals[Integrity.index_of(destinations[id])] = id
		origin += Vector3((world.resolve_entity(id) as WorkerAI)._planning_start())
	origin /= float(ids.size())
	var depths: Dictionary = {}
	var queue: Array[int] = []
	var points: Array = goals.keys()
	points.sort()
	for id: int in points:
		for neighbor: int in nav.astar.get_point_connections(id):
			if not goals.has(neighbor) and (reachable_outside == null or reachable_outside.has(neighbor)): depths[id] = 1; queue.append(id); break
	var cursor := 0
	while cursor < queue.size():
		var id: int = queue[cursor]
		cursor += 1
		for neighbor: int in nav.astar.get_point_connections(id):
			if goals.has(neighbor) and not depths.has(neighbor):
				depths[neighbor] = int(depths[id]) + 1
				queue.append(neighbor)
	var result: Dictionary = {}
	for id: int in ids: result[id] = []
	for id: int in points:
		var depth: int = depths.get(id, 1)
		if depth <= 1: continue
		var parent := -1
		var score := INF
		var connections := nav.astar.get_point_connections(id)
		connections.sort()
		for neighbor: int in connections:
			if not goals.has(neighbor) or int(depths.get(neighbor, 1)) != depth - 1: continue
			var distance := Vector3(nav._cell_from_id(neighbor)).distance_squared_to(origin)
			if distance < score: score = distance; parent = neighbor
		if parent >= 0: result[goals[parent]].append(goals[id])
	return result

func arrived(world: VoxelWorldManager, id: int) -> bool:
	var worker := world.resolve_entity(id) as WorkerAI
	return is_instance_valid(worker) and worker.current_cell == record.destinations[id] \
		and worker._at_anchor and not worker.is_moving and worker._traffic_resume_goal.x < 0

func _ensure_index() -> void:
	if is_same(_indexed_record, record): return
	_indexed_record = record
	goal_cells.clear()
	_parents.clear()
	_exclusions.clear()
	for id: int in record.actors:
		goal_cells[record.destinations[id]] = true
		for child: int in record.dependencies[id]: _parents[child] = id

func refresh_active(world: VoxelWorldManager) -> void:
	_ensure_index()
	active_ids.clear()
	var at_goal: Dictionary = {}
	for id: int in record.actors:
		at_goal[id] = arrived(world, id)
	done = true
	for id: int in record.actors:
		if at_goal[id]: continue
		done = false
		var ready := true
		for child: int in record.dependencies[id]:
			if not at_goal[child]: ready = false; break
		if ready: active_ids[id] = true

func refresh(world: VoxelWorldManager) -> void:
	var kept: Array[int] = []
	for id: int in record.actors:
		var worker := world.resolve_entity(id) as WorkerAI
		if is_instance_valid(worker) and not worker.is_queued_for_deletion() and worker.is_alive() \
				and worker.faction_id == Faction.Id.PLAYER and worker.unit_order.kind == Orders.Kind.MOVE \
				and worker.unit_order.cell == record.destinations[id]: kept.append(id)
	if kept != record.actors: record = filtered(record, kept)
	refresh_active(world)

func exclusions_for(id: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if id not in record.actors: return result
	_ensure_index()
	if _exclusions.has(id):
		result.assign(_exclusions[id])
		return result
	var allowed: Dictionary = {id: true}
	var cursor := id
	while _parents.has(cursor):
		cursor = _parents[cursor]
		allowed[cursor] = true
	for peer: int in record.actors:
		if not allowed.has(peer): result.append(record.destinations[peer])
	_exclusions[id] = result.duplicate()
	return result
