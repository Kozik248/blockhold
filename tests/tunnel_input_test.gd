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
func _motion(point: Vector2, alt: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.alt_pressed = alt
	root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _mouse(point: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT, alt: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.alt_pressed = alt
	event.pressed = pressed
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _click(control: Control, offset: Vector2 = Vector2.ZERO) -> void:
	await process_frame
	var point := control.get_global_rect().get_center() + offset
	await _motion(point)
	await _mouse(point, true)
	await _mouse(point, false)
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	for y in range(1, 5):
		for z in range(6, 9):
			for x in range(7, 13): Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.STONE)
	Fixture.sync(world)
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.MINE)
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5, 1.5, 7.5)), -90.0, -45.0, 22.0, true)
	await process_frame
	await process_frame
	var hud := scene.get_node("MainHUD") as MainHUD
	await _click(hud.forestry_zone_toggle)
	await _click(hud.area_task_option)
	for key: Key in [KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_ENTER]:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = pressed
			Input.parse_input_event(event)
			await process_frame
	_check(hud.area_task_option.selected == 2 and hud.area_height_spin.visible, "actual popup selects tunnel and reveals height control")
	await _click(hud.area_height_spin, Vector2(hud.area_height_spin.size.x / 2.0 - 7.0, -hud.area_height_spin.size.y / 4.0))
	_check(hud.area_height_spin.value == 3, "real height arrow requests three-block corridor")
	hud.area_height_spin.get_line_edit().release_focus()
	var camera := root.get_camera_3d()
	var start := camera.unproject_position(world.to_global(Vector3(6.99, 1.3, 7.5)))
	var finish := camera.unproject_position(world.to_global(Vector3(10.5, 5.01, 7.5)))
	_check(not hud.is_pointer_over_ui(start) and not hud.is_pointer_over_ui(finish), "wall entry and roof endpoint are available outside actual HUD")
	await _motion(start, true)
	await _mouse(start, true, MOUSE_BUTTON_LEFT, true)
	await _motion(finish, true)
	await _mouse(finish, false, MOUSE_BUTTON_LEFT, true)
	_check(world.get_task_markers().size() == 1, "actual Alt gesture creates tunnel from low wall entry to farther roof endpoint")
	if world.get_task_markers().is_empty():
		print("Tunnel input diagnostic: start=%s finish=%s status=%s" % [str(start), str(finish), hud._status.text])
		scene.free()
		_finish()
		return
	var marker := world.get_task_markers()[0]
	_check(marker.task_type == TaskMarker3D.TaskType.TUNNEL and marker.anchor == Vector3i(7, 3, 7) and marker.volume == Vector3i(4, 3, 1) and marker.tunnel_floor() == 0,
		"actual gesture keeps height independent of endpoint elevation")
	var card := hud.get_marker_card(marker.get_instance_id())
	_check(card.task_name == "Tunel" and card.filter_buttons.size() == 4 and card.inspect_button != null, "tunnel card provides excavation filters, pause, cap and editor")
	controller.set_mode(PlayerController.Mode.SELECT)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(3, 0, 7))
	controller.set_selected_workers([worker])
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5, -3, 7.5)), -90.0, -50.0, 26.0, true)
	await process_frame
	await physics_frame
	var flag_point := camera.unproject_position(marker.global_position + Vector3(0.3, 0.95, 0))
	if hud.is_pointer_over_ui(flag_point):
		scene.get_node("CameraBase").set_process(false)
		var right := camera.global_basis.x
		camera.global_position += right
		var dx := camera.unproject_position(marker.global_position + Vector3(0.3,0.95,0)).x - flag_point.x
		if absf(dx) > 0.001:
			camera.global_position += right * ((hud.unit_orders_panel.get_global_rect().end.x + 40.0 - flag_point.x) / dx - 1.0)
		flag_point = camera.unproject_position(marker.global_position + Vector3(0.3,0.95,0))
	_check(not hud.is_pointer_over_ui(flag_point), "entrance flag picking is outside selected-unit panel")
	await _motion(flag_point)
	await _mouse(flag_point, true, MOUSE_BUTTON_RIGHT)
	await _mouse(flag_point, false, MOUSE_BUTTON_RIGHT)
	_check(worker.assigned_marker() == marker and card.get_dot_count() == 1, "actual PPM assigns selected miner to entrance flag")
	await _click(card.activity_button)
	_check(not marker.work_enabled, "real tunnel pause retains assigned crew")
	await _click(card.inspect_button)
	_check(controller.get_selected_task_marker() == marker and hud._quarry_title.text == "TUNEL"
		and hud._sliders[1].editable and hud._sliders[1].min_value == 2 and hud._quarry_depth_label.text == "Wysokość",
		"actual editor exposes tunnel height with two-layer minimum")
	var id: int = world.get_entity_id(marker)
	var manager := root.get_node("SaveManager")
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "tunnel definition survives actual ZSTD file")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	_check(marker.task_type == TaskMarker3D.TaskType.TUNNEL and marker.volume.y == 3 and not marker.work_enabled and card.get_dot_count() == 1,
		"loaded tunnel preserves height, pause and original explicit crew")
	await _click(card.inspect_button)
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	var bottom := hud._root.get_node("BottomBar") as Control
	_check(root.size == Vector2i(1280, 720) and hud.task_list_panel.get_global_rect().end.y < bottom.get_global_rect().position.y, "tunnel editor and card fit actual 720p layout")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/tunnel-editor.png") == OK, "tunnel editor screenshot exported")
	scene.free()
	_finish()
func _finish() -> void:
	print("%s: tunnel input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
