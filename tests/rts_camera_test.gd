extends SceneTree
## --headless --path . --script res://tests/rts_camera_test.gd

const Controller = preload("res://scripts/system/rts_camera_controller.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)


func _rig() -> RTSCameraController:
	var rig := Controller.new()
	var elevation := Node3D.new()
	elevation.name = "CameraElevation"
	elevation.rotation.x = deg_to_rad(-45.0)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.position.z = 30.0
	rig.add_child(elevation)
	elevation.add_child(camera)
	root.add_child(rig)
	rig.set_process(false)
	rig.controls_enabled = false
	return rig


func _wheel(up: bool, shift: bool = false, ctrl: bool = false, factor: float = 1.0) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	event.pressed = true
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.factor = factor
	return event


func _settle(rig: RTSCameraController, fps: int = 60) -> void:
	for frame in range(fps * 2):
		rig._smooth(1.0 / fps)


func _run() -> void:
	_test_pan_and_elevation()
	_test_wheel_and_limits()
	_test_smoothing_and_orbit()
	await _test_main_integration()
	print("%s: RTS camera (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_pan_and_elevation() -> void:
	var rig := _rig()
	for yaw in [0.0, 90.0, 180.0, 270.0]:
		for pitch in [-10.0, -85.0]:
			rig.set_view(Vector3.ZERO, yaw, pitch, 30.0, true)
			var expected := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD * rig.pan_speed
			rig._move_target(Vector2(0, -1), 0.0, 1.0)
			_check(rig.global_position == Vector3.ZERO, "pan waits for smoothing")
			_settle(rig)
			_check(rig.global_position.distance_to(expected) < 0.001, "W follows displayed yaw %s, pitch %s" % [yaw, pitch])
			_check(absf(rig.global_position.y) < 0.001, "pitch never adds vertical pan")
	# Target yaw must not determine the direction until it is displayed.
	rig.set_view(Vector3.ZERO, 0.0, -45.0, 30.0, true)
	rig.set_view(Vector3.ZERO, 90.0, -45.0, 30.0)
	rig._move_target(Vector2(0, -1), 0.0, 1.0)
	_settle(rig)
	_check(rig.global_position.distance_to(Vector3.FORWARD * rig.pan_speed) < 0.001, "pan uses visible rather than target yaw")
	rig.set_view(Vector3.ZERO, 0.0, -45.0, 30.0, true)
	rig._move_target(Vector2(1, -1), 0.0, 1.0)
	_settle(rig)
	_check(absf(rig.global_position.length() - rig.pan_speed) < 0.001, "diagonal pan is normalized")
	rig.set_view(Vector3.ZERO, 0.0, -45.0, 30.0, true)
	rig._move_target(Vector2.ZERO, -1.0, 1.0)
	_settle(rig)
	_check(absf(rig.global_position.y + rig.elevation_speed) < 0.001, "Q can move below ground")
	_check(is_equal_approx(rig._camera.position.z, 30.0), "elevation does not zoom")
	rig.free()


func _test_wheel_and_limits() -> void:
	var rig := _rig()
	for modifiers in [[true, false], [false, true], [true, true]]:
		rig.set_view(Vector3.ZERO, 0.0, -45.0, 30.0, true)
		rig._scroll(_wheel(true, modifiers[0], modifiers[1]))
		_check(rig.global_position == Vector3.ZERO, "wheel elevation waits for smoothing")
		_settle(rig)
		_check(absf(rig.global_position.y - rig.elevation_scroll_step) < 0.001, "either/both modifiers elevate once")
		_check(is_equal_approx(rig._camera.position.z, 30.0), "modified wheel never zooms")
		rig._scroll(_wheel(false, modifiers[0], modifiers[1]))
		_settle(rig)
		_check(absf(rig.global_position.y) < 0.001, "modified wheel down lowers")
	rig.set_view(Vector3.ZERO, 0.0, -45.0, 30.0, true)
	rig._scroll(_wheel(true, false, false, 0.5))
	_check(is_equal_approx(rig._camera.position.z, 30.0), "zoom waits for smoothing")
	_settle(rig)
	_check(absf(rig._camera.position.z - 28.5) < 0.001, "high-resolution wheel is proportional")
	_check(rig.global_position == Vector3.ZERO, "normal wheel never elevates")
	for up in [true, false]:
		for step in range(100):
			rig._scroll(_wheel(up))
		_settle(rig)
		_check(absf(rig._camera.position.z - (rig.min_zoom if up else rig.max_zoom)) < 0.001, "zoom clamps at either limit")
	# At max zoom one inward step must immediately move the target again.
	rig._scroll(_wheel(true))
	_settle(rig)
	_check(absf(rig._camera.position.z - (rig.max_zoom - rig.zoom_step)) < 0.001, "zoom has no overscroll backlog")
	rig.free()


func _test_smoothing_and_orbit() -> void:
	var results: Array[Vector4] = []
	for fps in [30, 60, 144]:
		var rig := _rig()
		rig.set_view(Vector3.ZERO, 179.0, -45.0, 30.0, true)
		rig.set_view(Vector3(10, 20, 30), -179.0, -80.0, 60.0)
		rig._smooth(1.0 / fps)
		_check(rig.global_position.x > 0 and rig.global_position.x < 10, "pan interpolates")
		_check(rig.global_position.y > 0 and rig.global_position.y < 20, "elevation interpolates")
		_check(rig._camera.position.z > 30 and rig._camera.position.z < 60, "zoom interpolates")
		_check(rad_to_deg(rig._elevation.rotation.x) < -45 and rad_to_deg(rig._elevation.rotation.x) > -80, "pitch interpolates")
		_check(absf(wrapf(rig._yaw - deg_to_rad(179), -PI, PI)) < deg_to_rad(2), "yaw crosses PI by short path")
		for frame in range(fps - 1):
			rig._smooth(1.0 / fps)
		results.append(Vector4(rig.global_position.x, rig.global_position.y, rig._elevation.rotation.x, rig._camera.position.z))
		rig.free()
	_check(results[0].distance_to(results[1]) < 0.0001 and results[0].distance_to(results[2]) < 0.0001, "same target response at 30/60/144 FPS")
	var rig := _rig()
	rig._orbiting = true # Simulate an already accepted MMB drag in headless mode.
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(4000, 10000)
	rig._input(motion)
	_check(is_equal_approx(rig._target_pitch, deg_to_rad(-85)), "mouse pitch clamps down")
	rig._smooth(0.01)
	_check(rig._yaw < 0.0 and rig._target_yaw - rig._yaw < -TAU, "multi-turn mouse input retains direction and revolutions")
	motion.screen_relative = Vector2(0, -20000)
	rig._input(motion)
	_check(is_equal_approx(rig._target_pitch, deg_to_rad(-10)), "mouse pitch clamps up")
	rig._smooth(2.0)
	_check(rig._elevation.rotation.x <= deg_to_rad(-10) + 0.00001, "long frame does not overshoot")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_MIDDLE
	release.pressed = false
	rig._input(release)
	_check(not rig._orbiting, "MMB release ends orbit")
	rig._orbiting = true
	rig._notification(Node.NOTIFICATION_PAUSED)
	_check(not rig._orbiting, "pause releases MMB")
	rig.free()


func _test_main_integration() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.island_seed = 12345
	root.add_child(scene)
	var rig: RTSCameraController = scene.get_node("CameraBase")
	_check(root.get_camera_3d() == rig._camera, "Main uses the dual-gimbal camera")
	_check(rig._camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "arm zoom uses perspective")
	# The real main scene now generates its island in the background. Orders
	# are intentionally disabled until readiness; test F on a playable world.
	while world.is_world_loading():
		await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_E
	world._unhandled_input(key)
	_check(not world._rearm_requested, "E does not trigger rearming")
	key.keycode = KEY_F
	world._unhandled_input(key)
	_check(world._rearm_requested, "F preserves rearming shortcut")
	var distant_hit: Vector3i = world._trace_build_cell(Vector3.ONE * 530.0,
		-Vector3.ONE.normalized(), 1000.0)
	_check(distant_hit != Vector3i(-999, -999, -999), "distant diagonal build ray survives more than 1024 grid crossings")
	scene.free()
