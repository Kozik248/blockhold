extends SceneTree
const R = preload("res://scripts/combat/unit_regeneration.gd")
var checks := 0
var failures := 0
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _initialize() -> void:
	_check(R.valid_profile({"version":1,"rate":0.125,"delay":2.0}) and R.valid_state(R.create(0.125,2.0)),"finite fractional profile and initial clocks validate")
	var state := R.create(0.125,2.0)
	_check(R.advance(state,0.5) == 0.0 and state.tick_age == 0.5,"partial tick carries progress")
	_check(R.advance(state,0.5) == 0.0 and state.tick_age == 0.0,"delayed eligibility check still resets tick")
	_check(R.advance(state,1.0) == 0.0 and state.damage_age == 2.0,"strict delay equality does not heal")
	_check(R.advance(state,1.0) == 0.125,"first subsequent check heals exact fractional rate")
	_check(R.advance(state,60.0) == 0.125 and state.tick_age == 0.0 and state.damage_age == 4.0,"long delta requests one heal without catch-up and caps inert age")
	var before := state.duplicate(true)
	for delta: float in [0.0,-1.0,NAN,INF,-INF]:
		_check(R.advance(state,delta) == 0.0 and state == before,"invalid delta cannot mutate clocks "+str(delta))
	for index in range(15):
		var bad := R.create(0.125,2.0)
		match index:
			0: bad.version = true
			1: bad.version = 2
			2: bad.rate = NAN
			3: bad.rate = -1.0
			4: bad.rate = 1000.1
			5: bad.delay = INF
			6: bad.delay = true
			7: bad.delay = -1
			8: bad.delay = 3601
			9: bad.tick_age = 1.0
			10: bad.tick_age = -0.1
			11: bad.damage_age = 4.001
			12: bad.damage_age = true
			13: bad.extra = 1
			14: bad.erase("damage_age")
		_check(not R.valid_state(bad),"malformed saved regeneration rejects %d"%index)
	print("%s: unit regeneration (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
