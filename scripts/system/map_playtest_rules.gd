extends RefCounted
## Optional author-selected trial override. No match entities, arbitrary rules or saved game state.
const Modes=preload("res://scripts/system/mode_rules.gd")
static func valid(value:Variant)->bool:
 if value==null:return true
 if not value is Dictionary or value.size()!=2 or not value.has("mode") or not value.has("profile"):return false
 if not (value.mode is int or value.mode is float) or (value.mode!=Modes.Mode.SANDBOX and value.mode!=Modes.Mode.INVASION) or not Modes.valid_profile(value.profile):return false
 return value.mode!=Modes.Mode.SANDBOX or value.profile==Modes.PROFILE_STANDARD
static func canonical(value:Variant)->Variant:
 if value==null or not valid(value):return null
 return {"mode":int(value.mode),"profile":str(value.profile)}
