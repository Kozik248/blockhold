extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/economy_extensions_test.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const D = preload("res://scripts/ui/work_diagnostics.gd")
var Balance: GDScript
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _row(manager: TaskManager, material: int) -> Dictionary:
	var entries: Array = Balance.capture(manager,D.capture(manager))
	for entry: Dictionary in entries:
		if entry.material_id == material: return entry
	return {}
func _key(window: Window, code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		event.window_id = window.get_window_id()
		Input.parse_input_event(event)
func _click(button: Button) -> void:
	await process_frame
	var point := button.get_global_rect().get_center()
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
	await process_frame
func _run() -> void:
	if not FileAccess.file_exists("res://scripts/economy/material_balance.gd"):
		_check(false,"material demand view has an implementation")
		print("FAIL: material balance (1 check, 1 failure).")
		quit(1)
		return
	Balance = load("res://scripts/economy/material_balance.gd")
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Data.extended()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")) and C.register_scene(load("res://scenes/fixtures/test_rope_block.tscn")),"extended producer and consumer load")
	for cell: Vector3i in [Vector3i(2,1,5),Vector3i(4,1,5),Vector3i(6,1,5)]: world._register_block(cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	var station := Vector3i(8,1,5)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	for material: int in [32,32,32,6]: _check(world.deposit_resource(material as C.BlockType) != null,"fixture stores real physical ingredients")
	var manager := world.get_node("TaskManager") as TaskManager
	var craft_id := manager.add_craft_task(station)
	var craft: Dictionary = manager.tasks.filter(func(task: Dictionary): return task.id == craft_id)[0]
	_check(world.place_blueprint(Vector3i(10,1,8),47 as C.BlockType),"pending build has its own extended cost")
	var fiber := _row(manager,32)
	var rope := _row(manager,33)
	_check(fiber.required == 3 and fiber.stored == 3 and fiber.shortfall == 0,"waiting recipe reports exact remaining cost and free stock")
	_check(rope.required == 1 and rope.ordered == 2 and rope.shortfall == 1,"ordered output never masquerades as an existing physical product")
	_check(manager.edit_intent(craft.intent_id,false),"normal pause command disables manual production")
	_check(_row(manager,32).required == 0 and _row(manager,33).ordered == 0,"paused order has neither demand nor promised output")
	_check(manager.edit_intent(craft.intent_id,true),"normal resume restores manual order")
	var worker := world.get_workers()[0] as WorkerAI
	var claimed := manager.get_next_task(worker.current_cell,worker.get_instance_id())
	_check(claimed.get("id",-1) == craft_id,"normal claim atomically reserves the ingredient batch")
	worker.current_task = claimed
	fiber = _row(manager,32)
	_check(fiber.required == 3 and fiber.stored == 0 and fiber.assigned == 3 and fiber.shortfall == 0,"owned stock credits only its actual assigned task")
	var material := manager.take_build_resource(craft_id,worker.get_instance_id())
	var logical_id: int = craft.inputs[0].logical_id
	worker.carried_material = material
	worker.carried_resource_id = logical_id
	_check(_row(manager,32).assigned == 3,"withdrawing a source keeps its original carried credit")
	_check(manager.deliver_task_resource(craft_id,worker.get_instance_id(),material,Vector3(station)+Vector3.ONE*0.5,logical_id),"normal delivery enters task escrow")
	worker.carried_material = C.BlockType.AIR
	worker.carried_resource_id = 0
	fiber = _row(manager,32)
	_check(fiber.required == 2 and fiber.delivered == 1 and fiber.assigned == 2 and fiber.shortfall == 0,"delivered ingredient is deducted once from the remaining cost")
	var tasks_before := manager.tasks.duplicate(true)
	var reserved_before := world.get_warehouse()._reservations.duplicate()
	var next_id: int = world._entity_registry.next_id
	for index in range(10): Balance.capture(manager,D.capture(manager))
	_check(manager.tasks == tasks_before and world.get_warehouse()._reservations == reserved_before and world._entity_registry.next_id == next_id,"repeated material snapshots cannot claim, reserve, produce or allocate identities")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		var hud := scene.get_node("MainHUD") as MainHUD
		var panel: PanelContainer = hud.production_queue_panel
		(scene.get_node("PlayerController") as PlayerController).set_mode(PlayerController.Mode.CRAFT)
		await _click(hud.production_queue_button)
		_check(panel.visible,"real queue button opens the production panel")
		await _click(panel.view_option)
		var popup: PopupMenu = panel.view_option.get_popup()
		_check(popup.visible,"real selector opens its native popup")
		for index in range(popup.item_count):
			if popup.get_focused_item() == 4: break
			_key(popup,KEY_DOWN)
			await process_frame
		print("TRACE material menu focus=%d selected=%d" % [popup.get_focused_item(),panel.view_option.selected])
		_key(popup,KEY_ENTER)
		await process_frame
		await process_frame
		_check(panel.materials_view and panel.rows.get_child_count() == mini(panel.PAGE_SIZE,E.group_count()),"normal material view bounds the first page of registered resources")
		var shown: Dictionary = {}
		for page_index in range(ceili(E.group_count()/float(panel.PAGE_SIZE))):
			for item: Control in panel.rows.get_children():
				var material_id := int(String(item.name).trim_prefix("Material"))
				_check(not shown.has(material_id) and item.tooltip_text.begins_with(E.name_for_material(material_id)),"every registered material is named once with its full tooltip across native pages")
				shown[material_id] = true
			if not panel.forward.disabled:await _click(panel.forward)
		_check(shown.size() == E.group_count(),"native paging reaches every registered semantic resource")
		while panel.page > 0:await _click(panel.back)
		if panel.rows.has_node("Material33"):
			_check(panel.rows.get_node("Material33/Top/Title").text.contains("testowa lina") and panel.rows.get_node("Material33/Detail").text.contains("zamówione 2"),"visible rows separate physical shortage from ordered output")
		_check(panel.get_global_rect().end.x <= root.size.x and panel.get_global_rect().end.y <= root.size.y,"material view fits the 720p viewport")
		var large := Data.extended()
		for index in range(32-large.resources.size()):
			large.resources.append({"key":"display_%d" % index,"name":"Długi testowy materiał do sprawdzania widoku i braku %d" % index,"legacy_id":50+index,"aliases":[50+index],"stack_group":large.resources.size(),"kind":"raw","collider_size":[0.3,0.2,0.3]})
		_check(E.load_data(large),"larger installed catalogue preserves all existing semantic materials")
		panel.refresh(manager)
		_check(panel.rows.get_child_count() == 20 and not panel.forward.disabled,"material view bounds first page of the registered resources")
		await _click(panel.forward)
		_check(panel.page == 1 and panel.rows.get_child_count() == large.resources.size()-20 and panel.forward.disabled,"real Next button exposes remaining material page")
		var long_names := 0
		for long_row: Control in panel.rows.get_children():
			if long_row.tooltip_text.contains("Długi testowy materiał"):
				long_names += 1
				_check(long_row.get_node("Top/Shortfall").get_global_rect().end.x <= panel.get_global_rect().end.x,"long names retain visible shortfall and complete name in tooltip")
		_check(long_names > 0,"second material page exposes actual long-name fixture rows")
		await _click(panel.back)
		_check(panel.page == 0 and panel.rows.get_child_count() == 20,"real Back button restores material first page")
		_check(E.load_data(Data.extended()),"restoring catalogue removes obsolete display resources")
		panel.refresh(manager)
		await process_frame
		await process_frame
		_check(panel.rows.get_child_count() == mini(panel.PAGE_SIZE,E.group_count()),"catalogue reload refreshes bounded material rows without stale entries")
		while not panel.rows.has_node("Material33") and not panel.forward.disabled:await _click(panel.forward)
		if panel.rows.has_node("Material33"):
			var scroll := panel.rows.get_parent() as ScrollContainer
			scroll.scroll_vertical = 10000
			await process_frame
			await process_frame
			_check(scroll.get_global_rect().intersects(panel.rows.get_node("Material33").get_global_rect()),"scrolling exposes actual extended resource row")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/material-balance.png") == OK,"GPU records material needs and actual resource rows")
	manager.release_task(craft_id,worker.get_instance_id())
	worker.current_task = {}
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: material balance (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
