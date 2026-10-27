extends Node
const Exchange = preload("res://scripts/system/blueprint_exchange.gd")
const Library = preload("res://scripts/system/blueprint_library.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Marquee = preload("res://scripts/ui/selection_marquee.gd")
var player: PlayerController
var world: VoxelWorldManager
var hud: MainHUD
var designs: Array = []
var captured: Array = []
var placing: Array = []
var rotated_entries: Array = []
var turns := 0
var selecting := false
var dragging := false
var start := Vector2.ZERO
var pointer := Vector2.ZERO
var pending: Array[Dictionary] = []
var previews: Array[Node3D] = []
var preview_meshes: Array = []
var panel: PanelContainer
var toggle: Button
var select_button: Button
var save_button: Button
var use_button: Button
var delete_button: Button
var close_button: Button
var cancel_plans_button: Button
var move_plans_button: Button
var move_targets: Array = []
var undo_button: Button
var redo_button: Button
var captured_targets: Array = []
var planning_requests: Array[Dictionary] = []
var names: OptionButton
var name_edit: LineEdit
var details: Label
var scroll: ScrollContainer
var box: Control
var validation_time := 0.0
var preview_cell := Vector3i(-1, -1, -1)
var preview_valid := false
var preview_dirty := true
var load_error := OK
var import_button: Button
var export_button: Button
var rename_button: Button
var duplicate_button: Button
var rename_tool: Node
var exchange_dialog: FileDialog
var _exchange_kind: int = 0
var _exchange_design: Dictionary = {}

func _ready() -> void:
	player = get_parent() as PlayerController
	world = player._world
	hud = player._hud
	var loaded := Library.read_file()
	load_error = loaded.error
	designs = loaded.get("designs", [])
	_create_panel()
	hud._root.resized.connect(_layout)
	hud.task_list_panel.item_rect_changed.connect(_layout)
	hud._build_panel.visibility_changed.connect(func(): toggle.visible = not hud._build_panel.visible)
	hud.catalog_opened.connect(func(): _cancel(); panel.hide())
	hud.tool_selected.connect(func(_mode: int): _cancel(); panel.hide())
	hud.block_selected.connect(func(_block: int): _cancel(); panel.hide())
	world.world_reset.connect(func(): _cancel(); _cancel_library_dialogs(); captured.clear(); captured_targets.clear(); _refresh())
	world.session_finished.connect(_cancel_library_dialogs)
	var flow := world.get_parent().get_node_or_null("GameFlowManager")
	if flow != null: flow.state_changed.connect(func(state: int):
		if state != GameFlowManager.State.RUNNING: _cancel_library_dialogs())
	world.planning_history_changed.connect(_refresh_history)
	world.blueprints_changed.connect(func(): preview_dirty = true)
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	box = Marquee.new()
	layer.add_child(box)
	get_window().focus_exited.connect(_cancel)
	_refresh()
	_layout.call_deferred()

func _layout() -> void:
	if not is_instance_valid(panel): return
	var available := hud.task_list_panel.position.y - panel.position.y - 12.0
	panel.size = Vector2(350, clampf(available, 120.0, 480.0))

func _create_panel() -> void:
	toggle = Button.new()
	toggle.name = "BlueprintLibraryButton"
	toggle.text = "Projekty"
	toggle.position = Vector2(112, 24)
	toggle.custom_minimum_size = Vector2(94, 34)
	toggle.focus_mode = Control.FOCUS_NONE
	hud._root.add_child(toggle)
	hud.blueprint_library_button = toggle
	panel = PanelContainer.new()
	panel.name = "BlueprintLibrary"
	panel.position = Vector2(112, 64)
	panel.custom_minimum_size = Vector2(350, 0)
	panel.add_theme_stylebox_override("panel", hud._box(Color("14212bee"), Color("405362"), 8))
	hud._root.add_child(panel)
	hud.blueprint_library_panel = panel
	hud._block_panel_input(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_force_pass_scroll_events = false
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "BIBLIOTEKA PROJEKTÓW"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	header.add_child(title)
	close_button = _button(header, "Close", "X")
	close_button.tooltip_text = "Zamknij bibliotekę"
	close_button.pressed.connect(func(): panel.hide(); _cancel())
	names = OptionButton.new()
	names.name = "Designs"
	names.focus_mode = Control.FOCUS_NONE
	column.add_child(names)
	names.item_selected.connect(func(_index: int): _refresh_details())
	rename_tool = preload("res://scripts/ui/blueprint_rename_tool.gd").new()
	rename_tool.name = "BlueprintRenameTool"
	add_child(rename_tool)
	var edit_row := HBoxContainer.new()
	column.add_child(edit_row)
	rename_button = _button(edit_row, "RenameDesign", "Zmień nazwę projektu…")
	rename_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rename_button.pressed.connect(rename_tool.open_rename)
	duplicate_button = _button(edit_row, "DuplicateDesign", "Duplikuj")
	duplicate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duplicate_button.tooltip_text = "Utwórz niezależną kopię wybranego układu w bibliotece."
	duplicate_button.pressed.connect(_duplicate_design)
	select_button = _button(column, "Capture", "Zaznacz konstrukcje")
	select_button.pressed.connect(_begin_capture)
	name_edit = LineEdit.new()
	name_edit.name = "DesignName"
	name_edit.placeholder_text = "Nazwa nowego projektu"
	name_edit.max_length = 64
	column.add_child(name_edit)
	save_button = _button(column, "Save", "Zapisz zaznaczony układ")
	save_button.pressed.connect(_save_capture)
	var row := HBoxContainer.new()
	column.add_child(row)
	use_button = _button(row, "Place", "Ustaw projekt")
	use_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	use_button.pressed.connect(_begin_place)
	delete_button = _button(row, "Delete", "Usuń z biblioteki")
	delete_button.pressed.connect(_delete_design)
	var exchange_row := HBoxContainer.new()
	column.add_child(exchange_row)
	import_button = _button(exchange_row, "ImportDesign", "Importuj…")
	import_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_button.tooltip_text = "Dodaj jeden projekt z pliku JSON. Dotychczasowe projekty pozostają."
	import_button.pressed.connect(_open_exchange.bind(false))
	export_button = _button(exchange_row, "ExportDesign", "Eksportuj…")
	export_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_button.tooltip_text = "Zapisz wybrany projekt do pliku JSON, aby użyć go w innej bibliotece."
	export_button.pressed.connect(_open_exchange.bind(true))
	exchange_dialog = FileDialog.new()
	exchange_dialog.name = "BlueprintExchangeDialog"
	exchange_dialog.access = FileDialog.ACCESS_FILESYSTEM
	exchange_dialog.use_native_dialog = false
	exchange_dialog.mode_overrides_title = false
	exchange_dialog.deleting_enabled = false
	exchange_dialog.exclusive = true
	exchange_dialog.transient = true
	exchange_dialog.add_filter("*.json", "Projekt Blockhold")
	add_child(exchange_dialog)
	exchange_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	exchange_dialog.file_selected.connect(_exchange_file_selected)
	exchange_dialog.canceled.connect(_cancel_exchange)
	details = Label.new()
	details.name = "Details"
	details.custom_minimum_size.x = 306
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(details)
	cancel_plans_button = _button(column, "CancelPlans", "Anuluj zaznaczone plany")
	cancel_plans_button.pressed.connect(func(): _queue_planning(GameCommand.Kind.CANCEL_BLUEPRINTS, {"targets": captured_targets.duplicate(true)}))
	move_plans_button = _button(column, "MovePlans", "Przenieś zaznaczone plany")
	move_plans_button.pressed.connect(_begin_move)
	var history_row := HBoxContainer.new()
	column.add_child(history_row)
	undo_button = _button(history_row, "Undo", "Cofnij · Ctrl+Z")
	undo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_button.pressed.connect(func(): _queue_planning(GameCommand.Kind.UNDO_PLANNING))
	redo_button = _button(history_row, "Redo", "Ponów · Ctrl+Y")
	redo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	redo_button.pressed.connect(func(): _queue_planning(GameCommand.Kind.REDO_PLANNING))
	column.move_child(history_row, 1)
	panel.hide()
	toggle.pressed.connect(func():
		panel.visible = not panel.visible
		if panel.visible:
			hud.close_category()
			_refresh()
			_layout()
		else: _cancel())

func _button(parent: Node, id: String, caption: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	parent.add_child(button)
	return button

func _refresh() -> void:
	var previous := names.selected
	names.clear()
	for design: Dictionary in designs: names.add_item(design.name)
	if not designs.is_empty(): names.select(clampi(previous, 0, designs.size() - 1))
	use_button.disabled = designs.is_empty() or load_error != OK
	delete_button.disabled = use_button.disabled
	export_button.disabled = use_button.disabled
	rename_button.disabled = use_button.disabled
	duplicate_button.disabled = use_button.disabled or designs.size() >= Library.MAX_DESIGNS
	import_button.disabled = load_error != OK or designs.size() >= Library.MAX_DESIGNS
	save_button.disabled = captured.is_empty() or load_error != OK
	select_button.disabled = false
	cancel_plans_button.disabled = captured_targets.is_empty()
	move_plans_button.disabled = captured_targets.is_empty()
	_refresh_history()
	_refresh_details()

func _refresh_history() -> void:
	undo_button.disabled = world.planning_history.undo_steps.is_empty()
	redo_button.disabled = world.planning_history.redo_steps.is_empty()

func _queue_planning(kind: GameCommand.Kind, payload: Dictionary = {}) -> void:
	if not world.can_issue_orders(): return
	var already_queued := planning_requests.duplicate(true)
	_cancel()
	player._cancel_build_drag()
	planning_requests = already_queued
	if planning_requests.size() >= 32: return
	planning_requests.append({"kind": kind, "payload": payload})

func _refresh_details() -> void:
	if load_error != OK:
		details.text = "Nie można odczytać biblioteki. Plik zachowano; zapis jest zablokowany."
	elif not captured.is_empty(): details.text = "Zaznaczone: %d prefabów\nKoszt: %s" % [captured.size(), Library.cost_text(captured)]
	elif names.selected >= 0:
		var entries: Array = designs[names.selected].entries
		details.text = "%d prefabów · koszt według katalogu:\n%s" % [entries.size(), Library.cost_text(entries)]
	else: details.text = "Zaznacz środki własnych prefabów i planów. Teren i towary pozostają."

func _begin_capture() -> void:
	if not world.can_issue_orders(): return
	_cancel()
	player.set_mode(PlayerController.Mode.SELECT)
	selecting = true
	captured.clear()
	captured_targets.clear()
	_refresh()
	hud.set_status("Projekt: przeciągnij LPM wokół środków konstrukcji · PPM: anuluj")

func _current_library_for_write() -> Dictionary:
	var disk := Library.read_file()
	if disk.error != OK or (not FileAccess.file_exists(Library.PATH) and not designs.is_empty()):
		load_error = disk.error if disk.error != OK else ERR_FILE_NOT_FOUND
		_refresh()
		return {"error": load_error}
	return disk

func _save_capture() -> void:
	if load_error != OK or captured.is_empty() or not world.can_issue_orders(): return
	var caption := name_edit.text.strip_edges()
	if not Library.valid_name(caption): details.text = "Podaj nazwę projektu (1–64 znaki)."; return
	var disk := _current_library_for_write()
	if disk.error != OK: return
	for design: Dictionary in disk.designs:
		if design.name == caption: details.text = "Ta nazwa już istnieje. Wpisz inną nazwę."; return
	if disk.designs.size() >= Library.MAX_DESIGNS: details.text = "Biblioteka mieści najwyżej 64 projekty."; return
	var updated: Array = disk.designs.duplicate(true)
	updated.append({"name": caption, "entries": captured.duplicate(true)})
	var error := Library.write_file(updated)
	if error != OK: details.text = "Zapis nie powiódł się (%d). Układ pozostaje zaznaczony." % error; return
	designs = updated
	captured.clear()
	if is_instance_valid(name_edit):
		name_edit.text = ""
		name_edit.release_focus()
	_refresh()
	names.select(designs.size() - 1)
	_refresh_details()
	hud.set_status("Projekt zapisany: " + caption)

func _open_exchange(exporting: bool) -> void:
	if load_error != OK or not world.can_issue_orders(): return
	if exporting and (names.selected < 0 or names.selected >= designs.size()): return
	if not exporting and designs.size() >= Library.MAX_DESIGNS: return
	if is_instance_valid(rename_tool): rename_tool.cancel()
	player.suspend_player_input()
	_exchange_kind = 1 if exporting else 2
	_exchange_design = designs[names.selected].duplicate(true) if exporting else {}
	exchange_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	exchange_dialog.title = "Eksportuj projekt" if exporting else "Importuj projekt"
	exchange_dialog.deselect_all()
	exchange_dialog.invalidate()
	if exporting: exchange_dialog.current_file = "blockhold-" + str(_exchange_design.name).validate_filename().left(48) + ".json"
	var parent_size := Vector2i(get_viewport().get_visible_rect().size) if exchange_dialog.is_embedded() else get_window().size
	var available := parent_size - Vector2i(40, 80)
	exchange_dialog.size = Vector2i(mini(960, available.x), mini(560, available.y))
	exchange_dialog.popup_centered()
	exchange_dialog.get_ok_button().text = "Eksportuj" if exporting else "Importuj"
	exchange_dialog.get_cancel_button().text = "Anuluj"

func _cancel_library_dialogs() -> void:
	_cancel_exchange()
	if is_instance_valid(rename_tool): rename_tool.cancel()

func _cancel_exchange() -> void:
	_exchange_kind = 0
	_exchange_design.clear()
	if is_instance_valid(exchange_dialog): exchange_dialog.hide()

func _exchange_file_selected(path: String) -> void:
	var kind := _exchange_kind
	var selected := _exchange_design.duplicate(true)
	_cancel_exchange()
	if kind == 0 or load_error != OK or not world.can_issue_orders(): return
	if kind == 1:
		var error := Exchange.write_file(selected, path)
		if error != OK:
			details.text = "Nie udało się wyeksportować projektu. Wybierz inną nazwę lub miejsce; istniejące pliki zachowano."
			return
		hud.set_status("Wyeksportowano projekt: " + str(selected.name))
		return
	var imported := Exchange.read_file(path)
	if imported.error != OK:
		details.text = "Nie można odczytać projektu. Wybierz plik JSON jednego projektu Blockhold. Biblioteka pozostaje bez zmian."
		return
	var disk := _current_library_for_write()
	if disk.error != OK: return
	var merged := Exchange.merge(disk.designs, imported.design)
	if merged.error != OK:
		details.text = "Nie można dodać projektu: biblioteka jest pełna lub dane projektu są nieprawidłowe."
		return
	var error := Library.write_file(merged.designs)
	if error != OK:
		details.text = "Nie udało się zapisać biblioteki. Import nie zmienił dotychczasowych projektów."
		return
	designs = merged.designs
	_refresh()
	names.select(designs.size() - 1)
	_refresh_details()
	hud.set_status("Zaimportowano projekt: " + str(merged.imported_name))

func _duplicate_design() -> void:
	if load_error != OK or names.selected < 0 or names.selected >= designs.size() or not world.can_issue_orders(): return
	var selected: Dictionary = designs[names.selected].duplicate(true)
	var disk := _current_library_for_write()
	if disk.error != OK: return
	var copied := Exchange.duplicate_saved(disk.designs, selected)
	if copied.error != OK:
		if copied.error in [ERR_DOES_NOT_EXIST, ERR_OUT_OF_MEMORY]:
			designs = disk.designs
			_refresh()
		if copied.error == ERR_DOES_NOT_EXIST: details.text = "Projekt zmieniono lub usunięto poza grą. Wybierz ponownie; plik zachowano."
		elif copied.error == ERR_OUT_OF_MEMORY: details.text = "Biblioteka mieści najwyżej 64 projekty. Usuń zbędny układ przed utworzeniem kopii."
		else: details.text = "Nie można skopiować projektu. Dotychczasowe układy zachowano."
		return
	var error := Library.write_file(copied.designs)
	if error != OK: details.text = "Nie udało się zapisać kopii. Bibliotekę i zaznaczony układ zachowano."; return
	designs = copied.designs
	_cancel()
	_refresh()
	names.select(copied.index)
	_refresh_details()
	hud.set_status("Utworzono kopię projektu: " + str(copied.copied_name))

func _delete_design() -> void:
	if load_error != OK or names.selected < 0 or not world.can_issue_orders(): return
	if names.selected >= designs.size(): return
	var selected: Dictionary = designs[names.selected].duplicate(true)
	var disk := _current_library_for_write()
	if disk.error != OK: return
	var index: int = disk.designs.find(selected)
	if index < 0:
		designs = disk.designs
		_refresh()
		details.text = "Projekt zmieniono lub usunięto poza grą. Wybierz ponownie; plik zachowano."
		return
	var updated: Array = disk.designs.duplicate(true)
	updated.remove_at(index)
	var error := Library.write_file(updated)
	if error != OK: details.text = "Usunięcie nie powiodło się (%d)." % error; return
	designs = updated
	_cancel()
	_refresh()

func _begin_place() -> void:
	if load_error != OK or names.selected < 0 or not world.can_issue_orders(): return
	_cancel()
	player.set_mode(PlayerController.Mode.SELECT)
	placing = designs[names.selected].entries.duplicate(true)
	turns = 0
	_rebuild_preview()
	panel.hide()
	hud.set_status("Projekt: LPM ustawia całość · R / rolka: obrót · PPM: zakończ · koszt: " + Library.cost_text(placing))

func _begin_move() -> void:
	if captured_targets.is_empty() or not world.can_issue_orders(): return
	var targets := captured_targets.duplicate(true)
	if not world.can_remove_blueprint_targets(targets):
		details.text = "Wybierz także plany zależne od przenoszonej podpory. Cel mógł już zostać ukończony lub zastąpiony."
		return
	var anchors: Array[Vector3i] = []
	for target: Dictionary in targets: anchors.append(target.cell)
	_cancel()
	player.set_mode(PlayerController.Mode.SELECT)
	move_targets = targets
	placing = Library.capture(world, anchors)
	turns = 0
	_rebuild_preview()
	panel.hide()
	hud.set_status("Przenoszenie planów: LPM zatwierdza całą grupę · R / rolka: obrót · PPM: anuluj")

func _cancel() -> void:
	selecting = false
	dragging = false
	pending.clear()
	planning_requests.clear()
	placing.clear()
	move_targets.clear()
	rotated_entries.clear()
	if is_instance_valid(box): box.cancel()
	for node: Node3D in previews:
		if is_instance_valid(node): node.queue_free()
	previews.clear()
	preview_meshes.clear()
	preview_cell = Vector3i(-1, -1, -1)
	if is_instance_valid(name_edit) and name_edit.has_focus():
		name_edit.release_focus()

func _input(event: InputEvent) -> void:
	if is_instance_valid(exchange_dialog) and exchange_dialog.visible: return
	if world.enable_controls and world.can_issue_orders() and event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed:
		var focused := get_viewport().gui_get_focus_owner()
		if not focused is LineEdit and not focused is TextEdit:
			var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
			if key in [KEY_Z, KEY_Y]:
				_queue_planning(GameCommand.Kind.REDO_PLANNING if key == KEY_Y or event.shift_pressed else GameCommand.Kind.UNDO_PLANNING)
				get_viewport().set_input_as_handled()
				return
	if not selecting and placing.is_empty(): return
	if not world.enable_controls or not world.can_issue_orders() or world.is_world_loading(): _cancel(); return
	if event is InputEventKey and event.pressed and not event.echo:
		var focused := get_viewport().gui_get_focus_owner()
		if focused is LineEdit or focused is TextEdit: return
		if event.keycode == KEY_R or event.physical_keycode == KEY_R:
			if not placing.is_empty(): turns = posmod(turns + 1, 4); _rebuild_preview(); get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE: _cancel() # ESC still belongs to game flow.
	elif event is InputEventMouseMotion:
		pointer = event.position
		if dragging:
			box.show_drag(start, pointer)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and dragging:
			dragging = false
			box.cancel()
			if not hud.is_pointer_over_ui(pointer) and get_viewport().get_visible_rect().has_point(pointer): pending.append({"action": "capture", "rect": Rect2(start, pointer - start).abs()})
			get_viewport().set_input_as_handled()
			return
		if hud.is_pointer_over_ui(pointer): return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_cancel()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if selecting: start = pointer; dragging = true; box.show_drag(start, pointer)
				else: pending.append({"action": "move" if not move_targets.is_empty() else "place", "screen": pointer, "entries": rotated_entries.duplicate(true), "targets": move_targets.duplicate(true), "rotation": turns})
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not placing.is_empty():
			turns = posmod(turns + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 4)
			_rebuild_preview()
			get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if not planning_requests.is_empty():
		var requests := planning_requests.duplicate(true)
		planning_requests.clear()
		if world.enable_controls and world.can_issue_orders():
			for request: Dictionary in requests:
				var result := world.execute_game_command(world.make_world_command(request.kind as GameCommand.Kind, Vector3i.ZERO, request.payload))
				if result.accepted > 0:
					captured.clear()
					captured_targets.clear()
					_refresh()
					hud.set_status("Zmieniono %d planów. Niewykorzystane materiały są zachowane." % result.accepted)
				else: hud.set_status("Nie można zmienić tej grupy: plan ukończono, zastąpiono lub jest podporą innych projektów; ponowienie wymaga wolnego miejsca.")
	if not selecting and placing.is_empty(): return
	if not world.enable_controls or not world.can_issue_orders() or player.mode != PlayerController.Mode.SELECT: _cancel(); return
	var queued := pending.duplicate(true)
	pending.clear()
	for action: Dictionary in queued:
		if action.action == "capture": _capture_rect(action.rect)
		else:
			var cell := world.pick_build_cell(action.screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT:
				var moving: bool = action.action == "move"
				var result := world.execute_game_command(world.make_world_command(GameCommand.Kind.MOVE_BLUEPRINTS if moving else GameCommand.Kind.BUILD_DESIGN, cell,
					{"targets": action.targets, "rotation": action.rotation} if moving else {"entries": action.entries}))
				hud.set_status(("Przeniesiono" if moving else "Ustawiono") + " %d prefabów projektu." % result.accepted if result.accepted > 0 else "Cała grupa pozostaje: kolizja, brak podpory, nieaktualny cel albo niezmienione położenie.")
				if moving and result.accepted > 0:
					captured.clear()
					captured_targets.clear()
					_cancel()
					_refresh()
				preview_dirty = true
	if placing.is_empty(): return
	validation_time -= delta
	var screen := pointer
	if hud.is_pointer_over_ui(screen):
		for node: Node3D in previews: node.hide()
		return
	var cell := world.pick_build_cell(screen)
	if cell == VoxelWorldManager.NO_BUILD_HIT:
		for node: Node3D in previews: node.hide()
		return
	if cell != preview_cell or preview_dirty or validation_time <= 0.0:
		preview_cell = cell
		preview_valid = world.preview_move_blueprints(cell, move_targets, turns) if not move_targets.is_empty() else world.preview_blueprint_design(cell, rotated_entries)
		preview_dirty = false
		validation_time = 0.1
		for index in range(previews.size()):
			var entry: Dictionary = rotated_entries[index]
			previews[index].transform = Catalog.placement_transform(entry.block as Catalog.BlockType, entry.rotation, cell + entry.cell)
			for mesh: MeshInstance3D in preview_meshes[index]: mesh.material_override = player._valid_material if preview_valid else player._invalid_material
	for node: Node3D in previews: node.show()

func _rebuild_preview() -> void:
	for node: Node3D in previews: node.queue_free()
	previews.clear()
	preview_meshes.clear()
	rotated_entries = Library.rotated(placing, turns)
	for entry: Dictionary in rotated_entries:
		var node := Catalog.instantiate_preview(entry.block as Catalog.BlockType)
		node.hide()
		world.add_child(node)
		previews.append(node)
		var meshes: Array[MeshInstance3D] = []
		player._collect_preview_meshes(node, meshes)
		preview_meshes.append(meshes)
	preview_dirty = true

func _capture_rect(rect: Rect2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var anchors: Array[Vector3i] = []
	for states: Dictionary in [world.block_states, world.blueprint_states]:
		for anchor: Vector3i in states:
			var state: Dictionary = states[anchor]
			var cells := world._footprint(anchor, state.id as Catalog.BlockType, state.rotation)
			var center := Vector3.ZERO
			for cell: Vector3i in cells: center += Vector3(cell) + Vector3.ONE * 0.5
			center = world.to_global(center / cells.size())
			if not camera.is_position_behind(center) and rect.has_point(camera.unproject_position(center)): anchors.append(anchor)
	captured = Library.capture(world, anchors)
	captured_targets.clear()
	for anchor: Vector3i in anchors:
		if world.blueprint_states.has(anchor): captured_targets.append({"cell": anchor, "construction_id": world.get_construction_id(anchor, true)})
	if not preload("res://scripts/system/blueprint_history.gd").valid_targets(captured_targets): captured_targets.clear()
	selecting = false
	panel.show()
	_refresh()
	hud.set_status("Zaznaczono %d prefabów. Podaj nazwę i zapisz projekt." % captured.size() if not captured.is_empty() else "Brak konstrukcji albo przekroczony limit 512 prefabów / 4096 komórek.")
