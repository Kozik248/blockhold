extends PanelContainer
signal edit_requested(intent_id: int, active: bool, cancel: bool)
signal station_located
signal priority_requested(intent_id: int, priority: int)
signal policy_edit_requested(cell: Vector3i, target_id: int, mode: int, limit: int, active: bool)
const Policy = preload("res://scripts/economy/production_policy.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")
const Progress = preload("res://scripts/economy/production_progress.gd")
const MaterialBalance = preload("res://scripts/economy/material_balance.gd")
const PAGE_SIZE := 20
var page := 0
var summary: Label
var rows: VBoxContainer
var back: Button
var forward: Button
var stock_legend: Label
var view_option: OptionButton
var policy_view := false
var harvest_view := false
var other_view := false
var materials_view := false
var _row_nodes: Dictionary = {}
var _manager: TaskManager

func _ready() -> void:
	name = "ProductionQueue"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 480
	offset_right = 860
	offset_top = 24
	offset_bottom = 334
	custom_minimum_size.x = 380
	var column := VBoxContainer.new()
	add_child(column)
	summary = Label.new()
	column.add_child(summary)
	view_option = OptionButton.new()
	view_option.focus_mode = Control.FOCUS_NONE
	view_option.add_item("Partie produkcji")
	view_option.add_item("Automatyzacja")
	view_option.add_item("Ścinanie")
	view_option.add_item("Pozostałe zlecenia")
	view_option.add_item("Materiały")
	view_option.item_selected.connect(func(index: int): policy_view = index == 1; harvest_view = index == 2; other_view = index == 3; materials_view = index == 4; page = 0; refresh(_manager))
	column.add_child(view_option)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360, 220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	var pager := HBoxContainer.new()
	column.add_child(pager)
	back = Button.new()
	back.text = "Wstecz"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func(): page = maxi(0, page - 1); refresh(_manager))
	pager.add_child(back)
	forward = Button.new()
	forward.text = "Dalej"
	forward.focus_mode = Control.FOCUS_NONE
	forward.pressed.connect(func(): page += 1; refresh(_manager))
	pager.add_child(forward)
	stock_legend = Label.new()
	stock_legend.text = "Zapas + zamówione"
	stock_legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stock_legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stock_legend.add_theme_font_size_override("font_size", 14)
	stock_legend.clip_text = true
	stock_legend.hide()
	pager.add_child(stock_legend)
	hide()

func refresh(manager: TaskManager, work_snapshot: Dictionary = {}) -> void:
	_manager = manager
	stock_legend.hide()
	if not is_instance_valid(manager): return
	if materials_view:
		if not visible: return
		_refresh_materials(MaterialBalance.capture(manager,work_snapshot if not work_snapshot.is_empty() else Diagnostics.capture(manager)))
		return
	summary.tooltip_text = ""
	var entries: Array[Dictionary] = []
	if policy_view:
		for cell: Vector3i in manager.production_policies:
			var policy: Dictionary = manager.production_policies[cell]
			entries.append({"intent_id": policy.target_id, "station_id": manager._world.get_voxel_material(cell),
				"intent_active": policy.active, "recipe_key": str(policy.get("recipe_key", "")), "state": TaskManager.TaskState.PENDING, "policy": policy})
	else:
		for task: Dictionary in manager.tasks:
			if task.has("intent_id") and _matches_view(task):
				entries.append(task)
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var a_priority := int(a.get("intent_priority", 0))
			var b_priority := int(b.get("intent_priority", 0))
			return a_priority > b_priority if a_priority != b_priority else int(a.intent_id) < int(b.intent_id))
	page = clampi(page, 0, maxi(0, ceili(entries.size() / float(PAGE_SIZE)) - 1))
	var first := page * PAGE_SIZE
	var last := mini(entries.size(), first + PAGE_SIZE)
	var diagnostics := work_snapshot
	if visible and diagnostics.is_empty(): diagnostics = Diagnostics.capture(manager)
	summary.text = "%s · %d %s · %d–%d" % ["Automatyzacja" if policy_view else ("Zlecenia pracy" if other_view else ("Ścinanie" if harvest_view else "Produkcja")),
		entries.size(), _count_label(entries.size()), first + 1 if last > first else 0, last]
	back.disabled = page == 0
	forward.disabled = last >= entries.size()
	var coverage_by_material := {}
	var visible_ids: Dictionary = {}
	for index in range(first, last): visible_ids[int(entries[index].intent_id)] = true
	for id: int in _row_nodes.keys():
		if not visible_ids.has(id):
			var row: Control = _row_nodes[id]
			rows.remove_child(row)
			row.queue_free()
			_row_nodes.erase(id)
	for index in range(first, last):
		var task: Dictionary = entries[index]
		var id := int(task.intent_id)
		var is_policy := task.has("policy")
		var policy_cell: Vector3i = task.get("policy", {}).get("cell", Vector3i.ZERO)
		if not _row_nodes.has(id):
			var row := HBoxContainer.new()
			var title := Label.new()
			title.name = "Title"
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.clip_text = true
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title.add_theme_font_size_override("font_size", 14)
			row.add_child(title)
			if not harvest_view and not other_view:
				var station: Vector3i = policy_cell if is_policy else task.target_cell
				_add_station_link(title, station, id, is_policy)
			var heat := Label.new()
			heat.name = "HeatProgress"
			heat.add_theme_font_size_override("font_size",14)
			heat.add_theme_color_override("font_color",Color(1.0,0.72,0.36))
			row.add_child(heat)
			var priority := SpinBox.new()
			priority.name = "Priority"
			priority.min_value = -10
			priority.max_value = 10
			priority.custom_minimum_size.x = 58
			priority.tooltip_text = "Priorytet −10 do 10. Wyższy jest wybierany wcześniej; nie przerywa rozpoczętej pracy."
			priority.value_changed.connect(func(value: float):
				if not is_policy: priority_requested.emit(id, int(value)))
			row.add_child(priority)
			var pause := Button.new()
			pause.name = "Pause"
			pause.focus_mode = Control.FOCUS_NONE
			pause.custom_minimum_size.x = 76
			pause.pressed.connect(func():
				if is_policy:
					var current_policy: Dictionary = _manager.production_policies.get(policy_cell, {})
					if not current_policy.is_empty() and current_policy.target_id == id:
						policy_edit_requested.emit(policy_cell, id, current_policy.mode, current_policy.limit, not bool(current_policy.active))
					return
				var current := _manager.find_intent(id)
				if not current.is_empty(): edit_requested.emit(id, not bool(current.get("intent_active", true)), false))
			row.add_child(pause)
			var cancel := Button.new()
			cancel.name = "Cancel"
			cancel.text = "Usuń"
			cancel.focus_mode = Control.FOCUS_NONE
			cancel.custom_minimum_size.x = 66
			cancel.pressed.connect(func():
				if is_policy: policy_edit_requested.emit(policy_cell, id, 0, 1, false)
				else: edit_requested.emit(id, false, true))
			row.add_child(cancel)
			rows.add_child(row)
			_row_nodes[id] = row
		var row: HBoxContainer = _row_nodes[id]
		rows.move_child(row, index - first)
		var active := bool(task.get("intent_active", true))
		var state_text := "wstrzymane" if not active else ("w pracy" if task.state == TaskManager.TaskState.RESERVED else "czeka")
		var output := _other_title(task) if other_view else ("Drzewo (%d, %d)" % [task.target_cell.x, task.target_cell.z] if harvest_view else C.resource_name(C.craft_output_material(int(task.station_id) as C.BlockType, str(task.get("recipe_key", "")))))
		if is_policy:
			if active:
				state_text = "ciągle" if task.policy.mode == Policy.Mode.CONTINUOUS else "cel %d" % int(task.policy.limit)
			if task.policy.mode == Policy.Mode.TARGET and visible:
				var product := C.craft_output_material(int(task.station_id) as C.BlockType, str(task.get("recipe_key", "")))
				if not coverage_by_material.has(product):
					coverage_by_material[product] = manager.production_coverage(product)
				task.coverage = coverage_by_material[product]
				if active:
					stock_legend.show()
					state_text = "%d + %d · cel %d" % [task.coverage.stock, task.coverage.ordered, task.policy.limit]
		var progress_task: Dictionary = task
		if is_policy:
			for derived: Dictionary in manager.tasks:
				if derived.get("policy_cell",Vector3i(-1,-1,-1)) == policy_cell and str(derived.get("recipe_key","")) == str(task.get("recipe_key","")) and derived.has("heat_state"):
					progress_task = derived
					break
		var progress := Progress.describe(progress_task)
		if bool(progress.dependent): output = "Składnik: " + output
		var heat := row.get_node("HeatProgress") as Label
		heat.visible = not str(progress.short).is_empty()
		heat.text = str(progress.short)
		heat.tooltip_text = str(progress.detail)
		(row.get_node("Title") as Label).text = "%s · %s" % [output.capitalize(), state_text]
		(row.get_node("Pause") as Button).text = "Pauza" if active else "Wznów"
		var priority := row.get_node("Priority") as SpinBox
		priority.visible = not is_policy and not bool(progress.dependent)
		(row.get_node("Pause") as Button).visible = not bool(progress.dependent)
		(row.get_node("Cancel") as Button).visible = not bool(progress.dependent)
		priority.set_value_no_signal(int(task.get("intent_priority", 0)))
		row.tooltip_text = _other_title(task) if other_view else ("Ścinanie drzewa · 3 kłody po rzeczywistej pracy" if harvest_view else "%s · %s" % [C.display_name(int(task.station_id) as C.BlockType), C.craft_text(int(task.station_id) as C.BlockType, str(task.get("recipe_key", "")))])
		if task.has("coverage"):
			row.tooltip_text += "\nZapas osady: %d · Zamówione: %d · Cel: %d" % [task.coverage.stock, task.coverage.ordered, task.policy.limit]
			row.tooltip_text += "\nPierwsza liczba obejmuje też dostawy. Druga to wynik zleconych partii."
		if not str(progress.detail).is_empty(): row.tooltip_text += "\nStan: " + state_text + "\n" + str(progress.detail)
		if not diagnostics.is_empty(): row.tooltip_text += "\n" + _work_hint(manager, task, diagnostics)

# Two workshops can make the same product. Keep their position visible even
# when the queue is paused, and leave the full first line for the stock target.
func _add_station_link(title: Label, cell: Vector3i, id: int, is_policy: bool) -> void:
	var link := Button.new()
	link.name = "Locate"
	link.text = "Pokaż %d, %d, %d" % [cell.x, cell.y, cell.z]
	link.tooltip_text = "Pokaż stanowisko na mapie %s" % cell
	link.focus_mode = Control.FOCUS_NONE
	link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	link.flat = true
	link.clip_text = true
	link.add_theme_font_size_override("font_size", 13)
	link.add_theme_color_override("font_color", Color("9cd9f5"))
	link.pressed.connect(_locate_station.bind(cell, id, is_policy))
	title.add_child(link)
	title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var height := link.get_combined_minimum_size().y
	title.custom_minimum_size.y = title.get_line_height() + height + 2.0
	link.anchor_top = 1.0
	link.anchor_bottom = 1.0
	link.anchor_right = 1.0
	link.grow_vertical = Control.GROW_DIRECTION_BEGIN
	link.offset_top = -height


func _locate_station(cell: Vector3i, id: int, is_policy: bool) -> void:
	if not is_visible_in_tree() or get_tree().paused or not is_instance_valid(_manager): return
	var world := _manager._world as VoxelWorldManager
	if not is_instance_valid(world) or world.is_world_loading(): return
	if is_policy:
		if _manager.production_policies.get(cell, {}).get("target_id", 0) != id: return
	else:
		var task := _manager.find_intent(id)
		if task.is_empty() or task.target_cell != cell or not task.has("station_id"): return
	var rig := world.get_node_or_null("../CameraBase") as RTSCameraController
	if rig != null and rig.focus_horizontal(world.to_global(Vector3(cell) + Vector3.ONE * 0.5)):
		station_located.emit()


func _refresh_materials(entries: Array[Dictionary]) -> void:
	page = clampi(page,0,maxi(0,ceili(entries.size()/float(PAGE_SIZE))-1))
	var first := page*PAGE_SIZE
	var last := mini(entries.size(),first+PAGE_SIZE)
	summary.text = "Materiały · %d rodzajów · %d–%d" % [entries.size(),first+1 if last > first else 0,last]
	summary.tooltip_text = "Pozostałe koszty aktywnych zleceń. Brak uwzględnia wolne, przydzielone i istniejące towary w drodze. Zamówione wyniki czekają na wykonanie i nie są jeszcze fizycznym zapasem."
	back.disabled = page == 0
	forward.disabled = last >= entries.size()
	var visible_ids: Dictionary = {}
	for index in range(first,last): visible_ids[-int(entries[index].material_id)] = true
	for id: int in _row_nodes.keys():
		if not visible_ids.has(id):
			var row: Control = _row_nodes[id]
			rows.remove_child(row)
			row.queue_free()
			_row_nodes.erase(id)
	for index in range(first,last):
		var entry: Dictionary = entries[index]
		var id := -int(entry.material_id)
		if not _row_nodes.has(id):
			var row := VBoxContainer.new()
			row.name = "Material%d" % entry.material_id
			var top := HBoxContainer.new()
			top.name = "Top"
			row.add_child(top)
			var title := Label.new()
			title.name = "Title"
			title.clip_text = true
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.add_theme_font_size_override("font_size",14)
			top.add_child(title)
			var shortfall := Label.new()
			shortfall.name = "Shortfall"
			shortfall.add_theme_font_size_override("font_size",14)
			top.add_child(shortfall)
			var detail := Label.new()
			detail.name = "Detail"
			detail.clip_text = true
			detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			detail.add_theme_font_size_override("font_size",12)
			row.add_child(detail)
			rows.add_child(row)
			_row_nodes[id] = row
		var row: VBoxContainer = _row_nodes[id]
		rows.move_child(row,index-first)
		(row.get_node("Top/Title") as Label).text = entry.name
		(row.get_node("Top/Shortfall") as Label).text = "Brak %d" % entry.shortfall
		(row.get_node("Detail") as Label).text = "Do zleceń %d · wolne %d · przydzielone %d\nW drodze %d · zamówione %d" % [entry.required,entry.stored+entry.loose,entry.assigned,entry.moving+entry.pending,entry.ordered]
		row.tooltip_text = "%s\nW magazynie: %d · luźne: %d\nPrzydzielone: %d · dostarczone do zleceń: %d\nW drodze: %d · oczekują na aktywację: %d\nNiesione poza tymi zleceniami: %d · zamówione wyniki: %d" % [entry.name,entry.stored,entry.loose,entry.assigned,entry.delivered,entry.moving,entry.pending,entry.held,entry.ordered]

func _count_label(count: int) -> String:
	if other_view:
		if count == 1: return "zlecenie"
		return "zlecenia" if count % 10 in [2, 3, 4] and count % 100 not in [12, 13, 14] else "zleceń"
	if harvest_view:
		if count == 1: return "drzewo"
		return "drzewa" if count % 10 in [2, 3, 4] and count % 100 not in [12, 13, 14] else "drzew"
	if count == 1: return "stanowisko" if policy_view else "partia"
	if count % 10 in [2, 3, 4] and count % 100 not in [12, 13, 14]:
		return "stanowiska" if policy_view else "partie"
	return "stanowisk" if policy_view else "partii"

func _work_hint(manager: TaskManager, task: Dictionary, snapshot: Dictionary) -> String:
	if not task.get("intent_active", true):
		return "Zlecenie jest wstrzymane. Wybierz Wznów, aby je uruchomić." if other_view or harvest_view else "Produkcja jest wstrzymana. Wybierz Wznów, aby ją uruchomić."
	if task.has("policy"):
		for derived: Dictionary in manager.tasks:
			if derived.get("policy_cell", Vector3i(-1, -1, -1)) == task.policy.cell:
				if derived.state == TaskManager.TaskState.RESERVED: return "Cywil realizuje partię tego stanowiska."
				return String(Diagnostics.task_reason(manager, derived, snapshot).text)
		if task.has("coverage") and task.coverage.total >= int(task.policy.limit):
			return "Cel zapasu jest pokryty towarem lub zamówionymi partiami. Produkcja wznowi się po zużyciu."
		return "Stanowisko czeka na zaplanowanie kolejnej partii."
	if task.state == TaskManager.TaskState.RESERVED: return "Cywil realizuje to zlecenie."
	return String(Diagnostics.task_reason(manager, task, snapshot).text)

func _matches_view(task: Dictionary) -> bool:
	if other_view: return task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.SUMMON_WORKER, TaskManager.TaskType.DECONSTRUCT]
	if harvest_view: return task.type == TaskManager.TaskType.CHOP_TREE
	return task.type in [TaskManager.TaskType.CRAFT_PLANKS, TaskManager.TaskType.CRAFT_SWORD]

func _other_title(task: Dictionary) -> String:
	var kind := "Kopanie"
	if task.type == TaskManager.TaskType.SUMMON_WORKER: kind = "Przywołanie"
	elif task.type == TaskManager.TaskType.DECONSTRUCT: kind = "Rozbiórka"
	var cell: Vector3i = task.target_cell
	return "%s (%d, %d, %d)" % [kind, cell.x, cell.y, cell.z]
