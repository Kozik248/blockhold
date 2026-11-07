extends HBoxContainer
const ModeRules = preload("res://scripts/system/mode_rules.gd")
const MapDefinition = preload("res://scripts/system/map_definition.gd")

signal selection_changed
signal preference_error(message:String)
signal preference_committed
var slot_option: OptionButton
var autosave_toggle: CheckButton
var details_button:Button
var details_dialog:PanelContainer
var details_confirm:Button
var details_overlay:Control
var name_input:LineEdit
var details_label:Label
var preview_image:TextureRect
var _details_slot := -1
func _ready() -> void:
	name = "SaveOptions"
	var manager := get_node("/root/SaveManager")
	slot_option = OptionButton.new()
	slot_option.name = "Slot"
	slot_option.fit_to_longest_item = false
	slot_option.clip_text = true
	slot_option.custom_minimum_size.x = 120
	slot_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in range(4):slot_option.add_item(manager.get_slot_name(index))
	slot_option.select(manager.active_slot)
	slot_option.item_selected.connect(func(index: int):
		if manager.select_slot(index):
			selection_changed.emit()
			preference_committed.emit()
		else:
			slot_option.select(manager.active_slot)
			preference_error.emit("Nie udało się zmienić slotu. Poprzedni slot pozostaje wybrany."))
	add_child(slot_option)
	autosave_toggle = CheckButton.new()
	autosave_toggle.name = "Autosave"
	autosave_toggle.text = "Autozapis 5 min"
	autosave_toggle.button_pressed = manager.autosave_enabled
	autosave_toggle.toggled.connect(func(enabled: bool):
		if manager.set_autosave(enabled) != OK:
			autosave_toggle.set_pressed_no_signal(manager.autosave_enabled)
			preference_error.emit(manager.last_message)
		else:preference_committed.emit())
	add_child(autosave_toggle)

	details_button = Button.new()
	details_button.name = "Details"
	details_button.text = "…"
	details_button.tooltip_text = "Nazwa i informacje o wybranym zapisie"
	details_button.pressed.connect(open_details)
	add_child(details_button)
	manager.slot_names_changed.connect(refresh_names)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	details_overlay = Control.new()
	details_overlay.name = "SlotDetailsOverlay"
	details_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	details_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(details_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0,0,0,0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	details_overlay.add_child(shade)
	details_dialog = PanelContainer.new()
	details_dialog.name = "SlotDetails"
	details_dialog.theme = preload("res://scripts/ui/game_menu_theme.gd").create()
	details_overlay.add_child(details_dialog)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",12)
	details_dialog.add_child(content)
	var title := Label.new()
	title.text = "Szczegóły zapisu"
	content.add_child(title)
	details_label = Label.new()
	details_label.name = "Summary"
	details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_label.custom_minimum_size = Vector2(320,80)
	content.add_child(details_label)
	preview_image = TextureRect.new()
	preview_image.name = "WorldPreview"
	preview_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_image.custom_minimum_size = Vector2(240,135)
	preview_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(preview_image)
	name_input = LineEdit.new()
	name_input.name = "SaveName"
	name_input.max_length = manager.SLOT_NAME_LIMIT
	name_input.placeholder_text = "Własna nazwa slotu"
	content.add_child(name_input)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	details_confirm = Button.new()
	details_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(details_confirm)
	details_confirm.pressed.connect(func():
		if _details_slot > 0:
			if manager.set_slot_name(_details_slot,name_input.text) != OK:
				details_label.text = "Nie udało się zachować nazwy. Poprzednia nazwa pozostaje zapisana."
				return
			selection_changed.emit()
		close_details())
	var cancel := Button.new()
	cancel.text = "Anuluj"
	cancel.pressed.connect(close_details)
	actions.add_child(cancel)
	name_input.gui_input.connect(func(event:InputEvent):
		if event.is_action_pressed("ui_cancel"):
			name_input.accept_event()
			close_details())
	close_details()

func close_details() -> void:
	details_dialog.hide()
	details_overlay.hide()

func refresh_names() -> void:
	var manager := get_node("/root/SaveManager")
	for index in range(4):slot_option.set_item_text(index,manager.get_slot_name(index))
	slot_option.tooltip_text = manager.get_slot_name(manager.active_slot)

func open_details() -> void:
	var manager := get_node("/root/SaveManager")
	_details_slot = manager.active_slot
	var summary:Dictionary = manager.slot_summary(_details_slot)
	details_label.text = "Brak zapisu w tym slocie."
	if summary.exists:
		if summary.error != OK:details_label.text = "Zapis jest uszkodzony lub nieobsługiwany. Nie został zmieniony."
		else:
			var date := Time.get_datetime_string_from_unix_time(summary.modified_unix).replace("T"," ")+" UTC"
			details_label.text = "Sprawdzony zapis%s\n%s" % [" z kopii zapasowej" if summary.backup else "",date]
			if summary.mode >= 0:
				var seconds := int(summary.elapsed_seconds)
				details_label.text += "\n%s · %02d:%02d" % [ModeRules.title(summary.mode), seconds / 60, seconds % 60]
				if not summary.has("authored_map_title"):
					details_label.text += " · seed %d" % summary.seed
			if summary.has("wave_caption"):
				details_label.text += "\nProfil: %s\n%s" % [ModeRules.profile_title(summary.rule_profile), summary.wave_caption]
			if summary.has("authored_map_title"):
				details_label.text += "\n" + MapDefinition.display_title(summary.authored_map_title)
			elif summary.map_layout != "single.v1":
				details_label.text += "\n" + preload("res://scripts/world/world_map_layout.gd").title(summary.map_layout)
	var image:Image = manager.Preview.decode(summary.preview_png)
	preview_image.texture = ImageTexture.create_from_image(image) if image != null else null
	preview_image.visible = image != null and get_viewport().get_visible_rect().size.y >= 400
	if image != null and not preview_image.visible:details_label.text += "\nPodgląd dostępny w większym oknie."
	name_input.text = manager.get_slot_name(_details_slot) if _details_slot > 0 else "Autozapis"
	name_input.editable = _details_slot > 0
	details_confirm.text = "Zachowaj nazwę" if _details_slot > 0 else "Zamknij"
	# Canvas controls share the root logical coordinate space at every UI scale.
	# Embedded Window popup positions otherwise get scaled a second time.
	var available := get_viewport().get_visible_rect().size
	details_overlay.size = available
	details_dialog.custom_minimum_size.x = minf(440.0,available.x-24.0)
	details_dialog.reset_size()
	details_dialog.position = (available-details_dialog.size)*0.5
	details_overlay.show()
	details_dialog.show()
	_fit_details.call_deferred()
	if _details_slot > 0:name_input.grab_focus()

func _fit_details() -> void:
	if not details_dialog.visible:return
	var available := get_viewport().get_visible_rect().size
	details_overlay.size = available
	details_dialog.custom_minimum_size.x = minf(440.0,available.x-24.0)
	details_dialog.reset_size()
	details_dialog.position = (available-details_dialog.size)*0.5

func _input(event:InputEvent) -> void:
	if details_dialog != null and details_dialog.visible and event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():close_details()
