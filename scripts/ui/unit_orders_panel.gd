extends PanelContainer
signal order_requested(kind: int)
signal automatic_targeting_requested(enabled: bool)
var automatic_targeting_button: CheckButton
const Cmd = preload("res://scripts/system/game_command.gd")
const SelectionDetails = preload("res://scripts/ui/unit_selection_details.gd")
var details: Label
var _summary: Label
var explanation: Label
var _buttons: Dictionary = {}
var _compact_layout := false
var _column: VBoxContainer

func _ready() -> void:
	name = "UnitOrders"
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 112
	offset_right = 762
	offset_top = -420
	offset_bottom = -286
	custom_minimum_size = Vector2(650, 0)
	var column := VBoxContainer.new()
	_column = column
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	_summary = Label.new()
	var header := HBoxContainer.new()
	column.add_child(header)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.clip_text = true
	_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_summary)
	automatic_targeting_button = CheckButton.new()
	automatic_targeting_button.text = "Nowe cele"
	automatic_targeting_button.tooltip_text = "Automatycznie wybieraj kolejnych przeciwników. Wyłączenie nie przerywa obecnego starcia ani rozkazów Atak / Idź i atakuj. Preferencja cywila zadziała po przezbrojeniu."
	automatic_targeting_button.focus_mode = Control.FOCUS_NONE
	automatic_targeting_button.set_pressed_no_signal(true)
	automatic_targeting_button.toggled.connect(func(enabled: bool): automatic_targeting_requested.emit(enabled))
	header.add_child(automatic_targeting_button)
	var row := GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	column.add_child(row)
	for entry: Array in [[Cmd.Kind.STOP, "Stop"], [Cmd.Kind.HOLD_POSITION, "Trzymaj pozycję"], [Cmd.Kind.DEFEND, "Broń punktu"],
		[Cmd.Kind.ATTACK_MOVE, "Idź i atakuj"], [Cmd.Kind.REARM, "Uzbrój"], [Cmd.Kind.RETURN_WORK, "Do pracy"]]:
		var button := Button.new()
		button.name = "Order_%d" % int(entry[0])
		button.text = entry[1]
		if int(entry[0]) == Cmd.Kind.HOLD_POSITION: button.tooltip_text = "Dokończ rozpoczęty krok, potem walcz tylko z dostępnymi celami w obecnym zasięgu. Bez pościgu. Nowe cele respektują przełącznik powyżej."
		if int(entry[0]) == Cmd.Kind.DEFEND: button.tooltip_text = "Obrona do %s m od wskazanego punktu.\nPrzechwytuje widocznych i dostępnych wrogów po dokończeniu kroku.\nUstaw punkt tak, aby obejmował Kryształ." % preload("res://scripts/combat/unit_order.gd").DEFEND_RADIUS
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(124, 40)
		button.pressed.connect(func(): order_requested.emit(int(entry[0])))
		row.add_child(button)
		_buttons[int(entry[0])] = button
	details = Label.new()
	details.name = "SelectionDetails"
	details.clip_text = true
	details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details.mouse_filter = Control.MOUSE_FILTER_STOP
	details.hide()
	column.add_child(details)
	explanation = Label.new()
	explanation.name = "WorkExplanation"
	explanation.custom_minimum_size.x = 630
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.max_lines_visible = 3
	explanation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	explanation.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(explanation)
	hide()

func update_explanation(text: String, full_text: String = "") -> void:
	explanation.text = text
	explanation.tooltip_text = text if full_text.is_empty() else full_text

func update_selection(count: int, knights: int, selecting: bool, automatic_count: int = -1) -> void:
	visible = selecting and count > 0
	_summary.text = "Wybrane jednostki: %d · Cywile: %d · Wojsko: %d · PPM na wroga: atak" % [count, count - knights, knights]
	_summary.tooltip_text = _summary.text
	if automatic_count < 0: automatic_count = count
	automatic_targeting_button.set_pressed_no_signal(automatic_count == count)
	automatic_targeting_button.text = "Nowe cele: różne" if automatic_count > 0 and automatic_count < count else "Nowe cele"
	automatic_targeting_button.disabled = count == 0
	_buttons[Cmd.Kind.HOLD_POSITION].disabled = knights == 0
	_buttons[Cmd.Kind.DEFEND].disabled = knights == 0
	_buttons[Cmd.Kind.ATTACK_MOVE].disabled = knights == 0
	_buttons[Cmd.Kind.REARM].disabled = count == knights

func update_details(workers: Array) -> void:
	var snapshot := SelectionDetails.capture(workers)
	details.text = snapshot.text
	details.tooltip_text = snapshot.tooltip
	details.visible = snapshot.count > 0

func set_compact_layout(enabled: bool) -> void:
	if _compact_layout == enabled: return
	_compact_layout = enabled
	if is_instance_valid(explanation):
		explanation.max_lines_visible = 1 if enabled else 3
		explanation.autowrap_mode = TextServer.AUTOWRAP_OFF if enabled else TextServer.AUTOWRAP_WORD_SMART
		explanation.clip_text = enabled
	if is_instance_valid(_column): _column.add_theme_constant_override("separation",4 if enabled else 8)
