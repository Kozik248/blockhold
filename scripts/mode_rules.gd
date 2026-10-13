extends RefCounted
## Parametry autorskie Blockhold. Nie są pomiarami Castle Story.
enum Mode { SANDBOX, INVASION }
const VERSION := 2
const INVASION_INTERVAL := 60.0
const INVASION_LIMIT := 8
const INVASION_PREPARATION := 300.0
const INVASION_BREAK := 60.0
const INVASION_SPAWN_SPACING := 5.0
const WAVE_COUNTS := [2, 4, 6]


static func valid_mode(value: Variant) -> bool:
	return value is int and value in [Mode.SANDBOX, Mode.INVASION]


static func title(mode: int) -> String:
	return "Invasion" if mode == Mode.INVASION else "Sandbox"


static func allows_enemies(mode: int) -> bool:
	return mode == Mode.INVASION
