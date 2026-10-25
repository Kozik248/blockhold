extends Node
## Autoload SettingsManager. Preferencje gracza nie należą do zapisu świata.
## ConfigFile zawiera tylko prostą, walidowaną konfigurację; silnik zmieniamy
## dopiero po udanym zapisie, na głównym wątku, również podczas pauzy.

signal settings_applied(values: Dictionary)

const CameraBindings = preload("res://scripts/system/camera_bindings.gd")

enum WindowMode { EXCLUSIVE_FULLSCREEN, BORDERLESS, WINDOWED }
enum VSyncMode { DISABLED, ENABLED, ADAPTIVE }
enum AntiAliasing { DISABLED, TAA, MSAA_2X, MSAA_4X }
enum ShadowQuality { LOW, MEDIUM, HIGH }

const FORMAT_VERSION := 1
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const UI_SCALES := [0.75, 1.0, 1.25, 1.5]
const UI_KEYS := ["ui_scale"]
const SHADOW_SIZES := [1024, 2048, 4096]
const DEFAULTS := {
	"window_mode": WindowMode.WINDOWED, "resolution": Vector2i(1280, 800),
	"vsync": VSyncMode.ENABLED, "anti_aliasing": AntiAliasing.DISABLED,
	"shadow_quality": ShadowQuality.HIGH, "ssao": true, "volumetric_fog": true,
	"master_volume": 1.0, "world_sfx_volume": 1.0, "music_volume": 0.6,
	"camera_invert_y": false, "camera_keys": CameraBindings.DEFAULTS, "ui_scale": 1.0,
}
const DISPLAY_KEYS := ["window_mode", "resolution", "vsync"]
const GRAPHICS_KEYS := ["anti_aliasing", "shadow_quality", "ssao", "volumetric_fog"]
const AUDIO_KEYS := ["master_volume", "world_sfx_volume", "music_volume"]
const CONTROL_KEYS := ["camera_invert_y", "camera_keys"]

@export var config_path := "user://settings.cfg"
var last_error := ""
var last_apply_notice := ""
var shadow_atlas_size := -1
var effective_vsync := DisplayServer.VSYNC_ENABLED
var effective_window_size := Vector2i.ZERO
var _settings: Dictionary = DEFAULTS.duplicate(true)
var _lighting: Array[WeakRef] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


func get_settings() -> Dictionary:
	return _settings.duplicate(true) # Szkic panelu nie może zmienić live configu.


func load_settings() -> Error:
	last_error = ""
	var config := ConfigFile.new()
	var values: Dictionary = DEFAULTS.duplicate(true)
	var error: Error = OK
	if FileAccess.file_exists(config_path):
		error = config.load(config_path)
		if error == OK:
			var version: Variant = config.get_value("meta", "version", FORMAT_VERSION)
			if typeof(version) != TYPE_INT or version != FORMAT_VERSION:
				error = ERR_FILE_UNRECOGNIZED
			else:
				for key: String in DISPLAY_KEYS:
					values[key] = config.get_value("display", key, DEFAULTS[key])
				for key: String in GRAPHICS_KEYS:
					values[key] = config.get_value("graphics", key, DEFAULTS[key])
				for key: String in AUDIO_KEYS:
					values[key] = config.get_value("audio", key, DEFAULTS[key])
				for key: String in UI_KEYS:
					values[key] = config.get_value("interface", key, DEFAULTS[key])
				for key: String in CONTROL_KEYS:
					values[key] = config.get_value("controls", key, DEFAULTS[key])
		if error != OK:
			last_error = "Nie udało się wczytać ustawień. Przywrócono wartości domyślne."
	# Brak pierwszego configu nie jest błędem i nie tworzy pliku automatycznie.
	_settings = normalize_settings(values)
	_apply_engine(true)
	settings_applied.emit(get_settings())
	return error


func apply_settings(values: Dictionary, persist: bool = true) -> Error:
	last_error = ""
	var candidate := normalize_settings(values)
	if persist:
		var error := _write_config(candidate)
		if error != OK:
			last_error = "Nie udało się zapisać ustawień. Poprzednie ustawienia pozostają aktywne."
			return error
	var previous := _settings
	_settings = candidate
	# Zmiana samego SSAO nie przełącza okna fullscreen w okno i z powrotem.
	var display_changed: bool = previous.window_mode != candidate.window_mode \
		or (candidate.window_mode == WindowMode.WINDOWED and previous.resolution != candidate.resolution)
	_apply_engine(display_changed)
	settings_applied.emit(get_settings())
	return OK


static func normalize_settings(values: Dictionary) -> Dictionary:
	var normalized: Dictionary = DEFAULTS.duplicate(true)
	for entry: Array in [["window_mode", 3], ["vsync", 3], ["anti_aliasing", 4], ["shadow_quality", 3]]:
		var key: String = entry[0]
		var value: Variant = values.get(key, DEFAULTS[key])
		if typeof(value) == TYPE_INT and value >= 0 and value < entry[1]:
			normalized[key] = value
	var resolution: Variant = values.get("resolution", DEFAULTS.resolution)
	if typeof(resolution) == TYPE_VECTOR2I and resolution in RESOLUTIONS:
		normalized.resolution = resolution
	for key: String in ["ssao", "volumetric_fog", "camera_invert_y"]:
		if typeof(values.get(key)) == TYPE_BOOL:
			normalized[key] = values[key]
	for key: String in AUDIO_KEYS:
		var value: Variant = values.get(key, DEFAULTS[key])
		if (value is float or value is int) and is_finite(float(value)) and value >= 0.0 and value <= 1.0:
			normalized[key] = float(value)
	var ui_scale: Variant = values.get("ui_scale", 1.0)
	if (ui_scale is float or ui_scale is int) and float(ui_scale) in UI_SCALES:
		normalized.ui_scale = float(ui_scale)
	normalized.camera_keys = CameraBindings.normalize(values.get("camera_keys"))
	return normalized


func _write_config(values: Dictionary) -> Error:
	var config := ConfigFile.new()
	config.set_value("meta", "version", FORMAT_VERSION)
	for key: String in DISPLAY_KEYS:
		config.set_value("display", key, values[key])
	for key: String in GRAPHICS_KEYS:
		config.set_value("graphics", key, values[key])
	for key: String in AUDIO_KEYS:
		config.set_value("audio", key, values[key])
	for key: String in UI_KEYS:
		config.set_value("interface", key, values[key])
	for key: String in CONTROL_KEYS:
		config.set_value("controls", key, values[key])
	# Ten sam katalog pozwala podmienić kompletny plik przez rename. Stary cfg
	# pozostaje nienaruszony, gdy zapisu szkicu lub rename nie uda się wykonać.
	var destination := ProjectSettings.globalize_path(config_path)
	var temporary := destination + ".tmp"
	var error := config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, destination)
	if error != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return error


func get_capabilities() -> Dictionary:
	var renderer := RenderingServer.get_current_rendering_method()
	var headless := DisplayServer.get_name() == "headless"
	var forward_plus := not headless and renderer == "forward_plus"
	return {"taa": forward_plus, "ssao": forward_plus, "volumetric_fog": forward_plus,
		"adaptive_vsync": not headless and renderer != "gl_compatibility" \
			and DisplayServer.has_feature(DisplayServer.FEATURE_SWAP_BUFFERS),
		"renderer": renderer, "headless": headless}


func _apply_engine(update_window: bool) -> void:
	last_apply_notice = ""
	CameraBindings.apply_mapping(_settings.camera_keys)
	apply_audio_buses()
	var capabilities := get_capabilities()
	if not capabilities.headless:
		if update_window:
			_apply_window()
		var requested: DisplayServer.VSyncMode = _settings.vsync
		if requested == DisplayServer.VSYNC_ADAPTIVE and not capabilities.adaptive_vsync:
			requested = DisplayServer.VSYNC_ENABLED
		DisplayServer.window_set_vsync_mode(requested, get_window().get_window_id())
		effective_vsync = DisplayServer.window_get_vsync_mode(get_window().get_window_id())
		if effective_vsync != _settings.vsync:
			_append_notice("Sterownik zastosował dostępny tryb V-Sync.")
	var window := get_window()
	if not is_equal_approx(window.content_scale_factor, float(_settings.ui_scale)):
		window.content_scale_factor = float(_settings.ui_scale)
	var viewport := get_viewport()
	# Każdy wybór jest wyłączny: TAA i MSAA nigdy nie pozostają razem aktywne.
	viewport.use_taa = false
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	match int(_settings.anti_aliasing):
		AntiAliasing.TAA:
			viewport.use_taa = capabilities.taa
		AntiAliasing.MSAA_2X:
			viewport.msaa_3d = Viewport.MSAA_2X
		AntiAliasing.MSAA_4X:
			viewport.msaa_3d = Viewport.MSAA_4X
	var requested_shadow_size: int = SHADOW_SIZES[_settings.shadow_quality]
	if requested_shadow_size != shadow_atlas_size:
		RenderingServer.directional_shadow_atlas_set_size(requested_shadow_size, true)
		shadow_atlas_size = requested_shadow_size
	_apply_lighting(capabilities)


## AudioManager creates WorldSFX after this autoload has read preferences.
## Called again after bus creation, without rewriting config or window state.
func apply_audio_buses() -> void:
	for entry: Array in [[&"Master", "master_volume", 0.0], [&"WorldSFX", "world_sfx_volume", -3.0], [&"Music", "music_volume", -10.0]]:
		var bus := AudioServer.get_bus_index(entry[0])
		if bus < 0: continue
		var volume := float(_settings[entry[1]])
		AudioServer.set_bus_volume_db(bus, float(entry[2]) + linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(bus, volume <= 0.0)


func _apply_window() -> void:
	var window := get_window()
	window.min_size = Vector2i(640, 480)
	match int(_settings.window_mode):
		WindowMode.EXCLUSIVE_FULLSCREEN:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		WindowMode.BORDERLESS:
			# Zwykły fullscreen: rozmiar pulpitu, bez ramek, bez exclusive.
			window.mode = Window.MODE_FULLSCREEN
		WindowMode.WINDOWED:
			window.mode = Window.MODE_WINDOWED
			window.borderless = false # Powrót do dekorowanego okna systemowego.
			var area := DisplayServer.screen_get_usable_rect(window.current_screen)
			var requested: Vector2i = _settings.resolution
			var size := requested
			if area.size.x > 0 and area.size.y > 0:
				# Zostaw przestrzeń dla dekoracji systemowych. Preferowana
				# rozdzielczość w cfg nadal jest zapamiętana dla większego monitora.
				size = requested.min((area.size - Vector2i(48, 64)).max(Vector2i(640, 480)))
			window.size = size
			if area.size.x > 0 and area.size.y > 0:
				window.position = area.position + (area.size - size) / 2
			if size != requested:
				_append_notice("Dopasowano rozmiar okna do dostępnego miejsca na monitorze.")
	effective_window_size = window.size


func _append_notice(message: String) -> void:
	last_apply_notice += (" " if not last_apply_notice.is_empty() else "") + message


func register_lighting(controller: Node) -> void:
	if not is_instance_valid(controller) or not controller.has_method("apply_graphics_settings"):
		return
	for entry in _lighting:
		if entry.get_ref() == controller:
			controller.apply_graphics_settings(get_settings(), get_capabilities())
			return
	_lighting.append(weakref(controller))
	controller.apply_graphics_settings(get_settings(), get_capabilities())


func unregister_lighting(controller: Node) -> void:
	for index in range(_lighting.size() - 1, -1, -1):
		var node: Node = _lighting[index].get_ref()
		if not is_instance_valid(node) or node == controller:
			_lighting.remove_at(index)


func _apply_lighting(capabilities: Dictionary) -> void:
	for index in range(_lighting.size() - 1, -1, -1):
		var controller: Node = _lighting[index].get_ref()
		if not is_instance_valid(controller) or not controller.is_inside_tree():
			_lighting.remove_at(index)
		else:
			controller.apply_graphics_settings(get_settings(), capabilities)
