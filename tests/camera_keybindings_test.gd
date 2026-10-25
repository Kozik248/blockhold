extends "res://tests/camera_control_settings_test.gd"
const Bindings = preload("res://scripts/system/camera_bindings.gd")

func _key_event(key: int, pressed: bool = true, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key as Key
	event.keycode = key as Key
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(key: int, ctrl: bool = false) -> void:
	_key_event(key,true,ctrl)
	_key_event(key,false)
	await process_frame
	await process_frame

func _choose(panel: SettingsMenu, action: String) -> void:
	var control := panel.get_control(action)
	(panel.get_node("Card/Content/Scroll") as ScrollContainer).ensure_control_visible(control)
	await _click(control)

func _run() -> void:
	root.size = Vector2i(1280,800)
	var manager := root.get_node("SettingsManager")
	var original_path: String = manager.config_path
	var original_values: Dictionary = manager.get_settings()
	var path := "res://.godot/camera-keys-%s.cfg" % DisplayServer.get_name()
	manager.config_path = path
	var config := ConfigFile.new()
	config.set_value("meta","version",1)
	_check(config.save(path) == OK and manager.load_settings() == OK and manager.get_settings().camera_keys == Bindings.DEFAULTS,"legacy v1 config retains WASD and QE")
	for bad: Variant in [null,42,[],{"forward":KEY_R},{"forward":true},{"forward":KEY_UP},{"forward":KEY_S}]:
		_check(Bindings.normalize(bad) == Bindings.DEFAULTS,"invalid or colliding bindings cannot disable movement: %s" % str(bad))
	var custom := {"forward":KEY_I,"back":KEY_K,"left":KEY_J,"right":KEY_L,"down":KEY_U,"up":KEY_O}
	var values: Dictionary = manager.get_settings()
	values.camera_keys = custom.duplicate()
	var rig := _rig()
	_check(manager.apply_settings(values) == OK and rig._camera_keys == custom,"persisted Apply updates an existing camera")
	var fresh := _rig()
	_check(fresh._camera_keys == custom,"new camera starts with custom physical keys")
	config.load(path)
	_check(config.get_value("controls","camera_keys") == custom,"mapping is saved in player preferences")
	var snapshot: Dictionary = manager.get_settings()
	snapshot.camera_keys.forward = KEY_Z
	_check(manager.get_settings().camera_keys == custom and rig._camera_keys == custom,"nested returned dictionaries cannot mutate active controls")
	manager.apply_settings(Settings.DEFAULTS,false)
	_check(manager.load_settings() == OK and rig._camera_keys == custom,"reload restores bindings on existing cameras")
	manager.config_path = "user://missing-key-parent-%d/settings.cfg" % Time.get_ticks_usec()
	_check(manager.apply_settings(Settings.DEFAULTS) != OK and rig._camera_keys == custom,"failed save preserves live key mappings")
	manager.config_path = path
	_key_event(KEY_I)
	manager.apply_settings(Settings.DEFAULTS,false)
	_check(not Input.is_action_pressed(&"camera_forward"),"remapping releases a held old action instead of leaving phantom movement")
	_key_event(KEY_I,false)
	manager.apply_settings(values,false)
	# Real physical key events feed the same polling used by the camera.
	for action: String in custom:
		_key_event(custom[action])
		_check(Bindings.pressed(action),"physical event drives remapped action: " + action)
		_key_event(custom[action],false)
		_check(not Bindings.pressed(action),"release clears remapped action: " + action)
	_key_event(KEY_W)
	_check(not Bindings.pressed("forward"),"former W binding no longer moves forward")
	_key_event(KEY_W,false)
	_key_event(KEY_UP)
	_check(Bindings.pressed("forward"),"arrow keys remain an alternative")
	_key_event(KEY_UP,false)
	if DisplayServer.get_name() != "headless":
		rig.controls_enabled = true
		rig._camera.make_current()
		rig.set_view(Vector3.ZERO,0,-45,30,true)
		_key_event(KEY_I)
		rig._process(0.1)
		_key_event(KEY_I,false)
		_check(rig._target_position.z < -1.0,"actual camera process pans from remapped physical input")
		rig.set_view(Vector3.ZERO,0,-45,30,true)
		var test_btn := Button.new()
		root.add_child(test_btn)
		test_btn.grab_focus()
		_key_event(KEY_I)
		rig._process(0.1)
		_key_event(KEY_I,false)
		_check(rig._target_position.z < -1.0,"button focus does not block camera pan")
		rig.set_view(Vector3.ZERO,0,-45,30,true)
		var test_edit := LineEdit.new()
		root.add_child(test_edit)
		test_edit.grab_focus()
		_key_event(KEY_I)
		rig._process(0.1)
		_key_event(KEY_I,false)
		_check(is_equal_approx(rig._target_position.z,0.0),"text editor focus blocks camera pan")
		test_edit.free()
		test_btn.free()
		rig.controls_enabled = false
	var panel := load("res://scenes/settings_menu.tscn").instantiate() as SettingsMenu
	root.add_child(panel)
	panel.back_requested.connect(panel.close)
	panel.open()
	paused = true
	await process_frame
	await process_frame
	await _choose(panel,"forward")
	_check(panel.is_capturing_key(),"real click starts capture during pause")
	await _tap(KEY_R)
	_check(panel.is_capturing_key() and not panel.has_unsaved_changes(),"reserved build key rejected without losing capture")
	await _tap(KEY_K)
	_check(panel.is_capturing_key() and not panel.has_unsaved_changes(),"duplicate direction rejected")
	await _tap(KEY_Z,true)
	_check(panel.is_capturing_key() and not panel.has_unsaved_changes(),"modified key rejected")
	await _tap(KEY_ESCAPE)
	_check(not panel.is_capturing_key() and panel.visible and not panel.has_unsaved_changes(),"Escape cancels capture without closing options")
	await _choose(panel,"forward")
	await _tap(KEY_Z)
	_check(panel.has_unsaved_changes() and rig._camera_keys.forward == KEY_I,"accepted letter edits only draft")
	await _click(panel.get_control(&"back"))
	panel.open()
	await process_frame
	await process_frame
	_check(not panel.has_unsaved_changes() and rig._camera_keys.forward == KEY_I,"Back discards binding draft")
	await _choose(panel,"forward")
	await _tap(KEY_Z)
	await _click(panel.get_control(&"apply"))
	_check(rig._camera_keys.forward == KEY_Z and fresh._camera_keys.forward == KEY_Z and paused,"real Apply updates both cameras without resuming simulation")
	await _choose(panel,"camera_keys_reset")
	_check(panel.has_unsaved_changes() and rig._camera_keys.forward == KEY_Z,"reset is also a draft")
	await _click(panel.get_control(&"apply"))
	_check(rig._camera_keys == Bindings.DEFAULTS and not panel.has_unsaved_changes(),"reset restores all default keys after Apply")
	await _choose(panel,"up")
	panel.close()
	panel.open()
	_check(not panel.is_capturing_key(),"closing options clears unfinished capture")
	for viewport_size: Vector2i in [Vector2i(800,600),Vector2i(1280,800)]:
		root.size = viewport_size
		await process_frame
		await process_frame
		await _choose(panel,"camera_keys_reset")
		var viewport_rect := root.get_visible_rect()
		_check(viewport_rect.encloses(panel.get_control(&"apply").get_global_rect()) and viewport_rect.encloses(panel.get_control(&"back").get_global_rect()),"persistent actions fit window: %s" % str(viewport_size))
		_check((panel.get_node("Card/Content/Scroll") as Control).get_global_rect().encloses(panel.get_control("up").get_global_rect()),"last binding remains reachable by scrolling: %s" % str(viewport_size))
	if DisplayServer.get_name() != "headless":
		for frame in range(8):
			await process_frame
			await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/camera-keybindings.png") == OK,"rendered bindings and actions captured")
	panel.free()
	rig.free()
	fresh.free()
	paused = false
	manager.config_path = original_path
	manager.apply_settings(original_values,false)
	for suffix in ["",".tmp"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	print("%s: camera keybindings (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
