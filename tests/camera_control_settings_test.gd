extends "res://tests/rts_camera_test.gd"
const Settings = preload("res://scripts/system/settings_manager.gd")
func _motion(rig: RTSCameraController) -> float:
	rig._target_pitch = deg_to_rad(-45.0)
	rig._orbiting = true
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(0,10)
	rig._input(event)
	rig._end_orbit()
	return rig._target_pitch
func _click(button: Control) -> void:
	await process_frame
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	Input.parse_input_event(motion)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = motion.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280,800)
	var manager := root.get_node("SettingsManager")
	var old_path: String = manager.config_path
	var old_values: Dictionary = manager.get_settings()
	var path := "res://.godot/camera-controls-%s.cfg" % DisplayServer.get_name()
	manager.config_path = path
	var legacy := ConfigFile.new()
	legacy.set_value("meta","version",1)
	_check(legacy.save(path) == OK and manager.load_settings() == OK and not manager.get_settings().camera_invert_y, "old config keeps the original vertical orbit direction")
	_check(not Settings.normalize_settings({"camera_invert_y":"true"}).camera_invert_y and Settings.normalize_settings({"camera_invert_y":true}).camera_invert_y, "camera inversion accepts a strict boolean preference")
	var rig := _rig()
	_check(not rig.invert_mouse_y and _motion(rig) < deg_to_rad(-45.0), "default preference drives actual upward vertical orbit")
	var values: Dictionary = manager.get_settings()
	values.camera_invert_y = true
	_check(manager.apply_settings(values) == OK and rig.invert_mouse_y and _motion(rig) > deg_to_rad(-45.0), "successful Apply reverses actual orbit on an existing camera")
	var fresh := _rig()
	_check(fresh.invert_mouse_y, "new camera uses the active preference immediately")
	var saved := ConfigFile.new()
	_check(saved.load(path) == OK and saved.get_value("controls","camera_invert_y") == true, "control preference persists separately from world data")
	manager.apply_settings(Settings.DEFAULTS,false)
	_check(not rig.invert_mouse_y and manager.load_settings() == OK and rig.invert_mouse_y, "reload restores inversion on already existing cameras")
	manager.config_path = "user://missing-camera-parent-%d/settings.cfg" % Time.get_ticks_usec()
	_check(manager.apply_settings(Settings.DEFAULTS) != OK and rig.invert_mouse_y, "failed persistence cannot alter active camera direction")
	manager.config_path = path
	var panel := load("res://scenes/settings_menu.tscn").instantiate() as SettingsMenu
	root.add_child(panel)
	panel.back_requested.connect(panel.close)
	panel.open()
	paused = true
	await process_frame
	await process_frame
	var checkbox := panel.get_control(&"camera_invert_y") as CheckButton
	var scroll := panel.get_node("Card/Content/Scroll") as ScrollContainer
	scroll.ensure_control_visible(checkbox)
	await _click(checkbox)
	_check(not checkbox.button_pressed and panel.has_unsaved_changes() and rig.invert_mouse_y, "real checkbox changes only the draft during pause")
	if checkbox.button_pressed: printerr("CONTROL UI TRACE: viewport=",root.get_visible_rect()," card=",panel.get_node("Card").get_global_rect()," checkbox=",checkbox.get_global_rect()," scroll=",scroll.get_global_rect()," focus=",root.gui_get_focus_owner())
	await _click(panel.get_control(&"back"))
	panel.open()
	await process_frame
	await process_frame
	_check(checkbox.button_pressed and rig.invert_mouse_y and not panel.has_unsaved_changes(), "Back discards unfinished control changes")
	scroll.ensure_control_visible(checkbox)
	await _click(checkbox)
	await _click(panel.get_control(&"apply"))
	_check(not rig.invert_mouse_y and not fresh.invert_mouse_y and not manager.get_settings().camera_invert_y and paused, "real Apply updates both cameras without resuming gameplay")
	_check(is_equal_approx(rig._target_zoom,30.0) and is_equal_approx(fresh._target_zoom,30.0), "vertical inversion leaves zoom unchanged")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,800)
		scroll.ensure_control_visible(checkbox)
		for index in range(8):
			await process_frame
			await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/camera-control-settings.png") == OK, "GPU captures the real control preference and persistent action buttons")
	panel.free()
	rig.free()
	fresh.free()
	paused = false
	manager.config_path = old_path
	manager.apply_settings(old_values,false)
	for suffix in ["",".tmp"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	print("%s: camera control settings (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
