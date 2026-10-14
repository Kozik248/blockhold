extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _click(control: Control) -> void:
	await process_frame
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	scene.get_node("PlayerController").set_physics_process(true)
	await process_frame
	await process_frame
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	var hud := scene.get_node("MainHUD") as MainHUD
	var card := hud.get_marker_card(marker.get_instance_id())
	_check(card.filter_buttons.size() == 4, "quarry has four material controls")
	await _click(card.filter_buttons[0])
	_check(marker.material_filter == 14 and not card.filter_buttons[0].button_pressed, "real dirt checkbox applies via physics command")
	await _click(card.filter_buttons[1])
	_check(marker.material_filter == 12, "second checkbox retains first selection")
	var id: int = world.get_entity_id(marker)
	var manager := root.get_node("SaveManager")
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "real ZSTD file retains material filter")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	_check(marker.material_filter == 12 and not card.filter_buttons[0].button_pressed and card.filter_buttons[2].button_pressed, "restored controls match saved filter")
	scene.get_node("GameFlowManager").pause_game()
	hud.marker_filter_requested.emit(id, marker.revision, 15)
	await process_frame
	_check(marker.material_filter == 12, "game pause rejects late UI edit")
	scene.get_node("GameFlowManager").resume_game()
	hud.marker_filter_requested.emit(id, marker.revision, 15)
	scene.get_node("GameFlowManager").pause_game()
	scene.get_node("GameFlowManager").resume_game()
	hud.refresh_general_cards()
	_check(marker.material_filter == 12 and not card.filter_buttons[0].button_pressed, "cancelled UI command refreshes actual state")
	await _click(card.filter_buttons[0])
	_check(marker.material_filter == 13, "720p checkbox remains clickable after load and resume")
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	_check(root.size == Vector2i(1280, 720), "final quarry-filter view uses actual 720p window")
	var bottom := hud._root.get_node("BottomBar") as Control
	_check(hud.task_list_panel.get_global_rect().end.y < bottom.get_global_rect().position.y, "filter row stays above tool bar")
	for button: CheckBox in card.filter_buttons:
		_check(card.get_global_rect().encloses(button.get_global_rect()), "material checkbox fits inside card")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/marker-filter.png") == OK, "material-filter screenshot exported")
	scene.free()
	print("%s: marker filters input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
