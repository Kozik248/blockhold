extends RefCounted
enum Mode { MANUAL, CONTINUOUS, TARGET }
const MAX_TARGET := 100

static func create(cell: Vector3i, target_id: int, mode: int, limit: int, active: bool = true, recipe_key: String = "") -> Dictionary:
	var result := {"version": 1, "cell": cell, "target_id": target_id, "mode": mode,
		"limit": limit, "active": active, "work_seconds": 0.0}
	if not recipe_key.is_empty():
		result.version = 2
		result.recipe_key = recipe_key
	return result

static func valid(record: Variant) -> bool:
	if not record is Dictionary or not record.get("version") is int: return false
	if not record is Dictionary: return false
	var keyed: bool = record.get("version") in [2,3,4]
	if keyed and (not record.get("recipe_key") is String or record.recipe_key.is_empty() or record.recipe_key.length() > 64): return false
	if record.get("version") == 3 and (not record.get("work_units") is int or record.work_units < 0 or record.work_units > 10000 or record.get("work_seconds") != 0.0): return false
	if record.get("version") == 4 and (not preload("res://scripts/economy/heat_process.gd").valid(record.get("heat_state")) or record.get("work_seconds") != 0.0): return false
	return record.size() == (9 if record.get("version") in [3,4] else (8 if keyed else 7)) and record.get("version") is int and record.version in [1,2,3,4] \
		and record.get("cell") is Vector3i and record.get("target_id") is int and record.target_id > 0 \
		and record.target_id < 9007199254740991 and record.get("mode") is int \
		and record.mode in [Mode.CONTINUOUS, Mode.TARGET] and record.get("limit") is int \
		and record.limit >= 1 and record.limit <= MAX_TARGET and record.get("active") is bool \
		and (record.get("work_seconds") is float or record.get("work_seconds") is int) \
		and is_finite(float(record.work_seconds)) and record.work_seconds >= 0.0 and record.work_seconds <= 300.0
