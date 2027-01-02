extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Real input, modal navigation, frozen simulation and persisted graphics choices.
## Writes only an isolated .godot config; -- --capture adds rendered screenshots.

const Flow = preload("res://scripts/system/game_flow_manager.gd")
const TEST_PATH := "res://.godot/settings-ui-test.cfg"
const CHECK_SETTINGS := {"SSAO": "ssao", "VolumetricFog": "volumetric_fog"}
var _test_path := TEST_PATH
var _checks := 0
var _failures := 0
var _capture := false
var _manager: Node
var _original_path := ""
var _original_settings: Dictionary
var _user_config_before: PackedByteArray
var _user_save_before: PackedByteArray
var _finished := false


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if DisplayServer.get_name() != "headless":
		_test_path = "res://.godot/settings-ui-render-test.cfg"
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_buffer(file.get_length()) if file != null else PackedByteArray()


func _remove_test_files() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		var path: String = _test_path + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _scene(path: String) -> Node:
	_check(change_scene_to_file(path) == OK, "scene loads: " + path)
	await process_frame
	await process_frame
	return current_scene


func _click(button: BaseButton) -> void:
	await process_frame
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _escape(echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	event = InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _field(panel: Node, field_name: String) -> Node:
	return panel.find_child(field_name, true, false)


func _select(panel: Node, field_name: String, value: int) -> void:
	var field := _field(panel, field_name) as OptionButton
	_check(field != null, "settings option exists: " + field_name)
	if field != null:
		field.select(value)
		field.item_selected.emit(value)


func _set_check(panel: Node, field_name: String, enabled: bool) -> void:
	var field := _field(panel, field_name) as CheckButton
	var scroll := panel.get_node("Card/Content/Scroll") as ScrollContainer
	scroll.ensure_control_visible(field)
	await process_frame
	if field.disabled:
		# Headless has no advanced rendering. Preserve a requested preference
		# for roundtrip testing without claiming a disabled UI can be clicked.
		# Since Godot 4.8 a disabled button changes its state but emits nothing.
		field.set_pressed_no_signal(enabled)
		field.toggled.emit(enabled)
	elif field.button_pressed != enabled:
		await _click(field)
	var drafted: Variant = panel._draft.get(CHECK_SETTINGS[field_name])
	_check(field.button_pressed == enabled and drafted == enabled,
		"checkbox draft changes: %s (button=%s, draft=%s, disabled=%s)" % [field_name, field.button_pressed, drafted, field.disabled])


func _capture_screen(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/settings-%s.png" % name) == OK,
		"rendered settings screen exported: " + name)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	# Only a guard against a hang: two full 128x64x128 islands took 113 s on a
	# busy workstation, so this must stay far above any honest duration.
	create_timer(1200.0, true, false, true).timeout.connect(func() -> void:
		if not _finished:
			_check(false, "settings UI watchdog: test completed within 1200 seconds")
			_finish())
	_manager = root.get_node_or_null("SettingsManager")
	_check(_manager != null, "settings autoload precedes both menus")
	if _manager == null:
		quit(1)
		return
	_original_path = _manager.config_path
	_original_settings = _manager.get_settings()
	_user_config_before = _bytes("user://settings.cfg")
	_user_save_before = _bytes("user://savegame.sav")
	_manager.config_path = _test_path
	_remove_test_files()
	_check(_manager.apply_settings({"window_mode": 2, "resolution": Vector2i(1280, 800),
		"vsync": 1, "anti_aliasing": 0, "shadow_quality": 2,
		"ssao": true, "volumetric_fog": true}, false) == OK, "test initializes only its own display preferences")
	var baseline: Dictionary = _manager.get_settings()
	var menu := await _scene("res://scenes/main_menu.tscn")
	var options := menu.get_node("Center/Card/Content/Options") as Button
	_check(options != null and not options.disabled, "title has an enabled Options button")
	await _click(options)
	var panel := menu.get_node("SettingsMenu") as Control
	_check(panel.visible and not menu.get_node("Center").visible and not paused,
		"real title Options click replaces title card without pausing")
	_check(panel.process_mode == Node.PROCESS_MODE_ALWAYS, "universal panel processes independently of pause")
	var resolution := _field(panel, "Resolution") as OptionButton
	_check(resolution != null and not resolution.disabled, "resolution selector is enabled for Windowed")
	_select(panel, "WindowMode", 1)
	_check(resolution.disabled, "Borderless disables resolution selection")
	_select(panel, "WindowMode", 0)
	_check(resolution.disabled, "Exclusive Fullscreen disables resolution selection")
	_select(panel, "WindowMode", 2)
	_check(not resolution.disabled, "Windowed re-enables resolution selection")
	var capabilities: Dictionary = _manager.get_capabilities()
	_check((_field(panel, "SSAO") as CheckButton).disabled == not capabilities.ssao,
		"SSAO checkbox reflects the current renderer capability")
	_check((_field(panel, "VolumetricFog") as CheckButton).disabled == not capabilities.volumetric_fog,
		"volumetric fog checkbox reflects renderer support")
	# An uncommitted draft is local to this panel.
	_select(panel, "ShadowQuality", 0)
	await _click(_field(panel, "Back"))
	_check(not panel.visible and menu.get_node("Center").visible and not paused,
		"real Back click restores the title card")
	_check(_manager.get_settings() == baseline and not FileAccess.file_exists(_test_path),
		"Back discards draft without modifying active settings or creating config")
	await _click(options)
	_check((_field(panel, "ShadowQuality") as OptionButton).selected == 2,
		"reopening options repopulates the last applied values")
	_select(panel, "ShadowQuality", 0)
	_select(panel, "AntiAliasing", 3)
	await _set_check(panel, "SSAO", false)
	await _set_check(panel, "VolumetricFog", false)
	await _click(_field(panel, "Apply"))
	_check(FileAccess.file_exists(_test_path), "real Apply click writes only the isolated config")
	var applied: Dictionary = _manager.get_settings()
	_check(applied.shadow_quality == 0 and applied.anti_aliasing == 3
		and not applied.ssao and not applied.volumetric_fog,
		"Apply commits all selected graphics settings (expected 0, 3, false, false; got shadow_quality=%s, anti_aliasing=%s, ssao=%s, volumetric_fog=%s)"
		% [applied.shadow_quality, applied.anti_aliasing, applied.ssao, applied.volumetric_fog])
	# Headless never renders SSAO or fog, so the later Environment checks cannot
	# notice a wrong choice there. The written file proves it in every mode.
	var written := ConfigFile.new()
	_check(written.load(_test_path) == OK
		and written.get_value("graphics", "shadow_quality", -1) == 0 and written.get_value("graphics", "anti_aliasing", -1) == 3
		and written.get_value("graphics", "ssao", true) == false and written.get_value("graphics", "volumetric_fog", true) == false,
		"Apply writes the same four graphics choices to the config file")
	_check(panel.visible and menu.get_node("Center").visible == false,
		"Apply retains the options panel for further changes")
	await _capture_screen("advanced")
	(panel.get_node("Card/Content/Scroll") as ScrollContainer).scroll_vertical = 0
	await process_frame
	await _capture_screen("title")
	_select(panel, "ShadowQuality", 1)
	await _escape(true)
	_check(panel.visible, "held ESC echo cannot discard options")
	await _escape()
	_check(not panel.visible and _manager.get_settings() == applied,
		"title ESC returns once and discards subsequent draft")
	_check(options.has_focus(), "Back/ESC restore focus to the title Options action")
	await _click(menu.get_node("Center/Card/Content/Start"))
	var game := current_scene
	_check(game != null and game.scene_file_path == "res://scenes/main.tscn", "New Game remains accessible after options")
	if game == null or game.scene_file_path != "res://scenes/main.tscn":
		_finish()
		return
	var world: Node = game.get_node("VoxelWorldManager")
	while world.is_world_loading():
		await process_frame
	world.get_enemy_spawner().spawning_enabled = false
	for worker: Node in world.get_workers():
		worker.autonomy_enabled = false
	game.get_node("CameraBase").controls_enabled = false
	var environment: Environment = game.get_node("WorldEnvironment").environment
	_check(not environment.ssao_enabled and not environment.volumetric_fog_enabled,
		"new scene's duplicated Environment receives persisted disabled effects")
	_check(not game.get_node("IslandLighting/VoidFog").visible, "disabling fog also hides the local FogVolume")
	var crystal: Node = world.get_home_crystal()
	var flow: Node = game.get_node("GameFlowManager")
	var body: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(32.5, 40, 32.5)))
	world.get_enemy_spawner().seconds_remaining = 14.0
	world.get_enemy_spawner().spawning_enabled = true
	await create_timer(0.08).timeout
	await _escape()
	_check(paused and flow.state == Flow.State.PAUSED, "ESC pauses the real gameplay scene")
	await _click(flow.get_node("PauseMenu/Center/Card/Content/Options"))
	panel = flow.get_node("SettingsMenu")
	_check(panel.visible and flow._settings_open and paused and not flow.get_node("PauseMenu").visible,
		"pause Options hides pause card while keeping simulation stopped")
	_check((_field(panel, "Apply") as Button).can_process(), "Apply remains interactive under global pause")
	var binding: Control = panel.get_control(&"forward")
	(panel.get_node("Card/Content/Scroll") as ScrollContainer).ensure_control_visible(binding)
	await process_frame
	await _click(binding)
	_check(panel.is_capturing_key(), "paused game options start real key capture")
	await _escape()
	_check(panel.visible and flow._settings_open and paused and not panel.is_capturing_key(),
		"game flow ESC cancels key capture before closing settings or resuming")

	var body_position: Vector3 = body.global_position
	var worker_position: Vector3 = world.get_workers()[0].global_position
	var wave_time: float = world.get_enemy_spawner().seconds_remaining
	await create_timer(0.15, true).timeout
	_check(body.global_position.is_equal_approx(body_position), "Jolt body remains frozen while using options")
	_check(world.get_workers()[0].global_position.is_equal_approx(worker_position), "worker remains frozen in options")
	_check(is_equal_approx(world.get_enemy_spawner().seconds_remaining, wave_time), "wave countdown does not run behind options")
	await _capture_screen("paused")
	_select(panel, "ShadowQuality", 1)
	await _escape()
	_check(paused and flow.state == Flow.State.PAUSED and not panel.visible and flow.get_node("PauseMenu").visible,
		"one ESC closes options and returns to pause without resuming")
	_check(_manager.get_settings() == applied, "pause ESC discards the draft just like title Back")
	await _click(flow.get_node("PauseMenu/Center/Card/Content/Options"))
	_select(panel, "ShadowQuality", 1)
	await _click(_field(panel, "Apply"))
	_check(paused and flow._settings_open and _manager.get_settings().shadow_quality == 1,
		"applying graphics during pause neither resumes nor loses settings")
	await _click(_field(panel, "Back"))
	_check(paused and flow.get_node("PauseMenu").visible, "pause Back preserves paused state")
	await _click(flow.get_node("PauseMenu/Center/Card/Content/Options"))
	crystal.take_damage(10000)
	_check(paused and flow.state == Flow.State.GAME_OVER and not panel.visible and not flow._settings_open
		and flow.get_node("GameOverScreen").visible, "crystal defeat takes priority over the options modal")
	await _escape()
	_check(paused and flow.state == Flow.State.GAME_OVER, "ESC cannot escape defeat through options")
	var previous_game_id := game.get_instance_id()
	await _click(flow.get_node("GameOverScreen/Center/Card/Content/Restart"))
	while current_scene == null or current_scene.get_instance_id() == previous_game_id:
		await process_frame
	var restarted_world: Node = current_scene.get_node("VoxelWorldManager")
	while restarted_world.is_world_loading():
		await process_frame
	_check(current_scene.get_instance_id() != previous_game_id and not paused, "Restart removes both defeated round and old options")
	game = current_scene
	var restarted_environment: Environment = game.get_node("WorldEnvironment").environment
	_check(restarted_environment != environment and not restarted_environment.ssao_enabled
		and not restarted_environment.volumetric_fog_enabled,
		"restart applies preferences to its own fresh Environment resource")
	_check(_manager.get_settings().shadow_quality == 1 and root.msaa_3d == Viewport.MSAA_4X
		and not root.use_taa, "global shadow preference and exclusive AA choice survive restart")
	world = game.get_node("VoxelWorldManager")
	world.preset = 3
	world._generate_demo()
	_check(not restarted_environment.volumetric_fog_enabled and not game.get_node("IslandLighting/VoidFog").visible,
		"world reset cannot re-enable disabled volumetric fog")
	flow = game.get_node("GameFlowManager")
	flow.pause_game()
	await _click(flow.get_node("PauseMenu/Center/Card/Content/MainMenu"))
	menu = current_scene
	root.size = Vector2i(640, 480)
	await _click(menu.get_node("Center/Card/Content/Options"))
	panel = menu.get_node("SettingsMenu")
	await process_frame
	_check(root.get_visible_rect().encloses(panel.get_global_rect()), "options overlay fits a resized window")
	_check(root.get_visible_rect().encloses((_field(panel, "Back") as Button).get_global_rect()),
		"Back stays reachable in a small window")
	await _click(_field(panel, "Back"))
	_check(_bytes("user://settings.cfg") == _user_config_before and _bytes("user://savegame.sav") == _user_save_before,
		"test never modifies real user graphics preferences or the saved game")
	_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if is_instance_valid(_manager):
		_manager.config_path = _original_path
		_manager.apply_settings(_original_settings, false)
	_remove_test_files()
	paused = false
	print("%s: settings UI (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
