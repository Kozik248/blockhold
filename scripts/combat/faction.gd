class_name Faction
extends RefCounted
## Stable values in saves and commands; roles (civilian/knight) are separate.
enum Id { NEUTRAL = 0, PLAYER = 1, HOSTILE = 2 }

static func is_valid(value: Variant) -> bool:
	return value is int and value >= Id.NEUTRAL and value <= Id.HOSTILE

## Combat allegiance is separate from player command ownership. Both active
## factions can oppose each other; neutral or missing ownership never attacks.
static func are_hostile(first: Variant, second: Variant) -> bool:
	return is_valid(first) and is_valid(second) and first != Id.NEUTRAL \
		and second != Id.NEUTRAL and first != second