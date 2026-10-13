extends RefCounted
## Trwała intencja jednostki, niezależna od ścieżki i uchwytu przeciwnika.
enum Kind { AUTO, MOVE, STOP, DEFEND, ATTACK, ATTACK_MOVE }
const DEFEND_RADIUS := 6.0

static func create(kind: int = Kind.AUTO, cell := Vector3i.ZERO, target_id: int = 0) -> Dictionary:
	return {"version": 1, "kind": kind, "cell": cell, "target_id": target_id}

static func valid(data: Variant) -> bool:
	return data is Dictionary and data.size() == 4 and data.get("version") is int and data.version == 1 \
		and data.get("kind") is int and data.kind >= Kind.AUTO and data.kind <= Kind.ATTACK_MOVE \
		and data.get("cell") is Vector3i and data.get("target_id") is int \
		and data.target_id >= 0 and data.target_id < 9007199254740991 \
		and (data.kind == Kind.ATTACK and data.target_id > 0 or data.kind != Kind.ATTACK and data.target_id == 0)
