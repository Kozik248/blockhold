extends RefCounted
enum Mode { MANUAL, CONTINUOUS, TARGET }
const MAX_TARGET := 100

static func create(cell: Vector3i, target_id: int, mode: int, limit: int, active: bool = true) -> Dictionary:
	return {"version": 1, "cell": cell, "target_id": target_id, "mode": mode,
		"limit": limit, "active": active, "work_seconds": 0.0}

static func valid(record: Variant) -> bool:
	return record is Dictionary and record.size() == 7 and record.get("version") is int and record.version == 1 \
		and record.get("cell") is Vector3i and record.get("target_id") is int and record.target_id > 0 \
		and record.target_id < 9007199254740991 and record.get("mode") is int \
		and record.mode in [Mode.CONTINUOUS, Mode.TARGET] and record.get("limit") is int \
		and record.limit >= 1 and record.limit <= MAX_TARGET and record.get("active") is bool \
		and (record.get("work_seconds") is float or record.get("work_seconds") is int) \
		and is_finite(float(record.work_seconds)) and record.work_seconds >= 0.0 and record.work_seconds <= 300.0
