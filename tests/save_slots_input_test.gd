extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)
func _click(button: BaseButton) -> void:
	await process_frame
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(event)
	await process_frame
	await process_frame
func _slot(row: Node, index: int) -> void:
	row.slot_option.select(index)
	row.slot_option.item_selected.emit(index)
	await process_frame
func _run() -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	await process_frame
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var flow := scene.get_node("GameFlowManager")
	var manager := root.get_node("SaveManager")
	flow.pause_game()
	await process_frame
	var row: Node = flow.save_options
	var content := flow.get_node("PauseMenu/Center/Card/Content")
	_check(paused and row.can_process(), "slot controls stay interactive in pause")
	await _slot(row, 2)
	_check(manager.active_slot == 2 and not content.get_node("Save").disabled and content.get_node("Load").disabled,
		"empty manual slot enables Save and disables Load")
	world.get_workers()[0].health = 61
	await _click(content.get_node("Save"))
	_check(manager.has_save() and not content.get_node("Load").disabled, "real Save click creates selected slot")
	world.get_workers()[0].health = 29
	await _click(content.get_node("Load"))
	_check(world.get_workers()[0].health == 61 and paused, "real Load restores selected slot and retains pause")
	await _slot(row, 3)
	_check(content.get_node("Load").disabled, "empty third slot cannot load second slot")
	await _slot(row, 0)
	_check(content.get_node("Save").disabled, "autosave cannot be manually overwritten from pause")
	await _click(row.autosave_toggle)
	_check(not manager.autosave_enabled, "real checkbox click disables autosave")
	await _click(row.autosave_toggle)
	_check(manager.autosave_enabled, "real checkbox click re-enables autosave")
	var viewport := Rect2(Vector2.ZERO, Vector2(root.size))
	_check(viewport.encloses(content.get_global_rect()), "all pause actions fit 1280 by 720")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/save-slots.png") == OK, "pause screenshot exported")
	paused = false
	current_scene = null
	scene.free()
	await change_scene_to_file("res://scenes/main_menu.tscn")
	await process_frame
	await process_frame
	var menu := current_scene
	_check(menu.save_options.slot_option.selected == 0, "title reads persisted slot selection")
	await _slot(menu.save_options, 2)
	_check(not menu.get_node("Center/Card/Content/Load").disabled, "title enables Load for saved second slot")
	await _slot(menu.save_options, 3)
	_check(menu.get_node("Center/Card/Content/Load").disabled, "title disables Load for empty third slot")
	var card:ScrollContainer = menu.get_node("Center/Card")
	var title_load:Button = menu.get_node("Center/Card/Content/Load")
	title_load.grab_focus()
	for frame in range(4):await process_frame
	viewport = root.get_visible_rect()
	_check(viewport.encloses(card.get_global_rect()), "bounded title card fits actual viewport view="+str(viewport)+" card="+str(card.get_global_rect()))
	var metrics := FileAccess.open("res://output/save-title-viewport.json",FileAccess.WRITE)
	metrics.store_string(JSON.stringify({"visible_rect":str(viewport),"card":str(card.get_global_rect()),"root_size":str(root.size),"load":str(title_load.get_global_rect())}))
	metrics.close()
	_check(card.get_global_rect().encloses(title_load.get_global_rect()) and viewport.encloses(title_load.get_global_rect()), "keyboard focus reveals title Load inside actual scroll clip")
	print("%s: save slots input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
