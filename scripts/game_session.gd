extends RefCounted
## Stan normalnej partii; demonstratory pozostają poza sesją.
const Rules = preload("res://scripts/mode_rules.gd")
enum Status { RUNNING, DEFEAT, VICTORY }
var format_version := 2
var active := false
var mode: int = Rules.Mode.SANDBOX
var seed_value := 0
var elapsed_seconds := 0.0
var status: int = Status.RUNNING


func start(selected_mode: int, seed: int) -> void:
	assert(Rules.valid_mode(selected_mode))
	active = true
	format_version = 2
	mode = selected_mode
	seed_value = seed
	elapsed_seconds = 0.0
	status = Status.RUNNING


func advance(delta: float) -> void:
	if active and status == Status.RUNNING and is_finite(delta) and delta > 0.0:
		elapsed_seconds += delta


func defeat() -> void:
	if active and status == Status.RUNNING:
		status = Status.DEFEAT

func victory() -> void:
	if active and status == Status.RUNNING and mode == Rules.Mode.INVASION:
		status = Status.VICTORY

func uses_waves() -> bool:
	return active and format_version == 2 and mode == Rules.Mode.INVASION


func allows_enemies() -> bool:
	return not active or status == Status.RUNNING and Rules.allows_enemies(mode)


func serialize() -> Dictionary:
	return {"version": format_version, "rules_version": format_version, "mode": mode,
		"seed": seed_value, "elapsed_seconds": elapsed_seconds, "status": status}


static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 6:
		return false
	var elapsed: Variant = data.get("elapsed_seconds")
	return data.get("version") is int and data.version in [1, 2] \
		and data.get("rules_version") is int and data.rules_version == data.version \
		and Rules.valid_mode(data.get("mode")) and data.get("seed") is int \
		and data.get("status") is int and data.status in [Status.RUNNING, Status.DEFEAT, Status.VICTORY] \
		and (data.status != Status.VICTORY or data.version == 2 and data.mode == Rules.Mode.INVASION) \
		and (elapsed is float or elapsed is int) and is_finite(float(elapsed)) \
		and elapsed >= 0.0 and elapsed <= 315360000.0


func restore(data: Dictionary) -> void:
	assert(valid(data))
	active = true
	format_version = data.version
	mode = data.mode
	seed_value = data.seed
	elapsed_seconds = float(data.elapsed_seconds)
	status = data.status
