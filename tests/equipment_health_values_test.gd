extends SceneTree
const Health = preload("res://scripts/combat/unit_health_values.gd")
var checks := 0
var failures := 0
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _initialize() -> void:
	_check(Health.changed_maximum(95.25,100.0,450.0) == 445.25,"adding protection preserves exact fractional missing HP")
	_check(Health.changed_maximum(445.25,450.0,100.0) == 95.25,"removing protection preserves missing HP")
	_check(Health.changed_maximum(45.0,450.0,100.0) == 1.0,"large missing HP clamps living removal to one")
	_check(Health.changed_maximum(0.125,450.0,450.0) == 0.125,"unchanged maximum never heals sub-one positive HP")
	_check(Health.changed_maximum(0.0,450.0,100.0) == 0.0,"dead HP is not resurrected")
	for invalid: float in [NAN,INF,-INF,0.0,-1.0,0.5]:
		_check(Health.changed_maximum(50.0,100.0,invalid) == 50.0,"invalid new maximum does nothing "+str(invalid))
		_check(Health.changed_maximum(50.0,invalid,100.0) == 50.0,"invalid old maximum does nothing "+str(invalid))
	_check(Health.changed_maximum(101.0,100.0,450.0) == 101.0,"already invalid current HP cannot be normalized into a new bonus")
	print("%s: equipment health values (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
