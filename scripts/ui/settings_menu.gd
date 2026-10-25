class_name SettingsMenu
extends Control
## Uniwersalny panel opcji. ESC obsługuje menu, które otworzyło ten panel.
## Zmienione pola są szkicem; dopiero „Zastosuj” zmienia silnik i plik .cfg.

signal back_requested

const CameraBindings = preload("res://scripts/system/camera_bindings.gd")
const MenuTheme = preload("res://scripts/ui/game_menu_theme.gd")
const UI_SCALES := [0.75, 1.0, 1.25, 1.5]
const WINDOWED := 2
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]

var _draft: Dictionary = {}
var _saved: Dictionary = {}
var _capabilities: Dictionary = {}
var _syncing := false
var _capture_action := ""
var _binding_buttons: Dictionary = {}
var _reset_keys: Button

@onready var _card: PanelContainer = $Card
@onready var _fields: VBoxContainer = $Card/Content/Scroll/Fields
@onready var _ui_scale: OptionButton = $Card/Content/Scroll/Fields/UIScale
@onready var _window_mode: OptionButton = $Card/Content/Scroll/Fields/WindowMode
@onready var _resolution: OptionButton = $Card/Content/Scroll/Fields/Resolution
@onready var _vsync: OptionButton = $Card/Content/Scroll/Fields/VSync
@onready var _anti_aliasing: OptionButton = $Card/Content/Scroll/Fields/AntiAliasing
@onready var _shadow_quality: OptionButton = $Card/Content/Scroll/Fields/ShadowQuality
@onready var _ssao: CheckButton = $Card/Content/Scroll/Fields/SSAO
@onready var _fog: CheckButton = $Card/Content/Scroll/Fields/VolumetricFog
@onready var _master_volume: HSlider = $Card/Content/Scroll/Fields/MasterVolume
@onready var _world_sfx_volume: HSlider = $Card/Content/Scroll/Fields/WorldSFXVolume
@onready var _music_volume: HSlider = $Card/Content/Scroll/Fields/MusicVolume
@onready var _camera_invert_y: CheckButton = $Card/Content/Scroll/Fields/CameraInvertY
@onready var _note: Label = $Card/Content/Scroll/Fields/CapabilityNote
@onready var _apply_button: Button = $Card/Content/Actions/Apply
@onready var _back_button: Button = $Card/Content/Actions/Back
@onready var _status: Label = $Card/Content/Status


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = MenuTheme.create()
	# Dropdowny i przełączniki korzystają z tej samej palety co pozostałe menu.
	for style_name in ["normal", "hover", "pressed", "focus"]:
		theme.set_stylebox(style_name, "OptionButton", theme.get_stylebox(style_name, "Button"))
	theme.set_color("font_color", "OptionButton", MenuTheme.TEXT)
	theme.set_color("font_disabled_color", "OptionButton", MenuTheme.MUTED)
	theme.set_color("font_color", "CheckButton", MenuTheme.TEXT)
	theme.set_color("font_disabled_color", "CheckButton", MenuTheme.MUTED)
	_card.add_theme_stylebox_override("panel", MenuTheme.box(Color("0d1721"), Color("405362"), 24))
	_create_binding_controls()
	_populate_options()
	_ui_scale.item_selected.connect(_on_option_selected.bind("ui_scale"))
	_window_mode.item_selected.connect(_on_option_selected.bind("window_mode"))
	_resolution.item_selected.connect(_on_option_selected.bind("resolution"))
	_vsync.item_selected.connect(_on_option_selected.bind("vsync"))
	_anti_aliasing.item_selected.connect(_on_option_selected.bind("anti_aliasing"))
	_shadow_quality.item_selected.connect(_on_option_selected.bind("shadow_quality"))
	_ssao.toggled.connect(_on_check_toggled.bind("ssao"))
	_fog.toggled.connect(_on_check_toggled.bind("volumetric_fog"))
	_master_volume.value_changed.connect(_on_volume_changed.bind("master_volume"))
	_world_sfx_volume.value_changed.connect(_on_volume_changed.bind("world_sfx_volume"))
	_music_volume.value_changed.connect(_on_volume_changed.bind("music_volume"))
	_camera_invert_y.toggled.connect(_on_check_toggled.bind("camera_invert_y"))
	_apply_button.pressed.connect(apply)
	_back_button.pressed.connect(func() -> void: back_requested.emit())
	resized.connect(_fit_panel)
	_configure_focus()
	_fit_panel.call_deferred()


func _manager() -> Node:
	return get_node_or_null("/root/SettingsManager")


func _populate_options() -> void:
	for scale_value: float in UI_SCALES: _ui_scale.add_item("%d%%" % roundi(scale_value * 100.0))
	for label_text in ["Pełny ekran (Exclusive)", "Okno bez ramek (Borderless)", "Okno (Windowed)"]:
		_window_mode.add_item(label_text)
	for resolution: Vector2i in RESOLUTIONS:
		_resolution.add_item(_resolution_text(resolution))
		_resolution.set_item_metadata(_resolution.item_count - 1, resolution)
	for label_text in ["Wyłączony", "Włączony", "Adaptacyjny"]:
		_vsync.add_item(label_text)
	for label_text in ["Wyłączone", "TAA — temporalne", "MSAA 2×", "MSAA 4×"]:
		_anti_aliasing.add_item(label_text)
	for label_text in ["Niska — 1024", "Średnia — 2048", "Wysoka — 4096"]:
		_shadow_quality.add_item(label_text)


func _resolution_text(value: Vector2i) -> String:
	return "%d × %d" % [value.x, value.y]


func open() -> void:
	_reload_values()
	show()
	_fit_panel()
	_ui_scale.grab_focus.call_deferred()


func close() -> void:
	_capture_action = ""
	hide()
	_draft.clear()
	_saved.clear()


func has_unsaved_changes() -> bool:
	return not _draft.is_empty() and _draft != _saved


func _reload_values() -> void:
	_capture_action = ""
	var manager := _manager()
	if manager == null:
		_apply_button.disabled = true
		_status.text = "Menedżer ustawień jest niedostępny."
		_status.add_theme_color_override("font_color", MenuTheme.RED)
		return
	_saved = manager.get_settings().duplicate(true)
	_draft = _saved.duplicate(true)
	_capabilities = manager.get_capabilities()
	_sync_controls()
	_status.text = "Zmiany zatwierdzisz przyciskiem Zastosuj."
	_status.add_theme_color_override("font_color", MenuTheme.MUTED)


func _sync_controls() -> void:
	_syncing = true
	_ui_scale.select(UI_SCALES.find(float(_draft.get("ui_scale", 1.0))))
	_window_mode.select(int(_draft.get("window_mode", WINDOWED)))
	# Zachowujemy także poprawną niestandardową rozdzielczość z pliku konfiguracyjnego.
	while _resolution.item_count > RESOLUTIONS.size():
		_resolution.remove_item(_resolution.item_count - 1)
	var requested: Vector2i = _draft.get("resolution", Vector2i(1280, 800))
	var resolution_index := RESOLUTIONS.find(requested)
	if resolution_index < 0:
		_resolution.add_item(_resolution_text(requested))
		resolution_index = _resolution.item_count - 1
		_resolution.set_item_metadata(resolution_index, requested)
	_resolution.select(resolution_index)
	_vsync.select(int(_draft.get("vsync", 1)))
	_anti_aliasing.select(int(_draft.get("anti_aliasing", 0)))
	_shadow_quality.select(int(_draft.get("shadow_quality", 2)))
	_ssao.set_pressed_no_signal(bool(_draft.get("ssao", true)))
	_fog.set_pressed_no_signal(bool(_draft.get("volumetric_fog", true)))
	_master_volume.set_value_no_signal(float(_draft.get("master_volume", 1.0)) * 100.0)
	_world_sfx_volume.set_value_no_signal(float(_draft.get("world_sfx_volume", 1.0)) * 100.0)
	_music_volume.set_value_no_signal(float(_draft.get("music_volume", 0.6)) * 100.0)
	_camera_invert_y.set_pressed_no_signal(bool(_draft.get("camera_invert_y", false)))
	_update_volume_labels()
	_update_binding_labels()
	_syncing = false
	_refresh_availability()
	_apply_button.disabled = not has_unsaved_changes()


func _on_option_selected(index: int, setting: String) -> void:
	if _syncing or _draft.is_empty():
		return
	if setting == "ui_scale":
		_draft.ui_scale = UI_SCALES[index]
	elif setting == "resolution":
		_draft[setting] = _resolution.get_item_metadata(index)
	else:
		_draft[setting] = index
	_draft_changed()


func _on_check_toggled(enabled: bool, setting: String) -> void:
	if _syncing or _draft.is_empty():
		return
	_draft[setting] = enabled
	_draft_changed()


func _on_volume_changed(value: float, setting: String) -> void:
	if _syncing or _draft.is_empty(): return
	_draft[setting] = value / 100.0
	_update_volume_labels()
	_draft_changed()


func _update_volume_labels() -> void:
	_fields.get_node("MusicVolumeLabel").text = "Muzyka: %d%%" % roundi(_music_volume.value)
	_fields.get_node("MasterVolumeLabel").text = "Głośność główna: %d%%" % roundi(_master_volume.value)
	_fields.get_node("WorldSFXVolumeLabel").text = "Efekty świata: %d%%" % roundi(_world_sfx_volume.value)


func _draft_changed() -> void:
	_refresh_availability()
	_apply_button.disabled = not has_unsaved_changes()
	_status.text = "Niezastosowane zmiany." if has_unsaved_changes() else "Ustawienia bez zmian."
	_status.add_theme_color_override("font_color", MenuTheme.GOLD if has_unsaved_changes() else MenuTheme.MUTED)


func _refresh_availability() -> void:
	_resolution.disabled = int(_draft.get("window_mode", WINDOWED)) != WINDOWED
	_resolution.tooltip_text = "Rozdzielczość okna; pełny ekran i tryb bez ramek korzystają z rozmiaru monitora."
	_fields.get_node("ResolutionLabel").modulate = Color(0.65, 0.65, 0.65) if _resolution.disabled else Color.WHITE
	_anti_aliasing.set_item_disabled(1, not bool(_capabilities.get("taa", false)))
	_vsync.set_item_disabled(2, not bool(_capabilities.get("adaptive_vsync", false)))
	_ssao.disabled = not bool(_capabilities.get("ssao", false))
	_fog.disabled = not bool(_capabilities.get("volumetric_fog", false))
	_ssao.tooltip_text = "Miękkie zacienienie narożników klocków. Wymaga renderera Forward+."
	_fog.tooltip_text = "Mgła pod latającą wyspą. Wymaga renderera Forward+."
	var unavailable: Array[String] = []
	if not bool(_capabilities.get("taa", false)):
		unavailable.append("TAA")
	if _ssao.disabled:
		unavailable.append("SSAO")
	if _fog.disabled:
		unavailable.append("mgła wolumetryczna")
	_note.text = "%s wymagają renderera Forward+." % ", ".join(unavailable) if not unavailable.is_empty() else "SSAO i mgła wpływają na wydajność; możesz je wyłączyć osobno."
	if not bool(_capabilities.get("adaptive_vsync", false)):
		_note.text += " Adaptacyjny V-Sync nie jest dostępny w tym sterowniku."


func apply() -> void:
	var manager := _manager()
	if manager == null or _draft.is_empty():
		return
	var error: Error = manager.apply_settings(_draft.duplicate(true), true)
	if error != OK:
		_status.text = manager.last_error if not String(manager.last_error).is_empty() else "Nie udało się zapisać ustawień."
		_status.add_theme_color_override("font_color", MenuTheme.RED)
		return
	_saved = manager.get_settings().duplicate(true)
	_draft = _saved.duplicate(true)
	_capabilities = manager.get_capabilities()
	_sync_controls()
	_status.text = "Ustawienia zapisane."
	var notice: Variant = manager.get("last_apply_notice")
	if notice is String and not String(notice).is_empty():
		_status.text += " " + String(notice)
	_status.add_theme_color_override("font_color", Color("a5d5b0"))


func get_control(setting: StringName) -> Control:
	match setting:
		&"ui_scale": return _ui_scale
		&"window_mode": return _window_mode
		&"resolution": return _resolution
		&"vsync": return _vsync
		&"anti_aliasing": return _anti_aliasing
		&"shadow_quality": return _shadow_quality
		&"ssao": return _ssao
		&"volumetric_fog": return _fog
		&"master_volume": return _master_volume
		&"world_sfx_volume": return _world_sfx_volume
		&"music_volume": return _music_volume
		&"camera_invert_y": return _camera_invert_y
		&"camera_keys_reset": return _reset_keys
		&"apply": return _apply_button
		&"back": return _back_button
		&"status": return _status
	if _binding_buttons.has(String(setting)): return _binding_buttons[String(setting)]
	return null


func _configure_focus() -> void:
	var controls: Array[Control] = [_ui_scale, _window_mode, _resolution, _vsync, _anti_aliasing,
		_shadow_quality, _ssao, _fog, _master_volume, _world_sfx_volume, _music_volume, _camera_invert_y]
	for button: Button in _binding_buttons.values(): controls.append(button)
	controls.append_array([_reset_keys, _apply_button, _back_button])
	for index in controls.size():
		var current := controls[index]
		current.focus_next = current.get_path_to(controls[(index + 1) % controls.size()])
		current.focus_previous = current.get_path_to(controls[(index - 1 + controls.size()) % controls.size()])
		current.focus_neighbor_bottom = current.focus_next
		current.focus_neighbor_top = current.focus_previous


func _fit_panel() -> void:
	if not is_instance_valid(_card):
		return
	# Nagłówek i przyciski pozostają widoczne; przy niskim oknie przewijają się pola.
	_card.size = Vector2(minf(640.0, maxf(280.0, size.x - 32.0)), minf(740.0, maxf(260.0, size.y - 32.0)))
	_card.position = (size - _card.size) * 0.5


func _create_binding_controls() -> void:
	var note := Label.new()
	note.text = "Klawisze fizyczne A–Z (R: obrót budowy). Strzałki także przesuwają kamerę."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fields.add_child(note)
	for action: String in CameraBindings.DEFAULTS:
		var button := Button.new()
		button.custom_minimum_size.y = 42
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(_begin_key_capture.bind(action))
		_fields.add_child(button)
		_binding_buttons[action] = button
	_reset_keys = Button.new()
	_reset_keys.text = "Przywróć klawisze kamery"
	_reset_keys.custom_minimum_size.y = 42
	_reset_keys.pressed.connect(func() -> void:
		_capture_action = ""
		_draft.camera_keys = CameraBindings.DEFAULTS.duplicate()
		_update_binding_labels()
		_draft_changed())
	_fields.add_child(_reset_keys)


func _update_binding_labels() -> void:
	for action: String in _binding_buttons:
		var button: Button = _binding_buttons[action]
		button.text = "%s: %s" % [CameraBindings.LABELS[action], OS.get_keycode_string(_draft.camera_keys[action])]
		if action == _capture_action: button.text = "Naciśnij literę… (Esc: anuluj)"


func _begin_key_capture(action: String) -> void:
	if _draft.is_empty(): return
	_capture_action = action
	_update_binding_labels()
	_status.text = "Naciśnij nowy klawisz. Esc anuluje wybór."


func is_capturing_key() -> bool:
	return visible and not _capture_action.is_empty()


func _input(event: InputEvent) -> void:
	if not is_capturing_key() or not event is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_ESCAPE:
		_capture_action = ""
		_update_binding_labels()
		_draft_changed()
		return
	if not CameraBindings.allowed(key) or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed:
		_status.text = "Wybierz literę A–Z bez modyfikatorów. R jest zarezerwowane dla budowy."
		return
	for action: String in CameraBindings.DEFAULTS:
		if action != _capture_action and _draft.camera_keys[action] == key:
			_status.text = "Ten klawisz jest już używany: %s." % CameraBindings.LABELS[action]
			return
	_draft.camera_keys[_capture_action] = key
	_capture_action = ""
	_update_binding_labels()
	_draft_changed()
