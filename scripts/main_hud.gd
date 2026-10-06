class_name MainHUD
extends CanvasLayer
## Interfejs narzędzi. Panel nie przechwytuje kliknięć poza swoim obszarem.

signal tool_selected(mode: int)
signal block_selected(block_id: int)
signal quarry_size_changed(size: Vector3i)
signal quarry_confirmed
signal quarry_cancelled

const MINE := 0
const QUARRY := 1
const BUILD := 2
const CRAFT := 3
const SUMMON := 4
const Catalog = preload("res://scripts/block_catalog.gd")
const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const GOLD := Color("efc96f")
const TEXT := Color("e1e8ed")
const MUTED := Color("9aafbc")

var _root: Control
var _build_panel: PanelContainer
var _quarry_panel: PanelContainer
var _status: Label
var _tool_buttons: Array[Button] = []
var _block_buttons: Dictionary[int, Button] = {}
var _sliders: Array[HSlider] = []
var _values: Array[Label] = []
var _quarry_size := Vector3i(3, 3, 3) # X szerokość / Y głębokość / Z długość.
var _mode := MINE
var _selected_block := 2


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
	_create_bottom_bar()
	_create_build_panel()
	_create_quarry_panel()
	set_mode(MINE)
	set_status("LPM: wykop blok lub zetnij drzewo")
	var save_manager := get_node_or_null("/root/SaveManager")
	if save_manager != null:
		save_manager.status_changed.connect(set_status)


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
	var panel := _panel("BottomBar", -500, -146, 500, -20)
	var column := _column(panel)
	_status = _label(column, "", 14, MUTED)
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.name = "Tools"
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	# Two lines preserve readable Polish labels while all five tools fit at 1280 px.
	var captions := ["Kop pojedynczo\nMine", "Kamieniołom\nQuarry", "Buduj\nBuild", "Zleć produkcję\nOrder Craft", "Przyzwij Pracownika\nSummon"]
	var names := ["Mine", "Quarry", "Build", "Craft", "Summon"]
	for i in range(captions.size()):
		var button := _button(row, names[i], captions[i], Vector2(178, 58))
		button.add_theme_font_size_override("font_size", 14)
		button.toggle_mode = true
		button.pressed.connect(_select_tool.bind(i))
		_tool_buttons.append(button)
	_tool_buttons[CRAFT].tooltip_text = "LPM na ukończoną stację. Pień: 1 kłoda → 2 deski. Kuźnia: 1 ruda + 1 deska → 1 miecz. Praca: 2 s."
	_tool_buttons[SUMMON].tooltip_text = "LPM bezpośrednio na żywy Kryształ. Koszt: 1 ruda. Cywil przynosi ją z magazynu lub ziemi i pracuje 3 s."


func _create_build_panel() -> void:
	_build_panel = _panel("BuildPanel", -500, -461, 500, -160)
	var column := _column(_build_panel)
	_label(column, "BUDOWANIE", 18, GOLD)
	# Custom prefabs extend the menu automatically. A scrollable grid keeps it
	# inside the viewport even when the designer adds more block scenes.
	var scroll := ScrollContainer.new()
	scroll.name = "BlockList"
	scroll.custom_minimum_size.y = 195
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := _column(scroll, "Categories")
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(list, "Konstrukcje", 14, MUTED)
	var structures := GridContainer.new()
	structures.name = "Structures"
	structures.columns = 4
	structures.add_theme_constant_override("h_separation", 10)
	structures.add_theme_constant_override("v_separation", 10)
	list.add_child(structures)
	_label(list, "Funkcjonalne", 14, MUTED)
	var functional := GridContainer.new()
	functional.name = "Functional"
	functional.columns = 4
	functional.add_theme_constant_override("h_separation", 10)
	functional.add_theme_constant_override("v_separation", 10)
	list.add_child(functional)
	for block_id: int in Catalog.buildable_ids():
		var data := Catalog.definition(block_id)
		var parent: Node = functional if Catalog.is_functional(block_id) else structures
		_add_block(parent, str(data.get("scene_name", "Block_%d" % block_id)),
			Catalog.display_name(block_id), block_id)
	_label(column, "LPM: postaw projekt     R / rolka: obrót 90°     PPM: zakończ     Esc: pauza", 13, MUTED)


func _add_block(parent: Node, node_name: String, caption: String, block_id: int) -> void:
	var button := _button(parent, node_name, caption + "\n" + Catalog.cost_text(block_id), Vector2(210, 58))
	button.tooltip_text = "%s · koszt: %s" % [Catalog.display_name(block_id), Catalog.cost_text(block_id)]
	if not Catalog.craft_inputs(block_id).is_empty():
		button.tooltip_text += "\nZleć produkcję: %s, praca: 2 s." % Catalog.craft_text(block_id)
	elif block_id == Catalog.WEAPON_RACK:
		button.tooltip_text += "\nPusty stojak czeka na dostawę miecza. Jeden miecz wyposaża jednego rycerza."
	button.toggle_mode = true
	button.pressed.connect(_select_block.bind(block_id))
	_block_buttons[block_id] = button


func _create_quarry_panel() -> void:
	_quarry_panel = _panel("QuarryPanel", 0, 0, 0, 0)
	# Keep the middle of the world visible while editing the yellow volume.
	_quarry_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_quarry_panel.offset_left = -454
	_quarry_panel.offset_top = 24
	_quarry_panel.offset_right = -24
	_quarry_panel.offset_bottom = 356
	var column := _column(_quarry_panel)
	_label(column, "KAMIENIOŁOM", 18, GOLD)
	_label(column, "Rozmiar obszaru · podgląd na żywo", 14, MUTED)
	var names := ["Szerokość", "Głębokość", "Długość"]
	var node_names := ["Width", "Depth", "Length"]
	for axis in range(3):
		var row := HBoxContainer.new()
		row.name = node_names[axis]
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var title := _label(row, names[axis], 15)
		title.custom_minimum_size.x = 105
		var slider := HSlider.new()
		slider.name = "Slider"
		slider.min_value = 1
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
	var hint := _label(column, "Od znacznika: +X, +Z i w dół. Suwaki uwzględniają granice mapy.", 12, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	var cancel := _button(actions, "Cancel", "Anuluj", Vector2(110, 44))
	cancel.pressed.connect(func() -> void: quarry_cancelled.emit())
	var confirm := _button(actions, "Confirm", "Zatwierdź · Start Mining", Vector2(250, 44))
	confirm.pressed.connect(func() -> void: quarry_confirmed.emit())
	_quarry_panel.hide()


func _select_tool(mode: int) -> void:
	set_mode(mode)
	tool_selected.emit(mode)


func _select_block(block_id: int) -> void:
	_selected_block = block_id
	set_mode(BUILD)
	tool_selected.emit(BUILD)
	block_selected.emit(block_id)


func set_mode(mode: int) -> void:
	_mode = mode
	for i in range(_tool_buttons.size()):
		_tool_buttons[i].set_pressed_no_signal(i == mode)
	for block_id: int in _block_buttons:
		_block_buttons[block_id].set_pressed_no_signal(block_id == _selected_block)
	if is_instance_valid(_build_panel):
		_build_panel.visible = mode == BUILD
	if is_instance_valid(_quarry_panel) and mode != QUARRY:
		_quarry_panel.hide()


func show_quarry_panel(show_panel: bool) -> void:
	_quarry_panel.visible = show_panel
	if show_panel:
		_build_panel.hide()


func set_status(content: String) -> void:
	_status.text = content


func get_quarry_size() -> Vector3i:
	return _quarry_size


## Przy krawędzi mapy UI pokazuje dokładnie objętość, która zostanie zlecona.
func set_quarry_bounds(maximum: Vector3i) -> void:
	for axis in range(3):
		var slider := _sliders[axis]
		slider.set_block_signals(true)
		slider.max_value = clampi(maximum[axis], 1, Integrity.DIMENSIONS[axis])
		slider.value = clampi(_quarry_size[axis], 1, int(slider.max_value))
		_quarry_size[axis] = int(slider.value)
		_values[axis].text = str(_quarry_size[axis])
		slider.set_block_signals(false)
	quarry_size_changed.emit(_quarry_size)


func _on_size_changed(value: float, axis: int) -> void:
	_quarry_size[axis] = int(value)
	_values[axis].text = str(int(value))
	quarry_size_changed.emit(_quarry_size)


## Used before GUI dispatch solely for reserving Build's wheel input.
func is_pointer_over_ui(screen_position: Vector2) -> bool:
	for path in ["BottomBar", "BuildPanel", "QuarryPanel"]:
		var panel := _root.get_node(path) as Control
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(screen_position):
			return true
	return false
