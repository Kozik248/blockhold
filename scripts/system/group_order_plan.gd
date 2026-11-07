extends RefCounted
## Ephemeral preparation only. Save DTO keeps the original stable-ID intent.
const Planner = preload("res://scripts/system/group_destinations.gd")
const Cohort = preload("res://scripts/system/group_arrival_cohort.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Commands = preload("res://scripts/system/game_command.gd")
const RouteRequest = preload("res://scripts/system/group_route_request.gd")
var reason := ""
var done := false
var revision := -1
var cells: Dictionary = {}
var routes: Dictionary = {}
var route_hashes: Dictionary = {}
var starts: Dictionary = {}
var _ids: Array[int] = []
var _center: Vector3i
var _spread := true
var _travel: Dictionary = {}
var _stage := 0
var _index := 0
var _query: Variant = null
var _access: Dictionary = {}
var cohort_dependencies: Dictionary = {}
var last_access_nodes := 0
var _goal_nodes: Dictionary = {}
var _access_targets: Dictionary = {}
var _outside_reached: Dictionary = {}
var _access_seen: Dictionary = {}
var _access_queue: Array[int] = []
var _access_cursor := 0
var _request: Dictionary = {}

func configure(world: VoxelWorldManager, actors: Array[WorkerAI], request: Dictionary) -> void:
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	_request = request
	revision = nav.graph_revision
	_center = request.cell
	_spread = request.get("spread", true)
	if actors.is_empty() or actors.size() > Planner.MAX_ACTORS:
		reason = "formation_capacity"
		return
	if nav._ordinary_pending:
		reason = "navigation_pending"
		return
	if request.version < 3 and not nav.is_walkable(_center):
		reason = "target"
		return
	if request.version >= 3:
		cells = request.destinations.duplicate(true)
		_stage = 2
	for worker: WorkerAI in actors:
		if not is_instance_valid(worker) or not worker.is_alive() or worker.state == WorkerAI.State.FALLING:
			reason = "state"
			return
		var id := world.get_entity_id(worker)
		_ids.append(id)
		starts[id] = worker._planning_start()
	if _stage == 2: _begin_access(world)

func matches(world: VoxelWorldManager, actors: Array[WorkerAI]) -> bool:
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	if nav._ordinary_pending or nav.graph_revision != revision or actors.size() != _ids.size(): return false
	for index in range(actors.size()):
		var worker: WorkerAI = actors[index]
		if not is_instance_valid(worker) or not worker.is_alive() or worker.state == WorkerAI.State.FALLING \
				or world.get_entity_id(worker) != _ids[index] or worker._planning_start() != starts[_ids[index]]: return false
	return true

func advance(world: VoxelWorldManager, actors: Array[WorkerAI], budget: int, access_budget: int = 128) -> int:
	last_access_nodes = 0
	var work := 0
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	while work < budget and reason == "" and not done:
		if _stage == 1:
			var assigned := Planner.assign_with_travel(world, actors, _center, _spread, _travel, world.group_orders.prepared_goal_cells(_travel))
			if assigned.reason != "":
				reason = assigned.reason
				break
			cells = assigned.cells
			_begin_access(world)
			_index = 0
		if _stage == 3:
			_walk_access(world, access_budget)
			if _stage == 3: return work
		var id: int = _ids[_index]
		if _query == null:
			_query = RouteRequest.new()
			var avoid: Array[Vector3i] = []
			if _stage == 2: avoid.assign(_access.get(id, []))
			_query.configure(nav, starts[id], _center if _stage == 0 else cells[id], avoid)
			if _stage == 2: actors[_index].polling_metrics.path_queries += 1
		work += _query.advance(nav)
		if not _query.complete: continue
		var route: Array[Vector3i] = _query.route
		_query = null
		if route.is_empty():
			reason = "path"
			break
		if _stage == 0: _travel[id] = route.size()
		else:
			routes[id] = route
			route_hashes[id] = route.hash()
		_index += 1
		if _index == _ids.size():
			if _stage == 0: _stage = 1
			else: done = true
	return work

func _begin_access(world: VoxelWorldManager) -> void:
	_stage = 2
	if _request.kind != Commands.Kind.MOVE or not _spread or (_ids.size() <= 4 and _request.version < 3): return
	if _request.version == 4:
		cohort_dependencies = _request.dependencies.duplicate(true)
		_prepare_exclusions()
		return
	var nav: VoxelPathfinder = world.get_node("VoxelPathfinder")
	for id: int in _ids: _goal_nodes[Integrity.index_of(cells[id])] = true
	for node: int in _goal_nodes:
		if not nav.astar.has_point(node): continue
		for neighbor: int in nav.astar.get_point_connections(node):
			if not _goal_nodes.has(neighbor): _access_targets[neighbor] = true
	for id: int in _ids:
		var start: Vector3i = starts[id]
		var node: int = Integrity.index_of(start)
		if nav.astar.has_point(node): _seed_access(node)
		elif nav.is_stockpile_blocked(start):
			for direction: Vector3i in nav.CARDINAL:
				for step_y: int in range(-1, 2):
					var neighbor: Vector3i = start + direction + Vector3i.UP * step_y
					if nav.can_step(start, neighbor, true): _seed_access(Integrity.index_of(neighbor))
	_stage = 3
	if _access_queue.is_empty() or _access_targets.is_empty(): _finish_access(world)

func _seed_access(node: int) -> void:
	if _access_seen.has(node): return
	_access_seen[node] = true
	_access_queue.append(node)

func _walk_access(world: VoxelWorldManager, budget: int) -> void:
	var nav: VoxelPathfinder = world.get_node("VoxelPathfinder")
	while _access_cursor < _access_queue.size() and last_access_nodes < budget and not _access_targets.is_empty():
		var node: int = _access_queue[_access_cursor]
		_access_cursor += 1
		last_access_nodes += 1
		if not _goal_nodes.has(node):
			_outside_reached[node] = true
			_access_targets.erase(node)
		for neighbor: int in nav.astar.get_point_connections(node):
			if not _goal_nodes.has(neighbor): _seed_access(neighbor)
	if _access_cursor == _access_queue.size() or _access_targets.is_empty(): _finish_access(world)

func _finish_access(world: VoxelWorldManager) -> void:
	cohort_dependencies = Cohort._dependencies(world, cells, _ids, _outside_reached)
	_prepare_exclusions()
	_stage = 2
	_access_queue.clear()
	_access_seen.clear()
	_goal_nodes.clear()
	_access_targets.clear()
	_outside_reached.clear()

func _prepare_exclusions() -> void:
	var parent: Dictionary = {}
	for id: int in _ids:
		for child: int in cohort_dependencies[id]: parent[child] = id
	for id: int in _ids:
		var allowed: Dictionary = {id: true}
		var cursor: int = id
		while parent.has(cursor):
			cursor = parent[cursor]
			allowed[cursor] = true
		var blocked: Array[Vector3i] = []
		for peer_id: int in _ids:
			if not allowed.has(peer_id): blocked.append(cells[peer_id])
		_access[id] = blocked
