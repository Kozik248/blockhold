extends "res://tests/blueprint_history_input_test.gd"
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(true)
	var source := Vector3i(7, 1, 7)
	var entries: Array = [{"cell": Vector3i.ZERO, "block": int(C.BlockType.LARGE_BLOCK), "rotation": 0},
		{"cell": Vector3i(0, 1, 0), "block": int(C.BlockType.STONE), "rotation": 0},
		{"cell": Vector3i(3, 0, 0), "block": int(C.BlockType.STOCKPILE), "rotation": 1}]
	world.place_blueprint_design(source, entries)
	world._register_block(Vector3i(11, 1, 7), C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(7.5, 1, 8)), 35.0, -45.0, 23.0, true)
	await process_frame
	await process_frame
	var tool := player.get_node("BlueprintLibraryTool")
	await _click(tool.toggle)
	await _click(tool.select_button)
	var camera := root.get_camera_3d()
	var centers: Array[Vector3] = [Vector3(8, 1.5, 7.5), Vector3(7.5, 2.5, 7.5), Vector3(10.5, 1.5, 7.5), Vector3(11.5, 1.5, 7.5)]
	var rect := Rect2(camera.unproject_position(world.to_global(centers[0])), Vector2.ZERO)
	for center: Vector3 in centers: rect = rect.expand(camera.unproject_position(world.to_global(center)))
	rect = rect.grow(12)
	await _motion(rect.position)
	await _mouse(rect.position, true)
	await _motion(rect.end)
	await _mouse(rect.end, false)
	_check(tool.captured.size() == 4 and tool.captured_targets.size() == 3, "mixed real marquee distinguishes completed prefab from three movable plans")
	tool.scroll.ensure_control_visible(tool.move_plans_button)
	await process_frame
	await _click(tool.move_plans_button)
	_check(tool.move_targets.size() == 3 and tool.previews.size() == 3 and world.blueprint_states.size() == 3, "Move selection starts full preview while leaving source intact")
	await _key(KEY_R)
	_check(tool.turns == 1 and tool.rotated_entries == Library.rotated(entries, 1), "actual R rotates whole move preview")
	var destination := Vector3i(3, 1, 10)
	var point := camera.unproject_position(world.to_global(Vector3(destination) + Vector3(0.5, 0.01, 0.5)))
	await _motion(point)
	_check(tool.preview_valid and tool.preview_cell == destination, "hover validates destination with original group virtually removed")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/blueprint-move-preview.png")
	await _mouse(point, true)
	await _mouse(point, false)
	_check(world.blueprint_states.size() == 3 and not world.has_blueprint(source) and tool.placing.is_empty() and tool.move_targets.is_empty(), "actual click moves group once and closes move tool")
	_check(world.get_voxel_material(Vector3i(11, 1, 7)) == C.BlockType.STONE, "completed selected construction stays in original place")
	await _shortcut(KEY_Z)
	_check(world.has_blueprint(source) and world.blueprint_states.size() == 3, "Ctrl+Z restores original selected plans")
	await _shortcut(KEY_Y)
	_check(world.has_blueprint(destination) and not world.has_blueprint(source), "Ctrl+Y reapplies rotated move")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.has_blueprint(destination) and world.blueprint_states.size() == 3, "moved group survives actual world load")
	root.size = Vector2i(1280, 720)
	await _click(tool.toggle)
	await process_frame
	_check(root.get_visible_rect().encloses(tool.panel.get_global_rect()) and not tool.panel.get_global_rect().intersects(player._hud.task_list_panel.get_global_rect()), "scrolling move controls retain 720p panel bounds")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/blueprint-move.png")
	print("%s: blueprint move input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
