extends SceneTree
## GPU input regression: omit --headless; use --audio-driver Dummy.
## Sends real viewport press/motion/release events through GUI and player queues.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const START := Vector3i(20, 4, 20)

class PhysicsDriver extends Node:
	signal stepped
	var job: Callable
	var result: Variant

	func _physics_process(_delta: float) -> void:
		if job.is_valid():
			var current := job
			job = Callable()
			result = current.call()
			stepped.emit()

var checks := 0
var failures := 0
var completed := false
var _scene: Node3D
var _world: VoxelWorldManager
var _player: PlayerController
var _hud: MainHUD
var _camera: Camera3D
var _physics_driver: PhysicsDriver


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
		printerr("FAIL: line input test timed out before completing")
		quit(1)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: line_build_input_test requires actual GPU rendering; omit --headless")
		quit(1)
		return
	_watchdog()
	root.size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_check(Catalog.reload_defaults(), "default scenes load before rendered drag tests")
	await _fixture()
	await _test_drag_and_release()
	await _test_single_click()
	await _test_rapid_gestures()
	await _test_rotation_and_capture()
	await _test_cancellations()
	await _test_ui_guard()
	current_scene = null
	_scene.free()
	completed = true
	print("%s: GPU line input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _fixture() -> void:
	_scene = load("res://scenes/main.tscn").instantiate() as Node3D
	_world = _scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_world.generate_on_ready = false
	_world.enable_controls = true
	_world.preset = 3
	_world.visual_feedback_enabled = false
	root.add_child(_scene)
	current_scene = _scene
	_physics_driver = PhysicsDriver.new()
	_scene.add_child(_physics_driver)
	_world.set_physics_process(false)
	for worker: Node in get_nodes_in_group("voxel_workers"):
		if worker.get("_world") != _world:
			continue
		worker.set_physics_process(false)
		worker.autonomy_enabled = false
		worker.hide()
	_world.get_enemy_spawner().spawning_enabled = false
	_world.get_enemy_spawner().set_physics_process(false)
	_player = _scene.get_node("PlayerController") as PlayerController
	_player.set_physics_process(false)
	_hud = _scene.get_node("MainHUD") as MainHUD
	var rts_camera := _scene.get_node("CameraBase") as RTSCameraController
	rts_camera.controls_enabled = false
	rts_camera.set_process(false)
	_camera = Camera3D.new()
	_camera.name = "LineInputCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 16.0
	_camera.h_offset = -2.0
	_camera.far = 200.0
	_scene.add_child(_camera)
	var center := _world.to_global(Vector3(23.5, 4.0, 21.5))
	_camera.global_position = center + Vector3(8, 13, 14)
	_camera.look_at(center)
	_camera.current = true
	for z in range(20, 25):
		for y in range(4):
			_world.voxels[Integrity.index_of(Vector3i(20, y, z))] = Catalog.BlockType.STONE
	# A solid object in the middle remains an invalid candidate, shown red.
	_world.voxels[Integrity.index_of(START + Vector3i.RIGHT * 3)] = Catalog.BlockType.STONE
	_world._rebuild_static()
	_world.get_node("VoxelPathfinder").rebuild(_world.voxels)
	_world.get_node("TaskManager").clear_tasks()
	_player.select_block(Catalog.BlockType.STONE)
	_scene.get_node("HUD").hide() # The fixture has no active civilian to report.
	_hud.open_category("Kamień")
	await _frames()
	await physics_frame
	await physics_frame


func _point(cell: Vector3i) -> Vector2:
	return _camera.unproject_position(_world.to_global(Vector3(cell) + Vector3(0.5, 0.001, 0.5)))


func _mouse(point: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.global_position = point
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	return event


func _motion(point: Vector2, held: bool) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return event


func _tick() -> void:
	# With physics on its own thread, Jolt's direct space state is accessible
	# only inside a real physics notification, not from a rendered frame.
	_physics_driver.job = _player._physics_process.bind(1.0 / 60.0)
	await _physics_driver.stepped


func _frames() -> void:
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw


func _start(cell: Vector3i) -> void:
	var point := _point(cell)
	root.push_input(_motion(point, false), true)
	root.push_input(_mouse(point, true), true)
	await _tick()
	await _frames()
	_check(_player.is_dragging_build and _player.start_cell == cell, "world LPM press begins a drag at the picked surface cell")


func _test_drag_and_release() -> void:
	var start_point := _point(START)
	_physics_driver.job = _world.pick_build_cell.bind(start_point)
	await _physics_driver.stepped
	_check(not _hud.is_pointer_over_ui(start_point) and _physics_driver.result == START,
		"camera projection picks the intended bridge foundation outside GUI")
	await _start(START)
	_check(_world.blueprint_states.is_empty(), "press alone does not publish any blueprints")
	var endpoint := START + Vector3i.RIGHT * 6
	root.push_input(_motion(_point(endpoint), true), true)
	await _tick()
	await _frames()
	_check(_player.end_cell == endpoint and _player._drag_cells.size() == 7,
		"held motion extends seven cells across the fixed height plane over empty space")
	_check(_player._drag_validity.size() == 7 and _player._drag_validity.has(true) and _player._drag_validity.has(false),
		"live preview distinguishes supported and occupied candidates")
	_check(_world.blueprint_states.is_empty(), "held preview remains entirely outside the real blueprint/task state")
	_check(_player._drag_previews.size() >= _player._drag_cells.size(), "each proposed full prefab receives its own hologram")
	var instance_ids: Array[int] = []
	for index in range(mini(_player._drag_cells.size(), _player._drag_previews.size())):
		var visual: Node3D = _player._drag_previews[index]
		instance_ids.append(visual.get_instance_id())
		_check(visual.visible and visual.transform.is_equal_approx(Catalog.placement_transform(
			Catalog.BlockType.STONE, 0, _player._drag_cells[index])), "line hologram uses the authored placement transform")
		var meshes := visual.find_children("*", "MeshInstance3D", true, false)
		_check(not meshes.is_empty(), "line hologram renders authored geometry")
		for mesh: MeshInstance3D in meshes:
			_check(mesh.material_override == (_player._valid_material if _player._drag_validity[index] else _player._invalid_material),
				"line hologram material matches the exact chained validator result")
	root.push_input(_motion(_point(endpoint), true), true)
	await _tick()
	for index in range(instance_ids.size()):
		_check(_player._drag_previews[index].get_instance_id() == instance_ids[index], "unchanged cursor motion reuses allocated preview nodes")
	var picture := root.get_texture().get_image()
	_check(picture != null and not picture.is_empty(), "the actual GPU renders the multiple holograms")
	if picture != null and not picture.is_empty():
		DirAccess.make_dir_recursive_absolute("res://.godot/line-test")
		_check(picture.save_png("res://.godot/line-test/drag-preview.png") == OK, "rendered mixed-color line exports for review")
		if "--capture" in OS.get_cmdline_user_args():
			_check(picture.save_png("res://output/line-build-preview.png") == OK, "the engine exports the public line preview demonstrator")
	var submitted_cells: Array[Vector3i] = _player._drag_cells.duplicate()
	var expected: Array[bool] = _world.preview_bulk_blueprints(submitted_cells, Catalog.BlockType.STONE, 0)
	var accepted := expected.count(true)
	root.push_input(_mouse(_point(endpoint), false), true)
	_check(_world.blueprint_states.is_empty(), "release queues construction instead of mutating physics from the input callback")
	await _tick()
	await _frames()
	_check(not _player.is_dragging_build and _world.blueprint_states.size() == accepted,
		"world release commits exactly the valid anchors then ends the gesture")
	var jobs: Array = _world.get_node("TaskManager").tasks
	_check(jobs.size() == accepted, "world release publishes exactly one BUILD per accepted full block")
	_check(not _world.has_blueprint(START + Vector3i.RIGHT * 3), "occupied red block is not committed")
	for visual: Node3D in _player._drag_previews:
		_check(not visual.visible, "confirmed drag hides all temporary holograms")
	if "--capture" in OS.get_cmdline_user_args():
		for cell: Vector3i in submitted_cells:
			if _world.has_blueprint(cell):
				_check(_world.commit_build(cell, Catalog.BlockType.STONE), "captured bridge segment materializes with the declared cost")
		_world.flush_chunk_updates()
		_player._hide_preview()
		await _frames()
		var bridge := root.get_texture().get_image()
		_check(bridge != null and not bridge.is_empty() and bridge.save_png("res://output/line-build-bridge.png") == OK,
			"the engine exports the completed physical bridge demonstrator")
	_hud.close_category()


func _test_single_click() -> void:
	var cell := START + Vector3i.BACK * 2
	var before := _world.blueprint_states.size()
	var point := _point(cell)
	root.push_input(_motion(point, false), true)
	# Both events may arrive between physics ticks: retain the whole click.
	root.push_input(_mouse(point, true), true)
	root.push_input(_mouse(point, false), true)
	await _tick()
	await _frames()
	_check(_world.has_blueprint(cell) and _world.blueprint_states.size() == before + 1,
		"an ordinary same-frame click still places exactly one block")
	_check(not _player.is_dragging_build, "same-frame press/release leaves no latent drag")


func _test_rapid_gestures() -> void:
	# New pick surfaces lie in front of previous ghosts. A ray projected onto
	# an occluded old surface correctly hits the intervening blueprint instead.
	_camera.global_position += Vector3.BACK * 8.0
	for z in [27, 29, 32]:
		for y in range(4):
			_world.voxels[Integrity.index_of(Vector3i(20, y, z))] = Catalog.BlockType.STONE
	_world._rebuild_static()
	_world.flush_chunk_updates()
	var first := START + Vector3i.BACK * 7
	var second := START + Vector3i.BACK * 9
	var before := _world.blueprint_states.size()
	root.push_input(_motion(_point(first), false), true)
	root.push_input(_mouse(_point(first), true), true)
	root.push_input(_mouse(_point(first), false), true)
	root.push_input(_motion(_point(second), false), true)
	root.push_input(_mouse(_point(second), true), true)
	await _tick()
	_check(_world.has_blueprint(first) and _world.blueprint_states.size() == before + 1,
		"press/release/press in one physics interval commits only the completed first click")
	_check(_player.is_dragging_build and _player.start_cell == second and _player._build_button_down,
		"the second rapid press retains a live held drag after the first one finishes")
	root.push_input(_mouse(_point(second), false), true)
	await _tick()
	_check(not _player.is_dragging_build and _world.has_blueprint(second)
		and _world.blueprint_states.size() == before + 2,
		"the later release commits the second rapid click exactly once")


func _test_rotation_and_capture() -> void:
	var cell := START + Vector3i.BACK * 12
	# The extra shape row raises the HUD. Keep this world-space drag above it;
	# UI cancellation remains covered separately below.
	_camera.global_position += Vector3.BACK * 4.0
	_check(not _hud.is_pointer_over_ui(_point(cell)) and not _hud.is_pointer_over_ui(_point(cell + Vector3i.RIGHT * 6)),
		"rotation gesture endpoints remain outside responsive build controls")
	var before := _world.blueprint_states.size()
	_player.select_block(Catalog.BlockType.LARGE_BLOCK)
	await _start(cell)
	root.push_input(_motion(_point(cell + Vector3i.RIGHT * 6), true), true)
	await _tick()
	var previous_count := _player._drag_cells.size()
	var event := InputEventKey.new()
	event.keycode = KEY_R
	event.physical_keycode = KEY_R
	event.pressed = true
	root.push_input(event, true)
	await _tick()
	_check(_player.block_rotation == 1 and _player._drag_rotation == 1,
		"actual R input rotates both the selected brick and its active line")
	_check(previous_count == 4 and _player._drag_cells.size() == 7,
		"rotating a 2x1x1 brick recomputes footprint spacing immediately")
	var validity: Array[bool] = _world.preview_bulk_blueprints(_player._drag_cells, Catalog.BlockType.LARGE_BLOCK, 1)
	_check(_player._drag_validity == validity and not validity.has(false),
		"rotated live ghosts use the updated chain validator rather than stale unrotated results")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _tick()
	_check(not _player.is_dragging_build and _world.blueprint_states.size() == before,
		"capturing the mouse cancels an active line before camera orbit can move it")
	for visual: Node3D in _player._drag_previews:
		_check(not visual.visible, "captured mouse hides every rotated temporary ghost")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.push_input(_mouse(_point(cell), false), true)
	_player.select_block(Catalog.BlockType.STONE)


func _test_cancellations() -> void:
	var cell := START + Vector3i.BACK * 12
	var before := _world.blueprint_states.size()
	await _start(cell)
	root.push_input(_mouse(Vector2(40, 180), false), true)
	await _tick()
	_check(not _player.is_dragging_build and _world.blueprint_states.size() == before,
		"release over the category rail cancels without placing through GUI")
	await _start(cell)
	get_root().focus_exited.emit()
	await _tick()
	_check(not _player.is_dragging_build and _world.blueprint_states.size() == before,
		"window focus loss cancels the held world gesture")
	await _start(cell)
	var flow := _scene.get_node("GameFlowManager") as GameFlowManager
	_check(flow.pause_game() and paused, "real game flow opens pause during an active drag")
	_check(not _player.is_dragging_build, "pause clears the drag immediately despite frozen physics")
	root.push_input(_mouse(_point(cell), false), true)
	_check(flow.resume_game() and not paused, "resume restores simulation without restoring cancelled construction")
	await _tick()
	_check(_world.blueprint_states.size() == before, "release during pause cannot become a blueprint after resume")
	await _start(cell)
	_player.select_block(Catalog.BlockType.LARGE_BLOCK)
	_check(not _player.is_dragging_build and _world.blueprint_states.size() == before,
		"changing prefab cancels the old drag rather than retargeting it")
	_player.select_block(Catalog.BlockType.STONE)
	await _start(cell)
	root.push_input(_mouse(_point(cell), true, MOUSE_BUTTON_RIGHT), true)
	await _tick()
	_check(not _player.is_dragging_build and _player.mode == PlayerController.Mode.SELECT
		and _world.blueprint_states.size() == before, "world RMB cancels the line and returns to Select")
	root.push_input(_mouse(_point(cell), false), true)
	root.push_input(_mouse(_point(cell), false, MOUSE_BUTTON_RIGHT), true)
	_player.select_block(Catalog.BlockType.STONE)


func _test_ui_guard() -> void:
	var before := _world.blueprint_states.duplicate(true)
	_hud.open_category("Kamień")
	await _frames()
	var tile := _hud._block_buttons[Catalog.BlockType.LARGE_BLOCK]
	var point := tile.get_global_rect().get_center()
	root.push_input(_motion(point, false), true)
	root.push_input(_mouse(point, true), true)
	root.push_input(_mouse(point, false), true)
	await _tick()
	await _frames()
	_check(_player.selected_block == Catalog.BlockType.LARGE_BLOCK and not _player.is_dragging_build,
		"real icon click selects its typed prefab without beginning a drag behind the catalog")
	_check(_world.blueprint_states == before and _player._clicks.is_empty(),
		"catalog mouse input neither queues world presses nor modifies existing plans")
	_hud.close_category()
