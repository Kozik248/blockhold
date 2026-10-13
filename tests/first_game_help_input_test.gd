extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/block_catalog.gd")
const Order = preload("res://scripts/unit_order.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _click(button: Button) -> void:
	# Step text can change the panel height; let Container finish layout first.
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
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var hud := scene.get_node("MainHUD") as MainHUD
	var worker := world.get_workers()[0] as WorkerAI
	controller.set_selected_workers([worker])
	world.game_session.start(0, 17)
	hud.refresh_general_cards()
	var panel := hud.first_game_panel
	await process_frame
	await process_frame
	_check(panel.content.visible, "new session opens first game instructions")
	_check(hud.is_pointer_over_ui(panel.instruction.get_global_rect().get_center()), "instruction area blocks world interaction")
	var task_count: int = world.get_node("TaskManager").tasks.size()
	await _click(panel.next)
	panel.refresh(world)
	_check(panel.step == 1 and panel.instruction.text.contains("magazyn"), "real Next button opens warehouse guidance")
	await _click(panel.previous)
	panel.refresh(world)
	_check(panel.step == 0, "real Back button restores resource guidance")
	await _click(panel.toggle)
	_check(not panel.content.visible, "real toggle collapses instructions")
	panel.refresh(world)
	_check(not panel.content.visible, "polling does not reopen dismissed instructions")
	await _click(panel.toggle)
	_check(panel.content.visible, "real toggle reopens instructions")
	_check(world.get_node("TaskManager").tasks.size() == task_count, "guide clicks create no world tasks")
	worker.command_stop()
	hud.refresh_general_cards()
	_check(hud.unit_orders_panel.explanation.text.contains("Stop"), "selected stopped worker shows recovery hint")
	_check(not panel.get_global_rect().intersects(hud.unit_orders_panel.get_global_rect()), "guide and selection explanations do not overlap")
	_check(not panel.get_global_rect().intersects(scene.get_node("HUD/Panel").get_global_rect()), "guide does not obscure island status panel")
	_check(not hud.unit_orders_panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()), "selection explanation leaves task cards accessible")
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/first-game-help.png") == OK, "guide and explanation render together")
	root.size = Vector2i(1280, 720)
	# Legacy/completed fixtures do not earn tutorial work; layout must fit both states.
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(8, 1, 8), C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	world._register_block(Vector3i(10, 1, 8), C.BlockType.FORGE, 0, C.BlockType.STONE)
	worker.role = WorkerAI.Role.KNIGHT
	worker.unit_order = Order.create(Order.Kind.DEFEND, worker.current_cell)
	for index in range(5):
		panel.step = index
		panel.refresh(world)
		await process_frame
		await process_frame
		_check(not panel.get_global_rect().intersects(hud.unit_orders_panel.get_global_rect()), "guide step %d leaves selection accessible at 720p" % index)
	scene.free()
	await process_frame
	print("%s: first game help input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
