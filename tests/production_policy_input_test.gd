extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const STATION := Vector3i(8, 1, 5)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _click(point: Vector2) -> void:
	await process_frame
	await process_frame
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
func _select_production_mode(hud: MainHUD, mode: int) -> void:
	hud.production_mode_option.select(mode)
	hud.production_mode_option.item_selected.emit(mode)

func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	world._register_block(STATION, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var manager := world.get_node("TaskManager") as TaskManager
	var hud := scene.get_node("MainHUD") as MainHUD
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.CRAFT)
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	await process_frame
	hud.production_mode_option.select(2)
	hud.production_mode_option.item_selected.emit(2)
	hud.craft_batch_spin.value = 47
	_select_production_mode(hud, 1)
	_check(not hud.craft_batch_spin.visible, "continuous mode hides the quantity field")
	_select_production_mode(hud, 0)
	_check(hud.craft_batch_spin.value == 1, "stock target does not overwrite batch count")
	hud.craft_batch_spin.value = 3
	_select_production_mode(hud, 3)
	_select_production_mode(hud, 2)
	_check(hud.craft_batch_spin.value == 47, "returning to target mode restores the entered stock target")
	_select_production_mode(hud, 0)
	_check(hud.craft_batch_spin.value == 3, "returning to batch mode restores the entered count")
	_select_production_mode(hud, 2)
	_check(hud.production_mode == 2 and hud.craft_batch_spin.max_value == 100, "target mode exposes bounded target stock")
	var screen := root.get_camera_3d().unproject_position(world.to_global(Vector3(STATION) + Vector3(0.5, 0.5, 0.5)))
	_check(not hud.is_pointer_over_ui(screen), "target setup leaves physical station click accessible")
	await _click(screen)
	_check(manager.production_policies.has(STATION) and manager.production_policies[STATION].limit == 47
		and manager.production_policies[STATION].active, "real station click installs desired-stock policy")
	await _click(hud.production_queue_button.get_global_rect().get_center())
	var panel := hud.production_queue_panel
	panel.view_option.select(1)
	panel.view_option.item_selected.emit(1)
	await process_frame
	await process_frame
	_check(panel.policy_view and panel.rows.get_child_count() == 1, "automation view lists actual policy rather than derived manual intent")
	var row := panel.rows.get_child(0) as HBoxContainer
	var display := row.get_node("Title") as Label
	var legend := panel.stock_legend as Label
	_check(legend.is_visible_in_tree() and legend.text == "Zapas + zamówione"
		and legend.get_theme_font("font").get_string_size(legend.text, HORIZONTAL_ALIGNMENT_LEFT, -1, legend.get_theme_font_size("font_size")).x <= legend.size.x,
		"stock legend is fully visible beside paging controls")
	_check(display.text.contains("cel 47") and display.text.contains(" + ") and row.tooltip_text.contains("Zamówione:"),
		"automation shows the target and distinguishes stock from orders")
	_check(display.get_visible_line_count() > 0 and display.get_theme_font("font").get_string_size(display.text, HORIZONTAL_ALIGNMENT_LEFT, -1, display.get_theme_font_size("font_size")).x <= display.size.x,
		"the carpenter target and stock fit the visible automation row")
	await _click((row.get_node("Pause") as Button).get_global_rect().get_center())
	_check(not manager.production_policies[STATION].active and (row.get_node("Pause") as Button).text == "Wznów", "real policy Pause disables automatic demand")
	await _click((row.get_node("Pause") as Button).get_global_rect().get_center())
	_check(manager.production_policies[STATION].active, "real policy Resume preserves target")
	var rig := scene.get_node("CameraBase") as RTSCameraController
	rig.controls_enabled = true
	var locate := display.get_node("Locate") as Button
	_check(locate.text.contains("8, 1, 5") and display.get_global_rect().encloses(locate.get_global_rect())
		and locate.position.y >= display.get_line_height(),
		"position is visible below the target without using the action columns")
	await _click(locate.get_global_rect().get_center())
	var destination := world.to_global(Vector3(STATION) + Vector3.ONE * 0.5)
	_check(is_equal_approx(rig._target_position.x, destination.x) and is_equal_approx(rig._target_position.z, destination.z),
		"native policy location click finds the correct workstation")
	_check(manager.production_policies.size() == 1 and manager.production_policies[STATION].limit == 47,
		"location click cannot place a second order behind the panel")
	rig.controls_enabled = false
	_check(not panel.visible, "locating closes the queue to uncover the workshop")
	await _click(hud.production_queue_button.get_global_rect().get_center())
	_check(panel.visible and panel.policy_view, "reopening the queue retains the policy tab")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/production-policy.png") == OK, "GPU renders policy mode/target and automation row")
	await _click((row.get_node("Cancel") as Button).get_global_rect().get_center())
	_check(not legend.visible, "deleting the last policy clears the legend")
	_check(manager.production_policies.is_empty() and panel.rows.get_child_count() == 0, "real Delete disables policy without deleting unrelated manual orders")
	scene.free()
	await process_frame
	print("%s: production policy input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
