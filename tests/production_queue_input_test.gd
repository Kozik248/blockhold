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
func _click(button: Button) -> void:
	await process_frame
	await process_frame
	var point := button.get_global_rect().get_center()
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
	world._register_block(Vector3i(9, 1, 8), C.BlockType.FORGE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var manager := world.get_node("TaskManager") as TaskManager
	manager.add_craft_batches(Vector3i(9, 1, 8), 20)
	manager.add_craft_batches(Vector3i(9, 1, 8), 5)
	var first_id: int = manager.tasks[0].intent_id
	var hud := scene.get_node("MainHUD") as MainHUD
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.CRAFT)
	var panel := hud.production_queue_panel
	await process_frame
	await process_frame
	_check(not panel.visible, "production mode keeps queue collapsed until requested")
	await _click(hud.production_queue_button)
	_check(panel.visible and panel.rows.get_child_count() == 20 and panel.summary.text.contains("25 partii"),
		"real queue button opens bounded first page of 25 actual batches")
	_check(hud.is_pointer_over_ui(panel.get_global_rect().get_center()), "queue area cannot issue world clicks")
	var first_row := panel.rows.get_child(0) as HBoxContainer
	var rig := scene.get_node("CameraBase") as RTSCameraController
	rig.controls_enabled = true
	var before_view := rig._target_position
	var locate := first_row.get_node("Title/Locate") as Button
	await _click(locate)
	var point := world.to_global(Vector3(9.5, 1.5, 8.5))
	_check(is_equal_approx(rig._target_position.x, point.x) and is_equal_approx(rig._target_position.z, point.z)
		and is_equal_approx(rig._target_position.y, before_view.y), "manual batch centers its station without changing camera height")
	_check(not panel.visible and manager.tasks.size() == 25 and manager.find_intent(first_id).intent_active,
		"locating a batch issues no craft or edit command")
	rig.controls_enabled = false
	await _click(hud.production_queue_button)
	_check(panel.visible and panel.page == 0, "queue reopens on the same page after locating")
	await _click(first_row.get_node("Pause") as Button)
	_check(not manager.find_intent(first_id).intent_active and (first_row.get_node("Pause") as Button).text == "Wznów",
		"real pause button edits targeted intent through physics command")
	await _click(first_row.get_node("Pause") as Button)
	_check(manager.find_intent(first_id).intent_active, "real Resume button reactivates same stable intent")
	await _click(first_row.get_node("Cancel") as Button)
	_check(manager.find_intent(first_id).is_empty() and manager.tasks.size() == 24,
		"real Delete removes exactly one selected batch")
	await _click(panel.forward)
	_check(panel.page == 1 and panel.rows.get_child_count() == 4 and panel.forward.disabled,
		"pagination exposes remaining orders without constructing all rows")
	await _click(panel.back)
	_check(panel.page == 0 and panel.rows.get_child_count() == 20, "Back restores first queue page")
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	var before := manager.tasks.size()
	hud.intent_edit_requested.emit(int(manager.tasks[0].intent_id), false, true)
	_check(controller._clicks.is_empty() and manager.tasks.size() == before, "pause menu rejects deferred queue edits")
	flow.resume_game()
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.refresh(manager)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/production-queue.png") == OK,
		"GPU renders queue pagination and production toolbar")
	await _click(hud.production_queue_button)
	_check(not panel.visible and manager.tasks.size() == 24, "closing queue does not delete pending work")
	scene.free()
	paused = false
	await process_frame
	print("%s: production queue input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
