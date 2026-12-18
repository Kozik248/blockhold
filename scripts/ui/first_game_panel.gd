extends PanelContainer
const Help = preload("res://scripts/ui/first_game_help.gd")
var toggle: Button
var content: VBoxContainer
var instruction: Label
var previous: Button
var next: Button
var _scroll: ScrollContainer
var _compact_controls := false
var _obscured := false
var _session_active := false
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
	toggle.tooltip_text = toggle.text
	toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toggle.custom_minimum_size = Vector2(244,32)
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(_toggle)
	column.add_child(toggle)
	content = VBoxContainer.new()
	column.add_child(content)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_scroll)
	instruction = Label.new()
	instruction.add_theme_font_size_override("font_size", 14)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.custom_minimum_size.x = 330
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(instruction)
	var row := HBoxContainer.new()
	content.add_child(row)
	previous = Button.new()
	previous.text = "Wstecz"
	previous.focus_mode = Control.FOCUS_NONE
	previous.pressed.connect(func(): step = maxi(0, step - 1))
	row.add_child(previous)
	next = Button.new()
	next.text = "Dalej"
	next.focus_mode = Control.FOCUS_NONE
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
	_session_active = world.game_session.active
	visible = _session_active and not _obscured
	_progress = world.tutorial_progress
	step = int(_progress.step)
	content.visible = visible and not bool(_progress.collapsed)
	var entries := Help.steps(world, step == 4 and content.visible)
	var entry: Dictionary = entries[step]
	var complete: bool = entry.get("complete", _progress.step_complete(step))
	instruction.text = ("%s\n%s\n\n%s" % [entry.title, entry.text,
		entry.get("completion", "Ćwiczenie wykonane w tej partii.") if complete else
		("Obiekt gotowy; cel jeszcze niezaliczony." if entry.done else "")]).strip_edges()
	previous.disabled = step == 0
	next.disabled = step == entries.size() - 1


func fit_space(compact: bool, available_height: float, obscured: bool) -> void:
	_fit_controls(compact)
	_obscured = obscured
	visible = _session_active and not obscured
	var small_header := compact and not content.visible
	var width := 94.0 if small_header else 354.0
	offset_left = 216.0 if small_header else 112.0
	toggle.text = "Pomoc" if small_header else "Poradnik pierwszej partii"
	toggle.custom_minimum_size.x = 74.0 if small_header else 244.0
	custom_minimum_size.x = width
	instruction.custom_minimum_size.x = width - 24.0
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.custom_minimum_size.y = minf(instruction.get_combined_minimum_size().y, maxf(24.0 if compact else 32.0,available_height-toggle.get_combined_minimum_size().y-previous.get_combined_minimum_size().y-32.0)) if content.visible else 0.0
	size = Vector2(width,0)

func _fit_controls(compact: bool) -> void:
	if compact == _compact_controls: return
	_compact_controls = compact
	var frame := get_theme_stylebox("panel").duplicate() as StyleBox
	var margin := 6.0 if compact else 10.0
	frame.content_margin_left = margin
	frame.content_margin_right = margin
	frame.content_margin_top = margin
	frame.content_margin_bottom = margin
	add_theme_stylebox_override("panel",frame)
	(get_child(0) as VBoxContainer).add_theme_constant_override("separation",2 if compact else 4)
	content.add_theme_constant_override("separation",2 if compact else 4)
	for button: Button in [toggle,previous,next]:
		button.custom_minimum_size.y = 32.0 if button == toggle else (28.0 if compact else 0.0)
		if compact: button.add_theme_font_size_override("font_size",14)
		else: button.remove_theme_font_size_override("font_size")
		for state: String in ["normal","hover","pressed","disabled","hover_pressed"]:
			if compact:
				var style := button.get_theme_stylebox(state).duplicate() as StyleBox
				style.content_margin_top = 4.0
				style.content_margin_bottom = 4.0
				button.add_theme_stylebox_override(state,style)
			else: button.remove_theme_stylebox_override(state)
