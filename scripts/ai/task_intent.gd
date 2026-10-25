extends RefCounted
## Trwała intencja, bez właściciela, rezerwacji, WeakRef i InstanceId.
## Numery kind odpowiadają istniejącemu TaskManager.TaskType.
const KINDS := [0, 3, 4, 5, 7, 8]
const MAX_ID := 9007199254740991
const MAX_PENDING := 4096

static func valid(record: Variant) -> bool:
	if not record is Dictionary or not record.get("version") is int: return false
	if not record is Dictionary:
		return false
	var recipe_version: bool = record.get("version") in [2,3,4,5]
	if record.size() != (13 if record.get("version") == 5 else (12 if record.get("version") in [3,4] else (11 if recipe_version else 10))):
		return false
	if recipe_version and (record.get("kind") not in [4,5] or not record.get("recipe_key") is String \
			or record.recipe_key.is_empty() or record.recipe_key.length() > 64):
		return false
	for key: String in ["version", "id", "kind", "target_id", "material", "quantity", "priority"]:
		if not record.get(key) is int:
			return false
	if record.get("version") == 3 and (not record.get("work_units") is int or record.work_units < 0 or record.work_units > 10000 or record.get("work_seconds") != 0.0): return false
	if record.get("version") in [4,5] and (not preload("res://scripts/economy/heat_process.gd").valid(record.get("heat_state")) or record.get("work_seconds") != 0.0): return false
	if record.get("version") == 5 and not preload("res://scripts/economy/heat_dependency.gd").valid(record.get("heat_dependency")):return false
	var progress: Variant = record.get("work_seconds")
	return record.version in [1,2,3,4,5] and record.id > 0 and record.id < MAX_ID \
		and record.kind in KINDS and record.target_id >= 0 and record.target_id < MAX_ID \
		and (record.kind == 0 or record.target_id > 0) \
		and record.get("cell") is Vector3i and record.material >= 0 and record.material <= 255 \
		and record.quantity == 1 and record.priority >= -10 and record.priority <= 10 \
		and record.get("active") is bool and (progress is float or progress is int) \
		and is_finite(float(progress)) and progress >= 0.0 and progress <= 300.0

static func snapshot(task: Dictionary) -> Dictionary:
	var result := {"version": 1, "id": task.intent_id, "kind": int(task.type),
		"target_id": task.intent_target_id, "cell": task.target_cell,
		"material": task.intent_material, "quantity": 1,
		"active": task.get("intent_active", true), "priority": task.get("intent_priority", 0),
		"work_seconds": float(task.get("work_seconds", 0.0))}
	if not str(task.get("recipe_key", "")).is_empty():
		result.version = 2
		result.recipe_key = task.recipe_key
	if task.has("work_units"):
		result.version = 3
		result.work_units = int(task.work_units)
		result.work_seconds = 0.0
	if task.has("heat_state"):
		result.version = 4
		result.heat_state = task.heat_state.duplicate(true)
		result.work_seconds = 0.0
	if task.has("heat_dependency"):
		result.version = 5
		result.heat_dependency = task.heat_dependency.duplicate(true)
	return result
