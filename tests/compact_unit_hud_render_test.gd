extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Commands = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func settle() -> void:
	for frame in range(5): await process_frame
func click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event,true)
		await process_frame
	await settle()
func run() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(false)
	var worker := world.get_workers()[0] as WorkerAI
	var hud := scene.get_node("MainHUD") as MainHUD
	var info := scene.get_node("HUD/Panel") as Control
	var tools := hud._root.get_node("BottomBar/Content/Tools") as Control
	var panel: Control = hud.unit_orders_panel
	var settings := root.get_node("SettingsManager")
	var original: Dictionary = settings.get_settings()
	var explanation := "Jednostka czeka na ukończenie przebudowy nawigacji. Rozkaz zachowuje cel i oryginalne zasoby; możesz przejść do budowania, zmienić trasę albo sprawdzić szczegóły w dymku. "
	await settle()
	hud._task_card_timer.stop() # Isolate explicit long-text layout from the normal live diagnostics refresh.
	var peer := Fixture.extra_worker(world,Vector3i(5,0,3),false)
	peer.unit_order = preload("res://scripts/combat/unit_order.gd").create(preload("res://scripts/combat/unit_order.gd").Kind.STOP)
	var next_id: int = world._entity_registry.next_id
	for viewport: Vector2i in [Vector2i(1280,720),Vector2i(1280,800)]:
		root.size = viewport
		for scale_value in [0.75,1.0,1.25,1.5]:
			var values := original.duplicate(true)
			values.ui_scale = scale_value
			check(settings.apply_settings(values,false) == OK,"supported UI scale applies")
			controller.set_selected_workers([worker])
			panel.update_explanation(explanation)
			await settle()
			var label := "%s scale%s"%[viewport,scale_value]
			check(root.get_visible_rect().encloses(panel.get_global_rect()),"unit commands fit "+label)
			check(not panel.get_global_rect().intersects(hud.minimap.get_global_rect()),"map cannot cover health or orders "+label)
			if panel.get_global_rect().intersects(info.get_global_rect()):
				print("HUD_GEOMETRY ",label," panel=",panel.get_global_rect()," info=",info.get_global_rect()," info_min=",info.get_combined_minimum_size()," panel_min=",panel.get_combined_minimum_size()," tools=",tools.visible)
			check(not panel.get_global_rect().intersects(info.get_global_rect()),"world status cannot cover health or orders "+label)
			check(not panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),"visible logistics retain their gap "+label)
			check(root.get_visible_rect().encloses(hud.minimap.get_global_rect()) and hud.minimap.map_rect().size.y >= 40.0,"map stays on screen with a usable drawing area "+label)
			for button: Button in panel._buttons.values(): check(panel.get_global_rect().encloses(button.get_global_rect()),"every command remains inside panel "+label)
			var compact: bool = hud._root.size.x < 1100.0 or hud._root.size.y < 700.0
			check(tools.visible == (not compact),"contextual build strip visibility %s actual%s compact%s"%[label,tools.visible,compact])
			check(panel.explanation.tooltip_text == explanation,"complete explanation tooltip %s actual%s"%[label,panel.explanation.tooltip_text])
			check(hud.task_list_panel.visible,"logistics stay available "+label)
			controller.clear_selection()
			await settle()
			check(tools.visible and panel.explanation.max_lines_visible == 3,"clearing selection restores build tools and explanation "+label)
			await click(hud.selection_class_buttons[WorkerAI.Role.CIVILIAN])
			check(controller.selected_workers.size() == 2 and worker in controller.selected_workers and peer in controller.selected_workers,"real scaled class button restores selection "+label)
			if viewport == Vector2i(1280,720) and scale_value == 1.5:
				panel.update_explanation(explanation)
				await settle()
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png("res://output/compact-unit-hud.png") == OK,"GPU captures non-overlapping compact controls")
	await click(hud._category_buttons.values()[0])
	check(hud._build_panel.visible and controller.selected_workers.size() == 2,"visible category opens catalog without changing unit selection")
	var block: Button = hud._block_buttons.values()[0]
	await click(block)
	check(controller.mode == PlayerController.Mode.BUILD and tools.visible,"choosing a block restores construction tools from compact unit focus")
	check(world._entity_registry.next_id == next_id,"responsive layout and class selection allocate no world identity")
	controller.set_mode(PlayerController.Mode.SELECT)
	controller.set_selected_workers([worker,peer])
	hud.refresh_general_cards()
	check("Samodzielna praca jest wyłączona" in panel.explanation.tooltip_text and "Rozkaz Stop" in panel.explanation.tooltip_text,"group tooltip retains both distinct reasons instead of the shortened summary")
	settings.apply_settings(original,false)
	scene.free()
	print("%s: compact unit HUD (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
