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
func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.alt_pressed = true
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame
	await physics_frame
	await process_frame
func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.alt_pressed = true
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
	world.spawn_tree(Vector3i(7, 0, 7))
	world.spawn_tree(Vector3i(9, 0, 9))
	world.spawn_tree(Vector3i(13, 0, 13))
	Fixture.sync(world)
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.MINE)
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	var hud := scene.get_node("MainHUD") as MainHUD
	var start := _point(world, Vector3i(5, 0, 5))
	var finish := _point(world, Vector3i(11, 0, 11))
	_check(not hud.is_pointer_over_ui(start) and not hud.is_pointer_over_ui(finish), "area endpoints are accessible real ground")
	await _motion(start)
	await _mouse(start, true)
	_check(controller._chop_area_dragging and world.get_task_manager().tasks.is_empty(), "real Alt press begins area without prematurely chopping or creating mining flag")
	await _motion(finish)
	_check(controller._selection_box.visible, "real drag displays read-only rectangle preview")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/chop-area.png") == OK, "GPU renders forestry area gesture")
	await _mouse(finish, false)
	_check(world.get_task_manager().tasks.size() == 2 and world.get_task_markers().is_empty() and not controller._selection_box.visible,
		"real release schedules two tree intents and avoids accidental mine marker")
	await _mouse(hud.forestry_queue_button.get_global_rect().get_center(), true)
	await _mouse(hud.forestry_queue_button.get_global_rect().get_center(), false)
	var panel := hud.production_queue_panel
	_check(panel.visible and panel.harvest_view and panel.rows.get_child_count() == 2, "real forestry queue button lists actual area-created tree intents")
	var row := panel.rows.get_child(0) as HBoxContainer
	var first_intent: int = world.get_task_manager().tasks[0].intent_id
	var priority := row.get_node("Priority") as SpinBox
	var arrow := Vector2(priority.get_global_rect().end.x - 8, priority.get_global_rect().position.y + 7)
	await _mouse(arrow, true)
	await _mouse(arrow, false)
	_check(world.get_task_manager().find_intent(first_intent).intent_priority == 1, "real priority arrow updates stable tree intent through simulation command")
	await _mouse((row.get_node("Pause") as Button).get_global_rect().get_center(), true)
	await _mouse((row.get_node("Pause") as Button).get_global_rect().get_center(), false)
	_check(not world.get_task_manager().find_intent(first_intent).intent_active, "real tree queue Pause targets original stable intent")
	await _mouse((row.get_node("Pause") as Button).get_global_rect().get_center(), true)
	await _mouse((row.get_node("Pause") as Button).get_global_rect().get_center(), false)
	_check(world.get_task_manager().find_intent(first_intent).intent_active, "real tree queue Resume retains original target")
	await _mouse((row.get_node("Cancel") as Button).get_global_rect().get_center(), true)
	await _mouse((row.get_node("Cancel") as Button).get_global_rect().get_center(), false)
	_check(world.get_task_manager().find_intent(first_intent).is_empty() and panel.rows.get_child_count() == 1, "real tree queue Delete removes exactly one uncompleted harvest")
	await _mouse(hud.forestry_queue_button.get_global_rect().get_center(), true)
	await _mouse(hud.forestry_queue_button.get_global_rect().get_center(), false)
	var before: int = world.get_task_manager().tasks.size()
	await _mouse(start, true)
	await _motion(hud._tool_buttons[MainHUD.SELECT].get_global_rect().get_center())
	await _mouse(hud._tool_buttons[MainHUD.SELECT].get_global_rect().get_center(), false)
	_check(world.get_task_manager().tasks.size() == before and not controller._chop_area_down,
		"release over HUD cancels area without issuing terrain action")
	controller.set_mode(PlayerController.Mode.MINE)
	await _mouse(start, true)
	controller._clear_pending_input()
	await _mouse(finish, false)
	_check(world.get_task_manager().tasks.size() == before and not controller._chop_area_dragging,
		"focus/input cancellation prevents stale release from publishing area")
	scene.free()
	print("%s: chop area input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
