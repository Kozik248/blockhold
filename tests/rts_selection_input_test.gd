extends SceneTree
## GPU + real root.push_input; run without --headless, optionally -- --capture.

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
var completed := false
var _scene: Node3D
var _world: VoxelWorldManager
var _player: PlayerController
var _hud: MainHUD
var _camera: Camera3D
var _first: WorkerAI
var _second: WorkerAI
var _knight: WorkerAI


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
	return condition


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("FAIL: RTS input suite timed out")
		quit(1)


func _frames(count: int = 3) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw


func _mouse(point: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button as MouseButton
	event.position = point
	event.global_position = point
	event.pressed = pressed
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	return event


func _motion(point: Vector2, held: bool = false) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return event


func _click(point: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	# Press/release are intentionally in one frame: no lost quick clicks.
	root.push_input(_motion(point), true)
	root.push_input(_mouse(point, true, button), true)
	root.push_input(_mouse(point, false, button), true)
	await _frames()


func _point(cell: Vector3i) -> Vector2:
	return _camera.unproject_position(_world.to_global(Vector3(cell) + Vector3(0.5, 1.001, 0.5)))


func _unit_point(worker: WorkerAI) -> Vector2:
	return _camera.unproject_position(worker.to_global(Vector3(0, 0.85, 0)))


func _group_rect() -> Rect2:
	var a := _unit_point(_first)
	var b := _unit_point(_second)
	return Rect2(a.min(b) - Vector2.ONE * 18, (a - b).abs() + Vector2.ONE * 36)


func _begin_drag(rect: Rect2) -> void:
	root.push_input(_motion(rect.position), true)
	root.push_input(_mouse(rect.position, true), true)
	await _frames()
	root.push_input(_motion(rect.end, true), true)
	await _frames()


func _finish_drag(point: Vector2) -> void:
	root.push_input(_mouse(point, false), true)
	await _frames()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: rts_selection_input_test requires a real rendered viewport")
		quit(1)
		return
	_watchdog()
	await _fixture()
	await _test_click_and_marquee()
	await _test_direct_orders()
	await _test_gesture_cancellation()
	await _test_existing_tools()
	await _capture()
	paused = false
	current_scene = null
	_scene.free()
	completed = true
	print("%s: GPU RTS selection input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _fixture() -> void:
	root.size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_scene = Fixture.create(self, true)
	current_scene = _scene
	_world = _scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_world.enable_controls = true
	_player = _scene.get_node("PlayerController") as PlayerController
	_player.set_physics_process(true)
	_hud = _scene.get_node("MainHUD") as MainHUD
	_scene.get_node("HUD").hide()
	var rig := _scene.get_node("CameraBase") as RTSCameraController
	rig.set_process(false)
	_first = _world.get_workers()[0]
	_first.reset_to(Vector3i(4, 0, 5))
	_second = Fixture.extra_worker(_world, Vector3i(7, 0, 5), true)
	_knight = Fixture.extra_worker(_world, Vector3i(11, 0, 6), true)
	_second.autonomy_enabled = false
	_knight.autonomy_enabled = false
	_knight.role = WorkerAI.Role.KNIGHT
	_knight._apply_role_visual()
	_camera = Camera3D.new()
	_camera.name = "RTSInputCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 21.0
	_camera.far = 150.0
	_scene.add_child(_camera)
	var center := Vector3(8, 1, 8)
	_camera.global_position = center + Vector3(10, 16, 20)
	_camera.look_at(center)
	_camera.current = true
	await _frames()


func _test_click_and_marquee() -> void:
	_check(_player.mode == PlayerController.Mode.SELECT, "game starts in the selection tool")
	await _click(_unit_point(_first))
	_check(_player.selected_workers.size() == 1 and _first.is_selected,
		"quick real LPM click selects a worker despite its collision layer zero")
	_check(_world.get_task_markers().is_empty(), "worker selection does not create a Mine flag")
	await _click(_unit_point(_knight))
	_check(_player.selected_workers.size() == 1 and _knight.is_selected and not _first.is_selected,
		"clicking a knight replaces the civilian selection")
	var rect := _group_rect()
	await _begin_drag(rect)
	if not _player.is_dragging_selection:
		printerr("Selection diagnostic: rect=%s ui=%s mode=%d point_order=%d" % [str(rect),
			str(_hud.is_pointer_over_ui(rect.position)), _player.mode, _player._unit_point_order])
	_check(_player.is_dragging_selection and _player._selection_box.visible,
		"dragging empty terrain renders the marquee")
	_check(_player._selection_box.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"green rectangle never steals world release input")
	await _finish_drag(rect.end)
	_check(not _player.is_dragging_selection and not _player._selection_box.visible,
		"mouse release hides and ends the marquee")
	_check(_player.selected_workers.size() == 2 and _first.is_selected and _second.is_selected and not _knight.is_selected,
		"rectangle release selects just the two enclosed own workers")
	await _begin_drag(Rect2(rect.end, -rect.size))
	await _finish_drag(rect.position)
	_check(_player.selected_workers.size() == 2, "reverse-direction real drag selects the same pair")
	var empty_point := Vector2(-1, -1)
	for cell: Vector3i in [Vector3i(14, 0, 3), Vector3i(14, 0, 10), Vector3i(3, 0, 14)]:
		var candidate := _point(cell)
		if not _hud.is_pointer_over_ui(candidate):
			empty_point = candidate
			break
	_check(empty_point.x >= 0, "empty-terrain click is outside every visible HUD panel")
	await _click(empty_point)
	_check(_player.selected_workers.is_empty(), "single empty-terrain click clears selection")
	_check(_world.get_task_markers().is_empty(), "default terrain click is no longer single-block mining")
	# A wall on the sight ray must not allow single-click picking through it.
	var worker_position := _first.global_position
	var toward_camera := (_camera.global_position - worker_position).normalized()
	var wall_center := worker_position + Vector3.UP * 0.85 + toward_camera * 2.0
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 1.2
	shape.shape = box
	wall.add_child(shape)
	_scene.add_child(wall)
	wall.global_position = wall_center
	await _frames()
	await _click(_unit_point(_first))
	_check(_player.selected_workers.is_empty(), "analytical worker picking respects terrain occlusion")
	wall.free()
	await _frames()


func _test_direct_orders() -> void:
	var original_queries: int = _first.polling_metrics.path_queries
	await _click(_point(Vector3i(14, 0, 13)), MOUSE_BUTTON_RIGHT)
	_check(not _first.is_moving and _first.polling_metrics.path_queries == original_queries,
		"SELECT PPM with zero selection cannot fall through to legacy first-worker control")
	_player.set_selected_workers([_first, _second])
	var a := _first.global_position
	var b := _second.global_position
	var target := Vector3i(13, 0, 12)
	await _click(_point(target), MOUSE_BUTTON_RIGHT)
	_check(_first.state == WorkerAI.State.DIRECT_MOVE and _second.state == WorkerAI.State.DIRECT_MOVE,
		"real PPM terrain click dispatches direct movement to every selected worker")
	_check(_first._path.back() != _second._path.back() and (_first._path.back() == target or _second._path.back() == target)
		and Vector3(_first._path.back()).distance_to(Vector3(target)) <= 1.0 and Vector3(_second._path.back()).distance_to(Vector3(target)) <= 1.0,
		"both selected units receive separate close support cells around clicked target")
	_check(not _knight.is_moving, "unselected population receives no direct order")
	await _frames(12)
	_check(_first.global_position.distance_to(a) > 0.05 and _second.global_position.distance_to(b) > 0.05,
		"both selected capsules actually move through Jolt")
	_check(_player.selected_workers.size() == 2 and _first.is_selected and _second.is_selected,
		"RMB command preserves selection rings")
	_first.reset_to(Vector3i(4, 0, 5))
	_second.reset_to(Vector3i(7, 0, 5))
	_player.set_selected_workers([_first])
	await _frames()
	var button := _hud._tool_buttons[MainHUD.SELECT] as Control
	await _click(button.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_check(not _first.is_moving, "PPM over GUI cannot issue a terrain order behind it")


func _test_gesture_cancellation() -> void:
	_player.set_mode(PlayerController.Mode.SELECT)
	_player.set_selected_workers([_knight])
	var rect := _group_rect()
	await _begin_drag(rect)
	var button := _hud._tool_buttons[MainHUD.SELECT] as Control
	await _finish_drag(button.get_global_rect().get_center())
	_check(not _player.is_dragging_selection and not _player._selection_box.visible,
		"release consumed by GUI cancels the active marquee")
	_check(_player.selected_workers.size() == 1 and _knight.is_selected,
		"cancelled GUI release preserves the earlier selection")
	await _begin_drag(rect)
	root.focus_exited.emit()
	await _finish_drag(rect.end)
	_check(not _player.is_dragging_selection and not _player._selection_box.visible and _knight.is_selected,
		"focus loss clears the gesture before a stale release")
	await _begin_drag(rect)
	var flow := _scene.get_node("GameFlowManager") as GameFlowManager
	_check(flow.pause_game(), "pause is allowed during marquee drag")
	root.push_input(_mouse(rect.end, false), true)
	_check(flow.resume_game(), "simulation resumes after the cancelled selection gesture")
	await _frames()
	_check(not _player.is_dragging_selection and not _player._selection_box.visible and _knight.is_selected,
		"release during pause cannot apply a selection on resume")
	await _begin_drag(rect)
	_player.set_mode(PlayerController.Mode.QUARRY)
	await _finish_drag(rect.end)
	_check(not _player.is_dragging_selection and not _player._selection_box.visible,
		"switching tools cancels an in-progress marquee")
	_player.set_mode(PlayerController.Mode.SELECT)
	await _begin_drag(rect)
	_world.world_reset.emit()
	await _finish_drag(rect.end)
	_check(_player.selected_workers.is_empty() and not _player.is_dragging_selection,
		"world reset clears both the selected population and pending selection input")


func _test_existing_tools() -> void:
	# The additional Mine button preserves explicit tree/single mining orders.
	Fixture.set_cell(_world, Vector3i(10, 1, 10), C.BlockType.STONE)
	Fixture.sync(_world)
	_player.set_mode(PlayerController.Mode.MINE)
	await _click(_point(Vector3i(10, 1, 10)))
	_check(_world.get_task_markers().size() == 1,
		"explicit Mine tool still places a persistent single-block mining flag")
	if not _world.get_task_markers().is_empty():
		var marker := _world.get_task_markers()[0]
		var flag_point := _camera.unproject_position(marker.global_position + Vector3(0.3, 0.95, 0))
		_player.set_mode(PlayerController.Mode.SELECT)
		await _click(flag_point)
		_check(_hud._quarry_panel.visible, "persistent flags are still editable from the selection tool")
		_player._cancel_quarry()
		marker.remove_marker()
	await _frames()
	_player.select_block(C.BlockType.STONE)
	var cell := Vector3i(3, 1, 12)
	var point := _camera.unproject_position(_world.to_global(Vector3(cell) + Vector3(0.5, 0.001, 0.5)))
	await _click(point)
	_check(_world.has_blueprint(cell), "real quick LPM still commits a blueprint in Build mode")
	_check(not _player.is_dragging_selection and not _player._selection_box.visible,
		"Build input does not create a competing selection rectangle")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(_player.mode == PlayerController.Mode.SELECT,
		"PPM exits Build back to the new default RTS selection mode")


func _capture() -> void:
	_player.set_mode(PlayerController.Mode.SELECT)
	_first.reset_to(Vector3i(6, 0, 8))
	_second.reset_to(Vector3i(9, 0, 8))
	_knight.reset_to(Vector3i(12, 0, 9))
	_knight.role = WorkerAI.Role.KNIGHT
	_knight._apply_role_visual()
	_player.set_selected_workers([_first, _second, _knight])
	await _frames()
	var min_point := _unit_point(_first).min(_unit_point(_second)).min(_unit_point(_knight))
	var max_point := _unit_point(_first).max(_unit_point(_second)).max(_unit_point(_knight))
	var rect := Rect2(min_point - Vector2.ONE * 26, max_point - min_point + Vector2.ONE * 52)
	await _begin_drag(rect)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty(), "real renderer presents the RTS marquee and unit rings")
	if image != null and not image.is_empty() and "--capture" in OS.get_cmdline_user_args():
		_check(image.save_png("res://output/rts-selection.png") == OK,
			"engine captures the actual selection demonstrator")
	await _finish_drag(rect.end)
