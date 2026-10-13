extends HBoxContainer
signal selection_changed
var slot_option: OptionButton
var autosave_toggle: CheckButton
func _ready() -> void:
	name = "SaveOptions"
	var manager := get_node("/root/SaveManager")
	slot_option = OptionButton.new()
	slot_option.name = "Slot"
	slot_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label: String in ["Autozapis", "Slot 1", "Slot 2", "Slot 3"]: slot_option.add_item(label)
	slot_option.select(manager.active_slot)
	slot_option.item_selected.connect(func(index: int):
		if manager.select_slot(index): selection_changed.emit())
	add_child(slot_option)
	autosave_toggle = CheckButton.new()
	autosave_toggle.name = "Autosave"
	autosave_toggle.text = "Autozapis 5 min"
	autosave_toggle.button_pressed = manager.autosave_enabled
	autosave_toggle.toggled.connect(func(enabled: bool): manager.set_autosave(enabled))
	add_child(autosave_toggle)
