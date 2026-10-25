extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var warehouse := world.get_warehouse()
	world._register_block(Vector3i(9, 1, 8), C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(manager.add_craft_task(Vector3i(9, 1, 8)) > 0, "fixture creates a real material shortage")
	world.game_session.start(0, 17)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_selected_workers([worker])
	var hud := scene.get_node("MainHUD") as MainHUD
	hud.refresh_general_cards()
	await process_frame
	await process_frame
	var explanation: Label = hud.unit_orders_panel.explanation
	_check(explanation.text.contains("Brak wolnego kompletu"), "selected worker displays concrete material shortage")
	_check(explanation.tooltip_text.contains("Pień Cieśli"), "full description includes missing completed producer")
	_check(explanation.max_lines_visible == 3 and explanation.mouse_filter == Control.MOUSE_FILTER_STOP,
		"long explanation is bounded and can receive tooltip hover")
	_check(not hud.unit_orders_panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),
		"long shortage leaves task cards accessible at 720p")
	_check(not hud.unit_orders_panel.get_global_rect().intersects(hud.first_game_panel.get_global_rect()),
		"long shortage leaves beginner guide accessible at 720p")
	_check(hud.is_pointer_over_ui(explanation.get_global_rect().get_center()), "hover/click area is protected from world orders")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/work-blockers.png") == OK, "GPU exports shortage and tutorial together")
	world._register_block(Vector3i(11, 1, 8), C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(warehouse.deposit_resource(C.BlockType.ORE, Vector3i(2, 0, 2)) != null, "fixture supplies ore")
	_check(warehouse.deposit_resource(C.BlockType.WOOD_PLANK, Vector3i(4, 0, 2)) != null, "fixture supplies plank")
	hud.refresh_general_cards()
	_check(not explanation.text.contains("Brak wolnego kompletu") and not explanation.tooltip_text.contains("Pień Cieśli"),
		"display and full tooltip remove resolved material/station blockers")
	controller.clear_selection()
	hud.refresh_general_cards()
	_check(explanation.text.is_empty() and explanation.tooltip_text.is_empty(), "deselection clears old diagnostic")
	scene.free()
	await process_frame
	print("%s: work diagnostics input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
