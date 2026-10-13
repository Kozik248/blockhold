class_name Faction
extends RefCounted
## Stable values in saves and commands; roles (civilian/knight) are separate.
enum Id { NEUTRAL = 0, PLAYER = 1, HOSTILE = 2 }

static func is_valid(value: Variant) -> bool:
	return value is int and value >= Id.NEUTRAL and value <= Id.HOSTILE
