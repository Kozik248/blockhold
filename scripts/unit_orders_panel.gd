extends PanelContainer
signal order_requested(kind: int)
signal automatic_targeting_requested(enabled: bool)
var automatic_targeting_button: CheckButton
const Cmd = preload("res://scripts/game_command.gd")
const SelectionDetails = preload("res://scripts/unit_selection_details.gd")
var details: Label
var _summary: Label
var explanation: Label
var _buttons: Dictionary = {}

func _ready() -> void:
	name = "UnitOrders"
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 112
	offset_right = 762
	offset_top = -420
	offset_bottom = -286
	custom_minimum_size = Vector2(650, 0)
	var column := VBoxContainer.new()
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for entry: Array in [[Cmd.Kind.STOP, "Stop"], [Cmd.Kind.DEFEND, "Broń punktu"],
		[Cmd.Kind.ATTACK_MOVE, "Idź i atakuj"], [Cmd.Kind.REARM, "Uzbrój"], [Cmd.Kind.RETURN_WORK, "Do pracy"]]:
		var button := Button.new()
		button.name = "Order_%d" % int(entry[0])
		button.text = entry[1]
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

func update_explanation(text: String) -> void:
	explanation.text = text

func update_selection(count: int, knights: int, selecting: bool, automatic_count: int = -1) -> void:
	visible = selecting and count > 0
	_summary.text = "Wybrane jednostki: %d · Cywile: %d · Rycerze: %d · PPM na wroga: atak" % [count, count - knights, knights]
	_summary.tooltip_text = _summary.text
	if automatic_count < 0: automatic_count = count
	automatic_targeting_button.set_pressed_no_signal(automatic_count == count)
	automatic_targeting_button.text = "Nowe cele: różne" if automatic_count > 0 and automatic_count < count else "Nowe cele"
	automatic_targeting_button.disabled = count == 0
	_buttons[Cmd.Kind.DEFEND].disabled = knights == 0
	_buttons[Cmd.Kind.ATTACK_MOVE].disabled = knights == 0
	_buttons[Cmd.Kind.REARM].disabled = count == knights

func update_details(workers: Array) -> void:
	var snapshot := SelectionDetails.capture(workers)
	details.text = snapshot.text
	details.tooltip_text = snapshot.tooltip
	details.visible = snapshot.count > 0
