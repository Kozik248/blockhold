extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const STATION := Vector3i(8, 1, 5)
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
	world._register_block(STATION, C.BlockType.FORGE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var hud := scene.get_node("MainHUD") as MainHUD
	var manager := world.get_node("TaskManager") as TaskManager
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	await process_frame
	_check(not hud._craft_batch_row.visible and hud.craft_batches == 1, "non-production mode hides selector and defaults to one batch")
	await _click(hud._tool_buttons[MainHUD.CRAFT].get_global_rect().get_center())
	_check(controller.mode == PlayerController.Mode.CRAFT and hud._craft_batch_row.visible,
		"real production button exposes batch selector")
	hud.craft_batch_spin.value = 5
	_check(hud.craft_batches == 5 and hud.craft_batch_spin.max_value == 20, "selector updates bounded integer count")
	_check(hud.is_pointer_over_ui(hud.craft_batch_spin.get_global_rect().get_center()), "selector does not leak pointer input into world")
	await process_frame
	await process_frame
	var screen := root.get_camera_3d().unproject_position(world.to_global(Vector3(STATION) + Vector3(0.5, 0.5, 0.5)))
	_check(not hud.is_pointer_over_ui(screen), "actual forge click lies outside UI")
	await _click(screen)
	_check(manager.tasks.size() == 5 and world.serialize().task_intents.size() == 5, "one real station click orders exactly five durable batches")
	_check(hud._status.text.contains("5 partii"), "status reports accepted number of batches")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/craft-batches.png") == OK, "GPU renders production count and accepted order")
	await _click(hud._tool_buttons[MainHUD.SELECT].get_global_rect().get_center())
	_check(not hud._craft_batch_row.visible and manager.tasks.size() == 5, "switching tool hides selector without cancelling existing orders")
	scene.free()
	await process_frame
	print("%s: craft batches input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
