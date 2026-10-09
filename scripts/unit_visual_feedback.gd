class_name UnitVisualFeedback
extends Node
signal work_stroke
## Animuje wyłącznie bezpośrednie MeshInstance3D jednostki. Stopy logiczne,
## current_cell, graf oraz CollisionShape3D nie uczestniczą w animacji.

var bob_height := 0.065
var steps_per_second := 2.4
var work_angle_degrees := 12.0
var work_cycle_seconds := 0.5
var _unit: Node3D
var _parts: Dictionary = {} # Mesh -> niezmienny transform spoczynkowy.
var _phase := 0.0
var _bob := 0.0
var _lean := 0.0
var _working := false
var _work_tween: Tween
var _hit_tween: Tween
var _hit_material: StandardMaterial3D
var _hit_color := Color.WHITE
const PIVOT := Vector3(0, 0.85, 0)


func configure(unit: Node3D) -> void:
	_unit = unit
	_capture_parts()


func _capture_parts() -> void:
	if not is_instance_valid(_unit):
		return
	# Obejmuje również miecz, tarczę i model niesionego surowca utworzone
	# później. Zachowujemy ich dotychczasowe ścieżki węzłów.
	for child in _unit.get_children():
		if child is MeshInstance3D and not _parts.has(child):
			_parts[child] = child.transform


func update_motion(moving: bool, delta: float) -> void:
	if moving and not _working and delta > 0.0:
		_phase = fmod(_phase + delta * TAU * steps_per_second, TAU)
		_bob = bob_height * (0.5 + 0.5 * sin(_phase - PI * 0.5))
	else:
		_phase = 0.0
		_bob = 0.0 # Zerujemy OFFSET, a nie bazowe Y kapsułki (0.85 m).
	_apply_pose()


func set_part_scale(part: MeshInstance3D, value: Vector3) -> void:
	_capture_parts()
	if _parts.has(part):
		var rest: Transform3D = _parts[part]
		rest.basis = rest.basis.orthonormalized().scaled(value)
		_parts[part] = rest
		_apply_pose()


func set_working(working: bool) -> void:
	if working == _working:
		return # Jeden tween na wejście w stan, nie nowy tween w każdym ticku.
	_working = working
	if _work_tween != null:
		_work_tween.kill()
		_work_tween = null
	_lean = 0.0
	_bob = 0.0
	_phase = 0.0
	_apply_pose()
	if working:
		_work_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_loops()
		_work_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var half_cycle := maxf(0.05, work_cycle_seconds * 0.5)
		_work_tween.tween_method(_set_lean, 0.0, deg_to_rad(work_angle_degrees), half_cycle)
		_work_tween.tween_callback(_emit_work_stroke)
		_work_tween.tween_method(_set_lean, deg_to_rad(work_angle_degrees), 0.0, half_cycle)


func _emit_work_stroke() -> void:
	if _working:
		work_stroke.emit() # Dokładnie przy maksymalnym pochyleniu narzędzia.


func _set_lean(angle: float) -> void:
	_lean = angle
	_apply_pose()


func _apply_pose() -> void:
	_capture_parts()
	var tilt := Basis(Vector3.RIGHT, _lean)
	for part in _parts.keys():
		if not is_instance_valid(part):
			_parts.erase(part)
			continue
		var rest: Transform3D = _parts[part]
		part.transform = Transform3D(tilt * rest.basis,
			PIVOT + tilt * (rest.origin - PIVOT) + Vector3.UP * _bob)


func flash_hit() -> void:
	_clear_hit()
	var mesh := _unit.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return
	var source := mesh.get_active_material(0) as StandardMaterial3D
	if source == null:
		return
	# Materiał lokalny: trafienie jednego wroga nie barwi pozostałych.
	_hit_material = source.duplicate() as StandardMaterial3D
	mesh.material_override = _hit_material
	_hit_color = _hit_material.albedo_color
	_hit_material.albedo_color = Color(1.0, 0.3, 0.3)
	_hit_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_hit_tween.tween_property(_hit_material, "albedo_color", _hit_color, 0.18)


func _clear_hit() -> void:
	if _hit_tween != null:
		_hit_tween.kill()
		_hit_tween = null
	if _hit_material != null:
		_hit_material.albedo_color = _hit_color
		_hit_material = null


func reset_pose() -> void:
	set_working(false)
	_bob = 0.0
	_phase = 0.0
	_lean = 0.0
	_clear_hit()
	_apply_pose()


func _exit_tree() -> void:
	reset_pose() # Zatrzymuje pętlę również przy usunięciu jednostki lub sceny.

