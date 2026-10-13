extends RefCounted
## Deterministyczna maszyna faz, bez zegara ściennego i bez Node w zapisie.
const Rules = preload("res://scripts/mode_rules.gd")
enum Phase { PREPARATION, SPAWNING, CLEARING, INTERMISSION, VICTORY, DEFEAT }
var phase: int = Phase.PREPARATION
var wave_number := 1
var completed_waves := 0
var remaining := 300.0
var issued := 0
var total_spawned := 0
var total_defeated := 0
var active_ids: Array[int] = []

func start() -> void:
	phase = Phase.PREPARATION
	wave_number = 1
	completed_waves = 0
	remaining = Rules.INVASION_PREPARATION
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
			phase = Phase.VICTORY if wave_number == Rules.WAVE_COUNTS.size() else Phase.INTERMISSION
			remaining = 0.0 if phase == Phase.VICTORY else Rules.INVASION_BREAK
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
	if issued == Rules.WAVE_COUNTS[wave_number - 1]:
		phase = Phase.CLEARING
		remaining = 0.0
	else:
		remaining = Rules.INVASION_SPAWN_SPACING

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
	return {"version": 1, "phase": phase, "wave_number": wave_number,
		"completed_waves": completed_waves, "remaining": remaining,
		"issued": issued, "total_spawned": total_spawned,
		"total_defeated": total_defeated, "active_ids": active_ids.duplicate()}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 9:
		return false
	for key: String in ["version", "phase", "wave_number", "completed_waves", "issued", "total_spawned", "total_defeated"]:
		if not data.get(key) is int:
			return false
	if data.version != 1 or data.phase < 0 or data.phase > Phase.DEFEAT \
			or data.wave_number < 1 or data.wave_number > Rules.WAVE_COUNTS.size():
		return false
	var time: Variant = data.get("remaining")
	var ids: Variant = data.get("active_ids")
	if not (time is float or time is int) or not is_finite(float(time)) or time < 0.0 \
			or time > Rules.INVASION_PREPARATION or not ids is Array or ids.size() > Rules.INVASION_LIMIT:
		return false
	var seen := {}
	for id: Variant in ids:
		if not id is int or id <= 0 or id >= 9007199254740991 or seen.has(id):
			return false
		seen[id] = true
	var count: int = Rules.WAVE_COUNTS[data.wave_number - 1]
	var previous := 0
	for i in range(data.wave_number - 1):
		previous += Rules.WAVE_COUNTS[i]
	if data.issued < ids.size() or data.issued > count \
			or data.total_defeated != previous + data.issued - ids.size() \
			or data.total_spawned < data.total_defeated + ids.size() or data.total_spawned > 1000000:
		return false
	if data.phase == Phase.PREPARATION:
		return data.wave_number == 1 and data.completed_waves == 0 and data.issued == 0 \
			and data.total_spawned == 0 and ids.is_empty()
	if data.phase == Phase.INTERMISSION:
		return data.wave_number < Rules.WAVE_COUNTS.size() and data.completed_waves == data.wave_number \
			and data.issued == count and ids.is_empty() and time <= Rules.INVASION_BREAK
	if data.phase == Phase.VICTORY:
		return data.wave_number == Rules.WAVE_COUNTS.size() and data.completed_waves == data.wave_number \
			and data.issued == count and ids.is_empty() and time == 0.0
	if data.phase == Phase.DEFEAT:
		return data.completed_waves in [data.wave_number - 1, data.wave_number] \
			and (data.completed_waves != data.wave_number or data.issued == count and ids.is_empty())
	return data.completed_waves == data.wave_number - 1 \
		and (data.phase == Phase.SPAWNING and data.issued < count and time <= Rules.INVASION_SPAWN_SPACING \
			or data.phase == Phase.CLEARING and data.issued == count and time == 0.0)

func restore(data: Dictionary) -> void:
	assert(valid(data))
	phase = data.phase
	wave_number = data.wave_number
	completed_waves = data.completed_waves
	remaining = float(data.remaining)
	issued = data.issued
	total_spawned = data.total_spawned
	total_defeated = data.total_defeated
	active_ids.assign(data.active_ids)

func caption() -> String:
	var prefix := "Fala %d/%d" % [wave_number, Rules.WAVE_COUNTS.size()]
	match phase:
		Phase.PREPARATION: return "Przygotowanie: %d s" % ceili(remaining)
		Phase.SPAWNING: return "%s · najazd %d/%d · następny za %d s" % [prefix, issued, Rules.WAVE_COUNTS[wave_number - 1], ceili(remaining)]
		Phase.CLEARING: return "%s · pozostało wrogów: %d" % [prefix, active_ids.size()]
		Phase.INTERMISSION: return "%s ukończona · przerwa: %d s" % [prefix, ceili(remaining)]
		Phase.VICTORY: return "Wszystkie fale odparte"
		_: return "Kryształ zniszczony"
