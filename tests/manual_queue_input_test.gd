extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _click(control: Control, offset: Vector2 = Vector2.ZERO) -> void:
	await process_frame
	var point := root.get_final_transform() * (control.get_global_rect().get_center() + offset)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await physics_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	world._register_block(Vector3i(9, 1, 8), C.BlockType.FORGE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var manager := world.get_task_manager()
	manager.add_mine_task(Vector3i(6, 0, 6))
	manager.add_summon_task(world.get_home_crystal())
	manager.add_deconstruct_task(Vector3i(9, 1, 8))
	manager.add_craft_batches(Vector3i(9, 1, 8), 1)
	var mine_id: int = manager.tasks[0].intent_id
	var summon_id: int = manager.tasks[1].intent_id
	var demolition_id: int = manager.tasks[2].intent_id
	var hud := scene.get_node("MainHUD") as MainHUD
	controller.set_mode(PlayerController.Mode.SUMMON)
	await process_frame
	await _click(hud.forestry_queue_button)
	var panel := hud.production_queue_panel
	_check(panel.visible and panel.other_view and panel.rows.get_child_count() == 3, "summon tool opens exactly three other manual intents")
	var row: HBoxContainer = panel._row_nodes[mine_id]
	_check(row.get_node("Title").text.contains("Kopanie") and panel._row_nodes[summon_id].get_node("Title").text.contains("Przywołanie")
		and panel._row_nodes[demolition_id].get_node("Title").text.contains("Rozbiórka"), "each manual kind has actual coordinates and a distinct label")
	await _click(row.get_node("Pause"))
	_check(not manager.find_intent(mine_id).intent_active, "real Pause button suspends manual mining")
	await _click(row.get_node("Pause"))
	_check(manager.find_intent(mine_id).intent_active, "real Resume restores manual mining")
	var spin := row.get_node("Priority") as SpinBox
	await _click(spin, Vector2(spin.size.x / 2.0 - 7.0, -spin.size.y / 4.0))
	_check(manager.find_intent(mine_id).intent_priority == 1, "real priority arrow changes mining priority")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and manager.find_intent(mine_id).intent_priority == 1, "manual queue edits survive actual checkpoint")
	controller.set_mode(PlayerController.Mode.SUMMON)
	panel.refresh(manager)
	await _click(panel._row_nodes[summon_id].get_node("Cancel"))
	_check(manager.find_intent(summon_id).is_empty() and panel.rows.get_child_count() == 2, "real Delete removes only selected summon order")
	controller.set_mode(PlayerController.Mode.DECONSTRUCT)
	_check(panel.visible and panel.other_view, "demolition tool retains access to other manual queue")
	controller.set_mode(PlayerController.Mode.MINE)
	panel.view_option.select(3)
	panel.view_option.item_selected.emit(3)
	_check(panel.visible and panel.rows.get_child_count() == 2, "mining tool can select other orders without mixing in craft batches")
	var before := manager.tasks.duplicate(true)
	var next_id: int = world._entity_registry.next_id
	for index in range(20): panel.refresh(manager)
	_check(manager.tasks == before and world._entity_registry.next_id == next_id, "visible manual queue does not plan work or allocate new identities")
	var craft_id: int = manager.tasks.back().intent_id
	panel.view_option.select(0)
	panel.view_option.item_selected.emit(0)
	_check(panel.rows.get_child_count() == 1 and panel._row_nodes.has(craft_id), "switch to craft excludes mining and demolition rows")
	panel.view_option.select(3)
	panel.view_option.item_selected.emit(3)
	for x in range(1, 17): manager.add_mine_task(Vector3i(x, 0, 15))
	for x in range(1, 8): manager.add_mine_task(Vector3i(x, 0, 16))
	panel.refresh(manager)
	_check(panel.rows.get_child_count() == 20 and not panel.forward.disabled, "manual queue renders at most twenty pending rows")
	await _click(panel.forward)
	_check(panel.page == 1 and panel.rows.get_child_count() == 5 and panel.forward.disabled, "real next-page button shows remaining five manual orders")
	await _click(panel.back)
	_check(panel.page == 0 and panel._row_nodes.has(mine_id), "real previous-page button returns original stable intent")
	var late_id: int = manager.tasks.back().intent_id
	manager.set_intent_priority(late_id, 2)
	panel.refresh(manager)
	_check(panel.rows.get_child(0) == panel._row_nodes[late_id] and manager.tasks.back().intent_id == late_id,
		"higher priority appears first without reordering live scheduler task list")
	scene.get_node("GameFlowManager").pause_game()
	hud.intent_priority_requested.emit(mine_id, 10)
	await process_frame
	_check(manager.find_intent(mine_id).intent_priority == 1, "paused controller rejects late manual priority input")
	scene.get_node("GameFlowManager").resume_game()
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	_check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(panel.get_global_rect()), "manual queue fits 720p")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/manual-queue.png") == OK, "manual queue screenshot exported")
	scene.free()
	print("%s: manual queue input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
