extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Recipes = preload("res://tests/station_recipe_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const STATION := Vector3i(8,1,5)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await physics_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280,800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Recipes.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "two recipes register before UI interaction")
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
	hud.craft_batch_spin.value = 3
	await process_frame
	var point := root.get_camera_3d().unproject_position(world.to_global(Vector3(STATION) + Vector3(0.5,0.5,0.5)))
	_check(not hud.is_pointer_over_ui(point), "native station pick is outside existing UI")
	await _click(point)
	_check(panel.visible and panel.recipe_buttons.size() == 2 and manager.tasks.is_empty(), "real station click opens choices before creating any order")
	if panel.recipe_buttons.is_empty():
		printerr("RECIPE UI TRACE: mode=",controller.mode," point=",point," station=",world.is_crafting_station(STATION)," keys=",C.craft_recipe_keys(46 as C.BlockType)," status=",hud._status.text," clicks=",controller._clicks)
		scene.free()
		quit(1)
		return
	_check(panel.context_label.text.contains("3") and panel.recipe_buttons["test.fabric"].text.contains("10"), "choices describe captured batches and exact selected ingredients")
	_check(hud.is_pointer_over_ui(panel.get_global_rect().get_center()), "product panel blocks world gestures")
	_check(world.execute_game_command(world.make_world_command(GameCommand.Kind.SET_PRODUCTION_POLICY,STATION,{"mode":0,"limit":1,"active":false})).accepted == 1, "unrelated command can advance sequence while product chooser is open")
	await _click(panel.recipe_buttons["test.fabric"].get_global_rect().get_center())
	_check(not panel.visible and manager.tasks.size() == 3 and manager.tasks.all(func(row: Dictionary): return row.recipe_key == "test.fabric" and row.requirements.size() == 10), "real second-product button submits exactly three matching durable batches")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.serialize().task_intents.all(func(row: Dictionary): return row.recipe_key == "test.fabric"), "UI-selected recipe survives normal Save/Load")
	controller.set_mode(PlayerController.Mode.CRAFT)
	_check(panel.open_for(world,STATION,1,0), "chooser can reopen for a different order")
	await process_frame
	await process_frame
	await _click(panel.cancel_button.get_global_rect().get_center())
	_check(not panel.visible and manager.tasks.size() == 3, "Cancel adds no hidden batch")
	if panel.visible or manager.tasks.size() != 3: printerr("CANCEL TRACE: visible=",panel.visible," tasks=",manager.tasks.size()," rect=",panel.get_global_rect()," cancel=",panel.cancel_button.get_global_rect()," status=",hud._status.text)
	panel.open_for(world,STATION,2,2)
	await process_frame
	await _click(panel.recipe_buttons["test.fabric"].get_global_rect().get_center())
	_check(manager.production_policies.get(STATION,{}).get("recipe_key") == "test.fabric" and manager.production_policies[STATION].limit == 2, "real product choice also sets the selected target-stock policy")
	panel.open_for(world,STATION,1,0)
	await _click(hud._tool_buttons[MainHUD.SELECT].get_global_rect().get_center())
	_check(not panel.visible and manager.tasks.size() == 3, "changing tool closes unfinished choice without issuing it")
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.open_for(world,STATION,1,0)
	var stale: Dictionary = panel._command.duplicate(true)
	stale.payload.recipe_key = "test.fabric"
	_check(world.deserialize(world.serialize()) == OK and not panel.visible, "world reset closes the previous product choice")
	_check(world.execute_game_command(stale).accepted == 0 and manager.tasks.size() == 3, "frozen old-world command cannot rebound onto restored station")
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.open_for(world,STATION,1,0)
	world._register_block(STATION,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	await process_frame
	var count := manager.tasks.size()
	await _click(panel.recipe_buttons["test.fabric"].get_global_rect().get_center())
	_check(manager.tasks.size() == count and hud._status.text.contains("zmieniły"), "frozen chooser rejects a rebuilt physical station")
	panel.open_for(world,STATION,1,0)
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	panel._choose("test.fabric")
	_check(controller._clicks.is_empty() and manager.tasks.size() == count and not panel.visible, "pause rejects a pending product choice")
	flow.resume_game()
	controller.set_mode(PlayerController.Mode.CRAFT)
	panel.open_for(world,STATION,1,1)
	for resolution: Vector2i in [Vector2i(800,600),Vector2i(1280,720),Vector2i(1280,800)]:
		root.size = resolution
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(panel.get_global_rect()), "product panel fits viewport " + str(resolution))
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/station-recipe-selector.png") == OK, "GPU captures both available products and their ingredients")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	paused = false
	print("%s: station recipe input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
