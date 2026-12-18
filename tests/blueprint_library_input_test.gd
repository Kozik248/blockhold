extends SceneTree
const Native = preload("res://tests/native_window_input.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Library = preload("res://scripts/system/blueprint_library.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _mouse(point: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _click(control: Control) -> void:
	# Wait for the newly opened library to lay out its scrollable controls.
	root.grab_focus()
	await process_frame
	await RenderingServer.frame_post_draw
	var target := Native.route(control.get_viewport(), control.get_global_rect().get_center())
	Native.warp(target)
	await process_frame
	Native.motion(target)
	await process_frame
	for pressed: bool in [true, false]:
		Native.button(target, pressed)
		await process_frame
		await physics_frame
		await process_frame
func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await physics_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(true)
	world._register_block(Vector3i(7, 1, 7), C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE)
	world._register_block(Vector3i(7, 2, 7), C.BlockType.STAIRS, 1, C.BlockType.STONE)
	_check(world.place_blueprint(Vector3i(9, 1, 7), C.BlockType.STOCKPILE), "source has two completed prefabs and one plan")
	Fixture.sync(world)
	scene.get_node("CameraBase").set_view(world.to_global(Vector3(7.5, 1, 8)), 35.0, -45.0, 23.0, true)
	await process_frame
	await process_frame
	var tool := player.get_node("BlueprintLibraryTool")
	await _click(tool.toggle)
	_check(tool.panel.visible and tool.names.item_count == 0, "real library button opens empty isolated profile")
	await _click(tool.select_button)
	_check(tool.selecting, "library enters capture mode through the visible button")
	var camera := root.get_camera_3d()
	var points: Array[Vector2] = []
	for center: Vector3 in [Vector3(8, 1.5, 7.5), Vector3(7.5, 2.5, 7.5), Vector3(9.5, 1.5, 7.5)]:
		points.append(camera.unproject_position(world.to_global(center)))
	var rect := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points: rect = rect.expand(point)
	rect = rect.grow(12)
	_check(not player._hud.is_pointer_over_ui(rect.position) and not player._hud.is_pointer_over_ui(rect.end), "capture endpoints stay outside GUI")
	await _motion(rect.position)
	await _mouse(rect.position, true)
	_check(tool.dragging, "world press begins the capture rectangle")
	await _motion(rect.end)
	await _mouse(rect.end, false)
	_check(tool.captured.size() == 3 and player.selected_workers.is_empty(), "real marquee copies full mixed prefab group without selecting units")
	await _click(tool.name_edit)
	for letter in "Mur R":
		var event := InputEventKey.new()
		event.unicode = letter.unicode_at(0)
		event.keycode = letter.to_upper().unicode_at(0) as Key
		event.pressed = true
		root.push_input(event, true)
		await process_frame
	_check(tool.name_edit.text == "Mur R", "text input includes rotation letter without world order")
	await _click(tool.save_button)
	_check(tool.designs.size() == 1 and tool.names.item_count == 1 and Library.read_file().get("designs", []).size() == 1, "real Save persists named layout in JSON library")
	tool.name_edit.release_focus()
	await _click(tool.use_button)
	_check(tool.previews.size() == 3 and tool.rotated_entries.size() == 3 and not tool.panel.visible, "Place creates whole sanitized prefab preview and closes panel")
	await _key(KEY_R)
	_check(tool.turns == 1 and tool.rotated_entries == Library.rotated(tool.placing, 1), "actual R rotates all anchors and local prefab directions")
	var destination := Vector3i(3, 1, 9)
	var screen := camera.unproject_position(world.to_global(Vector3(destination) + Vector3(0.5, 0.01, 0.5)))
	await _motion(screen)
	_check(tool.preview_valid and tool.preview_cell == destination, "actual ground hover validates complete group at destination")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/blueprint-library-preview.png")
	var original: int = world.blueprint_states.size()
	await _mouse(screen, true)
	await _mouse(screen, false)
	_check(world.blueprint_states.size() == original + 3, "actual click atomically stamps rotated mixed design")
	var after: int = world.blueprint_states.size()
	await _mouse(screen, true)
	await _mouse(screen, false)
	_check(world.blueprint_states.size() == after, "second click cannot duplicate plans at occupied position")
	_check(not tool.preview_valid and tool.previews.size() == 3, "occupied preview turns whole group invalid without hiding individual prefabs")
	await _mouse(screen, true, MOUSE_BUTTON_RIGHT)
	await _mouse(screen, false, MOUSE_BUTTON_RIGHT)
	_check(tool.placing.is_empty() and tool.previews.is_empty(), "right click cancels group preview")
	await _click(tool.toggle)
	await _click(tool.use_button)
	player.suspend_player_input()
	_check(tool.placing.is_empty() and tool.pending.is_empty(), "pause input suspension cancels queued placement and ghosts")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.blueprint_states.size() == after and tool.designs.size() == 1, "world load preserves pasted group and independent library")
	root.size = Vector2i(1280, 720)
	await _click(tool.toggle)
	await process_frame
	_check(root.get_visible_rect().encloses(tool.panel.get_global_rect()) and not tool.panel.get_global_rect().intersects(player._hud.task_list_panel.get_global_rect()), "library controls fit 720p above task cards")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/blueprint-library.png")
	await _click(tool.select_button)
	await _mouse(rect.position, true)
	await _motion(tool.panel.get_global_rect().get_center())
	await _mouse(tool.panel.get_global_rect().get_center(), false)
	_check(not tool.dragging and tool.captured.is_empty() and world.blueprint_states.size() == after, "capture release over UI cancels rectangle without world or library mutation")
	await _click(tool.close_button)
	await _click(tool.toggle)
	await _click(tool.delete_button)
	_check(tool.designs.is_empty() and Library.read_file().get("designs", []).is_empty() and world.blueprint_states.size() == after, "delete removes saved library entry without removing world construction")
	print("%s: blueprint library input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
