extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Real scene changes, GUI input and physics pause. -- --capture exports screens.

const Flow = preload("res://scripts/system/game_flow_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
var _checks := 0
var _failures := 0
var _capture := false


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _scene(path: String) -> Node:
	_check(change_scene_to_file(path) == OK, "scene loads: " + path)
	await process_frame
	await process_frame
	await _wait_world_ready()
	return current_scene


func _escape(echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	event.echo = echo
	Input.parse_input_event(event)
	event = InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(event)
	await process_frame


func _click(button: Button) -> void:
	var starts_world := button.name in ["Start", "Restart"]
	# Containers lay out newly shown modals at the next frame.
	await process_frame
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(event)
	await process_frame
	await process_frame
	if starts_world and current_scene != null and current_scene.has_node("VoxelWorldManager"):
		var world := current_scene.get_node("VoxelWorldManager")
		var flow := current_scene.get_node("GameFlowManager")
		_check(flow.state == Flow.State.LOADING and paused and flow.get_node("LoadingScreen").visible,
			"Start/Restart shows a loading screen and pauses simulation immediately")
		var deadline := Time.get_ticks_msec() + 1200000 # Only a hang guard.
		while world.is_world_generating() and Time.get_ticks_msec() < deadline:
			await process_frame
		_check(not world.is_world_generating(), "background generation finishes before gameplay assertions")
	await _wait_world_ready()


func _wait_world_ready() -> void:
	if current_scene == null:
		return
	var world := current_scene.get_node_or_null("VoxelWorldManager")
	if world != null:
		while world.is_world_loading():
			await process_frame


func _save(name: String) -> void:
	if _capture:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/flow-%s.png" % name) == OK,
			"rendered %s screen exported" % name)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main_menu.tscn",
		"F5 launches the new title scene")
	var menu := await _scene("res://scenes/main_menu.tscn")
	_check(not paused and menu.process_mode == Node.PROCESS_MODE_ALWAYS, "title scene starts with a clean, interactive pause state")
	_check(menu.get_node("Center/Card/Content/Title").text == "BLOCKHOLD", "title is present")
	_check(menu.get_node("Center/Card/Content/Start").has_focus(), "Start receives keyboard focus")
	var viewport_rect := Rect2(Vector2.ZERO, Vector2(1280, 800))
	for path in ["Start", "Quit"]:
		_check(viewport_rect.encloses(menu.get_node("Center/Card/Content/" + path).get_global_rect()), "title action fits in the viewport: " + path)
	await _save("title")
	await _click(menu.get_node("Center/Card/Content/Start"))
	_check(current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn", "real Start click loads the gameplay scene")
	var game := current_scene
	var world: Node = game.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	var flow: Node = game.get_node("GameFlowManager")
	_check(flow.owns_game_scene() and flow.state == Flow.State.RUNNING and not paused, "gameplay owns the flow manager and starts running")
	_check(not flow.get_node("PauseMenu").visible and not flow.get_node("GameOverScreen").visible, "both overlays are initially hidden")
	_check(crystal.is_alive() and world.get_workers().size() == 4 and crystal.civilian_count() == 4
		and world.get_node("Debris").get_child_count() == 0,
		"new game has a living crystal, four civilians and no free resources")
	world.preset = 3
	world._generate_demo()
	crystal.reset_crystal(true)
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	worker.state = Worker.State.WORKING
	var walker: Node = crystal.spawn_worker()
	walker.autonomy_enabled = false
	_check(walker.move_to(Vector3i(6, 0, 7)), "pause fixture includes an actual moving worker")
	var body: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(5.5, 7, 5.5)))
	var effect: Node = world.spawn_voxel_feedback(Vector3i(5, 1, 5), Catalog.BlockType.STONE)
	var spawner: Node = world.get_enemy_spawner()
	spawner.spawning_enabled = true
	spawner.seconds_remaining = 10.0
	var camera: Node = game.get_node("CameraBase")
	camera.controls_enabled = false
	await create_timer(0.08).timeout
	var controller: Node = game.get_node("PlayerController")
	controller.set_mode(2) # BUILD should survive a pause.
	controller._clicks.append({"screen": Vector2.ZERO, "mode": 0, "block": 2, "rotation": 0})
	controller._quarry_commit = true
	world._mine_clicks.append(Vector2.ZERO)
	world._move_clicks.append(Vector2.ZERO)
	camera._orbiting = true
	camera._previous_mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _escape()
	_check(paused and flow.state == Flow.State.PAUSED and flow.get_node("PauseMenu").visible, "real ESC opens pause and stops the tree")
	_check(flow.process_mode == Node.PROCESS_MODE_ALWAYS and flow.get_node("PauseMenu").process_mode == Node.PROCESS_MODE_ALWAYS
		and flow.get_node("PauseMenu/Center/Card/Content/Resume").can_process(), "pause script and Resume remain interactive while paused")
	_check(not camera._orbiting and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "pause releases camera orbit and the cursor")
	_check(controller.mode == 2 and controller._clicks.is_empty() and not controller._quarry_commit
		and world._mine_clicks.is_empty() and world._move_clicks.is_empty(), "pause retains the selected tool but cancels unexecuted player input")
	_check(not world.can_issue_orders() and not worker.can_process() and not walker.can_process(), "paused gameplay rejects orders and stops worker processing")
	var position: Vector3 = walker.global_position
	var body_position: Vector3 = body.global_position
	var angle: float = worker.get_node("MeshInstance3D").rotation.x
	var ttl: float = effect._remaining
	var wave_time: float = spawner.seconds_remaining
	var camera_transform: Transform3D = camera.global_transform
	await create_timer(0.15, true).timeout
	_check(walker.global_position.is_equal_approx(position), "worker route is frozen during real pause time")
	_check(body.global_position.is_equal_approx(body_position), "Jolt resource body is frozen during pause")
	_check(is_equal_approx(worker.get_node("MeshInstance3D").rotation.x, angle), "working Tween freezes while paused")
	_check(is_equal_approx(effect._remaining, ttl) and is_equal_approx(spawner.seconds_remaining, wave_time), "particle lifetime and enemy countdown freeze")
	_check(camera.global_transform.is_equal_approx(camera_transform), "camera processing also freezes")
	if DisplayServer.get_name() != "headless":
		var pause_card := flow.get_node("PauseMenu/Center/Card") as ScrollContainer
		_check(pause_card.size.y < 720.0 and viewport_rect.encloses(pause_card.get_global_rect()),
			"pause card settles to its content height after real ESC at 1280 x 800")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/flow-pause-fitted.png") == OK,
			"capture the fitted pause card")
	await _save("pause")
	await _escape(true)
	_check(paused and flow.state == Flow.State.PAUSED, "held ESC echo cannot immediately toggle pause off")
	await _click(flow.get_node("PauseMenu/Center/Card/Content/Resume"))
	_check(not paused and flow.state == Flow.State.RUNNING and not flow.get_node("PauseMenu").visible,
		"real Resume click works while paused")
	_check(root.gui_get_focus_owner() == null, "resuming releases menu focus back to game controls")
	await create_timer(0.12).timeout
	_check(walker.global_position.distance_to(position) > 0.0 and body.global_position.distance_to(body_position) > 0.0,
		"worker navigation and Jolt gravity resume")
	_check(effect._remaining < ttl and spawner.seconds_remaining < wave_time, "effects and wave countdown resume without time skipping")
	await _escape()
	await _escape()
	_check(not paused and flow.state == Flow.State.RUNNING, "second ESC resumes a normal pause")
	var accepted := Vector3i(11, 1, 5)
	world.request_remove_voxel(accepted)
	flow.pause_game()
	_check(world._removals.has(accepted), "already committed AI/world removals are not lost by clearing player clicks")
	flow.resume_game()
	await physics_frame
	await physics_frame
	_check(world.get_voxel_material(accepted) == Catalog.BlockType.AIR, "accepted world transaction completes after resume")
	var signals: Array[int] = [0, 0]
	crystal.destroyed.connect(func(): signals[0] += 1)
	crystal.crystal_destroyed.connect(func(): signals[1] += 1)
	world.request_mine(Vector3i(9, 1, 5))
	# A real EnemyAI physics tick, rather than a synthetic death signal.
	spawner.spawn_cell = crystal.cell
	var attacker: Node = spawner.spawn_enemy()
	_check(attacker != null, "defeat fixture spawns an enemy at the crystal")
	attacker.crystal_damage = 1000
	attacker.crystal_attack_seconds = 0.01
	await create_timer(0.1, true, true).timeout # Exactly six physics ticks; process time may contain none.
	_check(signals == [1, 1], "crystal emits both its compatible legacy and public death signal once")
	_check(paused and flow.state == Flow.State.GAME_OVER and flow.get_node("GameOverScreen").visible
		and not flow.get_node("PauseMenu").visible, "crystal death opens a frozen defeat screen")
	_check(world.get_node("TaskManager").tasks.is_empty() and not spawner.spawning_enabled
		and not worker.autonomy_enabled and not walker.autonomy_enabled, "defeat completes existing cleanup for the entire population")
	crystal.take_damage(10)
	await _escape()
	_check(signals == [1, 1] and paused and not flow.resume_game(), "repeated death and ESC cannot revive the defeated round")
	await _save("defeat")
	await _click(flow.get_node("GameOverScreen/Center/Card/Content/Restart"))
	_check(not is_instance_valid(game) and current_scene.scene_file_path == "res://scenes/main.tscn" and not paused,
		"Restart replaces the entire old scene and unpauses")
	game = current_scene
	world = game.get_node("VoxelWorldManager")
	flow = game.get_node("GameFlowManager")
	crystal = world.get_home_crystal()
	_check(crystal.is_alive() and crystal.health == crystal.max_health and world.get_workers().size() == 4
		and crystal.civilian_count() == 4 and world.get_node("Debris").get_child_count() == 0
		and world.get_node("Effects").get_child_count() == 0 and flow.state == Flow.State.RUNNING,
		"restart recreates crystal, population and cosmetic state")
	flow.pause_game()
	crystal.take_damage(10000)
	_check(flow.state == Flow.State.GAME_OVER and paused, "death signal delivered during pause overrides the pause screen")
	await _click(flow.get_node("GameOverScreen/Center/Card/Content/MainMenu"))
	_check(current_scene.scene_file_path == "res://scenes/main_menu.tscn" and not paused, "defeat Main Menu button returns to an interactive title scene")
	await _click(current_scene.get_node("Center/Card/Content/Start"))
	game = current_scene
	flow = game.get_node("GameFlowManager")
	flow.pause_game()
	await process_frame
	await _click(flow.get_node("PauseMenu/Center/Card/Content/MainMenu"))
	_check(current_scene.scene_file_path == "res://scenes/main_menu.tscn" and not paused, "pause Main Menu button also cleans global pause")
	root.size = Vector2i(640, 480)
	await process_frame
	await process_frame
	# canvas_items keeps Control coordinates in the logical viewport at resize.
	_check(root.get_visible_rect().encloses(current_scene.get_node("Center/Card").get_global_rect()),
		"title card still fits a smaller window")
	# Quit executes synchronously; the SceneTree exits at the next iteration.
	menu = current_scene
	menu.get_node("Center/Card/Content/Quit").pressed.emit()
	_check(menu._switching and not paused, "Quit button requests exit with no stale pause")
	print("%s: game flow (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)

