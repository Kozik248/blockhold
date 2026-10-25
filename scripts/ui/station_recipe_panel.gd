extends PanelContainer
signal command_requested(command: Dictionary)
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var title: Label
var context_label: Label
var rows: VBoxContainer
var cancel_button: Button
var recipe_buttons: Dictionary = {}
var bundle_buttons: Dictionary = {}
var _economy_revision := -1
var _command: Dictionary = {}
var _world: VoxelWorldManager
var _registry_revision := -1

func _ready() -> void:
	name = "StationRecipes"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(380,260)
	offset_left = -190
	offset_top = -130
	offset_right = 190
	offset_bottom = 130
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	add_child(column)
	title = Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	context_label = Label.new()
	column.add_child(context_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360,160)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",8)
	scroll.add_child(rows)
	cancel_button = Button.new()
	cancel_button.text = "Anuluj"
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.pressed.connect(close)
	column.add_child(cancel_button)
	hide()

func close() -> void:
	hide()
	_command = {}

func open_for(world: VoxelWorldManager, selected: Vector3i, batches: int, mode: int) -> bool:
	close()
	if not is_instance_valid(world) or not world.can_issue_orders() or mode not in [0,1,2]: return false
	var state := world.get_block_state(selected)
	var cell: Vector3i = state.anchor
	if not world.is_crafting_station(cell): return false
	var station := int(state.id) as C.BlockType
	var keys := C.craft_recipe_keys(station)
	var bundles: Array[Dictionary] = []
	if mode == 0 and not keys.is_empty():
		var recipe := E.recipe(keys[0])
		bundles = E.bundles_for_station(station,str(recipe.get("station_scene","")))
	if keys.size() < 2 and bundles.is_empty(): return false
	_world = world
	_registry_revision = C.registry_revision
	_economy_revision = E.revision
	var payload := {"batches":batches} if mode == 0 else {"mode":mode,"limit":batches,"active":true}
	_command = world.make_world_command(Cmd.Kind.CRAFT if mode == 0 else Cmd.Kind.SET_PRODUCTION_POLICY,cell,payload)
	title.text = "%s · wybierz produkt" % C.display_name(station)
	context_label.text = "Partie: %d" % batches if mode == 0 else ("Produkcja ciągła" if mode == 1 else "Cel zapasu: %d" % batches)
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	recipe_buttons.clear()
	bundle_buttons.clear()
	for key: String in keys:
		var button := Button.new()
		button.text = "%s · %s" % [C.craft_text(station,key), C.craft_work_text(station,key)]
		button.focus_mode = Control.FOCUS_NONE
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(350,48)
		button.pressed.connect(_choose.bind(key))
		rows.add_child(button)
		recipe_buttons[key] = button
	for bundle: Dictionary in bundles:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		var count := 0
		var details: Array[String] = []
		for item: Dictionary in bundle.recipes:
			count += int(item.batches)
			details.append("%d × %s" % [int(item.batches) * batches,C.craft_text(station,item.recipe_key)])
		button.text = "Zestaw: %s · %d zleceń" % [bundle.name,count * batches]
		button.tooltip_text = "Osobne zlecenia produkcji:\n" + "\n".join(details)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(350,48)
		button.disabled = count * batches > Cmd.MAX_CRAFT_BATCHES
		if button.disabled: button.tooltip_text += "\nMaksymalnie %d zleceń. Zmniejsz liczbę partii." % Cmd.MAX_CRAFT_BATCHES
		button.pressed.connect(_choose.bind(bundle.key,true))
		rows.add_child(button)
		bundle_buttons[bundle.key] = button
	get_parent().move_child(self,-1) # Draw and receive GUI input above task cards.
	show()
	return true

func _choose(key: String, bundle := false) -> void:
	if _command.is_empty(): return
	if not is_instance_valid(_world) or not _world.can_issue_orders() or get_tree().paused or C.registry_revision != _registry_revision or E.revision != _economy_revision:
		close()
		return
	var command := _command.duplicate(true)
	command.payload["bundle_key" if bundle else "recipe_key"] = key
	# Preserve the opening world's identity, but submit with a fresh sequence
	# after any unrelated order issued while this panel remained open.
	command.id = _world.make_world_command(command.kind,command.cell,command.payload).id
	close()
	command_requested.emit(command)
