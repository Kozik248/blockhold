extends SceneTree
## Przyciski działają podczas prawdziwej pauzy i przejść pomiędzy scenami.
## Osobny plik testowy nigdy nie nadpisuje zapisu gracza.

const Flow = preload("res://scripts/system/game_flow_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const TEST_PATH := "res://.godot/save-load-ui-test.sav"
var _checks := 0
var _failures := 0
var _capture := false
var _original_path := ""
var _manager: Node


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _scene(path: String) -> Node:
	_check(change_scene_to_file(path) == OK, "scene opens: " + path)
	await process_frame
	await process_frame
	await _wait_world_ready()
	return current_scene


func _click(button: Button) -> void:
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
	await _wait_world_ready()


func _wait_world_ready() -> void:
	if current_scene == null:
		return
	var world := current_scene.get_node_or_null("VoxelWorldManager")
	if world != null:
		while world.is_world_loading():
			await process_frame


func _stop_autonomy(world: Node) -> void:
	world.get_enemy_spawner().spawning_enabled = false
	for worker: Node in world.get_workers():
		worker.autonomy_enabled = false
	current_scene.get_node("CameraBase").controls_enabled = false


func _capture_screen(name: String) -> void:
	if not _capture:
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/save-load-%s.png" % name) == OK,
		"captured " + name)


func _remove_test_files() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		var path: String = TEST_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	_manager = root.get_node_or_null("SaveManager")
	_check(_manager != null, "SaveManager autoload exists before the title scene")
	if _manager == null:
		quit(1)
		return
	_original_path = _manager.save_path
	_manager.save_path = TEST_PATH
	_remove_test_files()
	var menu := await _scene("res://scenes/main_menu.tscn")
	var menu_load: Button = menu.get_node("Center/Card/Content/Load")
	_check(menu_load.disabled and not _manager.has_save(), "title Load is disabled without a save")
	_check(menu.get_node("Center/Card/Content/Start").has_focus(), "adding Load retains Start keyboard focus")
	await _click(menu_load)
	_check(current_scene == menu and not menu._switching, "disabled Load cannot leave the menu")
	await _capture_screen("title-empty")
	await _click(menu.get_node("Center/Card/Content/Start"))
	var game := current_scene
	_check(game.scene_file_path == "res://scenes/main.tscn" and not paused, "New Game opens a running world")
	var world: Node = game.get_node("VoxelWorldManager")
	_stop_autonomy(world)
	var flow: Node = game.get_node("GameFlowManager")
	var crystal: Node = world.get_home_crystal()
	crystal.take_damage(31)
	world.get_enemy_spawner().seconds_remaining = 8.75
	var saved_seed: int = world.last_island_seed
	_check(flow.pause_game(), "pause opens before saving")
	var actions := flow.get_node("PauseMenu/Center/Card/Content")
	_check(actions.get_node("Save").can_process() and not actions.get_node("Save").disabled
		and actions.get_node("Load").disabled, "Save stays interactive under pause; missing Load stays disabled")
	await _click(actions.get_node("Save"))
	_check(_manager.has_save() and not actions.get_node("Load").disabled, "real Save creates a compressed file and enables Load")
	_check(paused and flow.state == Flow.State.PAUSED, "saving retains the pause state")
	_check(actions.get_node("Error").visible and actions.get_node("Error").text.contains("zapisana"), "pause panel confirms successful Save")
	_check(game.get_node("MainHUD")._status.text.to_lower().contains("zapis"), "HUD receives SaveManager feedback")
	crystal.take_damage(20)
	world.get_enemy_spawner().seconds_remaining = 2.0
	await _click(actions.get_node("Load"))
	crystal = world.get_home_crystal()
	_check(crystal.health == 69 and is_equal_approx(world.get_enemy_spawner().seconds_remaining, 8.75),
		"pause Load restores HP and countdown instead of continuing changed state")
	_check(paused and flow.state == Flow.State.PAUSED and flow.get_node("PauseMenu").visible,
		"Load leaves restored simulation paused until Resume")
	_check(world.get_workers().size() == 4, "pause Load creates exactly the saved population")
	for worker: Node in world.get_workers():
		_check(worker.state == Worker.State.IDLE, "restored worker starts idle")
	await _capture_screen("pause")
	await _click(actions.get_node("MainMenu"))
	menu = current_scene
	_check(menu.scene_file_path == "res://scenes/main_menu.tscn" and not paused,
		"returning from restored pause clears global pause")
	_check(not menu.get_node("Center/Card/Content/Load").disabled, "title Load detects the new save")
	await _capture_screen("title-save")
	await _click(menu.get_node("Center/Card/Content/Load"))
	game = current_scene
	world = game.get_node("VoxelWorldManager")
	_stop_autonomy(world)
	crystal = world.get_home_crystal()
	flow = game.get_node("GameFlowManager")
	_check(game.scene_file_path == "res://scenes/main.tscn" and not paused and flow.state == Flow.State.RUNNING,
		"title Load changes scene then starts restored simulation")
	_check(world.last_island_seed == saved_seed and crystal.health == 69 and world.get_workers().size() == 4,
		"title Load applies saved seed, HP and population after world configuration")
	# A corrupt save must not free the currently running world or its actors.
	flow.pause_game()
	crystal.take_damage(5)
	var workers: Array = world.get_workers().duplicate()
	var corrupt := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	_check(corrupt != null, "corruption fixture opens only the isolated test save")
	corrupt.store_string("This is not a compressed Blockhold save.")
	corrupt.close()
	flow.load_game()
	_check(current_scene == game and world.get_home_crystal() == crystal and crystal.health == 64
		and world.get_workers() == workers, "failed Load leaves every existing entity and HP unchanged")
	_check(paused and flow.state == Flow.State.PAUSED
		and flow.get_node("PauseMenu/Center/Card/Content/Error").text.contains("Nie udało"),
		"failed Load retains interactive pause and displays an error")
	await _click(flow.get_node("PauseMenu/Center/Card/Content/MainMenu"))
	menu = current_scene
	menu.load_game() # Explicit command also validates a damaged existing file.
	_check(current_scene == menu and not menu._switching and not paused,
		"corrupt title Load leaves the menu available for New Game")
	_check(menu.get_node("Center/Card/Content/Status").visible, "title explains the load failure")
	await _click(menu.get_node("Center/Card/Content/Start"))
	game = current_scene
	world = game.get_node("VoxelWorldManager")
	_stop_autonomy(world)
	crystal = world.get_home_crystal()
	flow = game.get_node("GameFlowManager")
	_check(crystal.health == crystal.max_health and not paused and world.get_workers().size() == 4,
		"New Game after corrupt Load has no stale pending restoration")
	# Reloaded crystal signals still reach the flow manager exactly once.
	flow.pause_game()
	await _click(flow.get_node("PauseMenu/Center/Card/Content/Save"))
	await _click(flow.get_node("PauseMenu/Center/Card/Content/Load"))
	crystal = world.get_home_crystal()
	crystal.take_damage(10000)
	_check(paused and flow.state == Flow.State.GAME_OVER and flow.get_node("GameOverScreen").visible,
		"restored crystal death still overrides pause and opens Game Over")
	_manager.save_path = _original_path
	_manager.clear_pending_load()
	_remove_test_files()
	paused = false
	print("%s: save/load UI (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
