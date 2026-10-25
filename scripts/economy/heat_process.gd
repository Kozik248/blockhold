extends RefCounted
## Value-only persistent fuel accounting. Caller consumes the selected real fuel
## atomically before committing begin_burn's returned state. No world mutation,
## resource creation, worker animation or reference runtime timing is inferred.
const MAX_ID := 9007199254740991
const MAX_UNITS := 64
static func _number(value: Variant) -> bool:
 return (value is float or value is int) and is_finite(float(value))
static func valid_profile(profile: Variant) -> bool:
 if not profile is Dictionary or profile.size() != 3: return false
 for key: String in ["version","units"]:
  if not _number(profile.get(key)) or float(profile[key]) != floorf(float(profile[key])): return false
 return profile.version == 1 and profile.units >= 1 and profile.units <= MAX_UNITS and _number(profile.get("seconds_per_unit")) and profile.seconds_per_unit >= 0.01 and profile.seconds_per_unit <= 300.0
static func create(profile: Dictionary) -> Dictionary:
 if not valid_profile(profile): return {}
 return {"version":1,"units":int(profile.units),"seconds_per_unit":float(profile.seconds_per_unit),"completed_units":0,"burning_fuel_id":0,"burn_elapsed":0.0,"spent_fuel_ids":[]}
static func valid(state: Variant) -> bool:
 if not state is Dictionary or state.size() != 7: return false
 for key: String in ["version","units","completed_units","burning_fuel_id"]:
  if not state.get(key) is int: return false
 if not valid_profile({"version":state.version,"units":state.units,"seconds_per_unit":state.get("seconds_per_unit")}): return false
 if not _number(state.get("burn_elapsed")) or state.burn_elapsed < 0.0 or state.burn_elapsed >= state.seconds_per_unit: return false
 if state.completed_units < 0 or state.completed_units > state.units or state.burning_fuel_id < 0 or state.burning_fuel_id >= MAX_ID: return false
 if not state.get("spent_fuel_ids") is Array or state.spent_fuel_ids.size() > state.units: return false
 var seen: Dictionary = {}
 for id: Variant in state.spent_fuel_ids:
  if not id is int or id <= 0 or id >= MAX_ID or seen.has(id): return false
  seen[id] = true
 var burning: bool = state.burning_fuel_id != 0
 if state.spent_fuel_ids.size() != state.completed_units+(1 if burning else 0): return false
 if burning:
  if state.completed_units == state.units or state.spent_fuel_ids.back() != state.burning_fuel_id: return false
 elif state.burn_elapsed != 0.0: return false
 return true
static func valid_for_profile(state: Variant,profile: Dictionary) -> bool:
 return valid(state) and valid_profile(profile) and state.units == int(profile.units) and state.seconds_per_unit == float(profile.seconds_per_unit)
static func begin_burn(state: Dictionary,fuel_id: Variant) -> Dictionary:
 if not fuel_id is int: return {}
 if not valid(state) or state.burning_fuel_id != 0 or state.completed_units == state.units or fuel_id <= 0 or fuel_id >= MAX_ID or fuel_id in state.spent_fuel_ids: return {}
 var result := state.duplicate(true)
 result.spent_fuel_ids.append(fuel_id)
 result.burning_fuel_id = fuel_id
 return result
static func advance(state: Dictionary,delta: float) -> Dictionary:
 if not valid(state) or not is_finite(delta) or delta < 0.0: return {}
 var result := state.duplicate(true)
 if result.burning_fuel_id == 0: return result
 if delta >= result.seconds_per_unit-result.burn_elapsed:
  result.completed_units += 1
  result.burning_fuel_id = 0
  result.burn_elapsed = 0.0
 else: result.burn_elapsed += delta
 # Deliberately never start another fuel unit from leftover delta: every fuel
 # removal must pass through the world's current owner/receipt checks again.
 return result
static func remaining_fuel(state: Dictionary) -> int:
 return state.units-state.spent_fuel_ids.size() if valid(state) else -1
static func finished(state: Dictionary) -> bool:
 return valid(state) and state.completed_units == state.units
static func disjoint_from(state: Dictionary,live_ids: Array) -> bool:
 if not valid(state): return false
 for id: Variant in live_ids:
  if id in state.spent_fuel_ids: return false
 return true
