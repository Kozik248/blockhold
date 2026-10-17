extends "res://tests/unit_order_input_test.gd"
func _run() -> void:
	root.size = Vector2i(1280,800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var worker := world.get_workers()[0] as WorkerAI
	worker.set_physics_process(false)
	var hud := scene.get_node("MainHUD") as MainHUD
	var panel: Control = hud.unit_orders_panel
	controller.set_selected_workers([worker])
	await process_frame
	await process_frame
	var details: Label = panel.details
	_check(panel.visible and details.visible and details.text.contains("100/100"), "selected civilian has numeric HP in actual HUD")
	worker.take_damage(27)
	for index in range(22): await physics_frame
	await process_frame
	_check(details.text.contains("73/100"), "normal controller polling refreshes actual damage")
	_check(hud.is_pointer_over_ui(details.get_global_rect().get_center()), "inspector label reserves pointer input")
	var second := Fixture.extra_worker(world,Vector3i(5,0,3))
	second.set_physics_process(false)
	controller.set_selected_workers([worker,second])
	await process_frame
	_check(details.text.contains("173/200") and details.text.contains("1/2"), "actual group selection displays aggregate health and injured members")
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	_check(details.visible and worker.health == 73 and second.health == 100, "pause keeps selection facts readable without changing HP")
	flow.resume_game()
	var settings := root.get_node("SettingsManager")
	var original: Dictionary = settings.get_settings()
	for scale: float in [0.75,1.0,1.25,1.5]:
		var values := original.duplicate(true)
		values.ui_scale = scale
		values.resolution = Vector2i(1280,720)
		settings.apply_settings(values,false)
		controller.set_selected_workers([worker,second])
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_global_rect()) and panel.get_global_rect().encloses(details.get_global_rect()), "inspector fits supported viewport at scale " + str(scale))
		_check(not panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()), "inspector preserves task panel gap at scale " + str(scale))
	settings.apply_settings(original,false)
	controller.set_selected_workers([worker])
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/unit-selection-details.png") == OK, "GPU captures live health and inspector")
	controller.clear_selection()
	await process_frame
	_check(not panel.visible and not details.visible and details.text.is_empty(), "clearing selection hides and clears previous data")
	scene.free()
	paused = false
	print("%s: unit selection details render (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
