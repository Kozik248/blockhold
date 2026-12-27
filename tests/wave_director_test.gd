extends SceneTree
const Director = preload("res://scripts/combat/wave_director.gd")
var checks := 0
var failures := 0
var next_id := 10
var blocked := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _spawn() -> int:
	if blocked:
		return 0
	next_id += 1
	return next_id

func _run() -> void:
	var director := Director.new()
	director.start()
	_check(director.phase == Director.Phase.PREPARATION and director.wave_number == 1, "first wave begins in preparation")
	_check(Director.valid(director.serialize()), "fresh wave checkpoint validates")
	_check(director.caption() == "Fala 1/3 za 05:00 · liczba wrogów: 2", "preparation shows the first standard wave size and countdown")
	var training := Director.new()
	training.start("training.v1")
	_check(training.caption() == "Fala 1/3 za 15:00 · liczba wrogów: 1", "training forecast uses its own timings and counts")
	director.advance(299.0, _spawn)
	_check(director.active_ids.is_empty(), "preparation does not create attackers early")
	director.advance(1.0, _spawn)
	_check(director.phase == Director.Phase.SPAWNING and director.active_ids.is_empty(), "preparation transitions without a burst")
	_check(director.caption(true).ends_with("następny teraz"), "compact arrival avoids a zero timer")
	_check(director.caption().ends_with("Wrogowie nadchodzą"), "immediate spawn uses an arrival message instead of a zero countdown")
	blocked = true
	director.advance(1.0, _spawn)
	_check(director.issued == 0 and director.active_ids.is_empty(), "blocked entrance does not consume a wave member")
	blocked = false
	director.advance(1.0, _spawn)
	_check(director.issued == 1 and director.active_ids.size() == 1, "available entrance creates exactly one tracked member")
	_check(director.caption().contains("Wprowadzeni wrogowie: 1/2") and director.caption().contains("Następny za"), "spawning caption distinguishes wave progress from the next arrival")
	var saved := director.serialize()
	var restored := Director.new()
	restored.restore(saved)
	_check(restored.serialize() == saved, "mid-spawn checkpoint preserves exact clocks and IDs")
	director.advance(100.0, _spawn)
	_check(director.phase == Director.Phase.CLEARING and director.active_ids.size() == 2, "long frame never creates multiple attackers")
	var first: int = director.active_ids[0]
	director.enemy_removed(first, true)
	director.enemy_removed(first, true)
	director.advance(100.0, _spawn)
	_check(director.phase == Director.Phase.CLEARING and director.total_defeated == 1, "duplicate death does not count twice; survivor prevents wave completion")
	var second: int = director.active_ids[0]
	director.enemy_removed(second, false)
	_check(director.phase == Director.Phase.SPAWNING and director.total_defeated == 1, "developer despawn requests replacement instead of granting victory")
	director.advance(1.0, _spawn)
	_check(director.active_ids.size() == 1 and director.total_spawned == 3, "despawned member is replaced without losing the wave budget")
	director.enemy_removed(director.active_ids[0], true)
	director.advance(0.1, _spawn)
	_check(director.phase == Director.Phase.INTERMISSION and director.completed_waves == 1, "cleared wave enters a break")
	var pause_snapshot := director.serialize()
	_check(Director.valid(pause_snapshot), "intermission checkpoint validates")
	_check(director.caption() == "Fala 2/3 za 01:00 · liczba wrogów: 4", "intermission forecasts the upcoming wave rather than the cleared wave")
	var restored_break := Director.new()
	restored_break.restore(pause_snapshot)
	_check(restored_break.caption() == director.caption(), "restoring intermission preserves the forecast")
	director.advance(60.0, _spawn)
	_check(director.wave_number == 2 and director.phase == Director.Phase.SPAWNING, "break opens the next wave")
	while director.phase != Director.Phase.VICTORY:
		director.advance(300.0, _spawn)
		for id: int in director.active_ids.duplicate():
			director.enemy_removed(id, true)
	_check(director.completed_waves == 3 and director.total_defeated == 12, "three finite waves end with victory")
	var victory := director.serialize()
	director.advance(1000.0, _spawn)
	_check(director.serialize() == victory and Director.valid(victory), "finished director freezes clocks and validates")
	for bad: Variant in [null, [], {}, true]:
		_check(not Director.valid(bad), "malformed shape rejects safely")
	for key: String in ["phase", "wave_number", "issued", "completed_waves", "total_spawned", "total_defeated"]:
		var corrupt := saved.duplicate(true)
		corrupt[key] = true
		_check(not Director.valid(corrupt), "typed integer rejects boolean: " + key)
	for bad: Variant in [-1.0, NAN, INF, true]:
		var corrupt := saved.duplicate(true)
		corrupt.remaining = bad
		_check(not Director.valid(corrupt), "invalid countdown rejects")
	var corrupt := saved.duplicate(true)
	corrupt.active_ids.append(corrupt.active_ids[0])
	_check(not Director.valid(corrupt), "duplicate enemy identity rejects")
	corrupt = victory.duplicate(true)
	corrupt.completed_waves = 2
	_check(not Director.valid(corrupt), "incomplete victory rejects")
	restored.defeat()
	var defeat := restored.serialize()
	restored.advance(20.0, _spawn)
	_check(restored.serialize() == defeat and Director.valid(defeat), "defeat freezes an unfinished wave")
	print("%s: wave director (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
