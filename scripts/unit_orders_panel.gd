extends PanelContainer
signal order_requested(kind: int)
const Cmd = preload("res://scripts/game_command.gd")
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
	column.add_child(_summary)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for entry: Array in [[Cmd.Kind.STOP, "Stop"], [Cmd.Kind.DEFEND, "Broń punktu"],
		[Cmd.Kind.ATTACK_MOVE, "Idź i atakuj"], [Cmd.Kind.REARM, "Uzbrój"], [Cmd.Kind.RETURN_WORK, "Do pracy"]]:
		var button := Button.new()
		button.name = "Order_%d" % int(entry[0])
		button.text = entry[1]
		button.custom_minimum_size = Vector2(124, 40)
		button.pressed.connect(func(): order_requested.emit(int(entry[0])))
		row.add_child(button)
		_buttons[int(entry[0])] = button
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

func update_selection(count: int, knights: int, selecting: bool) -> void:
	visible = selecting and count > 0
	_summary.text = "Wybrane jednostki: %d · Cywile: %d · Rycerze: %d · PPM na wroga: atak" % [count, count - knights, knights]
	_buttons[Cmd.Kind.DEFEND].disabled = knights == 0
	_buttons[Cmd.Kind.ATTACK_MOVE].disabled = knights == 0
	_buttons[Cmd.Kind.REARM].disabled = count == knights
