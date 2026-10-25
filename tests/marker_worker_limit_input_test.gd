extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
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
	var point := control.get_global_rect().get_center() + offset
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
	# Fast press/release before any physics tick must retain SpinBox commands.
	await process_frame
	await physics_frame
	await process_frame
func _arrow(spin: SpinBox, up: bool) -> void:
	await _click(spin, Vector2(spin.size.x / 2.0 - 7.0, (-1.0 if up else 1.0) * spin.size.y / 4.0))
func _right_click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
		root.push_input(event, true)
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
	await process_frame
	await process_frame
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	var hud := scene.get_node("MainHUD") as MainHUD
	var card := hud.get_marker_card(marker.get_instance_id())
	var spin := card.worker_limit_spin
	_check(spin != null and spin.value == 0 and spin.tooltip_text.contains("bez limitu"), "card explains default unlimited crew")
	await _arrow(spin, true)
	_check(marker.worker_limit == 1 and spin.value == 1, "actual up-arrow sets one-worker limit through physics command")
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	var actors: Array[int] = [world.get_entity_id(first), world.get_entity_id(second)]
	spin.get_line_edit().release_focus()
	var selection: Array[WorkerAI] = [first, second]
	controller.set_selected_workers(selection)
	# Keep the actual flag above the selected-unit panel in this small fixture.
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(9.5, -5, 9.5)), 40.0, -35.0, 28.0, true)
	await physics_frame
	await process_frame
	var camera := scene.get_viewport().get_camera_3d()
	var point := camera.unproject_position(marker.global_position + Vector3(0.3, 0.95, 0))
	_check(not hud.is_pointer_over_ui(point), "flag pointer is outside UI")
	await _right_click(point)
	_check(marker.get_assigned_worker_count() == 0 and first.assigned_marker() == null and second.assigned_marker() == null,
		"actual PPM rejects whole oversized two-worker selection")
	_check(hud._status.text.contains("Limit ekipy"), "HUD explains capacity rejection")
	if not hud._status.text.contains("Limit ekipy"): print("Flag context diagnostic: status=%s point=%s selected=%d mode=%d" % [hud._status.text, str(point), controller.selected_workers.size(), controller.mode])
	await _arrow(spin, true)
	_check(marker.worker_limit == 2, "real second arrow increases available slots")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER, actors, Vector3i.ZERO, world.get_entity_id(marker), marker.revision)).accepted == 2
		and card.get_dot_count() == 2, "two assigned workers appear as actual crew dots")
	await _arrow(spin, false)
	_check(marker.worker_limit == 1 and card.get_dot_count() == 2 and first.assigned_marker() == marker and second.assigned_marker() == marker,
		"actual down-arrow retains above-limit live crew")
	var manager := root.get_node("SaveManager")
	var id: int = world.get_entity_id(marker)
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "limit survives real compressed-file round trip")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	_check(marker.worker_limit == 1 and card.worker_limit_spin.value == 1 and card.get_dot_count() == 2, "restored card displays lowered cap and original two-member crew")
	scene.get_node("GameFlowManager").pause_game()
	hud.marker_worker_limit_requested.emit(id, marker.revision, 0)
	await process_frame
	_check(marker.worker_limit == 1, "global pause blocks late limit edit")
	scene.get_node("GameFlowManager").resume_game()
	card.worker_limit_spin.value = 0
	scene.get_node("GameFlowManager").pause_game()
	scene.get_node("GameFlowManager").resume_game()
	hud.refresh_general_cards()
	_check(marker.worker_limit == 1 and card.worker_limit_spin.value == 1, "cancelled pending editor command refreshes back to actual cap after resume")
	await physics_frame
	await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	await _arrow(card.worker_limit_spin, false)
	await physics_frame
	await process_frame
	_check(marker.worker_limit == 0, "actual 720p arrow restores unlimited setting")
	card.worker_limit_spin.get_line_edit().release_focus()
	var bottom := hud._root.get_node("BottomBar") as Control
	_check(hud.task_list_panel.get_global_rect().end.y < bottom.get_global_rect().position.y, "limit control preserves gap above tool bar")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/marker-worker-limit.png") == OK, "limit card screenshot exported")
	scene.free()
	print("%s: marker worker limit input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
