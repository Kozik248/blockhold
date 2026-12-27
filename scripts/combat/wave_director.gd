extends RefCounted
## Deterministyczna maszyna faz, bez zegara ściennego i bez Node w zapisie.
const Rules = preload("res://scripts/system/mode_rules.gd")
enum Phase { PREPARATION, SPAWNING, CLEARING, INTERMISSION, VICTORY, DEFEAT }
var rule_profile:String=Rules.PROFILE_STANDARD
var format_version:int=1
var _profile:Dictionary={}
func _rules() -> Dictionary:
	if _profile.is_empty():_profile=Rules.profile_data(rule_profile)
	return _profile

var phase: int = Phase.PREPARATION
var wave_number := 1
var completed_waves := 0
var remaining := 300.0
var issued := 0
var total_spawned := 0
var total_defeated := 0
var active_ids: Array[int] = []

func start(selected_profile:String=Rules.PROFILE_STANDARD) -> void:
	assert(Rules.valid_profile(selected_profile))
	rule_profile=selected_profile
	format_version=1 if rule_profile==Rules.PROFILE_STANDARD else 2
	_profile=Rules.profile_data(rule_profile)
	phase = Phase.PREPARATION
	wave_number = 1
	completed_waves = 0
	remaining = _rules().preparation
	issued = 0
	total_spawned = 0
	total_defeated = 0
	active_ids.clear()

func advance(delta: float, spawn: Callable) -> void:
	if not is_finite(delta) or delta <= 0.0 or phase in [Phase.VICTORY, Phase.DEFEAT]:
		return
	if phase == Phase.CLEARING:
		if active_ids.is_empty():
			completed_waves = wave_number
			phase = Phase.VICTORY if wave_number == _rules().wave_counts.size() else Phase.INTERMISSION
			remaining = 0.0 if phase == Phase.VICTORY else _rules().break_seconds
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining > 0.0:
		return
	if phase in [Phase.PREPARATION, Phase.INTERMISSION]:
		if phase == Phase.INTERMISSION:
			wave_number += 1
			issued = 0
		phase = Phase.SPAWNING
		return # Nie nadrabiamy wielu spawnów po długiej klatce.
	var id: int = spawn.call()
	if id <= 0 or id in active_ids:
		remaining = 1.0
		return
	active_ids.append(id)
	issued += 1
	total_spawned += 1
	if issued == _rules().wave_counts[wave_number - 1]:
		phase = Phase.CLEARING
		remaining = 0.0
	else:
		remaining = _rules().spawn_spacing

func enemy_removed(id: int, defeated: bool) -> void:
	if phase in [Phase.VICTORY, Phase.DEFEAT] or id not in active_ids:
		return
	active_ids.erase(id)
	if defeated:
		total_defeated += 1
	else:
		issued -= 1
		if phase == Phase.CLEARING:
			phase = Phase.SPAWNING
			remaining = 1.0

func defeat() -> void:
	if phase != Phase.VICTORY:
		phase = Phase.DEFEAT

func serialize() -> Dictionary:
	var data:Dictionary={"version":format_version,"phase":phase,"wave_number":wave_number,"completed_waves":completed_waves,"remaining":remaining,"issued":issued,"total_spawned":total_spawned,"total_defeated":total_defeated,"active_ids":active_ids.duplicate()}
	if format_version==2:data.rule_profile=rule_profile
	return data

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("version") is int or data.version not in [1,2] or data.size()!=(10 if data.version==2 else 9):
		return false
	var profile:Variant=data.get("rule_profile") if data.version==2 else Rules.PROFILE_STANDARD
	if not Rules.valid_profile(profile):return false
	var values:Dictionary=Rules.profile_data(profile)
	for key: String in ["version", "phase", "wave_number", "completed_waves", "issued", "total_spawned", "total_defeated"]:
		if not data.get(key) is int:
			return false
	if data.phase < 0 or data.phase > Phase.DEFEAT \
			or data.wave_number < 1 or data.wave_number > values.wave_counts.size():
		return false
	var time: Variant = data.get("remaining")
	var ids: Variant = data.get("active_ids")
	if not (time is float or time is int) or not is_finite(float(time)) or time < 0.0 \
			or time > values.preparation or not ids is Array or ids.size() > Rules.INVASION_LIMIT:
		return false
	var seen := {}
	for id: Variant in ids:
		if not id is int or id <= 0 or id >= 9007199254740991 or seen.has(id):
			return false
		seen[id] = true
	var count: int = values.wave_counts[data.wave_number - 1]
	var previous := 0
	for i in range(data.wave_number - 1):
		previous += values.wave_counts[i]
	if data.issued < ids.size() or data.issued > count \
			or data.total_defeated != previous + data.issued - ids.size() \
			or data.total_spawned < data.total_defeated + ids.size() or data.total_spawned > 1000000:
		return false
	if data.phase == Phase.PREPARATION:
		return data.wave_number == 1 and data.completed_waves == 0 and data.issued == 0 \
			and data.total_spawned == 0 and ids.is_empty()
	if data.phase == Phase.INTERMISSION:
		return data.wave_number < values.wave_counts.size() and data.completed_waves == data.wave_number \
			and data.issued == count and ids.is_empty() and time <= values.break_seconds
	if data.phase == Phase.VICTORY:
		return data.wave_number == values.wave_counts.size() and data.completed_waves == data.wave_number \
			and data.issued == count and ids.is_empty() and time == 0.0
	if data.phase == Phase.DEFEAT:
		return data.completed_waves in [data.wave_number - 1, data.wave_number] \
			and (data.completed_waves != data.wave_number or data.issued == count and ids.is_empty())
	return data.completed_waves == data.wave_number - 1 \
		and (data.phase == Phase.SPAWNING and data.issued < count and time <= values.spawn_spacing \
			or data.phase == Phase.CLEARING and data.issued == count and time == 0.0)

func restore(data: Dictionary) -> void:
	assert(valid(data))
	format_version=data.version
	rule_profile=data.get("rule_profile",Rules.PROFILE_STANDARD)
	_profile=Rules.profile_data(rule_profile)
	phase = data.phase
	wave_number = data.wave_number
	completed_waves = data.completed_waves
	remaining = float(data.remaining)
	issued = data.issued
	total_spawned = data.total_spawned
	total_defeated = data.total_defeated
	active_ids.assign(data.active_ids)

func caption(compact := false) -> String:
	var counts: Array = _rules().wave_counts
	var prefix := "Fala %d/%d" % [wave_number, counts.size()]
	match phase:
		Phase.PREPARATION, Phase.INTERMISSION:
			var upcoming := wave_number + int(phase == Phase.INTERMISSION)
			var seconds := ceili(remaining)
			return "Fala %d/%d za %02d:%02d · liczba wrogów: %d" % [
				upcoming, counts.size(), seconds / 60, seconds % 60, counts[upcoming - 1]]
		Phase.SPAWNING:
			if compact:
				var arrival := "teraz" if remaining <= 0.0 else "za %d s" % ceili(remaining)
				return "%s · %d/%d · następny %s" % [prefix, issued, counts[wave_number - 1], arrival]
			var incoming := "%s · Wprowadzeni wrogowie: %d/%d" % [prefix, issued, counts[wave_number - 1]]
			if remaining <= 0.0:
				return "%s · Wrogowie nadchodzą" % incoming
			return "%s · Następny za %d s" % [incoming, ceili(remaining)]
		Phase.CLEARING: return "%s · pozostało wrogów: %d" % [prefix, active_ids.size()]
		Phase.VICTORY: return "Wszystkie fale odparte"
		_: return "Kryształ zniszczony"
