extends RefCounted
## UI selection membership by stable IDs; no worker order or reservation changed.
const MAX_MEMBERS := 4096
var slots: Dictionary = {}
var _world: VoxelWorldManager
func configure(world: VoxelWorldManager) -> void: _world = world
func clear() -> void: slots.clear()

static func valid(record: Variant) -> bool:
	if not record is Dictionary or record.size() != 3 or not record.get("version") is int or record.version != 1 \
			or not record.get("slot") is int or record.slot < 1 or record.slot > 9 \
			or not record.get("actors") is Array or record.actors.is_empty() or record.actors.size() > MAX_MEMBERS: return false
	var seen: Dictionary = {}
	for id: Variant in record.actors:
		if not id is int or id <= 0 or id >= GameCommand.MAX_ID or seen.has(id): return false
		seen[id] = true
	return true

func store(slot: int, actors: Array[WorkerAI]) -> int:
	if slot < 1 or slot > 9: return 0
	var ids: Array[int] = []
	for worker: WorkerAI in actors:
		if not is_instance_valid(worker) or not worker.is_alive() or worker._world != _world or worker.faction_id != Faction.Id.PLAYER: continue
		var id := _world.get_entity_id(worker)
		if id > 0 and id not in ids and ids.size() < MAX_MEMBERS: ids.append(id)
	if ids.is_empty(): slots.erase(slot)
	else: slots[slot] = ids
	return ids.size()

func members(slot: int) -> Array[WorkerAI]:
	var result: Array[WorkerAI] = []
	for id: int in slots.get(slot, []):
		var worker := _world.resolve_entity(id) as WorkerAI
		if is_instance_valid(worker) and worker.is_alive() and worker._world == _world and worker.faction_id == Faction.Id.PLAYER: result.append(worker)
	return result

func serialize() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var keys: Array = slots.keys()
	keys.sort()
	for slot: int in keys:
		var ids: Array[int] = []
		for worker: WorkerAI in members(slot): ids.append(_world.get_entity_id(worker))
		if not ids.is_empty(): result.append({"version": 1, "slot": slot, "actors": ids})
	return result

func deserialize(records: Array) -> void:
	clear()
	for record: Dictionary in records: slots[int(record.slot)] = record.actors.duplicate()
