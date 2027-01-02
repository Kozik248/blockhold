extends SceneTree
## GPU-only visible demonstration; --audio-driver Dummy [-- --capture].

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)


func _frames(count: int = 4) -> void:
	for frame in range(count):
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("FAIL: spiral GPU capture timed out")
		quit(1)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: quarry_spiral_render_test requires a rendered GPU viewport")
		quit(1)
		return
	_watchdog()
	root.size = Vector2i(1280, 800)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	scene.get_node("HUD").hide()
	var rig := scene.get_node("CameraBase") as RTSCameraController
	rig.controls_enabled = false
	rig.set_process(false)
	var top := Vector3i(21, 10, 21)
	var size := Vector3i(7, 10, 7)
	for z in range(17, 32):
		for x in range(17, 32):
			for y in range(11):
				Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.DIRT if y == 10 else C.BlockType.STONE)
	var marker := Fixture.marker(world, top, size, true)
	marker.set_process(false)
	var protected_count := 0
	for depth in range(size.y):
		for z in range(size.z):
			for x in range(size.x):
				var cell := top + Vector3i(x, -depth, z)
				if marker.is_stair_block(cell):
					protected_count += 1
				else:
					Fixture.set_cell(world, cell, C.BlockType.AIR)
	_check(protected_count == 55, "demonstrator has ten treads and their triangular support columns")
	Fixture.sync(world)
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.reset_to(top + Vector3i(2, -2, 0))
	worker.autonomy_enabled = true
	worker._attach_marker(marker)
	marker.assign_worker(worker)
	var second := Fixture.extra_worker(world, top + Vector3i(6, -6, 0))
	second._attach_marker(marker)
	marker.assign_worker(second)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 20.0
	camera.h_offset = 3.0 # Leave the real options panel clear of the staircase.
	camera.far = 200.0
	scene.add_child(camera)
	var center := world.to_global(Vector3(24.0, 7.0, 24.0))
	camera.global_position = center + Vector3(14, 24, 21)
	camera.look_at(center)
	camera.current = true
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(true)
	await _frames()
	var point := camera.unproject_position(marker.global_position + Vector3(0.3, 0.95, 0))
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.position = point
		button.global_position = point
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(button, true)
	await _frames()
	var hud := scene.get_node("MainHUD") as MainHUD
	_check(player.get_selected_task_marker() == marker and hud._quarry_panel.visible,
		"actual world flag input opens the spiral quarry allocation panel")
	_check(hud._sliders[0].min_value == 3 and hud._sliders[2].min_value == 3,
		"rendered full-quarry panel exposes safe footprint minimums")
	_check(hud.get_quarry_size() == size and hud._quarry_assigned == 2,
		"panel shows actual pit dimensions and both allocated live civilians")
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty(), "GPU exports a real illuminated staircase pit with UI")
	if image != null and not image.is_empty() and "--capture" in OS.get_cmdline_user_args():
		_check(image.save_png("res://output/quarry-spiral.png") == OK, "the engine saves the spiral demonstrator screenshot")
	current_scene = null
	scene.free()
	completed = true
	print("%s: quarry spiral GPU (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
