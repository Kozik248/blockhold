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


# Optional authored first scenario; existing globals remain the standard profile.
const PROFILE_STANDARD := "standard.v1"
const PROFILE_TRAINING := "training.v1"
static func valid_profile(value:Variant) -> bool:
	return value is String and value in [PROFILE_STANDARD,PROFILE_TRAINING]
static func profile_data(key:String=PROFILE_STANDARD) -> Dictionary:
	if not valid_profile(key):return {}
	if key==PROFILE_TRAINING:
		return {"key":key,"preparation":900.0,"break_seconds":90.0,"wave_counts":[1,2,3],"spawn_spacing":INVASION_SPAWN_SPACING}
	return {"key":key,"preparation":INVASION_PREPARATION,"break_seconds":INVASION_BREAK,"wave_counts":WAVE_COUNTS.duplicate(),"spawn_spacing":INVASION_SPAWN_SPACING}
static func profile_title(key:String) -> String:
	return "Trening" if key==PROFILE_TRAINING else "Standard" if key==PROFILE_STANDARD else "Nieznany profil"
