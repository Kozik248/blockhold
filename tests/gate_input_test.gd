extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func _click_point(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	scene.get_node("PlayerController").set_physics_process(true)
	var cell := Vector3i(8, 1, 8)
	world._register_block(cell, C.BlockType.GATE, 0, C.BlockType.WOOD_PLANK, [6, 6, 6])
	Fixture.sync(world)
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5, 1.3, 8.5)), 40.0, -35.0, 14.0, true)
	await process_frame
	await process_frame
	var camera := root.get_camera_3d()
	var tool := scene.get_node("PlayerController/GateTool")
	var hud := scene.get_node("MainHUD") as MainHUD
	var point := camera.unproject_position(world.to_global(Vector3(8.5, 2.5, 8.5)))
	_check(not hud.is_pointer_over_ui(point), "gate selection ray is outside HUD")
	await _click_point(point)
	_check(tool.panel.visible and tool.action.text == "Otwórz bramę", "real LPM opens completed gate inspector")
	await _click_point(tool.action.get_global_rect().get_center())
	_check(world.get_voxel_material(cell) == C.BlockType.GATE_OPEN and tool.action.text == "Zamknij bramę", "real quick button press/release opens physical gate")
	world.get_workers()[0].reset_to(Vector3i(8, 0, 8))
	await _click_point(tool.action.get_global_rect().get_center())
	_check(world.get_voxel_material(cell) == C.BlockType.GATE_OPEN and hud._status.text.contains("zajęte"), "actual close button explains occupied portal")
	var saver := root.get_node("SaveManager")
	_check(saver.save_game(world) == OK and saver.load_game(world) == OK, "open gate survives real ZSTD round trip")
	_check(not tool.panel.visible and world.get_voxel_material(cell) == C.BlockType.GATE_OPEN, "load clears stale inspector and restores state")
	world.get_workers()[0].reset_to(Vector3i(3, 0, 3))
	await process_frame
	await physics_frame
	point = camera.unproject_position(world.to_global(Vector3(8.5, 2.95, 8.5)))
	await _click_point(point)
	_check(tool.panel.visible, "open frame can be selected by actual beam collider")
	await _click_point(tool.action.get_global_rect().get_center())
	_check(world.get_voxel_material(cell) == C.BlockType.GATE, "restored inspector closes vacant gate")
	_check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(tool.panel.get_global_rect()), "gate controls fit 720p")
	# Pausing after an actual button press must discard its pending command.
	tool.action.pressed.emit()
	scene.get_node("GameFlowManager").pause_game()
	scene.get_node("GameFlowManager").resume_game()
	await physics_frame
	_check(world.get_voxel_material(cell) == C.BlockType.GATE and tool.pending.is_empty() and not tool.panel.visible,
		"pause clears gate request and inspector before physics execution")
	await _click_point(camera.unproject_position(world.to_global(Vector3(8.5, 2.5, 8.5))))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/gate-inspector.png") == OK, "gate inspector screenshot exported")
	scene.free()
	print("%s: gate input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
