extends RefCounted
## Only the resistance calculation stage; defaults preserve current prototype damage.
enum Kind { MELEE, PIERCING, EXPLOSIVE, SUICIDE, MAGIC, SIEGE, ABSOLUTE }
const FIELDS := {Kind.MELEE:"melee",Kind.PIERCING:"piercing",Kind.EXPLOSIVE:"explosive",Kind.MAGIC:"magic",Kind.SIEGE:"siege"}
static func create() -> Dictionary: return {"version":1,"resistances":{}}
static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 2 or not value.get("version") is int or value.version != 1 or not value.get("resistances") is Dictionary or value.resistances.size() > FIELDS.size(): return false
	for key: Variant in value.resistances:
		var resistance: Variant = value.resistances[key]
		if not key is String or not key in FIELDS.values() or not (resistance is int or resistance is float) or not is_finite(float(resistance)) or resistance < 0.0 or resistance > 1.0: return false
	return true
static func valid_kind(kind: int) -> bool: return kind >= Kind.MELEE and kind <= Kind.ABSOLUTE
static func apply(amount: float, kind: int, profile: Dictionary) -> float:
	if not is_finite(amount) or amount <= 0.0 or not valid_kind(kind): return 0.0
	var field: String = FIELDS.get(kind,"")
	var resistance: float = profile.resistances.get(field,0.0)
	return amount*(1.0-resistance)
