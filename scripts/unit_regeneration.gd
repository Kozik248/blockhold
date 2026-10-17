extends RefCounted
## Optional game-time healing; no wall clock or catch-up loop.
static func _number(value: Variant, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 0 and value <= maximum
static func valid_profile(value: Variant) -> bool:
	return value is Dictionary and value.size() == 3 and value.get("version") is int and value.version == 1 \
		and _number(value.get("rate"),1000.0) and _number(value.get("delay"),3600.0)
static func valid_state(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 5: return false
	var profile := {"version":value.get("version"),"rate":value.get("rate"),"delay":value.get("delay")}
	return valid_profile(profile) and _number(value.get("tick_age"),1.0) and value.tick_age < 1.0 \
		and _number(value.get("damage_age"),float(value.delay)+2.0)
static func create(rate: float = 0.0, delay: float = 0.0) -> Dictionary:
	return {"version":1,"rate":rate,"delay":delay,"tick_age":0.0,"damage_age":0.0}
static func advance(state: Dictionary, delta: float) -> float:
	if state.rate <= 0.0 or not is_finite(delta) or delta <= 0.0: return 0.0
	state.damage_age = minf(float(state.delay)+2.0,float(state.damage_age)+delta)
	state.tick_age += delta
	if state.tick_age < 1.0: return 0.0
	state.tick_age = 0.0
	return float(state.rate) if state.damage_age > state.delay else 0.0
