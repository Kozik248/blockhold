class_name MainMenu
extends Control

const MenuTheme = preload("res://scripts/game_menu_theme.gd")
const ModeRules = preload("res://scripts/mode_rules.gd")
const SaveOptionsRow = preload("res://scripts/save_options_row.gd")
var save_options: HBoxContainer
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
var _switching := false
var _mode: OptionButton
var _mode_description: Label
@onready var _start: Button = $Center/Card/Content/Start
@onready var _load: Button = $Center/Card/Content/Load
@onready var _options: Button = $Center/Card/Content/Options
@onready var _quit: Button = $Center/Card/Content/Quit
@onready var _status: Label = $Center/Card/Content/Status
@onready var _center: Control = $Center
@onready var _settings: Control = $SettingsMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = MenuTheme.create()
	_create_mode_selector()
	save_options = SaveOptionsRow.new()
	$Center/Card/Content.add_child(save_options)
	$Center/Card/Content.move_child(save_options, _load.get_index())
	save_options.selection_changed.connect(_refresh_load_button)
	_start.pressed.connect(start_game)
	_load.pressed.connect(load_game)
	_options.pressed.connect(open_settings)
	_quit.pressed.connect(quit_game)
	_settings.back_requested.connect(close_settings)
	_refresh_load_button()
	_start.grab_focus.call_deferred()


func _create_mode_selector() -> void:
	var content := $Center/Card/Content
	_mode = OptionButton.new()
	_mode.name = "Mode"
	_mode.custom_minimum_size.y = 44
	_mode.add_item("Sandbox — spokojna budowa", ModeRules.Mode.SANDBOX)
	_mode.add_item("Invasion — obrona kryształu", ModeRules.Mode.INVASION)
	content.add_child(_mode)
	content.move_child(_mode, _start.get_index())
	_mode_description = Label.new()
	_mode_description.name = "ModeDescription"
	_mode_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_description.add_theme_font_size_override("font_size", 16)
	content.add_child(_mode_description)
	content.move_child(_mode_description, _start.get_index())
	_mode.item_selected.connect(_update_mode_description)
	_update_mode_description(0)


func _update_mode_description(index: int) -> void:
	_mode_description.text = "Buduj i rozwijaj osadę bez najazdów." if index == 0 else "5 minut przygotowania. Odeprzyj 3 fale."


func _input(event: InputEvent) -> void:
	# Ten sam ESC zamyka tylko opcje. Menu główne nie interpretuje go jako Quit.
	if not _settings.visible or not event.is_action("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		close_settings()


func open_settings() -> void:
	if _switching:
		return
	_center.hide()
	_settings.open()


func close_settings() -> void:
	_settings.close()
	_center.show()
	if not _switching:
		_options.grab_focus()


func _save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")


func _refresh_load_button() -> void:
	var manager := _save_manager()
	_load.disabled = _switching or manager == null or not manager.has_save()


func _set_switching(value: bool) -> void:
	_switching = value
	_start.disabled = value
	_mode.disabled = value
	_options.disabled = value
	_quit.disabled = value
	if value:
		close_settings()
	_refresh_load_button()


func start_game() -> void:
	if _switching:
		return
	_set_switching(true)
	var manager := _save_manager()
	if manager != null:
		manager.clear_pending_load()
	var tree := get_tree()
	tree.paused = false
	# Wywołanie usuwa starą scenę i dodaje nową bez ręcznego free().
	var packed := load(game_scene) as PackedScene
	var next := packed.instantiate() if packed != null else null
	var error: Error = ERR_CANT_CREATE
	if next != null and next.has_node("VoxelWorldManager"):
		next.get_node("VoxelWorldManager").new_game_mode = _mode.get_selected_id()
		error = tree.change_scene_to_node(next)
	if error != OK and next != null:
		next.free()
	if error != OK:
		_set_switching(false)
		_status.text = "Nie udało się rozpocząć gry. Spróbuj ponownie."
		_status.show()
		push_error("MainMenu: scene change failed (%s): %s" % [game_scene, error])


func load_game() -> void:
	if _switching:
		return
	var manager := _save_manager()
	if manager == null:
		_status.text = "Menedżer zapisu jest niedostępny."
		_status.show()
		return
	_set_switching(true)
	get_tree().paused = false
	# Menedżer najpierw sprawdza plik, potem przekazuje dane gotowej scenie gry.
	var error: Error = manager.request_load_game(game_scene)
	if error != OK:
		_set_switching(false)
		_status.text = "Nie udało się wczytać zapisu. Rozpocznij nową grę lub spróbuj ponownie."
		_status.show()


func quit_game() -> void:
	if _switching:
		return
	_set_switching(true)
	get_tree().paused = false
	get_tree().quit()
