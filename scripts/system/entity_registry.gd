extends RefCounted
## World-owned IDs, independent of Godot Object instance IDs. Never recycle.
const MAX_ID := 9007199254740991
var next_id: int = 1
var _entities: Dictionary = {}
var _ids: Dictionary = {}
var _registrations_since_prune := 0

func reset(minimum_next_id: int = 1) -> void:
	_entities.clear()
	_ids.clear()
	_registrations_since_prune = 0
	next_id = maxi(next_id, minimum_next_id)

func allocate_id() -> int:
	if next_id >= MAX_ID:
		return 0
	var id := next_id
	next_id += 1
	return id

func reserve_id(id: int) -> void:
	next_id = maxi(next_id, id + 1)

func register(entity: Node, restored_id: int = 0) -> int:
	if not is_instance_valid(entity) or not entity.is_inside_tree() or entity.is_queued_for_deletion():
		return 0
	var instance := entity.get_instance_id()
	var previous := int(_ids.get(instance, 0))
	if restored_id == 0 and previous > 0:
		return previous
	_registrations_since_prune += 1
	if _registrations_since_prune >= 64:
		_prune()
		_registrations_since_prune = 0
	var id := restored_id if restored_id > 0 else next_id
	if id < 1 or id >= MAX_ID or (_entities.has(id) and resolve(id) != entity):
		return 0
	if previous > 0:
		_entities.erase(previous)
	_entities[id] = weakref(entity)
	_ids[instance] = id
	next_id = maxi(next_id, id + 1)
	return id

func resolve(id: int) -> Node:
	var handle := _entities.get(id) as WeakRef
	var entity := handle.get_ref() as Node if handle != null else null
	return entity if is_instance_valid(entity) and entity.is_inside_tree() \
		and not entity.is_queued_for_deletion() else null

func _prune() -> void:
	for id: int in _entities.keys():
		if resolve(id) == null:
			_entities.erase(id)
	for instance: int in _ids.keys():
		if not _entities.has(_ids[instance]):
			_ids.erase(instance)


## Pure lookup: never register, reserve, prune or allocate during a contact query.
func existing_id(entity: Node) -> int:
	if not is_instance_valid(entity): return 0
	var id := int(_ids.get(entity.get_instance_id(),0))
	return id if id > 0 and resolve(id) == entity else 0
