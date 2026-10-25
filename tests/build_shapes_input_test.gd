extends "res://tests/blueprint_library_input_test.gd"
const Shape = preload("res://scripts/system/voxel_build_shape.gd")
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(true)
	var hud := player._hud
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(8, 0, 8)), 35.0, -45.0, 23.0, true)
	await process_frame
	await process_frame
	await _click(hud._category_buttons["Kamień"])
	await _click(hud._block_buttons[C.BlockType.STONE])
	await _click(hud._build_panel.get_node("Margin/Content/Header/Close") if hud._build_panel.has_node("Margin/Content/Header/Close") else hud._build_panel.find_child("Close", true, false))
	_check(player.mode == PlayerController.Mode.BUILD and hud.build_shape_row.visible, "real catalogue selection reveals shape controls")
	await _click(hud.build_shape_buttons[3])
	_check(hud.build_shape == 3 and hud.build_layers_spin.visible, "actual outline button reveals prefab layer control")
	var spin_point := hud.build_layers_spin.get_global_rect().get_center() + Vector2(hud.build_layers_spin.size.x / 2.0 - 7.0, -hud.build_layers_spin.size.y / 4.0)
	await _motion(spin_point)
	await _mouse(spin_point, true)
	await _mouse(spin_point, false)
	hud.build_layers_spin.get_line_edit().release_focus()
	_check(hud.build_layers_spin.value == 2, "actual spin arrow requests two prefab layers")
	var camera := root.get_camera_3d()
	var start := Vector3i(6, 1, 6)
	var finish := Vector3i(9, 1, 8)
	var a := camera.unproject_position(world.to_global(Vector3(start) + Vector3(0.5, 0.01, 0.5)))
	var b := camera.unproject_position(world.to_global(Vector3(finish) + Vector3(0.5, 0.01, 0.5)))
	_check(not hud.is_pointer_over_ui(a) and not hud.is_pointer_over_ui(b), "shape endpoints remain outside GUI")
	await _motion(a)
	await _mouse(a, true)
	await _motion(b)
	_check(player._drag_cells.size() == 20 and player._drag_validity.all(func(ok: bool): return ok), "real outline drag previews twenty supported prefabs")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/build-shapes-preview.png")
	await _mouse(b, false)
	_check(world.blueprint_states.size() == 20 and not world.has_blueprint(Vector3i(7, 1, 7)), "real release creates outline with empty interior")
	var tool := player.get_node("BlueprintLibraryTool")
	var undo := InputEventKey.new()
	undo.keycode = KEY_Z
	undo.physical_keycode = KEY_Z
	undo.ctrl_pressed = true
	undo.pressed = true
	root.push_input(undo, true)
	await process_frame
	await physics_frame
	await process_frame
	_check(world.blueprint_states.is_empty(), "Ctrl+Z treats complete outline as one planning action")
	Fixture.set_cell(world, Vector3i(7, 1, 6), C.BlockType.STONE)
	Fixture.sync(world)
	await _motion(a)
	await _mouse(a, true)
	await _motion(b)
	_check(player._drag_validity.size() == 20 and not player._drag_validity.any(func(ok: bool): return ok), "one blocked footprint colors entire outline invalid")
	await _mouse(b, false)
	_check(world.blueprint_states.is_empty(), "invalid release leaves no partial wall or resource reservation")
	Fixture.set_cell(world, Vector3i(7, 1, 6), C.BlockType.AIR)
	Fixture.sync(world)
	await _click(hud.build_shape_buttons[1])
	await _motion(a)
	await _mouse(a, true)
	await _motion(b)
	await _mouse(b, false)
	_check(world.blueprint_states.size() == 24 and world.has_blueprint(Vector3i(7, 2, 7)), "rectangle selector builds full repeated layer including interior")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.blueprint_states.size() == 24, "shape plans survive checkpoint as ordinary individual prefab records")
	root.size = Vector2i(1280, 720)
	await _click(hud._category_buttons["Kamień"])
	await _click(hud._block_buttons[C.BlockType.STONE])
	await _click(hud._build_panel.find_child("Close", true, false))
	await process_frame
	_check(root.get_visible_rect().encloses(hud.build_shape_row.get_global_rect()) and not hud.build_shape_row.get_global_rect().intersects(hud.task_list_panel.get_global_rect()), "shape controls fit 720p alongside build status")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/build-shapes.png")
	_check(tool != null, "planning history remains integrated after shape load")
	print("%s: build shapes input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
