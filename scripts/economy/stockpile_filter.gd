extends RefCounted
const Economy = preload("res://scripts/economy/economy_catalog.gd")
static func create(cell: Vector3i, target_id: int, material_key: String, max_count: int) -> Dictionary:
	return {"version": 1, "cell": cell, "target_id": target_id, "material_key": material_key, "max_count": max_count}
static func valid(record: Variant) -> bool:
	return record is Dictionary and record.size() == 5 and record.get("version") is int and record.version == 1 \
		and record.get("cell") is Vector3i and record.get("target_id") is int and record.target_id > 0 \
		and record.target_id < 9007199254740991 and record.get("material_key") is String \
		and (record.material_key.is_empty() or not Economy.resource(record.material_key).is_empty()) \
		and record.get("max_count") is int and record.max_count >= 1 and record.max_count <= 4
