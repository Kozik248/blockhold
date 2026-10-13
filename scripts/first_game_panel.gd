extends PanelContainer
const Help = preload("res://scripts/first_game_help.gd")
var toggle: Button
var content: VBoxContainer
var instruction: Label
var previous: Button
var next: Button
var _progress: RefCounted
var step := 0:
	set(value):
		step = clampi(value, 0, 4)
		if _progress != null:
			_progress.step = step

func _ready() -> void:
	name = "FirstGameHelp"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 112
	offset_right = 466
	offset_top = 24
	offset_bottom = 70
	custom_minimum_size.x = 354
	var column := VBoxContainer.new()
	add_child(column)
	toggle = Button.new()
	toggle.text = "Poradnik pierwszej partii"
	toggle.pressed.connect(_toggle)
	column.add_child(toggle)
	content = VBoxContainer.new()
	column.add_child(content)
	instruction = Label.new()
	instruction.add_theme_font_size_override("font_size", 14)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.custom_minimum_size.x = 330
	content.add_child(instruction)
	var row := HBoxContainer.new()
	content.add_child(row)
	previous = Button.new()
	previous.text = "Wstecz"
	previous.pressed.connect(func(): step = maxi(0, step - 1))
	row.add_child(previous)
	next = Button.new()
	next.text = "Dalej"
	next.pressed.connect(func(): step = mini(4, step + 1))
	row.add_child(next)
	content.hide()
	hide()

func _toggle() -> void:
	content.visible = not content.visible
	if _progress != null:
		_progress.collapsed = not content.visible

func refresh(world: VoxelWorldManager) -> void:
	if not is_instance_valid(world):
		return
	visible = world.game_session.active
	_progress = world.tutorial_progress
	step = int(_progress.step)
	content.visible = visible and not bool(_progress.collapsed)
	var entries := Help.steps(world)
	var entry: Dictionary = entries[step]
	instruction.text = "%s\n%s\n\n%s" % [entry.title, entry.text,
		"Ćwiczenie wykonane w tej partii." if _progress.step_complete(step) else
		("Obiekt gotowy; cel jeszcze niezaliczony." if entry.done else "Przejdź dalej, gdy chcesz poznać kolejny krok.")]
	previous.disabled = step == 0
	next.disabled = step == entries.size() - 1
