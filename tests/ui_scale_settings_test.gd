extends "res://tests/camera_control_settings_test.gd"

func _click(control: Control) -> void:
	await _settled()
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event,true)
	await _settled()

func _settled() -> void:
	for frame in range(4): await process_frame

func _select_scale(panel: SettingsMenu, index: int) -> void:
	var option := panel.get_control(&"ui_scale") as OptionButton
	(panel.get_node("Card/Content/Scroll") as ScrollContainer).ensure_control_visible(option)
	await _click(option)
	# Real popup keyboard input selects an item rather than emitting its signal.
	option.get_popup().set_focused_item(0)
	var keys: Array[Key] = []
	for n in range(index): keys.append(KEY_DOWN)
	keys.append(KEY_ENTER)
	for key: Key in keys:
		for pressed: bool in [true,false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
	await _settled()

func _run() -> void:
	root.size = Vector2i(1280,800)
	var manager := root.get_node("SettingsManager")
	var old_path: String = manager.config_path
	var old_values: Dictionary = manager.get_settings()
	var path := "res://.godot/ui-scale-%s.cfg" % DisplayServer.get_name()
	manager.config_path = path
	var config := ConfigFile.new()
	config.set_value("meta","version",1)
	_check(config.save(path) == OK and manager.load_settings() == OK and is_equal_approx(root.content_scale_factor,1.0),"old cfg defaults to original UI scale")
	for invalid: Variant in [true,"1.25",0,-1,2,1.1,NAN,INF]:
		_check(is_equal_approx(Settings.normalize_settings({"ui_scale":invalid}).ui_scale,1.0),"invalid UI scale defaults safely: %s" % str(invalid))
	for scale_value: float in Settings.UI_SCALES:
		var values: Dictionary = manager.get_settings()
		values.ui_scale = scale_value
		_check(manager.apply_settings(values) == OK and is_equal_approx(root.content_scale_factor,scale_value),"valid scale is applied and persisted: %s" % str(scale_value))
	config.load(path)
	_check(is_equal_approx(config.get_value("interface","ui_scale"),1.5),"UI scale is stored outside saved game")
	manager.apply_settings(Settings.DEFAULTS,false)
	_check(manager.load_settings() == OK and is_equal_approx(root.content_scale_factor,1.5),"reload restores the scale")
	manager.config_path = "user://missing-scale-parent-%d/settings.cfg" % Time.get_ticks_usec()
	_check(manager.apply_settings(Settings.DEFAULTS) != OK and is_equal_approx(root.content_scale_factor,1.5),"failed persistence preserves live scale")
	manager.config_path = path
	manager.apply_settings(Settings.DEFAULTS,false)
	var panel := load("res://scenes/settings_menu.tscn").instantiate() as SettingsMenu
	root.add_child(panel)
	panel.back_requested.connect(panel.close)
	panel.open()
	paused = true
	await _settled()
	await _select_scale(panel,3)
	_check((panel.get_control(&"ui_scale") as OptionButton).selected == 3 and panel.has_unsaved_changes() and is_equal_approx(root.content_scale_factor,1.0),"real popup selects a scale draft while paused")
	await _click(panel.get_control(&"back"))
	panel.open()
	await _settled()
	_check(not panel.has_unsaved_changes() and (panel.get_control(&"ui_scale") as OptionButton).selected == 1,"Back discards scale draft")
	await _select_scale(panel,3)
	await _click(panel.get_control(&"apply"))
	await _settled()
	_check(is_equal_approx(root.content_scale_factor,1.5) and paused and not panel.has_unsaved_changes(),"real Apply scales options immediately without resuming")
	for window_size: Vector2i in [Vector2i(800,600),Vector2i(1280,800)]:
		root.size = window_size
		for scale_value: float in Settings.UI_SCALES:
			var values: Dictionary = manager.get_settings()
			values.ui_scale = scale_value
			manager.apply_settings(values,false)
			await _settled()
			_check(root.get_visible_rect().encloses(panel.get_node("Card").get_global_rect()),"settings fit window at %s scale %s" % [str(window_size),str(scale_value)])
			_check(root.get_visible_rect().encloses(panel.get_control(&"apply").get_global_rect()) and root.get_visible_rect().encloses(panel.get_control(&"back").get_global_rect()),"actions remain reachable after scale change")
	panel.free()
	paused = false
	manager.apply_settings(Settings.DEFAULTS,false)
	if DisplayServer.get_name() != "headless": await _world_ui(manager)
	manager.config_path = old_path
	manager.apply_settings(old_values,false)
	for suffix in ["",".tmp"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	print("%s: UI scale settings (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)

func _world_ui(manager: Node) -> void:
	_check(change_scene_to_file("res://scenes/main.tscn") == OK,"real gameplay loads for scaled HUD")
	await _settled()
	var world := current_scene.get_node("VoxelWorldManager")
	while world.is_world_loading(): await process_frame
	world.get_enemy_spawner().spawning_enabled = false
	for worker: Node in world.get_workers(): worker.autonomy_enabled = false
	var camera := current_scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
	var hud := current_scene.get_node("MainHUD") as MainHUD
	var rig := current_scene.get_node("CameraBase") as RTSCameraController
	rig.controls_enabled = false
	rig.set_view(rig._target_position,rad_to_deg(rig._target_yaw),rad_to_deg(rig._target_pitch),rig._target_zoom,true)
	var old_transform := camera.global_transform
	var old_fov := camera.fov
	root.size = Vector2i(1280,800)
	await _settled()
	await RenderingServer.frame_post_draw
	var texture_size := root.get_texture().get_image().get_size()
	var base_logical_size := root.get_visible_rect().size
	var values: Dictionary = manager.get_settings()
	values.ui_scale = 1.5
	manager.apply_settings(values,false)
	await _settled()
	_check(root.get_visible_rect().size.distance_to(base_logical_size / 1.5) < 2.0,"UI scale changes logical canvas coordinates")
	_check(root.get_texture().get_image().get_size() == texture_size,"UI scale preserves rendered resolution")
	_check(camera.global_transform.is_equal_approx(old_transform) and is_equal_approx(camera.fov,old_fov),"UI scale preserves camera framing")
	_check(not hud.first_game_panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),"expanded compact guide remains above task cards")
	if hud.first_game_panel.content.visible: await _click(hud.first_game_panel.toggle)
	await _settled()
	_check(hud.minimap.visible and not hud.first_game_panel.get_global_rect().intersects(hud.minimap.get_global_rect()),"collapsed compact guide leaves the minimap available")
	var bottom := hud._root.get_node("BottomBar") as Control
	_check(root.get_visible_rect().encloses(bottom.get_global_rect()),"real tool bar remains on screen at 150 percent")
	_check(root.get_visible_rect().encloses(hud.task_list_panel.get_global_rect()),"real task cards remain on screen at 150 percent")
	_check(root.get_visible_rect().encloses(hud.minimap.get_global_rect()),"real minimap remains on screen at 150 percent")
	var info := current_scene.get_node("HUD/Panel") as Control
	_check(not info.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),"compact status information stays above task cards")
	_check(hud.is_pointer_over_ui(info.get_global_rect().get_center()),"compact status tooltips protect world input")
	_check(hud.is_pointer_over_ui(bottom.get_global_rect().get_center()),"scaled HUD retains world pointer protection")
	_check(not hud.minimap.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),"scaled minimap remains above task cards")
	var map: Node = hud.minimap
	var area: Rect2 = map.map_rect()
	var unit: Vector2 = (hud.minimap.size * 0.5 - area.position) / area.size
	var expected := Vector3(world.to_global(Vector3(unit.x * 128.0,0,unit.y * 128.0)))
	rig.controls_enabled = true
	await _click(hud.minimap)
	_check(absf(rig._target_position.x - expected.x) < 0.01 and absf(rig._target_position.z - expected.z) < 0.01,"real minimap click preserves world coordinates after UI scaling")
	rig.controls_enabled = false
	values.camera_keys.forward = KEY_Z
	manager.apply_settings(values,false)
	_check((current_scene.get_node("HUD/Panel/Text/Controls") as Label).text.begins_with("Z/"),"camera help reflects changed bindings even without a window resize")
	var build_button: Button = hud._category_buttons.values()[0]
	await _click(build_button)
	_check(hud._build_panel.visible,"real click still opens build catalog after scaling")
	_check(not hud.first_game_panel.visible,"expanded compact catalog temporarily hides the guide")
	_check(root.get_visible_rect().encloses(hud._sidebar.get_global_rect()),"expanded catalog stays inside scaled viewport")
	for frame in range(8):
		await process_frame
		await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/ui-scale-settings.png") == OK,"GPU captures real scaled gameplay HUD")
