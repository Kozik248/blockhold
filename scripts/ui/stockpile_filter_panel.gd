extends PanelContainer
signal filter_requested(cell: Vector3i, target_id: int, material_key: String, max_count: int)
const INVALID := Vector3i(-1, -1, -1)
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var keys: Array[String] = [""]
var cell := INVALID
var target_id := 0
var title: Label
var stock_status: Label
var kinds: OptionButton
var capacity: SpinBox
var apply_button: Button

func _ready() -> void:
	name = "StockpileFilter"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 480
	offset_right = 860
	offset_top = 24
	offset_bottom = 240
	custom_minimum_size.x = 380
	var column := VBoxContainer.new()
	add_child(column)
	title = Label.new()
	column.add_child(title)
	stock_status = Label.new()
	stock_status.add_theme_font_size_override("font_size", 13)
	column.add_child(stock_status)
	kinds = OptionButton.new()
	kinds.focus_mode = Control.FOCUS_NONE
	_refresh_kinds()
	column.add_child(kinds)
	var row := HBoxContainer.new()
	column.add_child(row)
	var label := Label.new()
	label.text = "Limit nowych dostaw:"
	row.add_child(label)
	capacity = SpinBox.new()
	capacity.min_value = 1
	capacity.max_value = 4
	capacity.value = 4
	row.add_child(capacity)
	apply_button = Button.new()
	apply_button.text = "Zastosuj"
	apply_button.focus_mode = Control.FOCUS_NONE
	apply_button.pressed.connect(func():
		if cell != INVALID: filter_requested.emit(cell, target_id, keys[kinds.selected], int(capacity.value)))
	column.add_child(apply_button)
	var note := Label.new()
	note.text = "Obecne przedmioty pozostają na stosie.\nFiltr i limit dotyczą kolejnych dostaw."
	note.add_theme_font_size_override("font_size", 13)
	column.add_child(note)
	hide()

func open_for(world: VoxelWorldManager, selected: Vector3i) -> void:
	if not world.get_warehouse().has_stockpile(selected): return
	_refresh_kinds()
	cell = selected
	target_id = world.get_construction_id(cell)
	title.text = "Magazyn · %d, %d, %d" % [cell.x, cell.y, cell.z]
	var filter := _current_filter(world.get_warehouse())
	kinds.select(maxi(0, keys.find(filter.get("material_key", ""))))
	capacity.value = int(filter.get("max_count", 4))
	show()
	get_parent().move_child(self,-1) # Draw and receive input above expanded task cards.
	refresh_stock(world)

func _refresh_kinds() -> void:
	var wanted: Array[String] = [""]
	wanted.append_array(Economy.resource_keys())
	if wanted == keys and kinds.item_count == wanted.size(): return
	keys = wanted
	kinds.clear()
	var labels := ["Wszystkie surowce", "Kamień", "Ruda", "Kłody", "Deski", "Miecze"]
	for index in range(keys.size()):
		kinds.add_item(labels[index] if index < labels.size() else Economy.resource(keys[index]).name)

func refresh_stock(world: VoxelWorldManager) -> void:
	if not visible: return
	var state: Dictionary = world.block_states.get(cell, {})
	if state.get("construction_id", 0) != target_id or world.get_voxel_material(cell) != C.BlockType.STOCKPILE:
		hide()
		return
	var warehouse := world.get_warehouse()
	var counts: Dictionary = {}
	for body: Node3D in warehouse.stacks.get(cell, {}).get("items", []):
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			var material := int(body.get("material_id")) as C.BlockType
			counts[material] = int(counts.get(material, 0)) + 1
	var contents: Array[String] = []
	for material: int in counts: contents.append("%d × %s" % [counts[material], C.resource_name(material as C.BlockType)])
	var filter := _current_filter(warehouse)
	var key: String = filter.get("material_key", "")
	var allowed := "wszystkie" if key.is_empty() else C.resource_name(Economy.material_for_key(key) as C.BlockType)
	stock_status.text = "Na stosie: %s\nObowiązuje: %s · limit %d" % [", ".join(contents) if not contents.is_empty() else "pusto", allowed, filter.get("max_count", 4)]

func _current_filter(warehouse: WarehouseInventory) -> Dictionary:
	var filter: Dictionary = warehouse.stockpile_filters.get(cell, {})
	return filter if filter.get("target_id", 0) == target_id else {}
