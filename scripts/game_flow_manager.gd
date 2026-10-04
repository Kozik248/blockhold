class_name GameFlowManager
extends CanvasLayer
## Scenowy menedżer, bez autoloada. Tylko aktualna scena gry steruje
## globalną pauzą; załadowana w tle druga wyspa nie pauzuje pierwszej.

signal state_changed(new_state: int)
enum State { RUNNING, PAUSED, GAME_OVER, TRANSITIONING }
const MenuTheme = preload("res://scripts/game_menu_theme.gd")
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
@export_file("*.tscn") var menu_scene := "res://scenes/main_menu.tscn"
@export var world_path: NodePath = ^"../VoxelWorldManager"
var state: State = State.RUNNING
var _world: Node3D
var _crystal: Node3D
var _pause_menu: Control
var _game_over: Control
var _resume: Button
var _restart: Button
var _errors: Array[Label] = []
var _buttons: Array[Button] = []
var _owns_pause := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20 # Ponad oboma istniejącymi HUD-ami i podglądami narzędzi.
	_pause_menu = _create_modal("PauseMenu", "PAUZA", "Gra została wstrzymana.", false)
	var pause_actions := _pause_menu.get_node("Center/Card/Content")
	_resume = _button(pause_actions, "Resume", "Wznów (Resume)", resume_game)
	_button(pause_actions, "MainMenu", "Menu Główne (Main Menu)", return_to_menu)
	_game_over = _create_modal("GameOverScreen", "PORAŻKA", "Twój rdzeń został zniszczony", true)
	var defeat_actions := _game_over.get_node("Center/Card/Content")
	_restart = _button(defeat_actions, "Restart", "Spróbuj Ponownie (Restart)", restart_game)
	_button(defeat_actions, "MainMenu", "Menu Główne (Main Menu)", return_to_menu)
	_world = get_node_or_null(world_path) as Node3D
	if _world == null:
		push_error("GameFlowManager requires VoxelWorldManager at world_path.")
		set_process_input(false)
		return
	_crystal = _world.get_home_crystal()
	_crystal.crystal_destroyed.connect(_on_crystal_destroyed)


func owns_game_scene() -> bool:
	return is_inside_tree() and get_tree().current_scene == get_parent()


func _input(event: InputEvent) -> void:
	if not owns_game_scene() or not event.is_action("ui_cancel"):
		return
	# ESC jest zarezerwowany dla przepływu gry także podczas orbity kamery.
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if state == State.RUNNING:
		pause_game()
	elif state == State.PAUSED:
		resume_game()
	# GAME_OVER i TRANSITIONING nigdy nie wracają do gry przez ESC.


func pause_game() -> bool:
	if not owns_game_scene() or state != State.RUNNING:
		return false
	_set_state(State.PAUSED)
	_resume.grab_focus()
	return true


func resume_game() -> bool:
	if not owns_game_scene() or state != State.PAUSED:
		return false
	_set_state(State.RUNNING)
	return true


func _on_crystal_destroyed() -> void:
	if not owns_game_scene() or state in [State.GAME_OVER, State.TRANSITIONING]:
		return
	_set_state(State.GAME_OVER) # Porażka ma pierwszeństwo również nad pauzą.
	_restart.grab_focus()


func _set_state(next: State) -> void:
	state = next
	_cancel_pending_input()
	_pause_menu.visible = state == State.PAUSED
	_game_over.visible = state == State.GAME_OVER
	_owns_pause = state != State.RUNNING
	get_tree().paused = _owns_pause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if state == State.RUNNING:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
	state_changed.emit(state)


func _cancel_pending_input() -> void:
	# Czyścimy intencje gracza. Istniejące zadania i transakcje AI pozostają
	# w kolejce, aby ukończone kopanie nie zniknęło podczas otwarcia pauzy.
	var controller := get_node_or_null("../PlayerController")
	if controller != null:
		controller.suspend_player_input()
	if is_instance_valid(_world):
		_world.clear_pending_player_input()


func return_to_menu() -> void:
	_change_scene(menu_scene)


func restart_game() -> void:
	if state == State.GAME_OVER:
		_change_scene(game_scene)


func _change_scene(path: String) -> void:
	if not owns_game_scene() or state == State.TRANSITIONING:
		return
	var previous := state
	state = State.TRANSITIONING
	_cancel_pending_input()
	for button in _buttons:
		button.disabled = true
	var tree := get_tree()
	_owns_pause = false
	tree.paused = false # NOWA scena zawsze otrzymuje działającą symulację.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var error := tree.change_scene_to_file(path)
	if error != OK:
		for button in _buttons:
			button.disabled = false
		_set_state(previous)
		for label in _errors:
			label.text = "Nie udało się otworzyć ekranu. Spróbuj ponownie."
			label.show()
		push_error("GameFlowManager: scene change failed (%s): %s" % [path, error])


func _create_modal(node_name: String, title: String, caption: String, defeat: bool) -> Control:
	var overlay := Control.new()
	overlay.name = node_name
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.theme = MenuTheme.create()
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.04, 0.84)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size.x = 580.0 if defeat else 480.0
	center.add_child(card)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 18)
	card.add_child(content)
	_label(content, "Title", title, 48, MenuTheme.RED if defeat else MenuTheme.GOLD)
	_label(content, "Caption", caption, 24 if defeat else 18, MenuTheme.RED if defeat else MenuTheme.MUTED)
	var error := _label(content, "Error", "", 16, MenuTheme.RED)
	error.hide()
	_errors.append(error)
	overlay.hide()
	return overlay


func _label(parent: Node, node_name: String, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, node_name: String, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size.y = 58
	button.pressed.connect(action)
	parent.add_child(button)
	_buttons.append(button)
	return button


func _exit_tree() -> void:
	# Usunięcie sceny bez użycia przycisku również nie zostawia globalnej pauzy.
	if _owns_pause:
		get_tree().paused = false
		_owns_pause = false

