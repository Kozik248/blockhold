class_name MainHUD
extends CanvasLayer
## Interfejs narzędzi. Panel nie przechwytuje kliknięć poza swoim obszarem.

signal tool_selected(mode: int)
signal catalog_opened
signal block_selected(block_type: Catalog.BlockType)
signal quarry_size_changed(size: Vector3i)
signal quarry_confirmed
signal quarry_cancelled
signal quarry_deleted
signal unit_order_requested(kind: int)
signal automatic_targeting_requested(enabled: bool)
signal selection_class_requested(role: int)
signal selection_group_requested(slot: int, store_group: bool)
var selection_tools_row: HBoxContainer
var build_shape_row: HBoxContainer
var build_shape := 0
var build_shape_buttons: Array[Button] = []
var build_layers_spin: SpinBox
var blueprint_library_panel: Control
var blueprint_library_button: Control
var selection_class_buttons: Dictionary = {}
var _selection_help_identity: Dictionary = {}
var selection_slot_option: OptionButton
var selection_store_button: Button
var selection_recall_button: Button
signal intent_edit_requested(intent_id: int, active: bool, cancel: bool)
signal intent_priority_requested(intent_id: int, priority: int)
signal marker_activity_requested(marker_id: int, revision: int, active: bool)
signal marker_worker_limit_requested(marker_id: int, revision: int, limit: int)
signal marker_filter_requested(marker_id: int, revision: int, mask: int)
signal marker_staffing_requested(marker_id: int, revision: int, count: int, priority: int)
signal marker_inspect_requested(marker_id: int)
signal production_policy_edit_requested(cell: Vector3i, target_id: int, mode: int, limit: int, active: bool)
signal stockpile_filter_requested(cell: Vector3i, target_id: int, material_key: String, max_count: int)
const StockpileFilterPanel = preload("res://scripts/ui/stockpile_filter_panel.gd")
var stockpile_filter_panel: PanelContainer
const ProductionPolicy = preload("res://scripts/economy/production_policy.gd")
const StationRecipePanel = preload("res://scripts/ui/station_recipe_panel.gd")
var station_recipe_panel: PanelContainer
const ProductionQueuePanel = preload("res://scripts/ui/production_queue_panel.gd")
var production_queue_panel: PanelContainer
const UnitOrdersPanel = preload("res://scripts/ui/unit_orders_panel.gd")
var unit_orders_panel: PanelContainer
const WorldMinimap = preload("res://scripts/ui/world_minimap.gd")
var minimap: Control
const FirstGamePanel = preload("res://scripts/ui/first_game_panel.gd")
const FirstGameHelp = preload("res://scripts/ui/first_game_help.gd")
const WorkDiagnostics = preload("res://scripts/ui/work_diagnostics.gd")
var first_game_panel: PanelContainer
var craft_batches := 1
var _batch_quantity := 1
var _stock_target := 1
var craft_batch_spin: SpinBox
var production_mode_option: OptionButton
var production_mode := 0 # UI: batches, continuous, target, disable.
var _craft_batch_row: HBoxContainer
var production_queue_button: Button
var forestry_queue_button: Button
var forestry_zone_toggle: CheckBox
var area_task_option: OptionButton
var area_height_spin: SpinBox
var _quarry_title: Label
var _quarry_forestry := false
var _quarry_cleanup := false
var _quarry_tunnel := false
var _quarry_depth_label: Label
var _forestry_row: HBoxContainer
var _production_queue_open := false

const SELECT := 0
const QUARRY := 1
const BUILD := 2
const CRAFT := 3
const SUMMON := 4
const MINE := 5 # Osobne, jawnie wybrane narzędzie wydobycia i drzew.
const DECONSTRUCT := 6 # Appended: earlier tool IDs stay stable.
const STORAGE := 7
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const IconStudioScene = preload("res://scenes/block_icon_studio.tscn")
const TaskCardScene = preload("res://scenes/task_card.tscn")
const GOLD := Color("efc96f")
const TEXT := Color("e1e8ed")
const MUTED := Color("9aafbc")

@export var task_world_path: NodePath = ^"../VoxelWorldManager"
@export var show_idle_task_card := true

# Karty flag reagują na sygnały. Tylko stany wolnych cywilów są odpytywane.
var task_list_container: HBoxContainer
var task_list_scroll: ScrollContainer
var task_list_panel: PanelContainer
var gate_panel: Control
var rack_panel: Control
var general_task_card: TaskCard
var idle_task_card: TaskCard
var _marker_cards: Dictionary[int, TaskCard] = {}
var _task_world: VoxelWorldManager
var _task_manager: TaskManager
var _task_card_timer: Timer
var _task_tracking_configured := false

var _status_expanded := false
var _status_details: Button
var _root: Control
# _build_panel keeps the existing integration point; it now refers to CatalogPanel.
var _build_panel: PanelContainer
var _sidebar: HBoxContainer
var _category_bar: PanelContainer
var _category_list: VBoxContainer
var _category_buttons: Dictionary[String, Button] = {}
var _catalog_title: Label
var _catalog_count: Label
var _catalog_scroll: ScrollContainer
var _catalog_sections: VBoxContainer
var _active_category: String = ""
var _catalog_revision: int = -1
var _icon_studio: BlockIconStudio
var _icon_requests: Array[Dictionary] = []
var _icon_queue_running: bool = false
var _icon_generation: int = 0
var _icon_catalog_revision: int = -1
var _quarry_panel: PanelContainer
var _status: Label
# Tool IDs remain stable for PlayerController; BUILD has no bottom-bar button.
var _tool_buttons: Array[Button] = [null, null, null, null, null, null, null, null]
var _block_buttons: Dictionary[Catalog.BlockType, Button] = {}
var _sliders: Array[HSlider] = []
var _values: Array[Label] = []
var _quarry_size := Vector3i(3, 3, 3) # X szerokość / Y głębokość / Z długość.
var _quarry_bounds := Integrity.DIMENSIONS
var _quarry_preserve_stairs := true
var _quarry_hint: Label
var _quarry_assigned := 0
var _allocation_label: Label
var _mode := SELECT
var _selected_block: Catalog.BlockType = Catalog.BlockType.STONE


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_stylebox("normal", "Button", _box(Color("202e3b"), Color("405362"), 8))
	theme.set_stylebox("hover", "Button", _box(Color("304657"), GOLD, 8))
	theme.set_stylebox("pressed", "Button", _box(Color("3f4036"), GOLD, 8))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	_root.theme = theme
	minimap = WorldMinimap.new()
	minimap.name = "Minimap"
	_root.add_child(minimap)
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -206
	minimap.offset_right = -18
	minimap.offset_top = 24
	minimap.offset_bottom = 224
	minimap.add_theme_stylebox_override("panel",_box(Color("111b24"),Color("405362"),8))
	unit_orders_panel = UnitOrdersPanel.new()
	_root.add_child(unit_orders_panel)
	unit_orders_panel.minimum_size_changed.connect(func(): _layout_panels.call_deferred())
	unit_orders_panel.visibility_changed.connect(func(): _layout_panels.call_deferred())
	var world_info := get_node_or_null("../HUD/Panel") as Control
	if world_info != null:
		world_info.minimum_size_changed.connect(func(): _layout_panels.call_deferred())
		_status_details = Button.new()
		_status_details.name = "StatusDetails"
		_status_details.theme = _root.theme
		_status_details.toggle_mode = true
		_status_details.custom_minimum_size.y = 30
		_status_details.tooltip_text = "Rozwiń pełne informacje i sterowanie. W zwartym widoku najedź na licznik lub komunikat, aby odczytać całość."
		world_info.get_node("Text").add_child(_status_details)
		world_info.get_node("Text").move_child(_status_details,0)
		_status_details.toggled.connect(func(expanded:bool):
			_status_expanded=expanded
			_layout_panels())
	unit_orders_panel.order_requested.connect(func(kind: int): unit_order_requested.emit(kind))
	unit_orders_panel.automatic_targeting_requested.connect(func(enabled: bool): automatic_targeting_requested.emit(enabled))
	first_game_panel = FirstGamePanel.new()
	first_game_panel.add_theme_stylebox_override("panel", _box(Color("111b24"), Color("405362"), 10))
	_root.add_child(first_game_panel)
	first_game_panel.minimum_size_changed.connect(_queue_guide_layout)
	production_queue_panel = ProductionQueuePanel.new()
	production_queue_panel.station_located.connect(func():
		_production_queue_open = false
		production_queue_panel.hide())
	production_queue_panel.priority_requested.connect(func(id: int, priority: int): intent_priority_requested.emit(id, priority))
	production_queue_panel.add_theme_stylebox_override("panel", _box(Color("111b24"), Color("405362"), 10))
	_root.add_child(production_queue_panel)
	production_queue_panel.edit_requested.connect(func(id: int, active: bool, cancel: bool): intent_edit_requested.emit(id, active, cancel))
	production_queue_panel.policy_edit_requested.connect(func(cell: Vector3i, id: int, mode: int, limit: int, active: bool):
		production_policy_edit_requested.emit(cell, id, mode, limit, active))
	stockpile_filter_panel = StockpileFilterPanel.new()
	stockpile_filter_panel.add_theme_stylebox_override("panel", _box(Color("111b24"), Color("405362"), 10))
	_root.add_child(stockpile_filter_panel)
	stockpile_filter_panel.filter_requested.connect(func(cell: Vector3i, id: int, key: String, count: int):
		stockpile_filter_requested.emit(cell, id, key, count))
	station_recipe_panel = StationRecipePanel.new()
	station_recipe_panel.add_theme_stylebox_override("panel", _box(Color("111b24"), Color("405362"), 10))
	_root.add_child(station_recipe_panel)
	# An offscreen SubViewport has no visible rectangle and receives no HUD input.
	_icon_studio = IconStudioScene.instantiate() as BlockIconStudio
	_icon_studio.name = "BlockIconStudio"
	add_child(_icon_studio)
	_create_bottom_bar()
	_create_task_list()
	_create_build_panel()
	_create_quarry_panel()
	_root.resized.connect(_layout_panels)
	_layout_panels.call_deferred()
	set_mode(SELECT)
	set_status("LPM: wykop blok lub zetnij drzewo")
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		_refresh_camera_help(settings.get_settings())
		settings.settings_applied.connect(_refresh_camera_help)
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null:
		save_manager.status_changed.connect(set_status)
	# HUD działa także samodzielnie w testach/edytorze. Wiązanie po ready
	# pozwala światu dokończyć konfigurację i odtwarza już istniejące flagi.
	_bind_initial_task_world.call_deferred()


func _create_task_list() -> void:
	task_list_panel = _panel("TaskList", -480, -262, 480, -158)
	task_list_panel.add_theme_stylebox_override("panel",
		_box(Color(0.045, 0.062, 0.08, 0.96), Color("3c5160"), 10))
	task_list_scroll = ScrollContainer.new()
	task_list_scroll.name = "Scroll"
	task_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	task_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	task_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	task_list_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	task_list_scroll.mouse_force_pass_scroll_events = false
	task_list_scroll.gui_input.connect(_on_task_list_input)
	task_list_panel.add_child(task_list_scroll)
	task_list_panel.minimum_size_changed.connect(func(): _layout_panels.call_deferred())
	task_list_container = HBoxContainer.new()
	task_list_container.name = "TaskListContainer"
	task_list_container.add_theme_constant_override("separation", 10)
	task_list_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_list_scroll.add_child(task_list_container)
	general_task_card = _new_task_card("GeneralTaskCard", "Budowanie / Logistyka")
	general_task_card.tooltip_text = "Aktywni cywile bez przydziału do flagi · odświeżanie co 0,5 s"
	if show_idle_task_card:
		idle_task_card = _new_task_card("IdleTaskCard", "Bezczynni")
		idle_task_card.tooltip_text = "Cywile w IDLE bez przydziału do flagi"
	_task_card_timer = Timer.new()
	_task_card_timer.name = "TaskCardPollTimer"
	_task_card_timer.wait_time = 0.5
	_task_card_timer.timeout.connect(refresh_general_cards)
	add_child(_task_card_timer)
	_task_card_timer.start() # Inherit: pauza gry zatrzymuje również odpytywanie.


func _on_task_list_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
				MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			var direction := 1.0 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT] else -1.0
			# Przewijamy przed accept_event: ogólny filtr paneli celowo blokuje
			# rolkę, zanim ScrollContainer obsłuży ją natywnie. Range zaciska końce.
			task_list_scroll.get_h_scroll_bar().value += direction * 64.0 * event.factor
		task_list_scroll.accept_event() # Również na końcu paska: bez zoomu kamery.


func _new_task_card(node_name: String, caption: String) -> TaskCard:
	var card := TaskCardScene.instantiate() as TaskCard
	card.name = node_name
	task_list_container.add_child(card)
	card.set_task_name(caption)
	return card


func _bind_initial_task_world() -> void:
	if is_inside_tree() and not _task_tracking_configured:
		configure_task_tracking(get_node_or_null(task_world_path) as VoxelWorldManager)


## Zmiana świata odłącza poprzednie sygnały, bez pozostawiania kart/referencji.
func configure_task_tracking(world: VoxelWorldManager) -> void:
	_task_tracking_configured = true # Jawne wiązanie ma pierwszeństwo przed deferred.
	var manager := world.get_node_or_null("TaskManager") as TaskManager if is_instance_valid(world) else null
	if _task_world == world and _task_manager == manager:
		_sync_task_cards() # Ponowne wiązanie tego samego świata zachowuje karty.
		return
	_disconnect_task_tracking()
	_clear_marker_cards()
	_task_world = world
	_layout_panels.call_deferred()
	if is_instance_valid(minimap): minimap.bind_world(world)
	_task_manager = manager
	if is_instance_valid(_task_manager):
		_task_manager.marker_created.connect(_on_task_marker_created)
		_task_manager.marker_destroyed.connect(_on_task_marker_destroyed)
		_task_manager.workers_assigned_changed.connect(_on_task_workers_assigned_changed)
	if is_instance_valid(_task_world):
		_task_world.world_reset.connect(_sync_task_cards)
	_sync_task_cards()


func _disconnect_task_tracking() -> void:
	if is_instance_valid(_task_manager):
		if _task_manager.marker_created.is_connected(_on_task_marker_created):
			_task_manager.marker_created.disconnect(_on_task_marker_created)
		if _task_manager.marker_destroyed.is_connected(_on_task_marker_destroyed):
			_task_manager.marker_destroyed.disconnect(_on_task_marker_destroyed)
		if _task_manager.workers_assigned_changed.is_connected(_on_task_workers_assigned_changed):
			_task_manager.workers_assigned_changed.disconnect(_on_task_workers_assigned_changed)
	if is_instance_valid(_task_world) and _task_world.world_reset.is_connected(_sync_task_cards):
		_task_world.world_reset.disconnect(_sync_task_cards)
	_task_world = null
	_task_manager = null


func _sync_task_cards() -> void:
	var alive_ids: Dictionary = {}
	if is_instance_valid(_task_manager):
		for marker: TaskMarker3D in _task_manager.get_markers():
			alive_ids[marker.get_instance_id()] = true
			_on_task_marker_created(marker)
	for marker_id: int in _marker_cards.keys():
		if not alive_ids.has(marker_id):
			_remove_marker_card(marker_id)
	refresh_general_cards()


func _on_task_marker_created(marker: TaskMarker3D) -> void:
	if not is_instance_valid(marker) or marker.is_queued_for_deletion():
		return
	var marker_id := marker.get_instance_id()
	if get_marker_card(marker_id) == null:
		var card := _new_task_card("MarkerCard_%d" % marker_id, marker.task_label())
		card.tooltip_text = "Górnicy ręcznie przypisani do tej flagi"
		_marker_cards[marker_id] = card
		var reference: WeakRef = weakref(marker)
		card.enable_activity_control(marker.work_enabled)
		if marker.task_type != TaskMarker3D.TaskType.QUARRY:
			card.enable_inspect_control()
			card.inspect_requested.connect(func():
				var current := reference.get_ref() as TaskMarker3D
				if is_instance_valid(current) and not current.is_queued_for_deletion():
					marker_inspect_requested.emit(_task_world.get_entity_id(current)))
		card.set_worker_limit_control(marker.worker_limit)
		card.set_staffing_control(marker.auto_workers, marker.staffing_priority)
		card.staffing_requested.connect(func(count: int, priority: int):
			var current := reference.get_ref() as TaskMarker3D
			if is_instance_valid(current) and not current.is_queued_for_deletion():
				marker_staffing_requested.emit(_task_world.get_entity_id(current), current.revision, count, priority))
		marker.staffing_changed.connect(func(current: TaskMarker3D):
			var current_card := get_marker_card(current.get_instance_id())
			if current_card != null: current_card.set_staffing_control(current.auto_workers, current.staffing_priority))
		if marker.task_type != TaskMarker3D.TaskType.FORESTRY: card.set_filter_control(marker.material_filter, marker.task_type == TaskMarker3D.TaskType.CLEANUP)
		card.filter_requested.connect(func(mask: int):
			var current := reference.get_ref() as TaskMarker3D
			if is_instance_valid(current) and not current.is_queued_for_deletion():
				marker_filter_requested.emit(_task_world.get_entity_id(current), current.revision, mask))
		marker.filter_changed.connect(func(current: TaskMarker3D):
			var current_card := get_marker_card(current.get_instance_id())
			if current_card != null: current_card.set_filter_control(current.material_filter, current.task_type == TaskMarker3D.TaskType.CLEANUP))
		card.worker_limit_requested.connect(func(limit: int):
			var current := reference.get_ref() as TaskMarker3D
			if is_instance_valid(current) and not current.is_queued_for_deletion():
				marker_worker_limit_requested.emit(_task_world.get_entity_id(current), current.revision, limit))
		marker.worker_limit_changed.connect(func(current: TaskMarker3D):
			var current_card := get_marker_card(current.get_instance_id())
			if current_card != null: current_card.set_worker_limit_control(current.worker_limit))
		card.activity_requested.connect(func():
			var current := reference.get_ref() as TaskMarker3D
			if is_instance_valid(current) and not current.is_queued_for_deletion():
				marker_activity_requested.emit(_task_world.get_entity_id(current), current.revision, not current.work_enabled))
		marker.activity_changed.connect(func(current: TaskMarker3D):
			var current_card := get_marker_card(current.get_instance_id())
			if current_card != null: current_card.enable_activity_control(current.work_enabled))
	# Pruning może synchronicznie wywołać inne callbacki przydziału.
	_on_task_workers_assigned_changed(marker_id, marker.get_assigned_worker_count())


func _on_task_marker_destroyed(marker: TaskMarker3D) -> void:
	if is_instance_valid(marker):
		_remove_marker_card(marker.get_instance_id())


func _on_task_workers_assigned_changed(marker_id: int, count: int) -> void:
	var card := get_marker_card(marker_id)
	if card != null:
		card.update_dots(count)


func get_marker_card(marker_id: int) -> TaskCard:
	var card := _marker_cards.get(marker_id) as TaskCard
	return card if is_instance_valid(card) and not card.is_queued_for_deletion() else null


func _remove_marker_card(marker_id: int) -> void:
	var card := get_marker_card(marker_id)
	_marker_cards.erase(marker_id)
	if card != null:
		# Usunięta karta nie zajmuje miejsca do końca klatki i nie reaguje na UI.
		if card.get_parent() != null:
			card.get_parent().remove_child(card)
		card.queue_free()


func _clear_marker_cards() -> void:
	for marker_id: int in _marker_cards.keys():
		_remove_marker_card(marker_id)


## Definicja użytkownika: żywy cywil, bez flagi, stan inny niż IDLE.
## Ruch ręczny/panika/spadanie także są aktywnością; rycerze nie są logistyką.
func refresh_general_cards() -> void:
	var active_count := 0
	var idle_count := 0
	if is_instance_valid(_task_world):
		for worker: WorkerAI in _task_world.get_workers():
			if worker.role != WorkerAI.Role.CIVILIAN or worker.assigned_marker() != null:
				continue
			if worker.state == WorkerAI.State.IDLE:
				idle_count += 1
			else:
				active_count += 1
	if is_instance_valid(general_task_card):
		general_task_card.update_dots(active_count)
	if is_instance_valid(idle_task_card):
		idle_task_card.update_dots(idle_count)
	if is_instance_valid(_task_world):
		var work_snapshot := WorkDiagnostics.capture(_task_manager)
		for marker: TaskMarker3D in _task_manager.get_markers():
			var card := get_marker_card(marker.get_instance_id())
			if card != null and marker.task_type != TaskMarker3D.TaskType.FORESTRY: card.set_filter_control(marker.material_filter, marker.task_type == TaskMarker3D.TaskType.CLEANUP)
			if card != null and card.worker_limit_spin != null and not card.worker_limit_spin.get_line_edit().has_focus():
				card.set_worker_limit_control(marker.worker_limit)
			if card != null and card.auto_workers_spin != null and not card.auto_workers_spin.get_line_edit().has_focus() and not card.staffing_priority_spin.get_line_edit().has_focus():
				card.set_staffing_control(marker.auto_workers, marker.staffing_priority)
		var explanation_workers: Array = _task_world.get_workers().filter(func(worker: WorkerAI): return worker.is_selected)
		_update_selection_explanation(explanation_workers, work_snapshot)
		var queue_reasons: Array = work_snapshot.get("pending_reasons", [])
		var queue_lines: Array[String] = []
		for reason: Dictionary in queue_reasons:
			queue_lines.append(str(reason.text))
		general_task_card.tooltip_text = "%s · Pracownicy: %d" % [general_task_card.task_name, active_count]
		if not queue_lines.is_empty():
			general_task_card.tooltip_text += "\n" + "\n".join(queue_lines)
		first_game_panel.refresh(_task_world)
		production_queue_panel.refresh(_task_manager, work_snapshot)
		stockpile_filter_panel.refresh_stock(_task_world)


func _box(fill: Color, border: Color, padding: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


func _panel(node_name: String, left: float, top: float, right: float, bottom: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = left
	panel.offset_top = top
	panel.offset_right = right
	panel.offset_bottom = bottom
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_block_panel_input(panel)
	panel.add_theme_stylebox_override("panel", _box(Color(0.045, 0.068, 0.095, 0.97), Color("3c5160")))
	_root.add_child(panel)
	return panel


func _column(parent: Node, node_name: String = "Content") -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = node_name
	column.add_theme_constant_override("separation", 10)
	parent.add_child(column)
	return column


func _label(parent: Node, content: String, size: int = 16, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, node_name: String, caption: String, minimum: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = minimum
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button


func _create_bottom_bar() -> void:
	var panel := _panel("BottomBar", -420, -146, 420, -20)
	var column := _column(panel)
	panel.minimum_size_changed.connect(func(): _layout_panels.call_deferred())
	var status_row := HBoxContainer.new()
	column.add_child(status_row)
	_status = _label(status_row, "", 14, MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 34
	selection_tools_row = HBoxContainer.new()
	status_row.add_child(selection_tools_row)
	build_shape_row = HBoxContainer.new()
	build_shape_row.name = "BuildShapeTools"
	column.add_child(build_shape_row)
	build_shape_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	for index in range(4):
		var label: String = ["Linia", "Warstwa", "Ściana", "Obwód"][index]
		var button := _button(build_shape_row, "BuildShape_%d" % index, label, Vector2(84, 34))
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == 0
		button.pressed.connect(func():
			build_shape = index
			build_layers_spin.visible = index > 0)
		build_shape_buttons.append(button)
	build_layers_spin = SpinBox.new()
	build_layers_spin.name = "BuildLayers"
	build_layers_spin.min_value = 1
	build_layers_spin.max_value = 16
	build_layers_spin.value = 1
	build_layers_spin.prefix = "Warstwy "
	build_layers_spin.custom_minimum_size.x = 126
	build_layers_spin.tooltip_text = "Liczba warstw całych prefabów nad początkową wysokością. Wysokie plany nadal wymagają dojścia pracowników."
	build_shape_row.add_child(build_layers_spin)
	build_layers_spin.hide()
	for entry: Array in [[WorkerAI.Role.CIVILIAN, "Cywile"], [WorkerAI.Role.KNIGHT, "Rycerze"], [WorkerAI.Role.ARCHER, "Łucz."], [WorkerAI.Role.HALBERDIER, "Halab."], [WorkerAI.Role.ARBALIST, "Kusz."]]:
		var button := _button(selection_tools_row, "SelectRole_%d" % int(entry[0]), entry[1], Vector2(66, 34))
		button.tooltip_text = "Zaznacz własne żywe jednostki tej klasy. Shift dodaje do zaznaczenia."
		button.pressed.connect(func(): selection_class_requested.emit(int(entry[0])))
		selection_class_buttons[int(entry[0])] = button
		if int(entry[0]) in [WorkerAI.Role.ARCHER,WorkerAI.Role.HALBERDIER,WorkerAI.Role.ARBALIST]: button.hide()
	selection_slot_option = OptionButton.new()
	selection_slot_option.custom_minimum_size = Vector2(64, 34)
	selection_slot_option.focus_mode = Control.FOCUS_NONE
	for slot in range(1, 10): selection_slot_option.add_item("Gr. %d" % slot)
	selection_tools_row.add_child(selection_slot_option)
	selection_store_button = _button(selection_tools_row, "StoreSelectionGroup", "Zapisz", Vector2(64, 34))
	selection_store_button.tooltip_text = "Zapisz obecne zaznaczenie w tej grupie. Skrót: Ctrl + 1–9."
	selection_store_button.pressed.connect(func(): selection_group_requested.emit(selection_slot_option.selected + 1, true))
	selection_recall_button = _button(selection_tools_row, "RecallSelectionGroup", "Wybierz", Vector2(72, 34))
	selection_recall_button.tooltip_text = "Wywołaj zapisaną grupę. Skrót: 1–9; Shift dodaje do zaznaczenia."
	selection_recall_button.pressed.connect(func(): selection_group_requested.emit(selection_slot_option.selected + 1, false))
	_forestry_row = HBoxContainer.new()
	status_row.add_child(_forestry_row)
	forestry_zone_toggle = CheckBox.new()
	forestry_zone_toggle.name = "ForestryZone"
	forestry_zone_toggle.text = "Trwała strefa"
	forestry_zone_toggle.focus_mode = Control.FOCUS_NONE
	forestry_zone_toggle.tooltip_text = "Alt + przeciągnij LPM: utwórz flagę wybranej pracy. Przypisz cywilów PPM; pusta strefa pozostaje."
	_forestry_row.add_child(forestry_zone_toggle)
	area_task_option = OptionButton.new()
	area_task_option.name = "AreaTask"
	area_task_option.focus_mode = Control.FOCUS_NONE
	area_task_option.add_item("Drzewa")
	area_task_option.add_item("Luźne surowce")
	area_task_option.add_item("Tunel")
	area_task_option.tooltip_text = "Drzewa: ścinanie i transport kłód. Luźne surowce: zbieranie do magazynu z wybranego obszaru."
	area_task_option.hide()
	_forestry_row.add_child(area_task_option)
	area_height_spin = SpinBox.new()
	area_height_spin.name = "AreaHeight"
	area_height_spin.min_value = 2
	area_height_spin.max_value = Integrity.SIZE_Y - 1
	area_height_spin.step = 1
	area_height_spin.value = 2
	area_height_spin.prefix = "Wys. "
	area_height_spin.custom_minimum_size.x = 96
	area_height_spin.tooltip_text = "Wysokość tunelu. Zaznaczenie zaczyna się od dolnego bloku ściany; podłoga i strop poza obszarem pozostają."
	area_height_spin.hide()
	_forestry_row.add_child(area_height_spin)
	area_task_option.item_selected.connect(func(index: int):
		area_height_spin.visible = index == 2 and forestry_zone_toggle.button_pressed and _mode == MINE
		_layout_panels.call_deferred())
	forestry_zone_toggle.toggled.connect(func(enabled: bool):
		area_task_option.visible = enabled and _mode == MINE
		area_height_spin.visible = enabled and _mode == MINE and area_task_option.selected == 2
		_layout_panels.call_deferred())
	forestry_queue_button = _button(_forestry_row, "ForestryQueue", "Zlecenia drzew", Vector2(142, 34))
	forestry_queue_button.pressed.connect(func():
		_production_queue_open = not _production_queue_open
		production_queue_panel.visible = _mode in [MINE, SUMMON, DECONSTRUCT] and _production_queue_open
		var view := 2 if _mode == MINE else 3
		production_queue_panel.view_option.select(view)
		production_queue_panel.view_option.item_selected.emit(view))
	_craft_batch_row = HBoxContainer.new()
	status_row.add_child(_craft_batch_row)
	production_mode_option = OptionButton.new()
	production_mode_option.name = "ProductionMode"
	production_mode_option.focus_mode = Control.FOCUS_NONE
	for label: String in ["Partie", "Ciągle", "Do zapasu", "Wyłącz"]:
		production_mode_option.add_item(label)
	production_mode_option.item_selected.connect(func(index: int):
		if production_mode == 0:
			_batch_quantity = craft_batches
		elif production_mode == 2:
			_stock_target = craft_batches
		production_mode = index
		var target_mode := index == 2
		craft_batch_spin.max_value = ProductionPolicy.MAX_TARGET if target_mode else preload("res://scripts/system/game_command.gd").MAX_CRAFT_BATCHES
		craft_batch_spin.value = _stock_target if target_mode else _batch_quantity
		craft_batches = int(craft_batch_spin.value)
		craft_batch_spin.tooltip_text = "Docelowa liczba sztuk wybranego produktu." if target_mode else "Liczba partii wybranej receptury."
		craft_batch_spin.visible = index == 0 or target_mode)
	_craft_batch_row.add_child(production_mode_option)
	craft_batch_spin = SpinBox.new()
	craft_batch_spin.name = "CraftBatches"
	craft_batch_spin.min_value = 1
	craft_batch_spin.max_value = preload("res://scripts/system/game_command.gd").MAX_CRAFT_BATCHES
	craft_batch_spin.step = 1
	craft_batch_spin.value = 1
	craft_batch_spin.custom_minimum_size.x = 86
	craft_batch_spin.tooltip_text = "Liczba partii wybranej receptury."
	craft_batch_spin.value_changed.connect(func(value: float): craft_batches = int(value))
	_craft_batch_row.add_child(craft_batch_spin)
	production_queue_button = _button(_craft_batch_row, "OpenProductionQueue", "Kolejka", Vector2(92, 34))
	production_queue_button.pressed.connect(func():
		_production_queue_open = not _production_queue_open
		production_queue_panel.visible = _mode == CRAFT and _production_queue_open
		production_queue_panel.refresh(_task_manager))
	var row := GridContainer.new()
	row.columns = 5
	row.name = "Tools"
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 8)
	column.add_child(row)
	var tools := [
		{"id": SELECT, "name": "Select", "caption": "Zaznacz\nSelect"},
		{"id": MINE, "name": "Mine", "caption": "Kop / Ścinaj\nMine"},
		{"id": QUARRY, "name": "Quarry", "caption": "Kamieniołom\nQuarry"},
		{"id": CRAFT, "name": "Craft", "caption": "Zleć produkcję\nOrder Craft"},
		{"id": SUMMON, "name": "Summon", "caption": "Przyzwij Pracownika\nSummon"},
	]
	for tool: Dictionary in tools:
		var button := _button(row, tool.name, tool.caption, Vector2(178, 58))
		button.add_theme_font_size_override("font_size", 14)
		button.toggle_mode = true
		button.pressed.connect(_select_tool.bind(int(tool.id)))
		_tool_buttons[int(tool.id)] = button
	_tool_buttons[CRAFT].tooltip_text = "Wybierz tryb produkcji i kliknij ukończone stanowisko. Jeśli ma kilka receptur, wybierz produkt."
	_tool_buttons[SELECT].tooltip_text = "LPM: wybierz pracownika · przeciągnij LPM: zaznacz grupę · PPM na teren: bezpośredni ruch"
	_tool_buttons[SUMMON].tooltip_text = "LPM bezpośrednio na żywy Kryształ. Koszt: 1 ruda. Cywil przynosi ją z magazynu lub ziemi i pracuje 3 s."


func _create_build_panel() -> void:
	_sidebar = HBoxContainer.new()
	_sidebar.name = "BuildSidebar"
	_sidebar.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_sidebar.anchor_bottom = 1.0
	_sidebar.offset_left = 16
	_sidebar.offset_top = 24
	_sidebar.offset_bottom = -278
	_sidebar.grow_horizontal = Control.GROW_DIRECTION_END
	_sidebar.add_theme_constant_override("separation", 10)
	_block_panel_input(_sidebar)
	_root.add_child(_sidebar)
	_category_bar = _side_panel(_sidebar, "CategoryBar", 88)
	var rail_scroll := ScrollContainer.new()
	rail_scroll.name = "Scroll"
	rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail_scroll.follow_focus = true
	_category_bar.add_child(rail_scroll)
	var rail_margin := _margin(rail_scroll, 8)
	rail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rail := _column(rail_margin, "Content")
	var heading := _label(rail, "BUDUJ", 11, GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_category_list = _column(rail, "Categories")
	_category_list.add_theme_constant_override("separation", 8)
	var deconstruct := _button(rail, "Deconstruct", "Rozbierz", Vector2(68, 48))
	deconstruct.add_theme_font_size_override("font_size", 11)
	deconstruct.toggle_mode = true
	deconstruct.tooltip_text = "Deconstruct · LPM na ukończony mur, schody lub budynek gracza. Praca: 2 s, zwrot kosztu budowy. Teren i projekty pozostają bez zmian."
	deconstruct.pressed.connect(_select_tool.bind(DECONSTRUCT))
	_tool_buttons[DECONSTRUCT] = deconstruct
	var storage := _button(rail, "Storage", "Magazyny", Vector2(68, 42))
	storage.add_theme_font_size_override("font_size", 11)
	storage.toggle_mode = true
	storage.pressed.connect(_select_tool.bind(STORAGE))
	_tool_buttons[STORAGE] = storage
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(spacer)
	var hint := _label(rail, "WYBIERZ\nKATEGORIĘ", 9, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_panel = _side_panel(_sidebar, "CatalogPanel", 360)
	var column := _column(_margin(_build_panel, 14), "Content")
	var header := HBoxContainer.new()
	header.name = "Header"
	column.add_child(header)
	_catalog_title = _label(header, "", 23, TEXT)
	_catalog_title.name = "CategoryTitle"
	_catalog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button(header, "Close", "X", Vector2(32, 32))
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.tooltip_text = "Zamknij katalog · wybrany klocek pozostaje aktywny"
	close.pressed.connect(close_category)
	_catalog_count = _label(column, "", 12, MUTED)
	_catalog_count.name = "BlockCount"
	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.name = "Scroll"
	_catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalog_scroll.mouse_force_pass_scroll_events = false
	column.add_child(_catalog_scroll)
	_catalog_sections = _column(_catalog_scroll, "Sections")
	_catalog_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_sections.add_theme_constant_override("separation", 18)
	var footer := _label(column, "LPM: klocek · przeciągnij: linia projektów.\nR / rolka: obrót · PPM na mapie: zakończ", 12, MUTED)
	footer.name = "Hint"
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refresh_categories()
	_build_panel.hide()


func _side_panel(parent: Node, node_name: String, width: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", _box(Color(0.045, 0.062, 0.08, 0.96), Color("42505a"), 0))
	_block_panel_input(panel)
	parent.add_child(panel)
	return panel


func _margin(parent: Node, padding: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, padding)
	parent.add_child(margin)
	return margin


func _refresh_categories() -> void:
	if _catalog_revision == Catalog.registry_revision:
		return
	for child: Node in _category_list.get_children():
		_category_list.remove_child(child)
		child.queue_free()
	_category_buttons.clear()
	for category: String in Catalog.build_categories():
		var node_name: String = {"Kamień": "Stone", "Drewno": "Wood", "Funkcjonalne": "Functional"}.get(category, category.validate_node_name())
		var caption := "Funkcje" if category == "Funkcjonalne" else category
		var button := _button(_category_list, str(node_name), caption, Vector2(68, 64))
		button.add_theme_font_size_override("font_size", 12)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.tooltip_text = category
		button.toggle_mode = true
		button.pressed.connect(open_category.bind(category))
		_category_buttons[category] = button
	_catalog_revision = Catalog.registry_revision


## Browsing does not change the active tool. Only choosing a block starts BUILD.
func open_category(category_name: String) -> void:
	_refresh_categories()
	if not _category_buttons.has(category_name):
		return
	catalog_opened.emit()
	_icon_generation += 1
	_icon_requests.clear()
	# A registry reload can replace a prefab while retaining its persistent ID.
	if _icon_catalog_revision != Catalog.registry_revision:
		_icon_studio.invalidate_cache()
		_icon_catalog_revision = Catalog.registry_revision
	_active_category = category_name
	_catalog_title.text = category_name
	_block_buttons.clear()
	for child: Node in _catalog_sections.get_children():
		_catalog_sections.remove_child(child)
		child.queue_free()
	var total := 0
	for subcategory: String in Catalog.build_subcategories(category_name):
		var section := _column(_catalog_sections, "Section_%d" % total)
		section.set_meta("subcategory", subcategory)
		var heading := HBoxContainer.new()
		section.add_child(heading)
		_label(heading, subcategory.to_upper(), 12, GOLD)
		var separator := HSeparator.new()
		separator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		separator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(separator)
		var grid := GridContainer.new()
		grid.name = "Blocks"
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		section.add_child(grid)
		for block_type: Catalog.BlockType in Catalog.build_ids_in_category(category_name, subcategory):
			var data := Catalog.definition(block_type)
			_add_block(grid, str(data.get("scene_name", "Block_%d" % block_type)), Catalog.display_name(block_type), block_type)
			total += 1
	_catalog_count.text = "%d dostępnych projektów" % total
	_catalog_scroll.scroll_vertical = 0
	_build_panel.show()
	_sync_selection()
	_sidebar.queue_sort()
	_layout_panels.call_deferred()
	# Buttons become clickable immediately; only their images arrive asynchronously.
	_populate_icons.call_deferred()


func close_category() -> void:
	_icon_generation += 1
	_icon_requests.clear()
	_build_panel.hide()
	_active_category = ""
	_sync_selection()
	_sidebar.queue_sort()
	_layout_panels.call_deferred()


func _sync_selection() -> void:
	for category: String in _category_buttons:
		_category_buttons[category].set_pressed_no_signal(_build_panel.visible and category == _active_category)
	for block_type: Catalog.BlockType in _block_buttons:
		_block_buttons[block_type].set_pressed_no_signal(_mode == BUILD and block_type == _selected_block)


## Prevent wheel fallback at scroll boundaries from reaching the RTS camera.
func _block_panel_input(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_force_pass_scroll_events = false
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			control.accept_event())


# A wrapped guide can change its minimum while the layout is being computed.
# Schedule at most once per frame instead of feeding the same deferred flush.
var _guide_layout_scheduled := false
func _queue_guide_layout() -> void:
	if _guide_layout_scheduled or not is_inside_tree():return
	_guide_layout_scheduled = true
	get_tree().process_frame.connect(_flush_guide_layout,CONNECT_ONE_SHOT)

func _flush_guide_layout() -> void:
	_guide_layout_scheduled = false
	if is_inside_tree():_layout_panels()


func _layout_panels() -> void:
	if not is_instance_valid(_sidebar):
		return
	var size := _root.size
	var compact := size.x < 1100.0 or size.y < 700.0
	var normal_status := is_instance_valid(_task_world) and _task_world.preset == 7
	var compact_info := compact or (normal_status and not _status_expanded)
	if is_instance_valid(_status_details):
		_status_details.visible = normal_status and not compact
		_status_details.text = "Zwiń informacje" if _status_expanded else "Rozwiń informacje"
	var compact_units: bool = compact and is_instance_valid(unit_orders_panel) and unit_orders_panel.visible
	unit_orders_panel.set_compact_layout(compact_units)
	var tools := _root.get_node("BottomBar/Content/Tools") as GridContainer
	tools.columns = 3 if compact else 5
	tools.visible = not compact_units
	var catalog_hint := _build_panel.get_node_or_null("Margin/Content/Hint") as Control
	if catalog_hint != null: catalog_hint.visible = not compact
	if is_instance_valid(_catalog_count): _catalog_count.visible = not compact
	var info_panel := get_node_or_null("../HUD/Panel") as Control
	if info_panel != null:
		for node_name: String in ["Title", "Controls", "Caption"]:
			var label := info_panel.get_node_or_null("Text/" + node_name) as Control
			if label != null: label.visible = not compact_info
		for node_name: String in ["WorkerStatus", "TaskCounts", "ThreatStatus", "CombatStatus"]:
			var label := info_panel.get_node_or_null("Text/" + node_name) as Label
			if label != null:
				label.custom_minimum_size.x = 280.0 if compact else 335.0
				label.max_lines_visible = (2 if node_name == "WorkerStatus" else 1) if compact else (2 if compact_info and node_name == "WorkerStatus" else -1)
				label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if compact or (compact_info and node_name == "WorkerStatus") else TextServer.OVERRUN_NO_TRIMMING
				label.mouse_filter = Control.MOUSE_FILTER_STOP if compact_info or node_name == "TaskCounts" else Control.MOUSE_FILTER_IGNORE
				if node_name == "TaskCounts" and label.has_meta("compact_counts"):
					label.text = label.get_meta("compact_counts" if compact else "stock_summary")
				if not label.has_meta("status_tooltip"):
					label.set_meta("status_tooltip",true)
					label.mouse_entered.connect(func(): label.tooltip_text = str(label.get_meta("status_details",label.text)))
		if is_instance_valid(_task_world) and _task_world.wave_director != null:
			_task_world._show_threat_status()
		info_panel.offset_left = -330.0 if compact else -385.0
		info_panel.size = Vector2(314.0 if compact else 369.0,0.0)
	if is_instance_valid(minimap):
		minimap.visible = not _quarry_panel.visible and not (compact and (_build_panel.visible or (first_game_panel.visible and first_game_panel.content.visible)))
		var info := get_node_or_null("../HUD/Panel") as Control
		var right := -18.0
		if is_instance_valid(info):
			right = info.get_global_rect().position.x-_root.global_position.x-size.x-14.0
		minimap.offset_right = right
		minimap.offset_left = right-188.0
	var width := _category_bar.get_combined_minimum_size().x
	if _build_panel.visible:
		width += 10 + _build_panel.get_combined_minimum_size().x
	_sidebar.offset_right = _sidebar.offset_left + width
	_sidebar.offset_bottom = -278
	# Content height is constrained by anchors; only the catalog scrolls.
	_sidebar.offset_top = 24 if size.y >= 600 else 12
	var bottom := _root.get_node("BottomBar") as Control
	var bottom_width := maxf(bottom.get_combined_minimum_size().x, minf(840, maxf(760, size.x - 32)))
	bottom.offset_left = -bottom_width * 0.5
	bottom.offset_right = bottom_width * 0.5
	bottom.offset_top = -20.0 - maxf(50.0 if compact_units else 126.0, bottom.get_combined_minimum_size().y)
	if is_instance_valid(task_list_panel):
		task_list_panel.offset_left = bottom.offset_left
		task_list_panel.offset_right = bottom.offset_right
		# Karty rosną po dodaniu kontrolek; ich minimum nie może rozpychać
		# paska w dół na narzędzia. Zachowaj odstęp przy każdej zmianie kart.
		var height := maxf(104.0, task_list_panel.get_combined_minimum_size().y)
		task_list_panel.offset_bottom = bottom.position.y - size.y - 10.0
		task_list_panel.offset_top = task_list_panel.offset_bottom - height
		if is_instance_valid(unit_orders_panel):
			var orders_height := maxf(134.0, unit_orders_panel.get_combined_minimum_size().y)
			unit_orders_panel.offset_bottom = task_list_panel.offset_top - 10.0
			unit_orders_panel.offset_top = unit_orders_panel.offset_bottom - orders_height

	if is_instance_valid(task_list_panel):
		_sidebar.offset_bottom = task_list_panel.offset_top - 10.0
		if is_instance_valid(minimap):
			var map_limit: float = unit_orders_panel.position.y if compact_units else task_list_panel.position.y
			minimap.offset_bottom = minf(224.0,map_limit - 10.0)
		if info_panel != null:
			info_panel.position.y = maxf(8.0,minf(24.0,unit_orders_panel.position.y-info_panel.get_combined_minimum_size().y-10.0)) if compact_units else 24.0
		var guide_limit: float = unit_orders_panel.position.y if unit_orders_panel.visible else task_list_panel.position.y
		first_game_panel.fit_space(compact, guide_limit - first_game_panel.position.y - 10.0, compact and _build_panel.visible)


func _add_block(parent: Node, node_name: String, caption: String, block_type: Catalog.BlockType) -> void:
	var button := _button(parent, node_name, "", Vector2(96, 84))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 80)
	button.set_meta("block_type", block_type)
	button.add_theme_stylebox_override("normal", _box(Color("1d2a34"), Color("3a4b57"), 8))
	button.add_theme_stylebox_override("hover", _box(Color("304657"), GOLD, 8))
	button.add_theme_stylebox_override("pressed", _box(Color("494437"), GOLD, 8))
	button.tooltip_text = "%s · koszt: %s" % [caption, Catalog.cost_text(block_type)]
	if not Catalog.craft_inputs(block_type).is_empty():
		button.tooltip_text += "\nZleć produkcję: %s, praca: %s." % [Catalog.craft_text(block_type),Catalog.craft_work_text(block_type)]
	elif block_type == Catalog.BlockType.WEAPON_RACK:
		button.tooltip_text += "\nPusty stojak czeka na dostawę miecza. Jeden miecz wyposaża jednego rycerza."
	button.toggle_mode = true
	button.pressed.connect(_select_block.bind(block_type))
	_block_buttons[block_type] = button
	_icon_requests.append({"button": weakref(button), "scene": Catalog.get_scene(block_type),
		"block_type": block_type, "generation": _icon_generation,
		"revision": Catalog.registry_revision})


## One consumer shares one studio. A switched category invalidates old targets,
## but finishing its current render still fills the cache for a future visit.
func _populate_icons() -> void:
	if _icon_queue_running or not is_inside_tree():
		return
	_icon_queue_running = true
	while not _icon_requests.is_empty() and is_inside_tree():
		var request: Dictionary = _icon_requests.pop_front()
		if not _icon_request_is_current(request):
			continue
		var texture: Texture2D = await _icon_studio.generate_icon(request.scene)
		# The studio resolves pending requests during scene exit, before disposal.
		if not is_inside_tree():
			break
		if texture != null and _icon_request_is_current(request):
			var button := (request.button as WeakRef).get_ref() as Button
			button.icon = texture
	_icon_queue_running = false


func _icon_request_is_current(request: Dictionary) -> bool:
	if request.generation != _icon_generation or request.revision != Catalog.registry_revision:
		return false
	var button := (request.button as WeakRef).get_ref() as Button
	return is_instance_valid(button) and not button.is_queued_for_deletion() \
		and _block_buttons.get(request.block_type) == button and _build_panel.visible


func _exit_tree() -> void:
	_icon_generation += 1
	_icon_requests.clear()
	_disconnect_task_tracking()
	if is_instance_valid(_task_card_timer):
		_task_card_timer.stop()


func _create_quarry_panel() -> void:
	_quarry_panel = _panel("QuarryPanel", 0, 0, 0, 0)
	_quarry_panel.add_theme_stylebox_override("panel", _box(Color("111b24"), Color("405362"), 10))
	# Keep the middle of the world visible while editing the yellow volume.
	_quarry_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_quarry_panel.offset_left = -454
	_quarry_panel.offset_top = 24
	_quarry_panel.offset_right = -24
	_quarry_panel.offset_bottom = 414
	var column := _column(_quarry_panel)
	_quarry_title = _label(column, "KAMIENIOŁOM", 18, GOLD)
	_label(column, "Flaga zadania · objętość i przydział", 14, MUTED)
	var names := ["Szerokość", "Głębokość", "Długość"]
	var node_names := ["Width", "Depth", "Length"]
	for axis in range(3):
		var row := HBoxContainer.new()
		row.name = node_names[axis]
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var title := _label(row, names[axis], 15)
		if axis == 1: _quarry_depth_label = title
		title.custom_minimum_size.x = 105
		var slider := HSlider.new()
		slider.name = "Slider"
		slider.min_value = 1 if axis == 1 else 3
		slider.max_value = Integrity.DIMENSIONS[axis]
		slider.step = 1
		slider.value = 3
		slider.focus_mode = Control.FOCUS_NONE
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(180, 32)
		slider.value_changed.connect(_on_size_changed.bind(axis))
		row.add_child(slider)
		_sliders.append(slider)
		var value := _label(row, "3", 16, GOLD)
		value.custom_minimum_size.x = 32
		_values.append(value)
	var workers := HBoxContainer.new()
	workers.name = "Workers"
	workers.add_theme_constant_override("separation", 10)
	column.add_child(workers)
	var workers_title := _label(workers, "Pracownicy", 15)
	workers_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_allocation_label = _label(workers, "Górnicy: 0", 16, GOLD)
	_allocation_label.name = "Value"
	_allocation_label.custom_minimum_size.x = 120
	_allocation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quarry_hint = _label(column, "", 12, MUTED)
	_quarry_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_quarry_hint()
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	var cancel := _button(actions, "Cancel", "Anuluj", Vector2(110, 44))
	cancel.pressed.connect(func() -> void: quarry_cancelled.emit())
	var confirm := _button(actions, "Confirm", "Zatwierdź · Start Mining", Vector2(250, 44))
	confirm.pressed.connect(func() -> void: quarry_confirmed.emit())
	var remove := _button(actions, "Delete", "Usuń Zadanie", Vector2(220, 44))
	remove.pressed.connect(func() -> void: quarry_deleted.emit())
	remove.hide()
	set_quarry_bounds(_quarry_bounds, false)
	_quarry_panel.hide()


func _select_tool(mode: int) -> void:
	set_mode(mode)
	tool_selected.emit(mode)


func _select_block(block_type: Catalog.BlockType) -> void:
	set_selected_block(block_type)
	set_mode(BUILD)
	tool_selected.emit(BUILD)
	block_selected.emit(block_type)


func set_selected_block(block_type: Catalog.BlockType) -> void:
	_selected_block = block_type
	_sync_selection()


func set_mode(mode: int) -> void:
	var previous_mode := _mode
	_mode = mode
	if is_instance_valid(_craft_batch_row):
		_craft_batch_row.visible = mode == CRAFT
	if is_instance_valid(selection_tools_row): selection_tools_row.visible = mode == SELECT
	if is_instance_valid(build_shape_row): build_shape_row.visible = mode == BUILD
	if is_instance_valid(_forestry_row):
		_forestry_row.visible = mode in [MINE, SUMMON, DECONSTRUCT]
		forestry_zone_toggle.visible = mode == MINE
		area_task_option.visible = mode == MINE and forestry_zone_toggle.button_pressed
		area_height_spin.visible = mode == MINE and forestry_zone_toggle.button_pressed and area_task_option.selected == 2
		forestry_queue_button.text = "Zlecenia drzew" if mode == MINE else "Zlecenia pracy"
	if is_instance_valid(production_queue_panel):
		if previous_mode != mode and mode in [CRAFT, MINE, SUMMON, DECONSTRUCT]:
			var view := 0 if mode == CRAFT else (2 if mode == MINE else 3)
			production_queue_panel.view_option.select(view)
			production_queue_panel.view_option.item_selected.emit(view)
		production_queue_panel.visible = mode in [CRAFT, MINE, SUMMON, DECONSTRUCT] and _production_queue_open
		production_queue_panel.refresh(_task_manager)
	if mode != STORAGE and is_instance_valid(stockpile_filter_panel): stockpile_filter_panel.hide()
	if mode != CRAFT and is_instance_valid(station_recipe_panel): station_recipe_panel.close()
	for i in range(_tool_buttons.size()):
		if is_instance_valid(_tool_buttons[i]):
			_tool_buttons[i].set_pressed_no_signal(i == mode)
	if mode != BUILD:
		close_category()
	_sync_selection()
	if is_instance_valid(_quarry_panel) and mode != QUARRY:
		_quarry_panel.hide()


func show_quarry_panel(show_panel: bool) -> void:
	_quarry_panel.visible = show_panel
	if is_instance_valid(minimap): minimap.visible = not show_panel
	if show_panel:
		close_category()


func set_status(content: String) -> void:
	_status.text = content


func get_quarry_size() -> Vector3i:
	return _quarry_size


## Przy krawędzi mapy UI pokazuje dokładnie objętość, która zostanie zlecona.
func set_quarry_bounds(maximum: Vector3i, emit_change: bool = true) -> void:
	_quarry_bounds = maximum.max(Vector3i.ONE).min(Integrity.DIMENSIONS)
	_sync_quarry_size()
	if emit_change:
		quarry_size_changed.emit(_quarry_size)


func set_quarry_size(size: Vector3i) -> void:
	_quarry_size = size
	_sync_quarry_size()


## Mine zachowuje flagę 1×1; tylko kopalnia QUARRY wymaga miejsca na schody.
func set_quarry_stairs(enabled: bool) -> void:
	_quarry_preserve_stairs = enabled
	_sync_quarry_size()
	_update_quarry_hint()

func set_quarry_task_type(kind: int) -> void:
	_quarry_forestry = kind == TaskMarker3D.TaskType.FORESTRY
	_quarry_cleanup = kind == TaskMarker3D.TaskType.CLEANUP
	_quarry_tunnel = kind == TaskMarker3D.TaskType.TUNNEL
	_quarry_title.text = "TUNEL" if _quarry_tunnel else ("STREFA ZBIERANIA" if _quarry_cleanup else ("STREFA ŚCINANIA" if _quarry_forestry else "KAMIENIOŁOM"))
	_quarry_depth_label.text = "Wysokość" if _quarry_tunnel else "Głębokość"
	_sliders[1].editable = kind in [TaskMarker3D.TaskType.QUARRY, TaskMarker3D.TaskType.TUNNEL]
	set_quarry_allocation(_quarry_assigned)
	_update_quarry_hint()


func _sync_quarry_size() -> void:
	var side_minimum := 3 if _quarry_preserve_stairs else 1
	# Najpierw X/Z, bo liczba stopni (a więc limit Y) zależy od obwodu.
	for axis: int in [0, 2]:
		_set_quarry_slider(axis, side_minimum, maxi(side_minimum, _quarry_bounds[axis]))
	var depth_maximum := _quarry_bounds.y
	if _quarry_preserve_stairs:
		depth_maximum = mini(depth_maximum, TaskMarker3D.max_stair_depth(_quarry_size))
	_set_quarry_slider(1, 2 if _quarry_tunnel else 1, maxi(2, depth_maximum) if _quarry_tunnel else depth_maximum)


func _set_quarry_slider(axis: int, minimum: int, maximum: int) -> void:
	var slider := _sliders[axis]
	slider.set_block_signals(true)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.value = clampi(_quarry_size[axis], minimum, maximum)
	_quarry_size[axis] = int(slider.value)
	_values[axis].text = str(_quarry_size[axis])
	slider.set_block_signals(false)


func _update_quarry_hint() -> void:
	if not is_instance_valid(_quarry_hint):
		return
	if _quarry_tunnel:
		_quarry_hint.text = "Drążenie od dostępnego frontu · podłoga i strop poza strefą pozostają.\nWskaż ekipę PPM · brak dojścia wstrzymuje pracę · filtry na karcie."
		return
	if _quarry_cleanup:
		_quarry_hint.text = "Luźne towary w obszarze · wymagany wolny magazyn.\nFiltry na karcie · PPM z ekipą: przydziel · pusta flaga pozostaje."
		return
	if _quarry_forestry:
		_quarry_hint.text = "Szerokość i długość · drzewa na każdej wysokości · pusta flaga pozostaje.\nZaznacz ekipę i PPM na flagę · LPM: przesuń flagę."
		return
	_quarry_hint.text = "Schody pozostają · min. 3×3 · głębokość ≤ obwód.\nZaznacz ekipę i PPM na flagę · LPM: przesuń flagę." if _quarry_preserve_stairs else "Pojedyncze bloki · bez schodów.\nZaznacz ekipę i PPM na flagę · LPM: przesuń flagę."


func get_quarry_stairs_enabled() -> bool:
	return _quarry_preserve_stairs


func set_quarry_editing(editing: bool) -> void:
	var actions := _quarry_panel.get_node("Content/Actions")
	(actions.get_node("Confirm") as Button).visible = not editing
	(actions.get_node("Delete") as Button).visible = editing
	(actions.get_node("Cancel") as Button).text = "Zamknij" if editing else "Anuluj"


func set_quarry_allocation(assigned: int) -> void:
	_quarry_assigned = assigned
	_allocation_label.text = ("Zbieracze: %d" if _quarry_cleanup else ("Drwale: %d" if _quarry_forestry else "Górnicy: %d")) % assigned


func _on_size_changed(value: float, axis: int) -> void:
	_quarry_size[axis] = int(value)
	_sync_quarry_size()
	quarry_size_changed.emit(_quarry_size)


## Used before GUI dispatch solely for reserving Build's wheel input.
func update_unit_selection(count: int, knights: int, selecting: bool, automatic_count: int = -1) -> void:
	if is_instance_valid(unit_orders_panel):
		unit_orders_panel.update_selection(count, knights, selecting, automatic_count)


func is_pointer_over_ui(screen_position: Vector2) -> bool:
	if not visible:
		return false
	var info := get_node_or_null("../HUD/Panel") as Control
	if info != null and (_root.size.x < 1100.0 or _root.size.y < 700.0 or (is_instance_valid(_status_details) and _status_details.visible)) and info.get_global_rect().has_point(screen_position): return true
	for panel: Control in [_sidebar, _root.get_node("BottomBar"), _quarry_panel, task_list_panel, unit_orders_panel, first_game_panel, production_queue_panel, stockpile_filter_panel]:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(screen_position):
			return true
	for panel: Control in [blueprint_library_panel, blueprint_library_button, gate_panel, rack_panel, minimap, station_recipe_panel]:
		if is_instance_valid(panel) and panel.is_visible_in_tree() and panel.get_global_rect().has_point(screen_position): return true
	return false


func _refresh_camera_help(values: Dictionary) -> void:
	var label := get_node_or_null("../HUD/Panel/Text/Controls") as Label
	if label == null: return
	var keys: Dictionary = preload("res://scripts/system/camera_bindings.gd").normalize(values.get("camera_keys"))
	var names: Array[String] = []
	for action: String in ["forward","back","left","right","down","up"]:
		names.append(OS.get_keycode_string(keys[action]))
	label.text = "%s/%s/%s/%s: ruch · %s/%s: wysokość\nMMB: obrót · Rolka: zoom\nEsc: pauza" % names

func update_unit_details(workers: Array) -> void:
	if not is_instance_valid(unit_orders_panel): return
	unit_orders_panel.update_details(workers)
	var identity: Dictionary = {}
	for worker: Variant in workers:
		if is_instance_valid(worker) and worker is WorkerAI: identity[worker.get_instance_id()] = worker.role
	if identity != _selection_help_identity:
		_selection_help_identity = identity
		var snapshot: Dictionary = {}
		if not identity.is_empty() and is_instance_valid(_task_manager): snapshot = WorkDiagnostics.capture(_task_manager)
		_update_selection_explanation(workers, snapshot)

func _update_selection_explanation(workers: Array, snapshot: Dictionary) -> void:
	var explanations: Array[String] = []
	for worker: Variant in workers:
		if not is_instance_valid(worker) or not worker is WorkerAI: continue
		var reason: String = FirstGameHelp.worker_reason(worker, snapshot)
		if reason not in explanations: explanations.append(reason)
	var summary: String = explanations[0] if not explanations.is_empty() else ""
	if explanations.size() > 1: summary += "\nRóżne stany grupy - najedź na opis, aby poznać pozostałe."
	unit_orders_panel.update_explanation(summary, "\n".join(explanations))

func initial_view_obstacles()->Array[Rect2]:
	var result:Array[Rect2]=[]
	for panel:Variant in [_sidebar,blueprint_library_button,task_list_panel,unit_orders_panel,minimap,first_game_panel,_root.get_node("BottomBar"),get_node_or_null("../HUD/Panel")]:
		if panel is Control and panel.is_visible_in_tree() and panel.size.x>0 and panel.size.y>0:
			result.append(panel.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,panel.size))
	return result
