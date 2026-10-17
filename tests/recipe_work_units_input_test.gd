extends "res://tests/station_recipe_input_test.gd"
func _run() -> void:
	root.size = Vector2i(1280,800)
	var data := Recipes.data()
	var recipe: Dictionary = data.recipes.back()
	recipe.version = 2
	recipe.erase("work_seconds")
	recipe.work_units = 10
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(data) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "unit recipe registers for actual product picker")
	world._register_block(STATION,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	controller.set_mode(PlayerController.Mode.CRAFT)
	var hud := scene.get_node("MainHUD") as MainHUD
	var panel: Control = hud.station_recipe_panel
	var manager := world.get_task_manager()
	_check(panel.open_for(world,STATION,2,0), "normal station chooser opens for manual unit work")
	await process_frame
	await process_frame
	var choice: Button = panel.recipe_buttons["test.fabric"]
	_check(choice.text.contains("Uderzenia: 10") and not choice.text.contains(" s"), "actual recipe button describes counted work without invented elapsed time")
	_check(panel.recipe_buttons["test.loom"].text.ends_with("0.50 s"), "timed neighbor keeps existing seconds label")
	await _click(choice.get_global_rect().get_center())
	var saved := world.serialize()
	_check(saved.task_intents.size() == 2 and saved.task_intents.all(func(row: Dictionary): return row.version == 3 and row.work_units == 0 and row.recipe_key == "test.fabric"), "actual GUI command queues two strict unit-count batches")
	_check(world.deserialize(saved) == OK, "UI-selected unit recipes restore through full validation")
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.open_for(world,STATION,1,2)
	await process_frame
	await process_frame
	await _click(panel.recipe_buttons["test.fabric"].get_global_rect().get_center())
	_check(manager.production_policies[STATION].version == 3 and manager.production_policies[STATION].work_units == 0, "actual target-policy choice uses unit progress")
	var settings := root.get_node("SettingsManager")
	var original: Dictionary = settings.get_settings()
	for scale: float in [0.75,1.0,1.25,1.5]:
		var values := original.duplicate(true)
		values.ui_scale = scale
		values.resolution = Vector2i(1280,720)
		settings.apply_settings(values,false)
		controller.set_mode(PlayerController.Mode.CRAFT)
		panel.open_for(world,STATION,1,0)
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_global_rect()) and panel.recipe_buttons["test.fabric"].text.contains("Uderzenia: 10"), "counted recipe chooser fits scale " + str(scale))
	settings.apply_settings(original,false)
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.open_for(world,STATION,1,0)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/recipe-work-units.png") == OK, "GPU captures both work modes in the actual chooser")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	paused = false
	print("%s: recipe work units input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
