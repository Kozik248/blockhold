class_name RTSCameraController
extends Node3D
## Dual gimbal: CameraBase (world Y yaw) -> CameraElevation (local X pitch)
## -> Camera3D (positive local Z distance, looking along local -Z).
## Attach to CameraBase. Camera InputMap actions are provided by SettingsManager.

const CameraBindings = preload("res://scripts/system/camera_bindings.gd")
var _camera_keys: Dictionary = CameraBindings.DEFAULTS.duplicate()

@export_group("Movement")
@export var controls_enabled := true:
	set(value):
		controls_enabled = value
		if not value and is_node_ready():
			_end_orbit()
@export_range(0.1, 200.0, 0.1) var pan_speed := 18.0 # World units / second.
@export_range(0.1, 200.0, 0.1) var elevation_speed := 12.0
@export_range(0.1, 50.0, 0.1) var elevation_scroll_step := 4.0

@export_group("Orbit")
@export_range(0.01, 2.0, 0.01) var mouse_sensitivity := 0.2 # Degrees / pixel.
@export_range(-89.0, -1.0, 0.1) var min_pitch_degrees := -85.0
@export_range(-89.0, -1.0, 0.1) var max_pitch_degrees := -10.0
@export var invert_mouse_y := false

@export_group("Zoom")
@export_range(0.1, 1000.0, 0.1) var min_zoom := 4.0
@export_range(0.1, 1000.0, 0.1) var max_zoom := 256.0
@export_range(0.1, 50.0, 0.1) var zoom_step := 3.0

@export_group("Smoothing")
## Exponential response rates, in 1/seconds. Higher = more responsive.
@export_range(0.1, 40.0, 0.1) var pan_smoothing := 10.0
@export_range(0.1, 40.0, 0.1) var elevation_smoothing := 10.0
@export_range(0.1, 40.0, 0.1) var orbit_smoothing := 14.0
@export_range(0.1, 40.0, 0.1) var zoom_smoothing := 12.0

@onready var _elevation: Node3D = $CameraElevation
@onready var _camera: Camera3D = $CameraElevation/Camera3D

var _target_position := Vector3.ZERO
# Continuous angles avoid the +/-PI discontinuity, including multiple turns.
var _yaw := 0.0
var _target_yaw := 0.0
var _target_pitch := 0.0
var _target_zoom := 0.0
var _orbiting := false
var _previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _previous_mouse_position := Vector2.ZERO


func _ready() -> void:
	assert(min_pitch_degrees <= max_pitch_degrees, "Pitch limits are reversed.")
	assert(min_zoom <= max_zoom, "Zoom limits are reversed.")
	# Preserve placement, but isolate the rig from parent rotation and scale.
	var start_transform := global_transform
	top_level = true
	global_transform = start_transform
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_elevation.position = Vector3.ZERO
	_camera.rotation = Vector3.ZERO
	set_view(global_position, rad_to_deg(global_rotation.y),
		rad_to_deg(_elevation.rotation.x), _camera.position.z, true)
	get_window().focus_exited.connect(_end_orbit)
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		_apply_controls(settings.get_settings())
		settings.settings_applied.connect(_apply_controls)


func _apply_controls(values: Dictionary) -> void:
	invert_mouse_y = bool(values.get("camera_invert_y", false))
	_camera_keys = CameraBindings.normalize(values.get("camera_keys"))


## Use this instead of moving the Camera3D directly (e.g. for scenario resets).
## The base position is also the orbit center. Elevation has no ground clamp.
func set_view(base_position: Vector3, yaw_degrees: float, pitch_degrees: float,
		distance: float, instant: bool = false) -> void:
	_target_position = base_position
	_target_yaw = _yaw + wrapf(deg_to_rad(yaw_degrees) - _yaw, -PI, PI)
	_target_pitch = deg_to_rad(clampf(pitch_degrees, min_pitch_degrees, max_pitch_degrees))
	_target_zoom = clampf(distance, min_zoom, max_zoom)
	if instant:
		global_position = _target_position
		_yaw = _target_yaw
		global_rotation = Vector3(0.0, _yaw, 0.0)
		_elevation.rotation = Vector3(_target_pitch, 0.0, 0.0)
		_camera.position = Vector3(0.0, 0.0, _target_zoom)


func focus_horizontal(point: Vector3) -> bool:
	if not controls_enabled or not point.is_finite(): return false
	_target_position.x = point.x
	_target_position.z = point.z
	return true

func _process(delta: float) -> void:
	var accepts_input := controls_enabled and _camera.is_current() and get_window().has_focus()
	if not accepts_input:
		_end_orbit()
	# Focused GUI controls own the keyboard only when entering text.
	var focus_owner := get_viewport().gui_get_focus_owner()
	var text_editing := focus_owner is LineEdit or focus_owner is TextEdit
	if accepts_input and not text_editing:
		var move := Vector2(
			float(CameraBindings.pressed("right")) - float(CameraBindings.pressed("left")),
			float(CameraBindings.pressed("back")) - float(CameraBindings.pressed("forward")))
		var lift := float(CameraBindings.pressed("up")) - float(CameraBindings.pressed("down"))
		_move_target(move, lift, delta)
	_smooth(delta)


func _move_target(move: Vector2, lift: float, delta: float) -> void:
	# Use the DISPLAYED yaw, never pitch or the future target yaw.
	# A diagonal has the same speed as a cardinal direction.
	var flat_move := Vector3(move.x, 0.0, move.y).limit_length(1.0)
	_target_position += Basis(Vector3.UP, _yaw) * flat_move * pan_speed * delta
	_target_position.y += lift * elevation_speed * delta


func _smooth(delta: float) -> void:
	# 1 - exp(-rate * dt) stays in [0, 1] even during a long frame.
	var pan_weight := 1.0 - exp(-pan_smoothing * delta)
	var elevation_weight := 1.0 - exp(-elevation_smoothing * delta)
	var orbit_weight := 1.0 - exp(-orbit_smoothing * delta)
	var zoom_weight := 1.0 - exp(-zoom_smoothing * delta)
	var next_position := global_position.lerp(_target_position, pan_weight)
	next_position.y = lerpf(global_position.y, _target_position.y, elevation_weight)
	global_position = next_position
	_yaw = lerpf(_yaw, _target_yaw, orbit_weight)
	# Rebase both angles together to keep precision over long sessions.
	var full_turns := _yaw - wrapf(_yaw, -PI, PI)
	_yaw -= full_turns
	_target_yaw -= full_turns
	global_rotation = Vector3(0.0, _yaw, 0.0)
	_elevation.rotation.x = lerpf(_elevation.rotation.x, _target_pitch, orbit_weight)
	_camera.position.z = lerpf(_camera.position.z, _target_zoom, zoom_weight)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or not _camera.is_current() or not get_window().has_focus():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			var focused := get_viewport().gui_get_focus_owner()
			if focused != null:
				focused.release_focus()
			if not _orbiting:
				_previous_mouse_mode = Input.mouse_mode
				_previous_mouse_position = get_viewport().get_mouse_position()
				_orbiting = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll(event)
			get_viewport().set_input_as_handled()


func _scroll(event: InputEventMouseButton) -> void:
	var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
	# factor preserves high-resolution wheel/trackpad steps; 0 is a valid
	# platform fallback where no precision factor was supplied.
	var steps := direction * (event.factor if event.factor > 0.0 else 1.0)
	if event.shift_pressed or event.ctrl_pressed:
		_target_position.y += steps * elevation_scroll_step
	else:
		_target_zoom = clampf(_target_zoom - steps * zoom_step, min_zoom, max_zoom)


func _input(event: InputEvent) -> void:
	# Finish an existing drag even if a GUI consumes the release event.
	if not _orbiting:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		_end_orbit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		_end_orbit()
		if not has_node("../GameFlowManager"):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		# Pixel displacement is already integrated: NEVER multiply by delta.
		# screen_relative keeps sensitivity independent of viewport stretch.
		_target_yaw -= deg_to_rad(event.screen_relative.x * mouse_sensitivity)
		var vertical_sign := -1.0 if invert_mouse_y else 1.0
		_target_pitch = clampf(_target_pitch - deg_to_rad(event.screen_relative.y * mouse_sensitivity * vertical_sign),
			deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
		get_viewport().set_input_as_handled()


func _end_orbit() -> void:
	if not _orbiting:
		return
	_orbiting = false
	Input.mouse_mode = _previous_mouse_mode
	if _previous_mouse_mode in [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_CONFINED] and get_window().has_focus():
		get_viewport().warp_mouse(_previous_mouse_position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		_end_orbit()
