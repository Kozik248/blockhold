extends SceneTree
const Settings = preload("res://scripts/system/settings_manager.gd")
var checks := 0
var failures := 0
var manager: Node
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
func _db(bus: String) -> float: return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
func _muted(bus: String) -> bool: return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))
func _run() -> void:
	manager = root.get_node("SettingsManager")
	var old_path: String = manager.config_path
	var old_settings: Dictionary = manager.get_settings()
	var user_config := _bytes("user://settings.cfg")
	var user_save := _bytes("user://savegame.sav")
	var test_path := "res://.godot/audio-settings-%s.cfg" % DisplayServer.get_name()
	manager.config_path = test_path
	var legacy := ConfigFile.new()
	legacy.set_value("meta","version",1)
	legacy.set_value("graphics","volumetric_fog",false)
	_check(legacy.save(test_path) == OK and manager.load_settings() == OK, "historical version-one config without audio loads")
	_check(manager.get_settings().master_volume == 1.0 and manager.get_settings().world_sfx_volume == 1.0 and not manager.get_settings().volumetric_fog, "migration preserves graphics and defaults both new audio preferences")
	_check(is_equal_approx(_db("Master"),0.0) and is_equal_approx(_db("WorldSFX"),-3.0), "100 percent preserves the original master and WorldSFX mix")
	for invalid: Variant in [true,"0.5",-0.1,1.1,NAN,INF,Vector2.ZERO]:
		var normalized := Settings.normalize_settings({"master_volume":invalid,"world_sfx_volume":0.25})
		_check(normalized.master_volume == 1.0 and normalized.world_sfx_volume == 0.25, "invalid volume defaults independently: " + str(invalid))
	var values: Dictionary = manager.get_settings()
	values.master_volume = 0.5
	values.world_sfx_volume = 0.25
	_check(manager.apply_settings(values) == OK, "Apply saves both audio preferences")
	_check(absf(_db("Master") - linear_to_db(0.5)) < 0.001 and absf(_db("WorldSFX") - (-3.0 + linear_to_db(0.25))) < 0.001 and not _muted("Master") and not _muted("WorldSFX"), "independent bus gains apply without overwriting the existing effects mix")
	var saved := ConfigFile.new()
	_check(saved.load(test_path) == OK and saved.get_value("audio","master_volume") == 0.5 and saved.get_value("audio","world_sfx_volume") == 0.25, "ConfigFile stores both values in a separate audio section")
	manager.apply_settings(Settings.DEFAULTS,false)
	_check(manager.load_settings() == OK and manager.get_settings().master_volume == 0.5 and manager.get_settings().world_sfx_volume == 0.25, "reload restores saved audio instead of world-state defaults")
	AudioServer.remove_bus(AudioServer.get_bus_index("WorldSFX"))
	manager.apply_audio_buses()
	_check(AudioServer.get_bus_index("WorldSFX") < 0, "early preference application tolerates the effects bus not existing yet")
	var extra: Node = load("res://scenes/audio_manager.tscn").instantiate()
	root.add_child(extra)
	_check(absf(_db("WorldSFX") - (-3.0 + linear_to_db(0.25))) < 0.001, "later audio-manager creation reapplies preferences after preparing buses")
	extra.free()
	paused = true
	values.master_volume = 0.0
	values.world_sfx_volume = 0.5
	_check(manager.apply_settings(values,false) == OK and _muted("Master") and not _muted("WorldSFX") and is_finite(_db("Master")), "zero master volume mutes all sound safely while paused")
	values.master_volume = 0.5
	values.world_sfx_volume = 0.0
	_check(manager.apply_settings(values,false) == OK and not _muted("Master") and _muted("WorldSFX") and is_finite(_db("WorldSFX")), "unmuting master and muting only effects are independent")
	var before: Dictionary = manager.get_settings()
	var before_master := _db("Master")
	var before_sfx := _db("WorldSFX")
	manager.config_path = "user://missing-audio-parent-%d/settings.cfg" % Time.get_ticks_usec()
	_check(manager.apply_settings(Settings.DEFAULTS) != OK and manager.get_settings() == before and _db("Master") == before_master and _db("WorldSFX") == before_sfx and _muted("WorldSFX"), "failed persistence leaves both bus levels and mute state unchanged")
	manager.config_path = test_path
	manager.apply_settings(Settings.DEFAULTS,false)
	paused = false
	if DisplayServer.get_name() != "headless": await _ui(test_path)
	manager.config_path = old_path
	manager.apply_settings(old_settings,false)
	paused = false
	_check(_bytes("user://settings.cfg") == user_config and _bytes("user://savegame.sav") == user_save, "audio tests never modify player preferences or saved world")
	for suffix in ["",".tmp"]:
		if FileAccess.file_exists(test_path + suffix): DirAccess.remove_absolute(test_path + suffix)
	print("%s: audio settings (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)

func _key(key: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
func _click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
func _ui(test_path: String) -> void:
	root.size = Vector2i(1280,800)
	var panel := load("res://scenes/settings_menu.tscn").instantiate() as SettingsMenu
	root.add_child(panel)
	panel.back_requested.connect(panel.close)
	panel.open()
	paused = true
	await process_frame
	await process_frame # Let the menu's deferred entry focus complete first.
	var master := panel.get_control(&"master_volume") as HSlider
	var effects := panel.get_control(&"world_sfx_volume") as HSlider
	var scroll := panel.get_node("Card/Content/Scroll") as ScrollContainer
	scroll.ensure_control_visible(master)
	master.grab_focus()
	await _key(KEY_HOME)
	_check(master.value == 0.0 and panel.has_unsaved_changes() and manager.get_settings().master_volume == 1.0 and not _muted("Master"), "real keyboard slider edits only the draft while paused")
	await _click(panel.get_control(&"apply"))
	_check(manager.get_settings().master_volume == 0.0 and _muted("Master") and not panel.has_unsaved_changes() and paused, "real Apply persists and mutes audio without resuming the game")
	scroll.ensure_control_visible(effects)
	effects.grab_focus()
	await _key(KEY_HOME)
	_check(effects.value == 0.0 and not _muted("WorldSFX"), "effects slider draft cannot mute the active effects bus")
	await _click(panel.get_control(&"back"))
	panel.open()
	_check(effects.value == 100.0 and master.value == 0.0 and not panel.has_unsaved_changes(), "Back discards uncommitted effects volume and reopening restores saved master mute")
	await process_frame
	await process_frame
	master.grab_focus()
	await _key(KEY_END)
	effects.grab_focus()
	await _key(KEY_HOME)
	for index in range(25): await _key(KEY_RIGHT)
	_check(effects.value == 25.0 and panel.get_node("Card/Content/Scroll/Fields/WorldSFXVolumeLabel").text.contains("25%"), "keyboard steps and percentage label expose exact effects volume")
	await _click(panel.get_control(&"apply"))
	_check(not _muted("Master") and manager.get_settings().world_sfx_volume == 0.25 and absf(_db("WorldSFX") - (-3.0 + linear_to_db(0.25))) < 0.001, "real Apply restores master and changes only effects gain")
	manager.config_path = "user://missing-audio-ui-parent-%d/settings.cfg" % Time.get_ticks_usec()
	master.grab_focus()
	await _key(KEY_HOME)
	await _click(panel.get_control(&"apply"))
	_check(not _muted("Master") and manager.get_settings().master_volume == 1.0 and manager.get_settings().world_sfx_volume == 0.25 and panel.has_unsaved_changes() and not str(manager.last_error).is_empty(), "UI reports failed save and preserves active audio")
	manager.config_path = test_path
	panel.close()
	panel.open()
	_check(master.value == 100.0 and effects.value == 25.0, "reopened audio sliders show the exact committed mix after a failed draft")
	for resolution: Vector2i in [Vector2i(800,600),Vector2i(1280,800)]:
		root.size = resolution
		await process_frame
		await process_frame
		scroll.ensure_control_visible(effects)
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_node("Card").get_global_rect()) and panel.get_control(&"apply").is_visible_in_tree() and panel.get_control(&"back").is_visible_in_tree(), "audio section scrolls while persistent action buttons fit " + str(resolution))
	for index in range(8):
		await process_frame
		await RenderingServer.frame_post_draw
	_check(master.value == 100.0 and effects.value == 25.0, "viewport resizing preserves both displayed volume preferences")
	var screenshot := root.get_texture().get_image()
	var colors: Dictionary = {}
	for y in range(0,screenshot.get_height(),32):
		for x in range(0,screenshot.get_width(),32): colors[screenshot.get_pixel(x,y).to_html()] = true
	_check(colors.size() > 8, "GPU screenshot contains rendered controls after the display resize settles")
	_check(screenshot.save_png("res://output/audio-settings.png") == OK, "GPU captures applied audio controls with percentages")
	panel.free()
