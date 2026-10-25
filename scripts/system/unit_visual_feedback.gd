class_name UnitVisualFeedback
extends Node
signal work_stroke
signal attack_contact
var _attack_progress := -1.0
var _hurt := 0.0
var _equip_amount := 0.0
var _equip_tween: Tween
var equipment_effects_started := 0
var _panic := false
const HumanoidRig = preload("res://scripts/system/humanoid_visual_rig.gd")
var _health_indicator: MeshInstance3D
var _rig: Node3D
var _last_position := Vector3.ZERO
var _facing := 0.0
## Animuje skinned rig oraz bezpośrednie MeshInstance3D jednostki. Stopy logiczne,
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
var _external_work := false
var _work_tween: Tween
var _hit_tween: Tween
var _hit_material: StandardMaterial3D
var _hit_color := Color.WHITE
var _original_override: Material
const PIVOT := Vector3(0, 0.85, 0)


func configure(unit: Node3D, enemy_model := false) -> void:
	_unit = unit
	_last_position = unit.global_position
	var body := unit.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if body != null:
		_rig = HumanoidRig.new()
		_rig.configure(body,enemy_model)
	_health_indicator = preload("res://scripts/ui/unit_health_indicator.gd").new()
	unit.add_child(_health_indicator)
	_health_indicator.configure(enemy_model)
	if unit.has_signal("health_changed"): unit.connect("health_changed",_health_indicator.update_health)
	_health_indicator.reset(float(unit.get("health")),float(unit.get("max_health")),unit.get("is_selected") == true)
	_capture_parts()


func _capture_parts() -> void:
	if not is_instance_valid(_unit):
		return
	# Obejmuje również miecz, tarczę i model niesionego surowca utworzone
	# później. Zachowujemy ich dotychczasowe ścieżki węzłów.
	for child in _unit.get_children():
		if child is MeshInstance3D and child != _health_indicator and not _parts.has(child):
			_parts[child] = child.transform


## Called once per simulation tick; only a currently validated contact can arm a pose.
func begin_tick() -> void:
	_attack_progress = -1.0

func set_combat(target_position: Vector3, progress: float) -> void:
	if not target_position.is_finite() or not is_finite(progress): return
	_attack_progress = clampf(progress,0.0,1.0)
	var direction: Vector3 = _unit.global_basis.inverse() * (target_position - _unit.global_position)
	if Vector2(direction.x,direction.z).length_squared() > 0.000001:
		_facing = atan2(direction.x,direction.z)

func confirm_attack_contact() -> void:
	# Notification and contact pose only: damage and its clock belong to the AI.
	_attack_progress = 1.0
	attack_contact.emit()

func set_panicking(value: bool) -> void:
	_panic = value

func update_motion(moving: bool, delta: float) -> void:
	if is_instance_valid(_unit):
		var displacement: Vector3 = _unit.global_basis.inverse() * (_unit.global_position - _last_position)
		if moving and Vector2(displacement.x,displacement.z).length_squared() > 0.000001:
			_facing = atan2(displacement.x,displacement.z)
		_last_position = _unit.global_position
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


func set_working(working: bool, external: bool = false) -> void:
	if working == _working and external == _external_work:
		return # Jeden tween na wejście w stan, nie nowy tween w każdym ticku.
	_working = working
	_external_work = external
	if _work_tween != null:
		_work_tween.kill()
		_work_tween = null
	_lean = 0.0
	_bob = 0.0
	_phase = 0.0
	_apply_pose()
	if working and not external:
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
	if is_instance_valid(_rig):
		var carrying: bool = _unit.get("carried_material") != null and int(_unit.get("carried_material")) > 0
		var stroke := clampf(_lean / maxf(0.001,deg_to_rad(work_angle_degrees)),0.0,1.0)
		_rig.pose(_phase,_working,stroke,carrying,_unit.get("role") is int and WorkerRole.is_military(_unit.get("role")),_attack_progress,_panic,_hurt,_equip_amount)

	var tilt := Basis(Vector3.UP,_facing) * Basis(Vector3.RIGHT, _lean)
	for part in _parts.keys():
		if not is_instance_valid(part):
			_parts.erase(part)
			continue
		var rest: Transform3D = _parts[part]
		var posed := rest
		# Keep public equipment paths; visual transforms follow the owning arm.
		if is_instance_valid(_rig) and part.name in [&"Sword",&"Shield",&"WornHead"]:
			var bone := 3 if part.name == &"Sword" else (1 if part.name == &"WornHead" else 2)
			var pivot: Vector3 = PIVOT + _rig.RESTS[bone]
			var arm := Basis(_rig.skeleton.get_bone_pose_rotation(bone))
			posed = Transform3D(arm * rest.basis,pivot + arm * (rest.origin-pivot))
		part.transform = Transform3D(tilt * posed.basis,
			PIVOT + tilt * (posed.origin - PIVOT) + Vector3.UP * _bob)

func update_health(current: float, maximum: float, recent := false) -> void:
	if is_instance_valid(_health_indicator): _health_indicator.update_health(current,maximum,recent)

func set_health_selected(selected: bool) -> void:
	if is_instance_valid(_health_indicator): _health_indicator.set_selected(selected)

func play_equipping() -> void:
	if not is_instance_valid(_unit) or not (_unit.get("role") is int and WorkerRole.is_military(_unit.get("role"))) or not _unit.is_alive(): return
	if _equip_tween != null: _equip_tween.kill()
	equipment_effects_started += 1
	_equip_amount = 0.0
	_equip_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_equip_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_equip_tween.tween_method(_set_equip_amount,0.0,1.0,0.12)
	_equip_tween.tween_method(_set_equip_amount,1.0,0.0,0.18)
	_equip_tween.finished.connect(_finish_equipping)

func _set_equip_amount(amount: float) -> void:
	_equip_amount = amount
	_apply_pose()

func _finish_equipping() -> void:
	_equip_tween = null

func refresh_rig_palette() -> void:
	if is_instance_valid(_rig): _rig.set_knight(_unit.get("role") is int and WorkerRole.is_military(_unit.get("role")))


func flash_hit() -> void:
	_clear_hit()
	var mesh := _unit.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return
	var source := mesh.get_active_material(0) as StandardMaterial3D
	if source == null:
		return
	# Materiał lokalny: trafienie jednego wroga nie barwi pozostałych.
	_original_override = mesh.material_override
	_hit_material = source.duplicate() as StandardMaterial3D
	mesh.material_override = _hit_material
	_hit_color = _hit_material.albedo_color
	_hit_material.albedo_color = Color(1.0, 0.3, 0.3)
	_hit_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_hurt = 1.0
	_apply_pose()
	_hit_tween.tween_method(_set_hurt,1.0,0.0,0.18)
	_hit_tween.parallel().tween_property(_hit_material, "albedo_color", _hit_color, 0.18)
	_hit_tween.finished.connect(_restore_hit_material)


func _set_hurt(value: float) -> void:
	_hurt = value
	_apply_pose()

func _clear_hit() -> void:
	_hurt = 0.0
	if _hit_tween != null:
		_hit_tween.kill()
		_hit_tween = null
	_restore_hit_material()

func _restore_hit_material() -> void:
	if _hit_material == null: return
	_hit_material.albedo_color = _hit_color
	var mesh := _unit.get_node_or_null("MeshInstance3D") as MeshInstance3D if is_instance_valid(_unit) else null
	# A class change during the flash owns its newer material.
	if mesh != null and mesh.material_override == _hit_material: mesh.material_override = _original_override
	_hit_material = null
	_original_override = null
	_hit_tween = null


func reset_pose() -> void:
	if _equip_tween != null: _equip_tween.kill()
	_equip_tween = null
	_equip_amount = 0.0
	if is_instance_valid(_health_indicator) and is_instance_valid(_unit):
		_health_indicator.reset(float(_unit.get("health")),float(_unit.get("max_health")),_unit.get("is_selected") == true)
	_attack_progress = -1.0
	_panic = false
	_hurt = 0.0
	_facing = 0.0
	if is_instance_valid(_unit): _last_position = _unit.global_position
	if is_instance_valid(_rig): _rig.reset_pose()
	set_working(false)
	_bob = 0.0
	_phase = 0.0
	_lean = 0.0
	_clear_hit()
	_apply_pose()


func _exit_tree() -> void:
	reset_pose() # Zatrzymuje pętlę również przy usunięciu jednostki lub sceny.


func pose_work_cycle(phase: float) -> void:
	if not _working or not _external_work: return
	_lean = deg_to_rad(work_angle_degrees)*(0.5-0.5*cos(phase*TAU))
	_apply_pose()

func report_work_contact() -> void:
	if _working and _external_work: work_stroke.emit()
