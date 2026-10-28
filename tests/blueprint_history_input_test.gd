extends "res://tests/blueprint_library_input_test.gd"
func _shortcut(key: Key, shift: bool = false, wait: bool = true) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.ctrl_pressed = true
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)
	if wait:
		await process_frame
		await physics_frame
		await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(true)
	var a := Vector3i(7, 1, 7)
	var b := a + Vector3i.RIGHT
	_check(world.place_bulk_blueprints([a, b], C.BlockType.STONE) == 2, "input fixture creates one planned line")
	var first_id: int = world.get_construction_id(a, true)
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(7.5, 1, 8)), 35.0, -45.0, 23.0, true)
	await process_frame
	await process_frame
	var tool := player.get_node("BlueprintLibraryTool")
	await _click(tool.toggle)
	_check(not tool.undo_button.disabled and tool.redo_button.disabled, "history buttons reflect one unbuilt planning operation")
	await _click(tool.undo_button)
	_check(world.blueprint_states.is_empty() and not tool.redo_button.disabled, "actual Undo click removes whole planned line")
	await _click(tool.redo_button)
	_check(world.blueprint_states.size() == 2 and world.get_construction_id(a, true) != first_id, "actual Redo click restores line with new IDs")
	await _shortcut(KEY_Z)
	_check(world.blueprint_states.is_empty(), "actual Ctrl+Z queues planning undo through physics")
	await _shortcut(KEY_Y)
	_check(world.blueprint_states.size() == 2, "actual Ctrl+Y restores planning group")
	await _click(tool.name_edit)
	await _shortcut(KEY_Z)
	_check(world.blueprint_states.size() == 2, "Ctrl+Z in name editor cannot mutate world plans")
	tool.name_edit.release_focus()
	await _click(tool.select_button)
	var camera := root.get_camera_3d()
	var left := camera.unproject_position(world.to_global(Vector3(a) + Vector3.ONE * 0.5))
	var right := camera.unproject_position(world.to_global(Vector3(b) + Vector3.ONE * 0.5))
	var rect := Rect2(left, right - left).abs().grow(12)
	await _motion(rect.position)
	await _mouse(rect.position, true)
	await _motion(rect.end)
	await _mouse(rect.end, false)
	_check(tool.captured_targets.size() == 2 and not tool.cancel_plans_button.disabled, "real marquee captures stable handles for whole planned prefabs")
	tool.scroll.ensure_control_visible(tool.cancel_plans_button)
	for frame in range(3): await process_frame
	_check(tool.scroll.get_global_rect().encloses(tool.cancel_plans_button.get_global_rect()), "cancel control is actually visible after ordinary scrolling")
	await _click(tool.cancel_plans_button)
	_check(world.blueprint_states.is_empty() and tool.captured_targets.is_empty(), "real Cancel selected plans removes exact group and clears selection")
	tool.scroll.ensure_control_visible(tool.undo_button)
	for frame in range(3): await process_frame
	await _click(tool.undo_button)
	_check(world.blueprint_states.size() == 2, "Undo restores canceled group")
	world.place_blueprint(Vector3i(4, 1, 10))
	world.place_blueprint(Vector3i(5, 1, 10))
	await _shortcut(KEY_Z, false, false)
	await _shortcut(KEY_Z, false, false)
	await process_frame
	await physics_frame
	await process_frame
	_check(world.blueprint_states.size() == 2, "two shortcuts before physics undo two distinct operations without dropping first request")
	await _shortcut(KEY_Z, true)
	_check(world.blueprint_states.size() == 3, "Ctrl+Shift+Z redoes latest operation")
	await _shortcut(KEY_Y)
	_check(world.blueprint_states.size() == 4, "remaining redo restores preceding operation")
	_check(root.get_visible_rect().encloses(tool.panel.get_global_rect()) and not tool.panel.get_global_rect().intersects(player._hud.task_list_panel.get_global_rect()), "planning controls fit 720p without overlapping task cards")
	Fixture.set_cell(world, Vector3i(10, 1, 10), C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(10, 1, 10), Vector3i(2, 1, 2))
	await process_frame
	await process_frame
	await process_frame
	_check(is_instance_valid(marker) and player._hud.get_marker_card(marker.get_instance_id()) != null and not tool.panel.get_global_rect().intersects(player._hud.task_list_panel.get_global_rect()) and root.get_visible_rect().encloses(tool.panel.get_global_rect()), "library resizes above taller quarry filter cards in 720p")
	if is_instance_valid(marker): marker.remove_marker()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/blueprint-history.png")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and tool.undo_button.disabled and tool.redo_button.disabled, "load resets visible history controls without removing world plans")
	print("%s: blueprint history input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
