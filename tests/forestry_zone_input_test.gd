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
	world.spawn_tree(Vector3i(7, 0, 7))
	world.spawn_tree(Vector3i(9, 0, 9))
	Fixture.sync(world)
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.MINE)
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	await process_frame
	var hud := scene.get_node("MainHUD") as MainHUD
	_check(not hud.forestry_zone_toggle.button_pressed, "existing area intents remain default gesture")
	await _click(hud.forestry_zone_toggle)
	_check(hud.forestry_zone_toggle.button_pressed, "actual checkbox enables persistent forest area")
	var start := _point(world, Vector3i(5, 0, 5))
	var finish := _point(world, Vector3i(11, 0, 11))
	_check(not hud.is_pointer_over_ui(start) and not hud.is_pointer_over_ui(finish), "720p area endpoints lie outside HUD")
	await _motion(start, true)
	await _mouse(start, true, MOUSE_BUTTON_LEFT, true)
	await _motion(finish, true)
	await _mouse(finish, false, MOUSE_BUTTON_LEFT, true)
	_check(world.get_task_markers().size() == 1 and world.get_task_manager().tasks.is_empty(), "real Alt rectangle creates only forestry zone, no eager tree intents")
	if world.get_task_markers().is_empty():
		scene.free()
		_finish()
		return
	var marker := world.get_task_markers()[0]
	var card := hud.get_marker_card(marker.get_instance_id())
	_check(marker.task_type == TaskMarker3D.TaskType.FORESTRY and marker.zone_trees().size() == 2, "actual zone includes both live trees")
	_check(card.task_name == "Ścinanie" and card.filter_buttons.is_empty(), "forest card has named crew controls without quarry filters")
	controller.set_mode(PlayerController.Mode.SELECT)
	var worker := world.get_workers()[0] as WorkerAI
	controller.set_selected_workers([worker])
	# Show flag above unit and task panels before exercising the actual raycast.
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5, -2, 8.5)), 40.0, -70.0, 28.0, true)
	await physics_frame
	await process_frame
	var flag_point := root.get_camera_3d().unproject_position(marker.global_position + Vector3(0.3, 0.95, 0))
	_check(not hud.is_pointer_over_ui(flag_point), "real forestry flag picking is outside UI")
	await _motion(flag_point)
	await _mouse(flag_point, true, MOUSE_BUTTON_RIGHT)
	await _mouse(flag_point, false, MOUSE_BUTTON_RIGHT)
	if worker.assigned_marker() != marker: print("Forest pick diagnostic: pointer=%s flag=%s selected=%d mode=%d status=%s" % [str(flag_point), str(marker.global_position), controller.selected_workers.size(), controller.mode, hud._status.text])
	_check(worker.assigned_marker() == marker and card.get_dot_count() == 1, "real PPM assigns selected forester and displays crew dot")
	await _click(card.activity_button)
	_check(not marker.work_enabled, "forest pause button sends simulation command")
	await _click(card.activity_button)
	_check(marker.work_enabled, "forest resume retains assigned forester")
	await _motion(flag_point)
	await _mouse(flag_point, true)
	await _mouse(flag_point, false)
	_check(controller.get_selected_task_marker() == marker and hud._quarry_title.text == "STREFA ŚCINANIA"
		and not hud._sliders[1].editable and hud._allocation_label.text == "Drwale: 1", "actual LPM opens correct forest editor with horizontal dimensions")
	var id: int = world.get_entity_id(marker)
	var manager := root.get_node("SaveManager")
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "actual ZSTD file saves live forestry zone")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	_check(marker.task_type == TaskMarker3D.TaskType.FORESTRY and card.task_name == "Ścinanie" and card.get_dot_count() == 1,
		"loaded forest card restores area and original explicit crew")
	await _click(card.inspect_button)
	_check(controller.get_selected_task_marker() == marker and hud._quarry_title.text == "STREFA ŚCINANIA", "real card editor opens restored zone independently of world occlusion")
	scene.get_node("GameFlowManager").pause_game()
	hud.marker_activity_requested.emit(id, marker.revision, false)
	await process_frame
	_check(marker.work_enabled, "paused game blocks forest edits")
	scene.get_node("GameFlowManager").resume_game()
	root.size = Vector2i(1280, 720)
	var bottom := hud._root.get_node("BottomBar") as Control
	await process_frame
	await process_frame
	_check(root.size == Vector2i(1280, 720), "final forest view uses actual 720p window")
	_check(hud.task_list_panel.get_global_rect().end.y < bottom.get_global_rect().position.y, "forest controls fit above toolbar at 720p")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/forestry-zone.png") == OK, "forest screenshot exported")
	scene.free()
	_finish()
func _finish() -> void:
	print("%s: forestry zones input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
