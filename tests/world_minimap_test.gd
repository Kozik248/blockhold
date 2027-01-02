extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _finish_map(map: Control) -> void:
	var frames := 0
	var bounded := true
	while map.refresh_pending() and frames < 17000: # Every frame scans at least one of the 16384 columns.
		await process_frame
		bounded = bounded and map.last_column_count <= 64
		frames += 1
	_check(not map.refresh_pending() and bounded,"terrain refresh finishes with at most 64 columns per frame")
func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> bool:
	var handled := false
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = pressed
		root.push_input(event,true)
		if pressed: handled = root.is_input_handled()
	await process_frame
	return handled
func _run() -> void:
	root.size = Vector2i(1280,720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var hud := scene.get_node("MainHUD") as MainHUD
	var rig := scene.get_node("CameraBase") as RTSCameraController
	await process_frame
	await process_frame
	var map: Control = hud.minimap
	if map == null:
		scene.free()
		quit(1)
		return
	_check(map != null and map.is_visible_in_tree(),"normal HUD exposes its actual minimap")
	await _finish_map(map)
	_check(map._image.get_pixel(3,3).is_equal_approx(C.terrain_color(C.BlockType.DIRT)),"map reads the actual topmost terrain material")
	_check(map._image.get_pixel(60,60).is_equal_approx(map.VOID),"empty columns remain actual void")
	var edit := Vector3i(3,0,3)
	world.voxels[I.index_of(edit)] = C.BlockType.STONE
	world._rebuild_static([edit,edit])
	await _finish_map(map)
	_check(map._image.get_pixel(3,3).is_equal_approx(C.terrain_color(C.BlockType.STONE)),"published terrain edit updates the corresponding column")
	map.request_full()
	map._process(0.016)
	world.voxels[I.index_of(Vector3i.ZERO)] = C.BlockType.STONE
	world._rebuild_static([Vector3i.ZERO])
	await _finish_map(map)
	_check(map._image.get_pixel(0,0).is_equal_approx(C.terrain_color(C.BlockType.STONE)),"edit arriving after an initial column scan is not lost")
	map._refresh_markers()
	_check(map._markers.size() == world.get_workers().size()+1,"read-only markers include actual living workers and home crystal")
	var actor := world.get_workers()[0] as WorkerAI
	actor.faction_id = Faction.Id.NEUTRAL
	map._refresh_markers()
	_check(map._markers[0].color.is_equal_approx(Color("9aafbc")),"neutral ownership uses its distinct minimap marker")
	actor.faction_id = Faction.Id.HOSTILE
	map._refresh_markers()
	_check(map._markers[0].color.is_equal_approx(Color("e87363")),"hostile worker is colored by ownership rather than class")
	actor.faction_id = Faction.Id.PLAYER
	var task_count: int = world.get_node("TaskManager").tasks.size()
	var terrain_hash := hash(world.voxels)
	world.enable_controls = true
	var view: Dictionary = world.serialize().camera
	rig.controls_enabled = true
	var unit := Vector2(0.6,0.4)
	var click_point: Vector2 = map.global_position+map.map_rect().position+unit*map.map_rect().size
	_check(hud.is_pointer_over_ui(click_point),"minimap participates in shared world-input UI occlusion")
	var player := scene.get_node("PlayerController") as PlayerController
	var selected: Array[WorkerAI] = [actor]
	player.set_selected_workers(selected)
	_check(await _click(click_point),"actual minimap GUI consumes the left click")
	_check(player.selected_workers == selected and not player.is_dragging_selection,"minimap pan preserves unit selection without starting a world marquee")
	for frame in range(100): await process_frame
	var local := world.to_local(rig.global_position)
	_check(Vector2(local.x,local.z).distance_to(Vector2(0.6*I.SIZE_X,0.4*I.SIZE_Z)) < 0.1,"real GUI left click pans native camera to its mapped position")
	var now: Dictionary = world.serialize().camera
	_check(is_equal_approx(now.position.y,view.position.y) and is_equal_approx(now.yaw,view.yaw) and is_equal_approx(now.pitch,view.pitch) and is_equal_approx(now.distance,view.distance),"map pan preserves elevation, yaw, pitch and zoom")
	_check(hash(world.voxels) == terrain_hash and world.get_node("TaskManager").tasks.size() == task_count,"map click cannot leak mining or production orders to world controls")
	await _click(click_point,MOUSE_BUTTON_RIGHT)
	_check(world.get_node("TaskManager").tasks.size() == task_count,"right map click also stays within GUI")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK,"ordinary checkpoint restores focused camera and existing world")
	await _finish_map(map)
	_check(map._image.get_pixel(3,3).is_equal_approx(C.terrain_color(C.BlockType.STONE)),"world reset repopulates the map from restored terrain")
	world.position += Vector3(13,0,-7)
	_check(await _click(click_point),"actual minimap GUI consumes the left click")
	for frame in range(100): await process_frame
	local = world.to_local(rig.global_position)
	_check(Vector2(local.x,local.z).distance_to(Vector2(0.6*I.SIZE_X,0.4*I.SIZE_Z)) < 0.1,"map focus respects translated world coordinates")
	world.position -= Vector3(13,0,-7)
	hud.show_quarry_panel(true)
	_check(not map.visible,"quarry inspector owns the overlapping HUD region")
	var hidden_cells: Array[Vector3i] = [Vector3i.ZERO]
	for repeat in range(100): map.request_columns(hidden_cells)
	_check(map._batches.is_empty() and map._full_cursor == 0,"hidden minimap coalesces edits without retaining event batches")
	hud.show_quarry_panel(false)
	_check(map.visible,"leaving quarry restores the map")
	await _finish_map(map)
	for resolution: Vector2i in [Vector2i(800,600),Vector2i(1280,720),Vector2i(1600,900)]:
		root.size = resolution
		await process_frame
		await process_frame
		_check(root.get_visible_rect().encloses(map.get_global_rect()),"map fits supported resolution " + str(resolution))
		_check(not map.get_global_rect().intersects((scene.get_node("HUD/Panel") as Control).get_global_rect()),"map never obscures existing world information "+str(resolution))
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		scene.free()
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
		world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
		while world.is_world_loading(): await process_frame
		await process_frame
		hud = scene.get_node("MainHUD") as MainHUD
		map = hud.minimap
		rig = scene.get_node("CameraBase") as RTSCameraController
		_check(world.get_workers().size() == 4 and world.get_home_crystal().cell == world.base_cell,"normal generated game provides four actual actors and its correctly placed crystal")
		await _finish_map(map)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/world-minimap.png") == OK,"GPU captures genuine generated terrain alongside the minimap")
	scene.free()
	print("%s: world minimap (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
