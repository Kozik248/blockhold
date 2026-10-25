extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const PLATE := Vector3i(5, 1, 3) # A normal palette is placed above the terrain.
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
func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var hud := scene.get_node("MainHUD") as MainHUD
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	await process_frame
	await _click(hud._tool_buttons[MainHUD.STORAGE].get_global_rect().get_center())
	_check(controller.mode == PlayerController.Mode.STORAGE, "real Magazyny button selects storage tool")
	var point := root.get_camera_3d().unproject_position(world.to_global(Vector3(PLATE) + Vector3(0.5, 0.1, 0.5)))
	_check(not hud.is_pointer_over_ui(point), "unopened panel leaves real palette selectable")
	await _click(point)
	var panel := hud.stockpile_filter_panel
	_check(panel.visible and panel.cell == PLATE and panel.target_id == world.get_construction_id(PLATE),
		"real palette click opens its stable filter settings")
	_check(hud.is_pointer_over_ui(panel.get_global_rect().get_center()), "settings block world interaction below them")
	panel.kinds.select(2)
	panel.capacity.value = 2
	await _click(panel.apply_button.get_global_rect().get_center())
	var inventory := world.get_warehouse()
	_check(inventory.stockpile_filters[PLATE].material_key == "ore" and inventory.stockpile_filters[PLATE].max_count == 2,
		"real Apply installs selected ore filter and limit")
	_check(not inventory.can_accept(PLATE, C.BlockType.WOOD_PLANK) and inventory.can_accept(PLATE, C.BlockType.ORE),
		"physical admission follows applied settings")
	var first := inventory.deposit_resource(C.BlockType.ORE, PLATE)
	var second := inventory.deposit_resource(C.BlockType.ORE, PLATE)
	var first_id: int = first.resource_id
	var second_id: int = second.resource_id
	panel.kinds.select(4)
	panel.capacity.value = 1
	await _click(panel.apply_button.get_global_rect().get_center())
	hud.refresh_general_cards()
	_check(panel.stock_status.text.contains("2 × ruda") and panel.stock_status.text.contains("deska")
		and panel.stock_status.text.contains("limit 1"), "live status distinguishes original ore from newly applied plank cap")
	_check(world.resolve_resource(first_id).stored and world.resolve_resource(second_id).stored,
		"real filter change retains both original items despite different material and smaller limit")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/stockpile-filter.png") == OK, "GPU renders palette settings")
	root.size = Vector2i(1280, 720)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(panel.get_global_rect().end.y < 720 and panel.apply_button.get_global_rect().end.y <= panel.get_global_rect().end.y,
		"expanded stock status and Apply fit a 720-pixel viewport")
	_check(root.get_texture().get_image().save_png("res://output/stockpile-filter-720.png") == OK, "GPU renders live stock status at 720 pixels")
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	hud.stockpile_filter_requested.emit(PLATE, panel.target_id, "stone", 1)
	_check(controller._clicks.is_empty() and inventory.stockpile_filters[PLATE].material_key == "wood_plank",
		"pause menu rejects deferred filter changes")
	flow.resume_game()
	var old_target: int = panel.target_id
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var next_id: int = world._entity_registry.next_id
	panel.refresh_stock(world)
	_check(not panel.visible and world._entity_registry.next_id == next_id, "replacement palette closes stale settings without allocating an identity")
	panel.open_for(world, PLATE)
	_check(panel.target_id != old_target and panel.kinds.selected == 0 and panel.capacity.value == 4
		and panel.stock_status.text.contains("wszystkie"), "new palette ignores old filter in controls and live applied status")
	controller.set_mode(PlayerController.Mode.SELECT)
	_check(not panel.visible, "changing tool closes palette settings")
	scene.free()
	paused = false
	await process_frame
	print("%s: stockpile filter input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
