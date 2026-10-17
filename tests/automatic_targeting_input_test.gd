extends "res://tests/unit_order_input_test.gd"
func _run() -> void:
	root.size = Vector2i(1280,800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world,Vector3i(5,0,3))
	var hud := scene.get_node("MainHUD") as MainHUD
	var panel: Control = hud.unit_orders_panel
	controller.set_selected_workers([first,second])
	await process_frame
	await process_frame
	var button: CheckButton = panel.automatic_targeting_button
	_check(panel.visible and button.button_pressed and hud.is_pointer_over_ui(button.get_global_rect().get_center()),"selected group's acquisition toggle is visible and captures GUI input")
	await _click(button.get_global_rect().get_center())
	_check(not first.automatic_targeting and not second.automatic_targeting and not button.button_pressed,"real toggle applies one false preference to both selected units")
	_check(first.unit_order.kind == 0 and second.unit_order.kind == 0,"target preference does not turn a civilian's work order into STOP")
	controller.set_selected_workers([first])
	controller.set_physics_process(false)
	await process_frame
	await _click(button.get_global_rect().get_center())
	controller.set_selected_workers([second])
	controller.set_physics_process(true)
	await physics_frame
	await process_frame
	_check(first.automatic_targeting and not second.automatic_targeting,"queued GUI command captures the visible selection rather than a later group")
	controller.set_selected_workers([first,second])
	await process_frame
	_check(button.text.contains("różne") and not button.button_pressed,"mixed group preferences are explicit without emitting a command during refresh")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.get_workers().filter(func(w: WorkerAI): return w.automatic_targeting).size() == 1,"mixed preferences survive normal world load")
	first = world.get_workers()[0]
	second = world.get_workers()[1]
	controller.set_selected_workers([first,second])
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	controller._queue_automatic_targeting(false)
	_check(controller._clicks.is_empty() and first.automatic_targeting != second.automatic_targeting,"pause cannot queue a preference change")
	flow.resume_game()
	var settings := root.get_node("SettingsManager")
	var original: Dictionary = settings.get_settings()
	for scale: float in [1.0,1.5]:
		var values := original.duplicate(true)
		values.ui_scale = scale
		values.resolution = Vector2i(1280,720)
		settings.apply_settings(values,false)
		controller.set_selected_workers([first,second])
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_global_rect()) and panel.get_global_rect().encloses(button.get_global_rect()),"selected acquisition control fits supported viewport at scale " + str(scale))
	settings.apply_settings(original,false)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/automatic-targeting.png") == OK,"GPU captures the actual mixed-state acquisition control")
	scene.free()
	paused = false
	print("%s: automatic targeting input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)

func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = pressed
		root.push_input(event,true)
	await process_frame
	await physics_frame
	await process_frame
