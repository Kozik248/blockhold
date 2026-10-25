extends RefCounted
## Persistent goals waiting for coherent navigation; no paths or reservations saved.
const Commands = preload("res://scripts/system/game_command.gd")
const Planner = preload("res://scripts/system/group_destinations.gd")
const MAX_REQUESTS := 64
var requests: Array[Dictionary] = []
var _world: VoxelWorldManager
var _retry := 0.0
var _cursor := 0
var _reasons: Dictionary = {}

func configure(world: VoxelWorldManager) -> void:
	_world = world

static func valid(record: Variant) -> bool:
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
		var record := request.duplicate(true)
		record.actors = kept
		result.append(record)
	return result

func deserialize(records: Array) -> void:
	clear()
	requests.assign(records.duplicate(true))
	for request: Dictionary in requests:
		for id: int in request.actors:
			var worker := _world.resolve_entity(id) as WorkerAI
			if is_instance_valid(worker): worker.command_stop()

func cancel(actor_ids: Array) -> void:
	for index in range(requests.size() - 1, -1, -1):
		var kept: Array[int] = []
		for id: int in requests[index].actors:
			if id not in actor_ids: kept.append(id)
		requests[index].actors = kept
		if kept.is_empty(): requests.remove_at(index)
	for id: int in actor_ids: _reasons.erase(id)

func enqueue(command: Dictionary, actors: Array[WorkerAI]) -> bool:
	if actors.size() > Planner.MAX_ACTORS: return false
	var remaining := 0
	for request: Dictionary in requests:
		if request.actors.any(func(id: int): return id not in command.actors): remaining += 1
	if remaining >= MAX_REQUESTS: return false
	for worker: WorkerAI in actors:
		if worker.state == WorkerAI.State.FALLING: return false
	cancel(command.actors)
	requests.append({"version": 2, "kind": command.kind, "cell": command.cell, "actors": command.actors.duplicate(),
		"spread": command.actors.size() > 1 and command.payload.get("spread", true)})
	for worker: WorkerAI in actors:
		worker.command_stop()
		worker.status_changed.emit("Czekam na spójny graf nawigacji dla grupy.")
	_retry = 0.0
	return true

func advance(delta: float) -> void:
	if requests.is_empty() or not _world.can_issue_orders() or _world.get_node("VoxelPathfinder")._ordinary_pending: return
	if _world.game_session.active and _world.game_session.status != _world.GameSession.Status.RUNNING: return
	_retry = maxf(0.0, _retry - delta)
	if _retry > 0.0: return
	_retry = 0.5
	var examined := 0
	while not requests.is_empty() and examined < mini(8, requests.size()):
		_cursor %= requests.size()
		var request: Dictionary = requests[_cursor]
		var actors: Array[WorkerAI] = []
		var removed: Array[int] = []
		for id: int in request.actors:
			var worker := _world.resolve_entity(id) as WorkerAI
			if not is_instance_valid(worker) or not worker.is_alive() or worker.faction_id != Faction.Id.PLAYER \
					or request.kind != Commands.Kind.MOVE and not WorkerRole.is_military(worker.role):
				removed.append(id)
			else: actors.append(worker)
		if not removed.is_empty(): cancel(removed)
		if actors.is_empty():
			examined += 1
			continue
		var planned := Planner.plan(_world, actors, request.cell, request.get("spread", true))
		if planned.reason != "":
			for worker: WorkerAI in actors: _reasons[_world.get_entity_id(worker)] = planned.reason
			_cursor += 1
		else:
			# Keep the authoritative request during callbacks from each applied member.
			for worker: WorkerAI in actors:
				var cell: Vector3i = planned.cells[_world.get_entity_id(worker)]
				match int(request.kind):
					Commands.Kind.MOVE: worker.command_direct_move(cell)
					Commands.Kind.DEFEND: worker.command_defend(cell)
					Commands.Kind.ATTACK_MOVE: worker.command_attack_move(cell)
			cancel(request.actors.duplicate())
			_cursor = 0
		examined += 1

func reason_for(actor_id: int) -> String:
	for request: Dictionary in requests:
		if actor_id not in request.actors: continue
		match String(_reasons.get(actor_id, "navigation_pending")):
			"path": return "Grupa czeka na bezpieczną drogę do celu. Udrożnij przejście lub wydaj nowy rozkaz."
			"target", "formation_capacity": return "Grupa czeka na dostępne miejsca wokół celu. Zwolnij teren lub wybierz inny punkt."
			"state": return "Grupa czeka, aż wszyscy członkowie odzyskają bezpieczne podparcie."
		return "Grupa czeka na spójny graf nawigacji. Ruch wznowi się automatycznie."
	return ""
