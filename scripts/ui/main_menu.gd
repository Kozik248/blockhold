class_name MainMenu
extends Control

const MenuTheme = preload("res://scripts/ui/game_menu_theme.gd")
const Layouts = preload("res://scripts/world/world_map_layout.gd")
var _layout:OptionButton
const WorldSeedInput = preload("res://scripts/ui/world_seed_input.gd")
const ModeRules = preload("res://scripts/system/mode_rules.gd")
const SaveOptionsRow = preload("res://scripts/ui/save_options_row.gd")
var save_options: HBoxContainer
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
var _switching := false
var _seed_error:Label
var _seed_input:LineEdit
var _profile: OptionButton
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
	_create_profile_selector()
	_create_seed_input()
	_create_layout_selector()
	_create_version_label()
	var map_presets := preload("res://scripts/ui/map_preset_tool.gd").new()
	map_presets.name = "MapPresetTool"
	add_child(map_presets)
	var terrain_editor := preload("res://scripts/ui/terrain_editor.gd").new()
	terrain_editor.name = "TerrainEditor"
	add_child(terrain_editor)
	save_options = SaveOptionsRow.new()
	$Center/Card/Content.add_child(save_options)
	$Center/Card/Content.move_child(save_options, _load.get_index())
	save_options.selection_changed.connect(_refresh_load_button)
	$Center/Card/Content.move_child(_status,save_options.get_index()+1)
	save_options.preference_error.connect(func(message:String):show_status(message))
	save_options.preference_committed.connect(func():_status.hide())
	_start.pressed.connect(start_game)
	_load.pressed.connect(load_game)
	_options.pressed.connect(open_settings)
	_quit.pressed.connect(quit_game)
	_settings.back_requested.connect(close_settings)
	_refresh_load_button()
	get_viewport().size_changed.connect(_fit_menu)
	_fit_menu()
	_fit_menu.call_deferred()
	_start.grab_focus.call_deferred()
	_restore_editor_playtest.call_deferred()


func _restore_editor_playtest() -> void:
	if is_inside_tree():preload("res://scripts/system/map_playtest.gd").restore(self)


func _create_version_label() -> void:
	var label := Label.new()
	label.name = "Version"
	label.text = "Wersja " + str(ProjectSettings.get_setting("application/config/version", "rozwój"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", MenuTheme.MUTED)
	label.add_theme_font_size_override("font_size", 14)
	var content := $Center/Card/Content
	content.add_child(label)
	content.move_child(label, content.get_node("Subtitle").get_index() + 1)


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
	_mode_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_description.add_theme_font_size_override("font_size", 16)
	content.add_child(_mode_description)
	content.move_child(_mode_description, _start.get_index())
	_mode.item_selected.connect(_update_mode_description)
	_update_mode_description(0)


func _create_layout_selector() -> void:
	var content := $Center/Card/Content
	_layout = OptionButton.new()
	_layout.name = "MapLayout"
	_layout.custom_minimum_size.y = 44
	for id:String in Layouts.IDS:
		_layout.add_item(Layouts.title(id))
		_layout.set_item_metadata(_layout.item_count-1,id)
	_layout.tooltip_text = "Układ terenu i ziarno wspólnie odtwarzają mapę. Archipelag: start na środkowej wyspie, cztery oddzielne wyspy do rozbudowy. Przesmyk: zachodnia osada i wschodni płaskowyż połączone wąskim przejściem."
	content.add_child(_layout)
	content.move_child(_layout,_start.get_index())


func _create_seed_input() -> void:
	var content := $Center/Card/Content
	# Reuse the old spacer; smaller gaps keep the existing menu height bounded.
	content.add_theme_constant_override("separation",14)
	var spacer:Control = content.get_node("Spacer")
	spacer.custom_minimum_size.y = 44
	var row := HBoxContainer.new()
	row.name = "WorldSeed"
	spacer.add_child(row)
	var label := Label.new()
	label.text = "Ziarno"
	row.add_child(label)
	_seed_input = LineEdit.new()
	_seed_input.name = "Input"
	_seed_input.placeholder_text = "Puste = losowa mapa"
	_seed_input.tooltip_text = "Ziarno mapy: 1–2147483647. Puste pole losuje mapę. Ziarno odtwarza teren, nie przebieg całej partii."
	_seed_input.max_length = 64
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_seed_input)
	_seed_error = Label.new()
	_seed_error.name = "Error"
	_seed_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_seed_error.add_theme_font_size_override("font_size",16)
	_seed_error.add_theme_color_override("font_color",MenuTheme.RED)
	spacer.add_child(_seed_error)
	_seed_error.hide()
	_seed_input.text_changed.connect(func(_text:String):
		_seed_error.hide()
		_fit_menu.call_deferred())


func _create_profile_selector() -> void:
	_profile = OptionButton.new()
	_profile.name = "InvasionProfile"
	_profile.custom_minimum_size.y = 44
	for key:String in [ModeRules.PROFILE_STANDARD,ModeRules.PROFILE_TRAINING]:
		_profile.add_item(ModeRules.profile_title(key))
		_profile.set_item_metadata(_profile.item_count-1,key)
	_profile.tooltip_text = "Wybierz wariant obrony kryształu. Parametry wybranego profilu są pod listą."
	var content := $Center/Card/Content
	content.add_child(_profile)
	content.move_child(_profile,_mode_description.get_index())
	_profile.item_selected.connect(func(_index:int):_update_mode_description(_mode.selected))
	_update_mode_description(_mode.selected)


func _update_mode_description(index: int) -> void:
	var invasion := _mode.get_item_id(index) == ModeRules.Mode.INVASION
	if is_instance_valid(_profile):
		_profile.visible = invasion
	if invasion:
		var profile_key: String = _profile.get_item_metadata(_profile.selected) if is_instance_valid(_profile) else ModeRules.PROFILE_STANDARD
		var rules := ModeRules.profile_data(profile_key)
		var counts := PackedStringArray()
		for count: int in rules.wave_counts:
			counts.append(str(count))
		_mode_description.text = "Przygotowanie: %d min · Przerwy: %d s\nWrogowie w kolejnych falach: %s" % [
			int(rules.preparation / 60.0), int(rules.break_seconds), " / ".join(counts)]
	else:
		_mode_description.text = "Buduj i rozwijaj osadę bez najazdów."
	_fit_menu.call_deferred()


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
	_profile.disabled = value
	_seed_input.editable = not value
	_options.disabled = value
	_quit.disabled = value
	if value:
		close_settings()
	_refresh_load_button()


func start_game() -> void:
	if _switching:
		return
	var requested_seed:Dictionary = WorldSeedInput.parse(_seed_input.text)
	if not requested_seed.valid:
		_seed_error.text = "Wpisz liczbę od 1 do 2147483647 lub pozostaw pole puste."
		_seed_error.show()
		_seed_input.grab_focus()
		_reveal_seed_error.call_deferred()
		return
	_seed_error.hide()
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
		next.get_node("VoxelWorldManager").new_game_rule_profile = str(_profile.get_item_metadata(_profile.selected))
		next.get_node("VoxelWorldManager").island_seed = requested_seed.seed
		next.get_node("VoxelWorldManager").map_layout = str(_layout.get_item_metadata(_layout.selected))
		error = tree.change_scene_to_node(next)
	if error != OK and next != null:
		next.free()
	if error != OK:
		_set_switching(false)
		show_status("Nie udało się rozpocząć gry. Spróbuj ponownie.")
		push_error("MainMenu: scene change failed (%s): %s" % [game_scene, error])


func load_game() -> void:
	if _switching:
		return
	var manager := _save_manager()
	if manager == null:
		show_status("Menedżer zapisu jest niedostępny.")
		return
	_set_switching(true)
	get_tree().paused = false
	# Menedżer najpierw sprawdza plik, potem przekazuje dane gotowej scenie gry.
	var error: Error = manager.request_load_game(game_scene)
	if error != OK:
		_set_switching(false)
		show_status("Nie udało się wczytać zapisu. Rozpocznij nową grę lub spróbuj ponownie.")


func quit_game() -> void:
	if _switching:
		return
	_set_switching(true)
	get_tree().paused = false
	get_tree().quit()


func _reveal_seed_error() -> void:
	if not is_inside_tree() or not _seed_error.visible:return
	_fit_menu()
	$Center/Card.ensure_control_visible(_seed_error)


func _fit_menu() -> void:
	# A validated Start can detach this menu before queued layout work runs.
	if not is_inside_tree():return
	var card := $Center/Card as ScrollContainer
	var content := $Center/Card/Content as VBoxContainer
	var available := get_viewport().get_visible_rect().size
	var padding := 16 if available.x < 560.0 else 32
	var width := minf(540.0,maxf(240.0,available.x-24.0))
	card.follow_focus = true
	card.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card.add_theme_stylebox_override("panel",MenuTheme.box(Color("0d1721"),Color("405362"),padding))
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := content.get_node("Title") as Label
	var font := title.get_theme_font("font")
	var title_width := font.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
	var font_size := clampi(int(floor(64.0*(width-padding*2.0-20.0)/maxf(1.0,title_width))),24,64)
	title.add_theme_font_size_override("font_size",font_size)
	var height := minf(maxf(80.0,available.y-24.0),content.get_combined_minimum_size().y+padding*2.0)
	card.custom_minimum_size = Vector2(width,height)


func _reveal_preference_status() -> void:
	if not is_inside_tree() or not _status.visible:return
	_fit_menu()
	MenuTheme.reveal_feedback($Center/Card,_status)

func show_status(message:String,failed:bool=true)->void:
	_status.text=message
	_status.add_theme_color_override("font_color",MenuTheme.RED if failed else MenuTheme.GOLD)
	_status.show()
	_fit_menu.call_deferred()
	_reveal_preference_status.call_deferred()
