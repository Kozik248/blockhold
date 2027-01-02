extends SceneTree
## Real viewport input: four rotations, sidebar routing and owned-block removal.
## Omit --headless; optional -- --capture exports output/deconstruction.png.

const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const BRICK := Vector3i(7, 1, 10)
const FORGE := Vector3i(11, 1, 10)
const NATURAL := Vector3i(5, 1, 10)
const GHOST := Vector3i(4, 1, 5)
var checks := 0
var failures := 0
var completed := false
var _scene: Node3D
var _world: VoxelWorldManager
var _player: PlayerController
var _hud: MainHUD
var _camera: Camera3D
var _rig: RTSCameraController


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _watchdog() -> void:
	# Process time stretches with slow frames, so a busy computer cannot trip this guard.
	await create_timer(75.0).timeout
	if not completed:
		printerr("FAIL: deconstruction input suite timed out")
		quit(1)


func _frames(count: int = 3) -> void:
	for index in range(count):
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw


func _button(point: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	return event


func _motion(point: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	return event


func _click(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	root.push_input(_motion(point), true)
	root.push_input(_button(point, true, button), true)
	root.push_input(_button(point, false, button), true)
	await _frames()


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await _frames()


func _wheel(point: Vector2, up: bool) -> void:
	var index := MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	root.push_input(_motion(point), true)
	var event := _button(point, true, index)
	event.factor = 1.0
	root.push_input(event, true)
	root.push_input(_button(point, false, index), true)
	await _frames()


func _point(cell: Vector3i) -> Vector2:
	return _camera.unproject_position(_world.to_global(Vector3(cell) + Vector3(0.5, 1.001, 0.5)))


func _deconstruct_tasks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for task: Dictionary in _world.get_task_manager().tasks:
		if task.type == TaskManager.TaskType.DECONSTRUCT:
			result.append(task)
	return result


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: deconstruct_input_test needs a rendered viewport")
		quit(1)
		return
	_watchdog()
	await _fixture()
	await _test_rotations()
	await _test_deconstruction()
	await _capture()
	current_scene = null
	_scene.free()
	await process_frame
	completed = true
	print("%s: GPU deconstruction input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _fixture() -> void:
	root.size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_scene = Fixture.create(self)
	current_scene = _scene
	_world = _scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_world.enable_controls = true
	_player = _scene.get_node("PlayerController") as PlayerController
	_player.set_physics_process(true)
	_hud = _scene.get_node("MainHUD") as MainHUD
	_scene.get_node("HUD").hide()
	_rig = _scene.get_node("CameraBase") as RTSCameraController
	_rig.controls_enabled = true
	_rig.set_view(Vector3(8, 1, 8), 30, -45, 23, true)
	_camera = _rig.get_node("CameraElevation/Camera3D") as Camera3D
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 21.0
	_camera.current = true
	_world._register_block(BRICK, C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE)
	_world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE)
	for rotation in range(4):
		_world._register_block(Vector3i(4 + rotation * 3, 1, 7), C.BlockType.STAIRS, rotation, C.BlockType.WOOD_PLANK)
	_world.voxels[I.index_of(NATURAL)] = C.BlockType.STONE
	Fixture.sync(_world)
	_check(_world.place_blueprint(GHOST, C.BlockType.STONE), "fixture keeps an unbuilt blueprint separate from authored structures")
	await _frames(6)


func _test_rotations() -> void:
	_hud.open_category("Drewno")
	await _frames()
	await _click(_hud._block_buttons[C.BlockType.STAIRS].get_global_rect().get_center())
	_check(_player.mode == PlayerController.Mode.BUILD and _player.selected_block == C.BlockType.STAIRS,
		"real catalogue click enters Build with the prefab type")
	# Build remains selected when the catalogue is closed; the world cursor
	# has enough room for a real press/drag regardless of sidebar width.
	await _click(_hud._build_panel.get_node("Margin/Content/Header/Close").get_global_rect().get_center())
	_check(_player.mode == PlayerController.Mode.BUILD and not _hud._build_panel.visible,
		"closing the catalogue leaves the selected prefab active")
	var point := _point(Vector3i(8, 0, 12))
	_check(not _hud.is_pointer_over_ui(point), "rotation cursor sits outside the building sidebar")
	root.push_input(_motion(point), true)
	root.push_input(_button(point, true), true)
	await _frames()
	_check(_player.is_dragging_build and not _player._drag_previews.is_empty(), "real held LPM renders a stable drag preview")
	for turn in range(1, 5):
		await _key(KEY_R)
		var expected := turn % C.ROTATION_COUNT
		_check(_player.block_rotation == expected, "real R input cycles through quarter turn %d" % expected)
		_check(not _player._drag_previews.is_empty() and _player._drag_previews[0].visible
			and _player._drag_rotation == expected and _player._drag_previews[0].transform.basis.is_equal_approx(
			C.placement_transform(C.BlockType.STAIRS, expected, Vector3i.ZERO).basis),
			"live prefab preview follows the exact orientation %d" % expected)
	await _wheel(point, false)
	_check(_player.block_rotation == 3, "reverse wheel wraps zero to 270 degrees")
	await _wheel(point, true)
	_check(_player.block_rotation == 0, "forward wheel wraps 270 degrees to zero")
	var before_zoom := _rig._target_zoom
	await _wheel(_hud._category_bar.get_global_rect().get_center(), true)
	_check(_player.block_rotation == 0 and is_equal_approx(before_zoom, _rig._target_zoom),
		"wheel over the building rail neither rotates the block nor zooms the camera")
	# Releasing over GUI cancels the test gesture instead of placing a block.
	root.push_input(_button(_hud._category_bar.get_global_rect().get_center(), false), true)
	await _frames()


func _test_deconstruction() -> void:
	var button := _hud._tool_buttons[MainHUD.DECONSTRUCT]
	_check(button != null and button.name == &"Deconstruct" and button.text.contains("Rozbierz"),
		"the new tool lives in the building sidebar")
	_check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(button.get_global_rect()), "Deconstruct fits inside the target viewport")
	await _click(button.get_global_rect().get_center())
	_check(_player.mode == PlayerController.Mode.DECONSTRUCT and button.button_pressed and not _hud._build_panel.visible,
		"real sidebar click selects Deconstruct and closes the catalogue")
	_check(_deconstruct_tasks().is_empty() and _player._clicks.is_empty(), "tool button does not leak a world order")
	var natural_point := _point(NATURAL)
	_check(not _hud.is_pointer_over_ui(natural_point), "natural-rock click sits outside GUI")
	await _click(natural_point)
	_check(_deconstruct_tasks().is_empty() and _world.get_voxel_material(NATURAL) == C.BlockType.STONE,
		"natural stone sharing the small-block ID cannot be deconstructed")
	await _click(_point(GHOST))
	_check(_deconstruct_tasks().is_empty() and _world.has_blueprint(GHOST), "unbuilt hologram cannot become a deconstruction task")
	var brick_point := _point(BRICK + Vector3i.RIGHT)
	_check(not _hud.is_pointer_over_ui(brick_point), "brick second-cell click sits outside GUI")
	await _click(brick_point)
	var tasks := _deconstruct_tasks()
	_check(tasks.size() == 1 and tasks[0].target_cell == BRICK,
		"clicking the second cell queues one task for the entire authored brick")
	_check(_world.get_voxel_material(BRICK) == C.BlockType.LARGE_BLOCK,
		"marking schedules physical work instead of instantly deleting the block")
	_check(_world._deconstruction_previews.has(BRICK), "queued brick receives a persistent red highlight")
	if _world._deconstruction_previews.has(BRICK):
		var visual: Node3D = _world._deconstruction_previews[BRICK].visual
		_check(visual.visible and visual.transform.is_equal_approx(C.placement_transform(C.BlockType.LARGE_BLOCK, 0, BRICK)),
			"red highlight covers the entire authored footprint at its exact transform")
	await _click(_point(BRICK))
	_check(_deconstruct_tasks().size() == 1, "repeated clicks cannot duplicate the same building's task")
	await _click(_point(FORGE))
	_check(_deconstruct_tasks().size() == 2, "functional forge prefab uses the same deconstruction tool")
	await _click(_hud.general_task_card.get_global_rect().get_center())
	_check(_deconstruct_tasks().size() == 2 and _player._clicks.is_empty(), "task-card GUI shields deconstruction input")
	await _click(Vector2(1200, 300), MOUSE_BUTTON_RIGHT)
	_check(_player.mode == PlayerController.Mode.SELECT and not button.button_pressed,
		"right-click exits Deconstruct and clears its toggle")


func _capture() -> void:
	_player.set_mode(PlayerController.Mode.DECONSTRUCT)
	_camera.size = 24.0 # Frame all four stair prefabs above the task strip.
	_hud.set_status("Rozbiórka: czerwone konstrukcje · 4 kierunki schodów · odzysk materiałów po 2 s")
	await _frames(6)
	var picture := root.get_texture().get_image()
	_check(picture != null and not picture.is_empty(), "actual GPU presents deconstruction and all four stair orientations")
	if picture != null and not picture.is_empty() and "--capture" in OS.get_cmdline_user_args():
		_check(picture.save_png("res://output/deconstruction.png") == OK, "exports a real Godot deconstruction demonstrator")
