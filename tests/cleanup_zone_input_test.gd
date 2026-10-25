extends SceneTree
const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _point(world: VoxelWorldManager, cell: Vector3i) -> Vector2:
	return root.get_camera_3d().unproject_position(world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5)))
func _motion(point: Vector2, alt: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.alt_pressed = alt
	root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _mouse(point: Vector2, pressed: bool, alt: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.alt_pressed = alt
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _click(control: Control) -> void:
	await process_frame
	var point := control.get_global_rect().get_center()
	await _motion(point)
	await _mouse(point, true)
	await _mouse(point, false)
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.MINE)
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	await process_frame
	var hud := scene.get_node("MainHUD") as MainHUD
	await _click(hud.forestry_zone_toggle)
	_check(hud.area_task_option.visible, "real zone toggle reveals work-type selector")
	await _click(hud.area_task_option)
	var popup := hud.area_task_option.get_popup()
	_check(popup.visible, "actual selector click opens available zone kinds")
	for key: Key in [KEY_DOWN, KEY_DOWN, KEY_ENTER]:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			Input.parse_input_event(event)
			await process_frame
	_check(hud.area_task_option.selected == 1, "keyboard selects loose resources in real popup")
	if hud.area_task_option.selected != 1:
		print("Popup diagnostic: visible=%s focused=%d selected=%d" % [str(popup.visible), popup.get_focused_item(), hud.area_task_option.selected])
		scene.free()
		_finish()
		return
	var start := _point(world, Vector3i(5, 0, 5))
	var finish := _point(world, Vector3i(11, 0, 11))
	_check(not hud.is_pointer_over_ui(start) and not hud.is_pointer_over_ui(finish), "cleanup endpoints lie outside 720p HUD")
	await _motion(start, true)
	await _mouse(start, true, true)
	await _motion(finish, true)
	await _mouse(finish, false, true)
	_check(world.get_task_markers().size() == 1, "actual Alt rectangle creates cleanup area")
	if world.get_task_markers().is_empty():
		scene.free()
		_finish()
		return
	var marker := world.get_task_markers()[0]
	var card := hud.get_marker_card(marker.get_instance_id())
	_check(marker.task_type == TaskMarker3D.TaskType.CLEANUP and card.task_name == "Zbieranie" and card.filter_buttons.size() == C.Economy.group_count(),
		"cleanup card exposes all registered resource types")
	await _click(card.filter_buttons[4])
	_check(marker.material_filter == (C.Economy.all_group_mask() & ~(1 << 4)), "actual sword checkbox changes expanded resource mask")
	await _click(card.filter_buttons[2])
	_check(marker.material_filter == (C.Economy.all_group_mask() & ~(1 << 4) & ~(1 << 2)), "actual log checkbox retains other filter choices")
	await _click(card.activity_button)
	_check(not marker.work_enabled, "actual cleanup pause changes zone activity")
	await _click(card.inspect_button)
	_check(controller.get_selected_task_marker() == marker and hud._quarry_title.text == "STREFA ZBIERANIA"
		and not hud._sliders[1].editable, "real editor opens horizontal collection zone")
	var id: int = world.get_entity_id(marker)
	var manager := root.get_node("SaveManager")
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "cleanup survives actual compressed file round trip")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	_check(marker.material_filter == (C.Economy.all_group_mask() & ~(1 << 4) & ~(1 << 2)) and not marker.work_enabled and not card.filter_buttons[4].button_pressed,
		"loaded resource controls match saved mask and pause")
	await _click(card.activity_button)
	_check(marker.work_enabled, "loaded cleanup resumes through real button")
	await _click(card.inspect_button)
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	_check(root.size == Vector2i(1280, 720), "final cleanup view uses actual 720p window")
	var bottom := hud._root.get_node("BottomBar") as Control
	_check(hud.task_list_panel.get_global_rect().end.y < bottom.get_global_rect().position.y, "resource filter row fits above toolbar")
	for button: CheckBox in card.filter_buttons:
		_check(card.get_global_rect().encloses(button.get_global_rect()), "resource checkbox is inside visible card")
	for kind: int in [MainHUD.SELECT, MainHUD.MINE, MainHUD.QUARRY, MainHUD.CRAFT, MainHUD.SUMMON]:
		var button := hud._tool_buttons[kind]
		_check(button.visible and bottom.get_global_rect().encloses(button.get_global_rect()), "each original tool remains visible and inside toolbar")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/cleanup-zone.png") == OK, "cleanup screenshot exported")
	scene.free()
	_finish()
func _finish() -> void:
	print("%s: cleanup zones input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
