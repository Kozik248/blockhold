extends SceneTree
## Configuration validation, transactional Apply, renderer state and scene resets.
## No write is ever made to user://settings.cfg or user://savegame.sav.

const TEST_PATH := "res://.godot/settings-manager-test.cfg"
var _test_path := TEST_PATH
const INVALID_PATH := "res://.godot/settings-missing-parent-test/settings.cfg"
const DEFAULTS := {"window_mode": 2, "resolution": Vector2i(1280, 800),
	"vsync": 1, "anti_aliasing": 0, "shadow_quality": 2,
	"ssao": true, "volumetric_fog": true, "master_volume": 1.0, "world_sfx_volume": 1.0, "music_volume": 0.6, "ui_scale": 1.0, "camera_invert_y": false, "camera_keys": preload("res://scripts/system/camera_bindings.gd").DEFAULTS}
var _checks := 0
var _failures := 0
var _manager: Node
var _original_path := ""
var _original_settings: Dictionary
var _user_config_before: PackedByteArray
var _user_save_before: PackedByteArray
var _applied_signals := 0


func _initialize() -> void:
	if DisplayServer.get_name() != "headless":
		_test_path = "res://.godot/settings-manager-render-test.cfg"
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


func _set_config_value(config: ConfigFile, key: String, value: Variant) -> void:
	for section: String in config.get_sections():
		if config.has_section_key(section, key):
			config.set_value(section, key, value)
			return
	_check(false, "persisted config contains expected key: " + key)


func _run() -> void:
	_manager = root.get_node_or_null("SettingsManager")
	_check(_manager != null and root.get_node_or_null("SaveManager") != null,
		"independent settings and saved-game autoloads are registered")
	if _manager == null:
		quit(1)
		return
	_original_path = _manager.config_path
	_original_settings = _manager.get_settings()
	_user_config_before = _bytes("user://settings.cfg")
	_user_save_before = _bytes("user://savegame.sav")
	var save_manager: Node = root.get_node("SaveManager")
	var save_path_before: String = save_manager.save_path
	var save_error_before: int = save_manager.last_error
	var pending_before: bool = save_manager.has_pending_load()
	_manager.config_path = _test_path
	_remove_test_files()
	_manager.settings_applied.connect(func(_values: Dictionary): _applied_signals += 1)
	_check(_manager.process_mode == Node.PROCESS_MODE_ALWAYS, "settings autoload remains usable during pause")
	_check(_manager.load_settings() == OK and _manager.get_settings() == DEFAULTS,
		"missing config loads complete defaults without error")
	_check(not FileAccess.file_exists(_test_path), "missing config is not silently written at startup")
	var preferences := {"window_mode": 2, "resolution": Vector2i(1920, 1080),
		"vsync": 0, "anti_aliasing": 3, "shadow_quality": 0,
		"ssao": false, "volumetric_fog": false, "master_volume": 1.0, "world_sfx_volume": 1.0, "music_volume": 0.6, "ui_scale": 1.0, "camera_invert_y": false, "camera_keys": preload("res://scripts/system/camera_bindings.gd").DEFAULTS}
	var signal_before := _applied_signals
	_check(_manager.apply_settings(preferences) == OK, "Apply persists a complete valid configuration")
	_check(_applied_signals == signal_before + 1, "successful Apply publishes exactly one settings snapshot")
	_check(_manager.get_settings() == preferences, "requested settings are normalized and retained")
	_check(FileAccess.file_exists(_test_path), "ConfigFile save uses the isolated test path")
	var exposed: Dictionary = _manager.get_settings()
	exposed.ssao = true
	_check(not _manager.get_settings().ssao, "get_settings returns independent data instead of mutable manager state")
	_check(_manager.apply_settings(DEFAULTS, false) == OK, "transient Apply can change active settings without writing config")
	_check(_manager.load_settings() == OK and _manager.get_settings() == preferences,
		"configuration roundtrip restores all display and graphics fields")
	_check(root.msaa_3d == Viewport.MSAA_4X and not root.use_taa,
		"MSAA 4x updates root viewport and excludes TAA")
	_check(_manager.shadow_atlas_size == 1024, "Low selects the 1024 directional-shadow atlas")
	if DisplayServer.get_name() != "headless":
		_check(root.mode == Window.MODE_WINDOWED and not root.borderless,
			"Windowed leaves exclusive mode and removes the borderless flag")
		var available := DisplayServer.screen_get_usable_rect(root.current_screen).size
		var expected_size := Vector2i(1920, 1080).min((available - Vector2i(48, 64)).max(Vector2i(640, 480)))
		_check(root.size == expected_size, "Windowed applies resolution with the documented monitor-fit constraint")
		_check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "Off applies native V-Sync mode")
	var capabilities: Dictionary = _manager.get_capabilities()
	for key: String in ["taa", "ssao", "volumetric_fog", "adaptive_vsync"]:
		_check(capabilities.has(key) and typeof(capabilities[key]) == TYPE_BOOL,
			"capabilities provide a renderer/display support flag: " + key)
	# A malformed field must not suppress neighboring valid entries.
	var config := ConfigFile.new()
	_check(config.load(_test_path) == OK, "the saved file is a readable native ConfigFile")
	_set_config_value(config, "window_mode", 17)
	_set_config_value(config, "resolution", Vector2i(-8, 99999))
	_set_config_value(config, "vsync", "enabled")
	_set_config_value(config, "anti_aliasing", -1)
	_set_config_value(config, "shadow_quality", "ultra")
	_set_config_value(config, "ssao", "false")
	config.set_value("unrecognized", "future_option", 99)
	_check(config.save(_test_path) == OK, "mixed invalid configuration fixture writes only test config")
	_check(_manager.load_settings() == OK, "parseable invalid fields are safely defaulted")
	var mixed: Dictionary = _manager.get_settings()
	for key: String in ["window_mode", "resolution", "vsync", "anti_aliasing", "shadow_quality", "ssao"]:
		_check(mixed[key] == DEFAULTS[key], "invalid field receives only its own default: " + key)
	_check(not mixed.volumetric_fog, "neighboring valid disabled fog is preserved during field validation")
	_check(not mixed.has("future_option"), "unknown configuration keys do not leak into active settings")
	# A syntactically broken cfg reports its error but still starts with defaults.
	var broken := FileAccess.open(_test_path, FileAccess.WRITE)
	_check(broken != null, "corrupt fixture opens only the test config")
	broken.store_string("[display\nwindow_mode = ???\n")
	broken.close()
	_check(_manager.load_settings() != OK, "corrupt ConfigFile reports a parse failure")
	_check(_manager.get_settings() == DEFAULTS and not str(_manager.last_error).is_empty(),
		"corrupt config applies complete safe defaults and retains a readable error")
	# Apply writes first: an inaccessible path must not partially change the game.
	_manager.config_path = INVALID_PATH
	var before: Dictionary = _manager.get_settings()
	var atlas_before: int = _manager.shadow_atlas_size
	var msaa_before: int = root.msaa_3d
	var taa_before: bool = root.use_taa
	signal_before = _applied_signals
	_check(_manager.apply_settings(preferences) != OK, "unwritable config destination causes Apply to fail")
	_check(_manager.get_settings() == before and _applied_signals == signal_before,
		"failed persistence preserves current preferences and emits no applied signal")
	_check(root.msaa_3d == msaa_before and root.use_taa == taa_before and _manager.shadow_atlas_size == atlas_before,
		"failed Apply also leaves effective viewport and directional-shadow state unchanged")
	_check(not FileAccess.file_exists(INVALID_PATH), "failed Apply does not create a misleading config")
	_manager.config_path = _test_path
	# Test exclusivity across every AA transition and capability-safe TAA.
	for mode: int in [2, 1, 3, 0]:
		var values := DEFAULTS.duplicate()
		values.anti_aliasing = mode
		_check(_manager.apply_settings(values, false) == OK, "AA mode can be applied: %d" % mode)
		_check(root.use_taa == (mode == 1 and capabilities.taa), "TAA effective state respects support: %d" % mode)
		var expected_msaa := Viewport.MSAA_DISABLED
		if mode == 2:
			expected_msaa = Viewport.MSAA_2X
		elif mode == 3:
			expected_msaa = Viewport.MSAA_4X
		_check(root.msaa_3d == expected_msaa, "MSAA is disabled for TAA/Off and matches selected level: %d" % mode)
		_check(_manager.get_settings().anti_aliasing == mode, "unsupported renderer preserves requested AA preference: %d" % mode)
	for quality: int in [0, 1, 2]:
		var values := DEFAULTS.duplicate()
		values.shadow_quality = quality
		_manager.apply_settings(values, false)
		_check(_manager.shadow_atlas_size == [1024, 2048, 4096][quality], "all directional shadow levels map to atlas sizes: %d" % quality)
	if DisplayServer.get_name() != "headless":
		for mode: int in [1, 0, 2]:
			var values := DEFAULTS.duplicate()
			values.window_mode = mode
			_manager.apply_settings(values, false)
			await process_frame
			if mode == 1:
				# Windows suppresses decorations through fullscreen mode; its
				# separate stored borderless flag need not be true in this mode.
				_check(root.mode == Window.MODE_FULLSCREEN,
					"Borderless uses normal desktop fullscreen without exclusive ownership")
				_check(root.size == DisplayServer.screen_get_size(root.current_screen),
					"Borderless fills the selected display")
			elif mode == 0:
				_check(root.mode == Window.MODE_EXCLUSIVE_FULLSCREEN, "Exclusive uses the engine's dedicated exclusive mode")
			else:
				_check(root.mode == Window.MODE_WINDOWED and not root.borderless,
					"switching from exclusive to Windowed restores normal framing")
		var adaptive := DEFAULTS.duplicate()
		adaptive.vsync = 2
		_manager.apply_settings(adaptive, false)
		var expected_vsync := DisplayServer.VSYNC_ADAPTIVE if capabilities.adaptive_vsync else DisplayServer.VSYNC_ENABLED
		_check(DisplayServer.window_get_vsync_mode() == expected_vsync,
			"Adaptive selects native support or the explicit On fallback")
	# Scene-local duplicated environments must receive manager preferences at ready.
	var no_effects := DEFAULTS.duplicate()
	no_effects.ssao = false
	no_effects.volumetric_fog = false
	_check(_manager.apply_settings(no_effects, false) == OK, "graphics effects can be disabled before creating the world")
	_check(change_scene_to_file("res://scenes/main.tscn") == OK, "lighting fixture opens the real gameplay scene")
	await process_frame
	await process_frame
	var game := current_scene
	var world: Node = game.get_node("VoxelWorldManager")
	while world.is_world_loading():
		await process_frame
	world.get_enemy_spawner().spawning_enabled = false
	for worker: Node in world.get_workers():
		worker.autonomy_enabled = false
	var environment: Environment = game.get_node("WorldEnvironment").environment
	_check(not environment.ssao_enabled and not environment.volumetric_fog_enabled,
		"new duplicated Environment receives disabled effects immediately")
	_check(not game.get_node("IslandLighting/VoidFog").visible, "local fog geometry also respects disabled effects")
	_manager.apply_settings(DEFAULTS, false)
	_check(environment.ssao_enabled == capabilities.ssao
		and environment.volumetric_fog_enabled == capabilities.volumetric_fog,
		"registered existing lighting receives live settings changes within renderer capabilities")
	_manager.apply_settings(no_effects, false)
	world.preset = 3
	world._generate_demo()
	_check(not environment.ssao_enabled and not environment.volumetric_fog_enabled,
		"regeneration cannot overwrite disabled graphics preferences")
	world.preset = 7
	world._generate_demo()
	_check(not environment.ssao_enabled and not environment.volumetric_fog_enabled
		and not game.get_node("IslandLighting/VoidFog").visible,
		"returning to a floating island also preserves disabled fog and SSAO")
	_check(_bytes("user://settings.cfg") == _user_config_before and _bytes("user://savegame.sav") == _user_save_before,
		"isolated config tests preserve both real user settings and saved game byte-for-byte")
	_check(save_manager.save_path == save_path_before and save_manager.last_error == save_error_before
		and save_manager.has_pending_load() == pending_before,
		"SettingsManager never mutates SaveManager state")
	_manager.config_path = _original_path
	_manager.apply_settings(_original_settings, false)
	_remove_test_files()
	paused = false
	print("%s: settings manager (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
