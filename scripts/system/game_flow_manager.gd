class_name GameFlowManager
extends CanvasLayer
## Scenowy menedżer, bez autoloada. Tylko aktualna scena gry steruje
## globalną pauzą; załadowana w tle druga wyspa nie pauzuje pierwszej.

signal state_changed(new_state: int)
enum State { RUNNING, PAUSED, GAME_OVER, TRANSITIONING, LOADING }
const MenuTheme = preload("res://scripts/ui/game_menu_theme.gd")
const SettingsScene = preload("res://scenes/settings_menu.tscn")
const LoadingScene = preload("res://scenes/loading_screen.tscn")
const SaveOptionsRow = preload("res://scripts/ui/save_options_row.gd")
var save_options: HBoxContainer
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
@export_file("*.tscn") var menu_scene := "res://scenes/main_menu.tscn"
@export var world_path: NodePath = ^"../VoxelWorldManager"
var state: State = State.RUNNING
var _world: Node3D
var _crystal: Node3D
var _pause_menu: Control
var _game_over: Control
var _loading_screen: Control
var _resume: Button
var _save: Button
var _load: Button
var _options: Button
var _settings: Control
var _settings_open := false
var _restart: Button
var _result_load: Button
var _errors: Array[Label] = []
var _buttons: Array[Button] = []
var _owns_pause := false
var _save_busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20 # Ponad oboma istniejącymi HUD-ami i podglądami narzędzi.
	_pause_menu = _create_modal("PauseMenu", "PAUZA", "Gra została wstrzymana.", false)
	var pause_actions := _pause_menu.get_node("Center/Card/Content")
	_resume = _button(pause_actions, "Resume", "Wznów (Resume)", resume_game)
	save_options = SaveOptionsRow.new()
	pause_actions.add_child(save_options)
	save_options.selection_changed.connect(_refresh_save_availability)
	save_options.preference_error.connect(func(message:String):_save_notice(message,true))
	save_options.preference_committed.connect(func():_pause_menu.get_node("Center/Card/Content/Error").hide())
	_save = _button(pause_actions, "Save", "Zapisz Grę (Save)", save_game_with_preview)
	_load = _button(pause_actions, "Load", "Wczytaj Grę (Load)", load_game)
	_options = _button(pause_actions, "Options", "Ustawienia (Options)", open_settings)
	_button(pause_actions, "MainMenu", "Menu Główne (Main Menu)", return_to_menu)
	_game_over = _create_modal("GameOverScreen", "PORAŻKA", "Twój rdzeń został zniszczony", true)
	var defeat_actions := _game_over.get_node("Center/Card/Content")
	_restart = _button(defeat_actions, "Restart", "Spróbuj Ponownie (Restart)", restart_game)
	_result_load = _button(defeat_actions, "Load", "Wczytaj zapis", load_game)
	_button(defeat_actions, "MainMenu", "Menu Główne (Main Menu)", return_to_menu)
	_settings = SettingsScene.instantiate() as Control
	_settings.name = "SettingsMenu"
	_settings.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_settings)
	_settings.back_requested.connect(close_settings)
	_settings.close()
	_loading_screen = LoadingScene.instantiate() as Control
	_loading_screen.name = "LoadingScreen"
	_loading_screen.theme = MenuTheme.create()
	add_child(_loading_screen)
	_loading_screen.get_node("Center/Content/MainMenu").pressed.connect(return_to_menu)
	for path:String in ["Center/Content/Title","Center/Content/Status"]:
		_loading_screen.get_node(path).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_loading_screen.hide()
	_world = get_node_or_null(world_path) as Node3D
	if _world == null:
		push_error("GameFlowManager requires VoxelWorldManager at world_path.")
		set_process_input(false)
		return
	if bool(_world.get_meta("_blockhold_editor_playtest",false)):
		_save.hide();_load.hide();save_options.hide()
		_pause_menu.get_node("Center/Card/Content/Caption").text="Próba mapy. Zapisy rozgrywki są wyłączone."
		for parent:Control in [_pause_menu,_game_over]:parent.get_node("Center/Card/Content/MainMenu").text="Wróć do edytora"
		_loading_screen.get_node("Center/Content/MainMenu").text="Wróć do edytora"
	_bind_crystal()
	_world.world_generation_started.connect(_on_generation_started)
	_world.world_generation_complete.connect(_on_generation_complete)
	_world.world_generation_failed.connect(_on_generation_failed)
	_world.session_finished.connect(_on_session_finished)
	_refresh_save_availability()
	get_viewport().size_changed.connect(_fit_modals)
	_fit_modals.call_deferred()
	_check_restored_defeat.call_deferred()
	_start_initial_generation.call_deferred()


func _start_initial_generation() -> void:
	if owns_game_scene() and _world._initial_generation_pending:
		start_new_game()


func start_new_game() -> bool:
	if not owns_game_scene() or _world.is_world_generating() or _world.preset != 7:
		return false
	return _world.begin_world_generation()


func _on_generation_started() -> void:
	if owns_game_scene():
		_set_state(State.LOADING)
		_loading_screen.get_node("Center/Content/Status").text = "Przygotowujemy wyspę i płaskowyże."
		_loading_screen.get_node("Center/Content/Title").text="Generowanie Świata..."
		_loading_screen.get_node("Center/Content/Spinner").show()


func _on_generation_complete() -> void:
	if owns_game_scene() and state == State.LOADING:
		_bind_crystal()
		if not _world.authored_map.is_empty():
			var report:Dictionary=preload("res://scripts/system/map_start_validator.gd").inspect_start(_world)
			if not report.valid:
				_on_generation_failed(preload("res://scripts/system/map_start_validator.gd").failure_message(report))
				return
		_world.start_game_session()
		_set_state(State.RUNNING)
		if not _world.authored_map.is_empty():_focus_authored_start.call_deferred()


func _on_generation_failed(message: String) -> void:
	if owns_game_scene() and state == State.LOADING:
		_loading_screen.get_node("Center/Content/Status").text = message
		_loading_screen.get_node("Center/Content/Title").text="Nie można uruchomić mapy"
		_loading_screen.get_node("Center/Content/Spinner").hide()


func _check_restored_defeat() -> void:
	# Wczytany martwy kryształ nie emituje śmierci podczas odbudowy świata.
	# Oczekujemy, aż scena będzie już current_scene i HUD zakończy _ready().
	if owns_game_scene() and _world.game_session.active and _world.game_session.status == 2:
		_on_session_finished()
	elif owns_game_scene() and is_instance_valid(_crystal) \
			and _crystal.get("_active") == true and _crystal.health <= 0:
		_on_crystal_destroyed()


func _bind_crystal() -> void:
	# Odczyt może wymienić encje. Nigdy nie pozostawiamy sygnału starego rdzenia.
	if is_instance_valid(_crystal) and _crystal.crystal_destroyed.is_connected(_on_crystal_destroyed):
		_crystal.crystal_destroyed.disconnect(_on_crystal_destroyed)
	_crystal = _world.get_home_crystal()
	if is_instance_valid(_crystal):
		_crystal.crystal_destroyed.connect(_on_crystal_destroyed)


func _save_manager() -> Node:
	return get_node_or_null("/root/SaveManager")


func _refresh_save_availability() -> void:
	var manager := _save_manager()
	var trial:bool=is_instance_valid(_world) and bool(_world.get_meta("_blockhold_editor_playtest",false))
	_save.disabled = trial or _save_busy or manager == null or manager.active_slot == 0
	var has_checkpoint: bool = not trial and manager != null and manager.has_save()
	_load.disabled = _save_busy or not has_checkpoint
	_result_load.visible = has_checkpoint
	_result_load.disabled = _load.disabled
	if has_checkpoint:
		_result_load.tooltip_text = manager.get_slot_name(manager.active_slot)


func _save_notice(message: String, failed: bool = false) -> void:
	var menu := _game_over if state == State.GAME_OVER else _pause_menu
	var label := menu.get_node("Center/Card/Content/Error") as Label
	label.add_theme_color_override("font_color", MenuTheme.RED if failed else MenuTheme.GOLD)
	label.text = message
	label.show()
	_reveal_save_notice.call_deferred()


func save_game() -> void:
	if not owns_game_scene() or state != State.PAUSED or _save_busy or _settings_open:
		return
	var manager := _save_manager()
	if manager == null:
		_save_notice("Menedżer zapisu jest niedostępny.", true)
		return
	_save_busy = true
	_refresh_save_availability()
	_cancel_pending_input()
	# Zapis jest synchroniczny: symulacja nie zmieni połowy migawki.
	var error: Error = manager.save_game(_world)
	_save_busy = false
	_refresh_save_availability()
	_save_notice("Gra została zapisana." if error == OK else "Nie udało się zapisać gry. Spróbuj ponownie.", error != OK)


func save_game_with_preview() -> void:
	if not owns_game_scene() or state != State.PAUSED or _save_busy or _settings_open:
		return
	var manager := _save_manager()
	if manager == null:
		_save_notice("Menedżer zapisu jest niedostępny.", true)
		return
	_save_busy = true
	_refresh_save_availability()
	_cancel_pending_input()
	# Renderujemy sam świat; symulacja pozostaje zamrożona podczas przygotowania miniatury.
	var error: Error = await manager.save_with_preview(_world)
	_save_busy = false
	_refresh_save_availability()
	_save_notice("Gra została zapisana." if error == OK else "Nie udało się zapisać gry. Spróbuj ponownie.", error != OK)


func load_game() -> void:
	if not owns_game_scene() or state not in [State.PAUSED, State.GAME_OVER] or _save_busy or _settings_open:
		return
	var manager := _save_manager()
	if manager == null:
		_save_notice("Menedżer zapisu jest niedostępny.", true)
		return
	_save_busy = true
	_refresh_save_availability()
	var error: Error = manager.load_game(_world)
	_save_busy = false
	# Po odczycie pozostajemy w pauzie, aby gracz spokojnie obejrzał świat.
	if error == OK:
		_bind_crystal()
		if _world.game_session.active and _world.game_session.status == 2:
			_on_session_finished()
		elif _crystal.get("_active") == true and _crystal.health <= 0:
			_on_crystal_destroyed()
		else:
			_set_state(State.PAUSED)
	_refresh_save_availability()
	if error != OK:
		_save_notice("Nie udało się wczytać zapisu. Obecna gra pozostaje bez zmian.", true)
	elif state == State.GAME_OVER:
		_save_notice("Wczytano wynik zapisanej partii.")
	else:
		_save_notice("Gra została wczytana. Wybierz Wznów.")


func owns_game_scene() -> bool:
	return is_inside_tree() and get_tree().current_scene == get_parent()


func _input(event: InputEvent) -> void:
	if save_options != null and save_options.get("details_dialog") != null and save_options.get("details_dialog").visible and event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():save_options.call("close_details")
		return
	if not owns_game_scene() or not event.is_action("ui_cancel"):
		return
	# ESC jest zarezerwowany dla przepływu gry także podczas orbity kamery.
	get_viewport().set_input_as_handled()
	if _world.has_method("is_world_loading") and _world.is_world_loading():
		return # SceneTree must keep pumping background uploads and physics sync.
	if not event.is_pressed() or event.is_echo():
		return
	if _settings_open:
		close_settings()
		return # Nie wznawiamy symulacji tym samym zdarzeniem ESC.
	if state == State.RUNNING:
		pause_game()
	elif state == State.PAUSED:
		resume_game()
	# GAME_OVER i TRANSITIONING nigdy nie wracają do gry przez ESC.


func open_settings() -> bool:
	if not owns_game_scene() or state != State.PAUSED or _save_busy or _settings_open:
		return false
	_cancel_pending_input()
	_settings_open = true
	_pause_menu.hide()
	_settings.open()
	# Opcje mają PROCESS_MODE_ALWAYS, lecz świat pozostaje w stanie PAUSED.
	return true


func close_settings() -> void:
	_settings_open = false
	if is_instance_valid(_settings):
		_settings.close()
	if is_instance_valid(_pause_menu):
		_pause_menu.visible = state == State.PAUSED
	if state == State.PAUSED and is_instance_valid(_options):
		_options.grab_focus()


func pause_game() -> bool:
	if not owns_game_scene() or state != State.RUNNING \
			or (_world.has_method("is_world_loading") and _world.is_world_loading()):
		return false
	_set_state(State.PAUSED)
	_refresh_save_availability()
	_resume.grab_focus()
	return true


func resume_game() -> bool:
	if not owns_game_scene() or state != State.PAUSED:
		return false
	_set_state(State.RUNNING)
	return true


func _on_crystal_destroyed() -> void:
	if not owns_game_scene() or state in [State.GAME_OVER, State.TRANSITIONING, State.LOADING]:
		return
	_show_result(false)
	_restart.grab_focus()


func _on_session_finished() -> void:
	if owns_game_scene() and state not in [State.TRANSITIONING, State.LOADING]:
		_show_result(_world.game_session.status == 2)
		_restart.grab_focus()


func _show_result(victory: bool) -> void:
	var content := _game_over.get_node("Center/Card/Content")
	content.get_node("Error").hide()
	var title := content.get_node("Title") as Label
	title.text = "ZWYCIĘSTWO" if victory else "PORAŻKA"
	title.add_theme_color_override("font_color", MenuTheme.GOLD if victory else MenuTheme.RED)
	var caption := content.get_node("Caption") as Label
	caption.text = "Wszystkie fale odparte. Kryształ przetrwał." if victory else "Twój rdzeń został zniszczony"
	caption.add_theme_color_override("font_color", MenuTheme.GOLD if victory else MenuTheme.RED)
	var stats := content.get_node_or_null("Results") as Label
	if stats == null:
		stats = _label(content, "Results", "", 18, MenuTheme.MUTED)
		content.move_child(stats, caption.get_index() + 1)
	stats.visible = _world.game_session.active
	if stats.visible:
		var seconds := int(_world.game_session.elapsed_seconds)
		stats.text = "%s · Czas: %02d:%02d\nCywile: %d · Wojsko: %d · Kryształ: %d/%d" % [
			preload("res://scripts/system/mode_rules.gd").title(_world.game_session.mode), seconds / 60, seconds % 60,
			_crystal.civilian_count(), _world.get_workers().size() - _crystal.civilian_count(), _crystal.health, _crystal.max_health]
		if _world.game_session.rule_profile==preload("res://scripts/system/mode_rules.gd").PROFILE_TRAINING:
			stats.text += "\nProfil: Trening"
		if _world.wave_director != null:
			stats.text += "\nFale odparte: %d/%d · Pokonani: %d · Przybyli: %d" % [
				_world.wave_director.completed_waves, _world.game_session.invasion_profile().wave_counts.size(),
				_world.wave_director.total_defeated, _world.wave_director.total_spawned]
	_set_state(State.GAME_OVER)
	_refresh_save_availability()
	_fit_modals.call_deferred()


func _set_state(next: State) -> void:
	_settings_open = false
	if is_instance_valid(_settings):
		_settings.close() # Zmiana stanu porzuca niezastosowane ustawienia.
	state = next
	_cancel_pending_input()
	_pause_menu.visible = state == State.PAUSED and not _settings_open
	_game_over.visible = state == State.GAME_OVER
	_loading_screen.visible = state == State.LOADING
	var gameplay_hud:CanvasLayer=get_parent().get_node_or_null("MainHUD") as CanvasLayer
	if gameplay_hud!=null:gameplay_hud.visible=state!=State.LOADING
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
		_change_scene(game_scene, true)


func _change_scene(path: String, preserve_mode: bool = false) -> void:
	if not owns_game_scene() or state == State.TRANSITIONING:
		return
	var previous := state
	_settings_open = false
	_settings.close()
	state = State.TRANSITIONING
	_cancel_pending_input()
	for button in _buttons:
		button.disabled = true
	var tree := get_tree()
	_owns_pause = false
	tree.paused = false # NOWA scena zawsze otrzymuje działającą symulację.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var error: Error
	if preserve_mode:
		var packed := load(path) as PackedScene
		var next := packed.instantiate() if packed != null else null
		if next != null and next.has_node("VoxelWorldManager"):
			next.get_node("VoxelWorldManager").new_game_mode = _world.new_game_mode
			next.get_node("VoxelWorldManager").new_game_rule_profile = _world.new_game_rule_profile
			next.get_node("VoxelWorldManager").island_seed = _world.island_seed
			next.get_node("VoxelWorldManager").map_layout = _world.map_layout
			next.get_node("VoxelWorldManager").authored_map = _world.authored_map.duplicate(true)
			if bool(_world.get_meta("_blockhold_editor_playtest",false)):next.get_node("VoxelWorldManager").set_meta("_blockhold_editor_playtest",true)
			error = tree.change_scene_to_node(next)
			if error != OK:
				next.free()
		else:
			if next != null:
				next.free()
			error = ERR_CANT_CREATE
	else:
		error = tree.change_scene_to_file(path)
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
	var card := ScrollContainer.new()
	card.follow_focus = true
	card.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card.name = "Card"
	card.custom_minimum_size.x = 580.0 if defeat else 480.0
	center.add_child(card)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 18)
	card.add_child(content)
	content.minimum_size_changed.connect(_fit_modal_height.bind(card), CONNECT_DEFERRED)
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



func _fit_modals() -> void:
	if not is_inside_tree() or is_queued_for_deletion():return
	var available := get_viewport().get_visible_rect().size
	var padding := 16 if available.x < 560.0 else 32
	for overlay:Control in [_pause_menu,_game_over]:
		if not is_instance_valid(overlay):continue
		var card := overlay.get_node("Center/Card") as ScrollContainer
		var content := card.get_node("Content") as VBoxContainer
		card.add_theme_stylebox_override("panel",MenuTheme.box(Color("0d1721"),Color("405362"),padding))
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var preferred := 580.0 if overlay == _game_over else 480.0
		card.custom_minimum_size.x = minf(preferred,maxf(240.0,available.x-24.0))
		_fit_modal_height(card)
	if is_instance_valid(_loading_screen):
		_loading_screen.get_node("Center/Content").custom_minimum_size.x=minf(640.0,maxf(240.0,available.x-48.0))


func _fit_modal_height(card: ScrollContainer) -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	var content := card.get_node("Content") as VBoxContainer
	var padding := card.get_theme_stylebox("panel").get_minimum_size().y
	var available := maxf(80.0, get_viewport().get_visible_rect().size.y - 24.0)
	card.custom_minimum_size.y = minf(available, content.get_combined_minimum_size().y + padding)


func _reveal_save_notice() -> void:
	if not is_inside_tree():return
	var menu := _game_over if state == State.GAME_OVER else _pause_menu
	var notice: Label = menu.get_node("Center/Card/Content/Error")
	if notice.visible:
		_fit_modals()
		MenuTheme.reveal_feedback(menu.get_node("Center/Card"), notice)

func _focus_authored_start()->void:
	if not owns_game_scene() or state!=State.RUNNING:return
	var rig:Node=get_parent().get_node_or_null("CameraBase")
	if rig==null:return
	var original:Array=[rig._target_position,rig._target_yaw,rig._target_pitch,rig._target_zoom];var tree:SceneTree=get_tree()
	await tree.process_frame
	await tree.process_frame
	if not owns_game_scene() or state!=State.RUNNING or _world.authored_map.is_empty():return
	if [rig._target_position,rig._target_yaw,rig._target_pitch,rig._target_zoom]!=original:return # Respect intervening camera input or an explicit view.
	var result:Dictionary=preload("res://scripts/system/authored_start_view.gd").apply(_world)
	if not result.is_empty():_world.set_meta("_authored_start_view",result)
