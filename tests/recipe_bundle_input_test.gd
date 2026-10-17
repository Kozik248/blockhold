extends "res://tests/station_recipe_input_test.gd"
const Bundles = preload("res://tests/recipe_bundle_catalog_test.gd")
func _scroll_to_bundle(panel: Control) -> void:
	var scroll: ScrollContainer = panel.rows.get_parent()
	var point := scroll.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for i in range(6):
		for pressed: bool in [true,false]:
			var wheel := InputEventMouseButton.new()
			wheel.position = point
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = pressed
			Input.parse_input_event(wheel)
	Input.flush_buffered_events()
	await process_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280,800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Bundles.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "named bundle registers before native input")
	world._register_block(STATION,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var hud := scene.get_node("MainHUD") as MainHUD
	var manager := world.get_task_manager()
	var panel: Control = hud.station_recipe_panel
	scene.get_node("CameraBase").set_view(Vector3(8,1,8),40.0,-57.5,26.0,true)
	await process_frame
	await process_frame
	await _click(hud._tool_buttons[MainHUD.CRAFT].get_global_rect().get_center())
	hud.craft_batch_spin.value = 2
	await process_frame
	var point := root.get_camera_3d().unproject_position(world.to_global(Vector3(STATION) + Vector3(0.5,0.5,0.5)))
	await _click(point)
	_check(panel.visible and panel.bundle_buttons.size() == 1 and manager.tasks.is_empty(), "real station click offers bundle without creating tasks")
	if panel.bundle_buttons.is_empty():
		scene.free()
		quit(1)
		return
	var button: Button = panel.bundle_buttons["test.textiles"]
	_check(button.text.contains("4") and button.tooltip_text.contains("2 ×") and button.tooltip_text.contains("testowa tkanina"), "bundle preview gives expanded order count and separate recipe costs")
	_check(hud.is_pointer_over_ui(button.get_global_rect().get_center()), "bundle controls capture world gestures")
	await _scroll_to_bundle(panel)
	_check(panel.rows.get_parent().get_global_rect().encloses(button.get_global_rect()), "native wheel exposes the complete bundle button")
	await _click(button.get_global_rect().get_center())
	_check(not panel.visible and manager.tasks.size() == 4 and manager.tasks.map(func(t: Dictionary): return t.recipe_key) == ["test.loom","test.fabric","test.loom","test.fabric"], "real bundle button submits one compound command with four durable orders")
	_check(hud._status.text.contains("4 osobnych"), "HUD confirms the actual expanded order count")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.serialize().task_intents == saved.task_intents, "UI bundle survives normal Save/Load without hidden kit state")
	panel.open_for(world,STATION,11,0)
	await process_frame
	await process_frame
	_check(panel.bundle_buttons["test.textiles"].disabled and panel.bundle_buttons["test.textiles"].tooltip_text.contains("20"), "UI explains combined twenty-order limit before submission")
	await _scroll_to_bundle(panel)
	await _click(panel.bundle_buttons["test.textiles"].get_global_rect().get_center())
	_check(manager.tasks.size() == 4 and panel.visible, "disabled oversized bundle cannot submit a partial group")
	panel.open_for(world,STATION,1,1)
	_check(panel.bundle_buttons.is_empty(), "continuous policy shows individual products only")
	panel.open_for(world,STATION,1,2)
	_check(panel.bundle_buttons.is_empty(), "target stock policy has no ambiguous compound target")
	panel.open_for(world,STATION,1,0)
	_check(E.load_data(Bundles.data()), "catalog can reload while a chooser is open")
	panel._choose("test.textiles",true)
	_check(not panel.visible and manager.tasks.size() == 4, "economy revision invalidates a frozen bundle choice before issuing it")
	panel.open_for(world,STATION,1,0)
	world._register_block(STATION,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	await process_frame
	await _scroll_to_bundle(panel)
	await _click(panel.bundle_buttons["test.textiles"].get_global_rect().get_center())
	_check(manager.tasks.size() == 4 and not panel.visible, "rebuilt station rejects all bundle components")
	panel.open_for(world,STATION,1,0)
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	panel._choose("test.textiles",true)
	_check(manager.tasks.size() == 4 and not panel.visible, "pause rejects compound selection")
	flow.resume_game()
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.open_for(world,STATION,1,0)
	for resolution: Vector2i in [Vector2i(800,600),Vector2i(1280,720),Vector2i(1280,800)]:
		root.size = resolution
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_global_rect()), "bundle chooser fits " + str(resolution))
	await _scroll_to_bundle(panel)
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/recipe-bundle-selector.png") == OK, "GPU captures actual bundle choice beside individual recipes")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	paused = false
	print("%s: recipe bundle input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
