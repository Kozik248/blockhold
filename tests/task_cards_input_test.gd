extends SceneTree
## Real GPU + GUI input: the task strip owns clicks/wheel, never world orders.

const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
var completed := false
var _scene: Node3D
var _world: VoxelWorldManager
var _hud: MainHUD
var _player: PlayerController
var _rig: RTSCameraController
var _camera: Camera3D
var _markers: Array[TaskMarker3D] = []
var _workers: Array[WorkerAI] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("FAIL: task card GUI suite timed out")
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


func _motion(point: Vector2, held: bool = false) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return event


func _click(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	root.push_input(_motion(point), true)
	root.push_input(_button(point, true, button), true)
	root.push_input(_button(point, false, button), true)
	await _frames()


func _wheel(point: Vector2, button: MouseButton = MOUSE_BUTTON_WHEEL_DOWN) -> void:
	root.push_input(_motion(point), true)
	var event := _button(point, true, button)
	event.factor = 1.0
	root.push_input(event, true)
	root.push_input(_button(point, false, button), true)
	await _frames()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: task_cards_input_test needs an actual rendered viewport")
		quit(1)
		return
	_watchdog()
	await _fixture()
	await _test_layout_and_capture()
	await _test_strip_input()
	await _test_marquee_release()
	await _capture()
	paused = false
	current_scene = null
	_scene.free()
	await process_frame
	completed = true
	print("%s: GPU task cards input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _fixture() -> void:
	root.size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_scene = Fixture.create(self)
	current_scene = _scene
	_world = _scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_world.enable_controls = true
	_hud = _scene.get_node("MainHUD") as MainHUD
	_hud.configure_task_tracking(_world)
	_scene.get_node("HUD").hide()
	_player = _scene.get_node("PlayerController") as PlayerController
	_player.set_physics_process(true)
	_rig = _scene.get_node("CameraBase") as RTSCameraController
	_rig.controls_enabled = true
	_rig.set_view(Vector3(8, 1, 8), 30, -45, 22, true)
	_camera = _rig.get_node("CameraElevation/Camera3D") as Camera3D
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 21.0
	_camera.current = true
	_workers.append(_world.get_workers()[0])
	for index in range(7):
		_workers.append(Fixture.extra_worker(_world, Vector3i(3 + index, 0, 4)))
	for worker: WorkerAI in _workers:
		worker.autonomy_enabled = false
	for index in range(8):
		var marker := Fixture.marker(_world, Vector3i(8 + index % 3 * 2, 0, 7 + index / 3 * 2), Vector3i.ONE)
		marker.set_process(false)
		_markers.append(marker)
	for index in range(5):
		_world.get_node("TaskManager").assign_marker(_workers[index], _markers[0])
		_workers[index]._attach_marker(_markers[0])
	_workers[5].state = WorkerAI.State.HAULING
	_hud.refresh_general_cards()
	await _frames(5)


func _test_layout_and_capture() -> void:
	var panel := _hud.task_list_panel.get_global_rect()
	var bottom := (_hud._root.get_node("BottomBar") as Control).get_global_rect()
	_check(panel.end.y < bottom.position.y, "task strip sits above the tools with a visible gap")
	_check(_hud.is_pointer_over_ui(panel.get_center()), "task strip participates in authoritative world-input guard")
	_check(_hud.task_list_container.get_child_count() == 10, "two permanent plus eight live flag cards are rendered")
	_check(_hud.get_marker_card(_markers[0].get_instance_id()).get_dot_count() == 5, "rendered quarry card shows five assigned worker dots")
	_check(_hud.general_task_card.get_dot_count() == 1 and _hud.idle_task_card.get_dot_count() == 2,
		"rendered general and idle cards show disjoint unassigned populations")
	var bar := _hud.task_list_scroll.get_h_scroll_bar()
	_check(bar.visible and bar.max_value > bar.page, "many cards overflow through a horizontal scrollbar")
	_check(_hud.task_list_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "one-row strip cannot produce a vertical scrollbar")
	_check(_hud.task_list_scroll.mouse_force_pass_scroll_events == false, "wheel events at the strip boundary cannot bubble to the camera")


func _test_strip_input() -> void:
	var point := _hud.general_task_card.get_global_rect().get_center()
	_player.set_mode(PlayerController.Mode.SELECT)
	_player.set_selected_workers([_workers[6]])
	await _click(point)
	_check(not _player.is_dragging_selection and _player.selected_workers.size() == 1,
		"left-clicking a task card cannot start a world marquee or clear selection")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(_workers[6].state == WorkerAI.State.IDLE and not _workers[6].is_moving,
		"right-clicking a task card cannot issue a world Direct Move")
	var markers_before := _world.get_task_markers().size()
	_player.set_mode(PlayerController.Mode.MINE)
	await _click(point)
	_check(_world.get_task_markers().size() == markers_before, "task-card click cannot leak a Mine order into terrain")
	_player.select_block(C.BlockType.STONE)
	var rotation := _player.block_rotation
	var zoom := _rig._target_zoom
	var start_scroll := _hud.task_list_scroll.scroll_horizontal
	await _wheel(point)
	_check(_hud.task_list_scroll.scroll_horizontal > start_scroll, "mouse wheel scrolls horizontally through real task cards")
	_check(_player.block_rotation == rotation, "wheel over task strip does not rotate Build preview")
	_check(is_equal_approx(_rig._target_zoom, zoom), "wheel over task strip does not zoom RTS camera")
	_hud.task_list_scroll.scroll_horizontal = 100000
	await _frames()
	var end_scroll := _hud.task_list_scroll.scroll_horizontal
	await _wheel(point)
	_check(_hud.task_list_scroll.scroll_horizontal == end_scroll \
		and _player.block_rotation == rotation and is_equal_approx(_rig._target_zoom, zoom),
		"wheel at the far scroll boundary stays owned by GUI")
	_hud.task_list_scroll.scroll_horizontal = 0
	_player.set_mode(PlayerController.Mode.SELECT)
	await _frames()


func _test_marquee_release() -> void:
	var start := Vector2(960, 320) # Empty viewport space, away from HUD and offscreen units.
	var finish := _hud.task_list_panel.get_global_rect().get_center()
	root.push_input(_motion(start), true)
	root.push_input(_button(start, true), true)
	await _frames()
	root.push_input(_motion(finish, true), true)
	await _frames()
	_check(_player.is_dragging_selection, "a real drag begins outside the task strip")
	root.push_input(_button(finish, false), true)
	await _frames()
	_check(not _player.is_dragging_selection and not _player._selection_box.visible,
		"release over the task strip cancels an active marquee")
	_check(_player.selected_workers.size() == 1 and _workers[6].is_selected,
		"cancelled GUI release preserves the prior unit selection")


func _capture() -> void:
	for index in range(_markers.size() - 1, 1, -1):
		_markers[index].remove_marker()
	_markers.resize(2)
	_markers[0].relocate(Vector3i(9, 0, 8), Vector3i(3, 1, 3))
	_markers[1].relocate(Vector3i(3, 0, 12), Vector3i(3, 1, 3))
	for index in range(5):
		_workers[index].reset_to(Vector3i(6 + index % 3, 0, 8 + index / 3))
		_world.get_node("TaskManager").assign_marker(_workers[index], _markers[0])
		_workers[index]._attach_marker(_markers[0])
	_workers[5].reset_to(Vector3i(5, 0, 10))
	_workers[5].state = WorkerAI.State.HAULING
	_workers[6].reset_to(Vector3i(7, 0, 11))
	_workers[7].reset_to(Vector3i(8, 0, 11))
	_player.set_selected_workers([_workers[0], _workers[1], _workers[2]])
	_hud.set_status("Kopalnia: 5 górników · Logistyka: 1 · Bezczynni: 2")
	_hud.refresh_general_cards()
	_hud.task_list_scroll.scroll_horizontal = 0
	await _frames(6)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty(), "actual renderer presents the dark task cards and gold worker dots")
	if image != null and not image.is_empty() and "--capture" in OS.get_cmdline_user_args():
		_check(image.save_png("res://output/task-cards.png") == OK, "captures a real Godot task-card demonstrator")
