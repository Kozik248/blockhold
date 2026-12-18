extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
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
	root.push_input(motion,true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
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
	_check(panel.step == 1 and panel.instruction.text.contains("Przygotuj deski"), "real Next button opens Sandbox plank guidance")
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
	var settings := root.get_node("SettingsManager")
	var original: Dictionary = settings.get_settings()
	worker.role = WorkerAI.Role.CIVILIAN
	worker.unit_order = Order.create()
	controller.set_selected_workers([worker])
	world.game_session.start(1, 17)
	for resolution: Vector2i in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = resolution
		for factor: float in [0.75,1.0,1.25,1.5]:
			var values := original.duplicate(true)
			values.ui_scale = factor
			_check(settings.apply_settings(values,false) == OK,"guide accepts supported UI scale")
			controller.set_selected_workers([worker])
			panel.step = 3
			panel.refresh(world)
			hud.refresh_general_cards()
			for frame in range(8): await process_frame
			_check(panel.instruction.text.contains("halabardnika") and panel.instruction.text.contains("kryształu opałowego"),"ordinary guide reveals paid alternate class chain")
			_check(not panel.toggle.get_global_rect().intersects(hud.blueprint_library_button.get_global_rect()) and not panel._scroll.get_global_rect().intersects(hud.blueprint_library_button.get_global_rect()),"guide leaves Projects button and its title readable")
			if panel.get_global_rect().intersects(hud.unit_orders_panel.get_global_rect()): print("GEOMETRY ",resolution,"/",factor," guide ",panel.get_global_rect()," orders ",hud.unit_orders_panel.get_global_rect()," scroll ",panel._scroll.get_global_rect())
			_check(not panel.get_global_rect().intersects(hud.unit_orders_panel.get_global_rect()),"long equipment guidance leaves selected unit orders accessible")
			_check(not panel.get_global_rect().intersects(scene.get_node("HUD/Panel").get_global_rect()),"scaled guide leaves status readable")
			_check(root.get_visible_rect().encloses(panel.get_global_rect()),"equipment guidance stays in viewport")
			_check(panel._scroll.get_global_rect().size.y > 20 and panel.next.get_global_rect().end.y <= panel.get_global_rect().end.y,"instructions can scroll while navigation stays reachable")
			await _click(panel.next)
			panel.refresh(world)
			_check(panel.step == 4,"real next remains usable below long instructions")
	# The measured first-knight warehouse sequence is longer than the old hint.
	# Verify real navigation and bounded scrolling for that step at each scale.
	for factor:float in [0.75,1.0,1.25,1.5]:
		var values:Dictionary = settings.get_settings()
		values.ui_scale = factor
		settings.apply_settings(values,false)
		root.size = Vector2i(1280,720)
		panel.step = 1
		panel.refresh(world)
		hud.refresh_general_cards()
		for frame in range(8):await process_frame
		_check(root.get_visible_rect().encloses(panel.get_global_rect()),"first-knight warehouse instructions fit actual viewport at every scale")
		_check(not panel.get_global_rect().intersects(hud.unit_orders_panel.get_global_rect()),"warehouse instructions preserve selected worker controls")
		_check(panel._scroll.size.y>20 and panel.next.get_global_rect().end.y<=panel.get_global_rect().end.y,"warehouse text scrolls while navigation remains accessible")
		await _click(panel.next)
		panel.refresh(world)
		_check(panel.step==2,"real Next reaches Forge guidance after long warehouse instructions")
	settings.apply_settings(original,false)
	root.size = Vector2i(1280,720)
	panel.step = 1
	panel.refresh(world)
	hud.refresh_general_cards()
	for frame in range(8): await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/automatic-warehouse-guidance.png") == OK,"automatic warehouse sequence has an actual native artifact")
	panel.step = 3
	panel.refresh(world)
	for frame in range(8): await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/paid-equipment-guidance.png") == OK,"paid class guidance has a native rendered artifact")
	scene.free()
	await process_frame
	print("%s: first game help input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
