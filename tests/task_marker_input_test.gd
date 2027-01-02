extends SceneTree
## GPU/real-input verification: omit --headless, use --audio-driver Dummy.

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const FIRST := Vector3i(20, 4, 23)
const SECOND := Vector3i(29, 4, 23)
var checks := 0
var failures := 0
var completed := false
var _scene: Node3D
var _world: VoxelWorldManager
var _player: PlayerController
var _hud: MainHUD
var _camera: Camera3D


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
		printerr("FAIL: marker input suite timed out")
		quit(1)


func _frames(count: int = 3) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw


func _mouse(point: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	return event


func _motion(point: Vector2, held: bool = false) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return event


func _click(point: Vector2) -> void:
	root.push_input(_motion(point), true)
	root.push_input(_mouse(point, true), true)
	root.push_input(_mouse(point, false), true)
	await _frames()


func _control_click(control: Control) -> void:
	await _click(control.get_global_rect().get_center())


func _point(cell: Vector3i) -> Vector2:
	return _camera.unproject_position(_world.to_global(Vector3(cell) + Vector3(0.5, 1.001, 0.5)))


func _flag_point(marker: TaskMarker3D) -> Vector2:
	return _camera.unproject_position(marker.global_position + Vector3(0.3, 0.95, 0))


func _quarry_control(path: String) -> Control:
	return _hud._quarry_panel.get_node("Content/" + path) as Control


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: task_marker_input_test requires a real rendered viewport")
		quit(1)
		return
	_watchdog()
	root.size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _fixture()
	var first := await _create_marker(FIRST)
	var second := await _create_marker(SECOND)
	if _check(first != null and second != null and first != second, "two separate player-created flags persist in one world"):
		await _test_context_assignment(first)
		await _test_pick_and_allocation(first)
		await _test_queued_edits_cancel(first)
		await _test_move_and_cancel(first)
		await _test_edge_drag(first)
		await _test_delete(second)
		await _test_build_and_ui_guard(first)
		await _capture(first)
	current_scene = null
	_scene.free()
	completed = true
	print("%s: GPU task marker input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _fixture() -> void:
	_scene = Fixture.create(self)
	current_scene = _scene
	_world = _scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_world.enable_controls = true
	_player = _scene.get_node("PlayerController") as PlayerController
	_player.set_physics_process(true)
	_hud = _scene.get_node("MainHUD") as MainHUD
	for worker: WorkerAI in _world.get_workers(false):
		worker.hide()
	_scene.get_node("HUD").hide()
	for z in range(18, 30):
		for x in range(16, 35):
			for y in range(5):
				Fixture.set_cell(_world, Vector3i(x, y, z), C.BlockType.STONE)
	Fixture.sync(_world)
	var rig := _scene.get_node("CameraBase") as RTSCameraController
	rig.controls_enabled = false
	rig.set_process(false)
	_camera = Camera3D.new()
	_camera.name = "TaskMarkerTestCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 23.0
	_camera.far = 200.0
	_scene.add_child(_camera)
	var center := _world.to_global(Vector3(25.0, 4.0, 24.0))
	_camera.global_position = center + Vector3(14, 22, 22)
	_camera.look_at(center)
	_camera.current = true
	await _frames()


func _create_marker(anchor: Vector3i) -> TaskMarker3D:
	await _control_click(_hud._tool_buttons[MainHUD.QUARRY])
	_check(_player.mode == PlayerController.Mode.QUARRY, "real Bottom Bar click selects the quarry tool")
	await _click(_point(anchor))
	if not _check(_hud._quarry_panel.visible, "terrain click opens the editable quarry preview"):
		return null
	var size := _hud.get_quarry_size()
	var preview := _player._marker.get_node("FlagPreview") as Node3D
	var expected := Vector3(anchor) + Vector3(size.x * 0.5, 1, size.z * 0.5)
	_check(preview.position.is_equal_approx(expected), "uncommitted preview flag is centered on top of the actual HUD dimensions")
	_check(preview.find_children("*", "CollisionShape3D").is_empty(), "flag preview adds no picking or navigation collider")
	await _control_click(_quarry_control("Actions/Confirm"))
	var found: TaskMarker3D
	for marker: TaskMarker3D in _world.get_task_markers():
		if marker.anchor == anchor:
			found = marker
	_check(found != null, "real Confirm input creates a persistent flag at the selected voxel")
	return found


func _test_context_assignment(marker: TaskMarker3D) -> void:
	var context_camera_transform := _camera.global_transform
	var first := _world.get_node("WorkerAI") as WorkerAI
	first.show()
	first.reset_to(Vector3i(19, 4, 26))
	var second := Fixture.extra_worker(_world, Vector3i(21, 4, 27))
	var knight := Fixture.extra_worker(_world, Vector3i(23, 4, 27))
	knight.role = WorkerAI.Role.KNIGHT
	knight.autonomy_enabled = false
	knight._apply_role_visual()
	_player.set_mode(PlayerController.Mode.SELECT)
	_player.set_selected_workers([first, second, knight])
	await _frames()
	var point := _flag_point(marker)
	if _hud.is_pointer_over_ui(point):
		var right := _camera.global_basis.x
		_camera.global_position += right
		var dx := _flag_point(marker).x - point.x
		if absf(dx) > 0.001:
			_camera.global_position += right * ((_hud.unit_orders_panel.get_global_rect().end.x + 40.0 - point.x) / dx - 1.0)
		point = _flag_point(marker)
	_check(not _hud.is_pointer_over_ui(point), "context flag remains visible outside the responsive unit panel")
	root.push_input(_motion(point), true)
	for pressed: bool in [true, false]:
		var event := _mouse(point, pressed)
		event.button_index = MOUSE_BUTTON_RIGHT
		event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
		root.push_input(event, true)
	await _frames()
	_check(first.assigned_marker() == marker and second.assigned_marker() == marker,
		"actual PPM flag ray assigns every selected civilian")
	_check(first.state != WorkerAI.State.DIRECT_MOVE and second.state != WorkerAI.State.DIRECT_MOVE,
		"flag context order has priority over terrain DIRECT_MOVE")
	_check(knight.assigned_marker() == null and not knight.is_moving,
		"mixed selection does not convert its knight into a quarry worker or terrain mover")
	_check(marker.assigned_workers.size() == 2 and marker.get_node("WorkerCount").text == "Górnicy: 2",
		"flag Label3D mirrors actual live context assignment")
	_check(_player.selected_workers.size() == 3 and first.is_selected and second.is_selected,
		"context assignment preserves selected unit rings")
	_player.set_mode(PlayerController.Mode.QUARRY)
	var repeat := _mouse(point, true)
	repeat.button_index = MOUSE_BUTTON_RIGHT
	repeat.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(repeat, true)
	await _frames()
	_check(_player.mode == PlayerController.Mode.SELECT and first.assigned_marker() == marker,
		"PPM on flag also routes the selected team while canceling a previously active tool")
	_check(marker.assigned_workers.size() == 2 and marker.get_node("WorkerCount").text == "Górnicy: 2",
		"repeated real context input never duplicates selected worker membership")
	_player.clear_selection()
	# PPM with no selected units never triggers legacy first-worker assignment.
	var count := marker.assigned_workers.size()
	var event := _mouse(point, true)
	event.button_index = MOUSE_BUTTON_RIGHT
	event.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(event, true)
	await _frames()
	_check(marker.assigned_workers.size() == count, "empty-selection PPM cannot assign a hidden default worker")
	_camera.global_transform = context_camera_transform


func _test_pick_and_allocation(marker: TaskMarker3D) -> void:
	await _click(_flag_point(marker))
	_check(_hud._quarry_panel.visible and _quarry_control("Actions/Delete").visible
		and not _quarry_control("Actions/Confirm").visible, "picking the 3D flag opens editing and Delete rather than creating a new quarry")
	_check(_quarry_control("Workers").get_node_or_null("Plus") == null
		and _quarry_control("Workers").get_node_or_null("Minus") == null,
		"allocation UI has a live worker count and no plus/minus capacity controls")
	_check(_quarry_control("Workers/Value").text == "Górnicy: 2",
		"panel mirrors the actual two assigned civilians")
	var old_volume := marker.volume
	var slider := _hud._sliders[0]
	var rect := slider.get_global_rect()
	await _click(Vector2(rect.position.x + 1, rect.get_center().y))
	_check(marker.volume.x == 3 and _hud._sliders[0].min_value == 3
		and _hud._sliders[2].min_value == 3,
		"actual quarry sliders refuse width/length below the 3x3 spiral minimum")
	await _click(Vector2(rect.position.x + rect.size.x * 0.18, rect.get_center().y))
	_check(marker.volume.x != old_volume.x and marker.volume.x == _hud.get_quarry_size().x,
		"real slider input resizes both persistent volume and yellow preview")
	_check(marker.volume_bounds.size == Vector3(marker.volume), "visible volume bounds follow edited slider values")
	await _control_click(_quarry_control("Actions/Cancel"))
	_check(not _hud._quarry_panel.visible and _world.get_task_markers().size() == 2,
		"Close dismisses the panel while preserving both quarry orders")


func _start_drag(marker: TaskMarker3D) -> void:
	var point := _flag_point(marker)

	root.push_input(_motion(point), true)
	root.push_input(_mouse(point, true), true)
	await _frames()


func _test_queued_edits_cancel(marker: TaskMarker3D) -> void:
	await _click(_flag_point(marker))
	var old_volume := marker.volume
	var point := Vector2.ZERO
	var rect := _hud._sliders[0].get_global_rect()
	point = Vector2(rect.position.x + rect.size.x * 0.34, rect.get_center().y)
	root.push_input(_motion(point), true)
	root.push_input(_mouse(point, true), true)
	root.push_input(_mouse(point, false), true)
	_check(marker.volume == old_volume,
		"GUI edits remain pending until a physics tick rather than mutating marker state inside input")
	root.focus_exited.emit()
	await _frames()
	_check(marker.volume == old_volume,
		"focus loss discards pending volume edits before their physics commit")
	_check(_hud.get_quarry_size() == old_volume,
		"cancelled pending edits restore the actual marker values in the displayed panel")


func _test_edge_drag(marker: TaskMarker3D) -> void:
	var original_anchor := marker.anchor
	var original_volume := marker.volume
	var camera_transform := _camera.global_transform
	for z in range(18, 30):
		for x in range(52, 64):
			for y in range(5):
				Fixture.set_cell(_world, Vector3i(x, y, z), C.BlockType.STONE)
	Fixture.sync(_world)
	marker.relocate(Vector3i(54, 4, 23))
	marker.set_volume(Vector3i(8, 3, 3))
	var center := _world.to_global(Vector3(58.0, 4.0, 23.5))
	_camera.global_position = center + Vector3(14, 22, 22)
	_camera.look_at(center)
	await _frames()
	var initial_pointer := _flag_point(marker)
	await _start_drag(marker)
	var offset := _player._marker_grab_offset
	var edge := Vector3i(62, 4, 23)
	var point := _point(edge)
	root.push_input(_motion(point, true), true)
	await _frames()
	var expected := TaskMarker3D.normalize_anchor(edge + offset, true)
	_check(marker.anchor == expected and marker.volume.x >= 3
		and marker.anchor.x + marker.volume.x <= _world.SIZE_X,
		"array-edge drag preserves the centered flag grab offset and an in-bounds safe quarry")
	var back := Vector3i(54, 4, 23)
	point = initial_pointer
	root.push_input(_motion(point, true), true)
	await _frames()
	_check(marker.anchor == back and marker.volume == Vector3i(8, 3, 3),
		"moving away from the edge in the same gesture restores its intended full volume")
	_check(marker.anchor == Vector3i(54, 4, 23),
		"returning to the exact original press point after moving does not leave the flag at the far endpoint")
	root.push_input(_mouse(point, false), true)
	await _frames()
	_check(not _player.is_dragging_marker, "edge round-trip release leaves no held marker gesture")
	marker.relocate(original_anchor)
	marker.set_volume(original_volume)
	_camera.global_transform = camera_transform
	await _frames()


func _test_move_and_cancel(marker: TaskMarker3D) -> void:
	var before := marker.anchor
	var old_revision := marker.revision
	var destination := Vector3i(23, 4, 21)
	await _start_drag(marker)
	var expected := destination + _player._marker_grab_offset
	root.push_input(_motion(_point(destination), true), true)
	await _frames()
	_check(marker.anchor == expected and marker.revision > old_revision,
		"held LPM and actual cursor motion translate the flag in integer terrain coordinates")
	_check(marker.volume_bounds.position == Vector3(expected - Vector3i(0, marker.volume.y - 1, 0)),
		"drag updates the quarry volume and resets its iterator revision")
	root.push_input(_mouse(_point(destination), false), true)
	await _frames()
	_check(_world.get_task_markers().size() == 2 and marker.anchor != before, "release keeps the relocated existing flag without duplicating it")
	await _start_drag(marker)
	var stable := marker.anchor
	root.push_input(_mouse(Vector2(40, 180), false), true)
	root.push_input(_motion(_point(Vector3i(26, 4, 21)), true), true)
	await _frames()
	_check(marker.anchor == stable, "release over UI ends the flag drag so later held motion cannot move the zone")
	await _start_drag(marker)
	root.focus_exited.emit()
	root.push_input(_motion(_point(Vector3i(26, 4, 21)), true), true)
	await _frames()
	_check(marker.anchor == stable, "focus loss clears the marker gesture before subsequent motion")
	root.push_input(_mouse(_flag_point(marker), false), true)
	await _start_drag(marker)
	var flow := _scene.get_node("GameFlowManager") as GameFlowManager
	_check(flow.pause_game() and paused, "game flow pauses during an active flag drag")
	root.push_input(_mouse(_point(Vector3i(26, 4, 21)), false), true)
	_check(flow.resume_game() and not paused, "the pause panel restores simulation")
	await _frames()
	_check(marker.anchor == stable, "release during pause cannot later translate a resumed flag")


func _test_delete(marker: TaskMarker3D) -> void:
	await _click(_flag_point(marker))
	var anchor := marker.anchor
	await _control_click(_quarry_control("Actions/Delete"))
	_check(_world.get_task_markers().size() == 1, "real Delete removes only the selected persistent flag")
	for remaining: TaskMarker3D in _world.get_task_markers():
		_check(remaining.anchor != anchor, "deleting one flag cannot silently remove the other zone")


func _test_build_and_ui_guard(marker: TaskMarker3D) -> void:
	var before := _world.blueprint_states.size()
	_player.select_block(C.BlockType.STONE)
	var start := Vector3i(18, 5, 20)
	var end := start + Vector3i.RIGHT * 3
	var point := _camera.unproject_position(_world.to_global(Vector3(start) + Vector3(0.5, 0.001, 0.5)))
	var endpoint := _camera.unproject_position(_world.to_global(Vector3(end) + Vector3(0.5, 0.001, 0.5)))
	root.push_input(_motion(point), true)
	root.push_input(_mouse(point, true), true)
	await _frames()
	root.push_input(_motion(endpoint, true), true)
	await _frames()
	root.push_input(_mouse(endpoint, false), true)
	await _frames()
	_check(_world.blueprint_states.size() == before + 4, "line building still receives terrain drag input alongside persistent flag picking")
	await _click(_flag_point(marker))
	before = _world.blueprint_states.size()
	await _control_click(_quarry_control("Workers/Value"))
	_check(_world.blueprint_states.size() == before and not _player.is_dragging_build,
		"worker-count UI input cannot place or begin a blueprint behind the panel")


func _capture(marker: TaskMarker3D) -> void:
	await _click(_flag_point(marker))
	if "--capture" in OS.get_cmdline_user_args():
		var worker := Fixture.extra_worker(_world, marker.anchor + Vector3i.LEFT)
		worker.show()
		var manager := _world.get_node("TaskManager") as TaskManager
		if manager.assign_marker(worker, marker):
			worker._attach_marker(marker)
		_check(_hud._quarry_assigned == 3,
			"the rendered panel and central flag show three actual assigned civilians")
	await _frames()
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty(), "GPU renders the flag and translucent volume in the world")
	if image != null and not image.is_empty() and "--capture" in OS.get_cmdline_user_args():
		_check(image.save_png("res://output/task-marker-assignment.png") == OK, "the actual engine exports the marker/editor demonstrator")
