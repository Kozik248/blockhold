extends SceneTree
const Session = preload("res://scripts/system/game_session.gd")
const Rules = preload("res://scripts/system/mode_rules.gd")
const Flow = preload("res://scripts/system/game_flow_manager.gd")
const TEST_SAVE := "user://game-session-test.sav"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/session-%s.png" % name) == OK,
		"rendered %s exported" % name)


func _wait_game() -> Node:
	await process_frame
	await process_frame
	var world := current_scene.get_node("VoxelWorldManager")
	_check(paused and not world.game_session.active, "loading freezes gameplay before session clock starts")
	var deadline := Time.get_ticks_msec() + 1200000 # Only a hang guard.
	while (world.is_world_generating() or world.is_world_loading()) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not world.is_world_generating() and not world.is_world_loading(), "normal island generation completes")
	await physics_frame
	await process_frame
	print("Session test: island ready, mode=%d." % world.game_session.mode)
	return world


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var session := Session.new()
	session.advance(10.0)
	_check(session.elapsed_seconds == 0.0 and not session.active, "demonstrator has no normal party clock")
	session.start(Rules.Mode.INVASION, 123)
	session.advance(12.5)
	_check(session.elapsed_seconds == 12.5 and session.allows_enemies(), "running Invasion advances simulation time")
	_check(Session.valid(session.serialize()), "session DTO is valid")
	for bad: Variant in [null, [], {}, true, {"version": 1}]:
		_check(not Session.valid(bad), "invalid session shape rejects safely")
	session.defeat()
	session.advance(3.0)
	_check(session.elapsed_seconds == 12.5 and not session.allows_enemies(), "defeat stops the clock and threat")
	_check(change_scene_to_file("res://scenes/main_menu.tscn") == OK, "main menu opens")
	await process_frame
	await process_frame
	var menu := current_scene
	var selector := menu.get_node("Center/Card/Content/Mode") as OptionButton
	_check(selector.item_count == 2 and selector.get_selected_id() == Rules.Mode.SANDBOX, "menu defaults to explicit Sandbox")
	await _capture("menu")
	menu.start_game()
	var world := await _wait_game()
	var flow := current_scene.get_node("GameFlowManager")
	var spawner: Node = world.get_enemy_spawner()
	_check(world.game_session.active and world.game_session.mode == Rules.Mode.SANDBOX
		and not spawner.spawning_enabled and world.get_workers().size() == 4, "Sandbox starts a normal population without attackers")
	var sandbox_status := current_scene.get_node("HUD/Panel/Text/ThreatStatus") as Label
	_check("Kryształ: 100/100" in sandbox_status.text and "bez najazdów" in sandbox_status.text
		and "Wrogowie:" not in sandbox_status.text, "Sandbox HUD shows crystal health and peaceful rules without wave telemetry")
	await _capture("sandbox")
	spawner.spawning_enabled = true
	spawner._physics_process(100.0)
	_check(not spawner.spawning_enabled and spawner.spawn_enemy() == null and spawner.alive_count() == 0,
		"Sandbox rejects both automatic and manual enemy spawning")
	flow.return_to_menu()
	await process_frame
	await process_frame
	menu = current_scene
	selector = menu.get_node("Center/Card/Content/Mode")
	selector.select(1)
	selector.item_selected.emit(1)
	_check("Przygotowanie: 5 min" in menu.get_node("Center/Card/Content/ModeDescription").text, "Invasion describes its preparation time")
	menu.start_game()
	world = await _wait_game()
	flow = current_scene.get_node("GameFlowManager")
	spawner = world.get_enemy_spawner()
	_check(world.game_session.active and world.game_session.mode == Rules.Mode.INVASION
		and spawner.spawning_enabled and spawner.spawn_interval == Rules.INVASION_PREPARATION,
		"menu selection reaches Invasion without developer shortcuts")
	_check(world.game_session.seed_value == world.last_island_seed and world.last_island_seed != 0,
		"session records the actual generated seed")
	var invasion_status := current_scene.get_node("HUD/Panel/Text/ThreatStatus") as Label
	_check("Wrogowie:" in invasion_status.text and "Fala 1/3" in invasion_status.text,
		"Invasion HUD keeps enemy telemetry and the wave forecast")
	await _capture("invasion")
	_check(flow.pause_game(), "session pauses through normal flow")
	var elapsed: float = world.game_session.elapsed_seconds
	var remaining: float = spawner.seconds_remaining
	await create_timer(0.15, true).timeout
	_check(world.game_session.elapsed_seconds == elapsed and spawner.seconds_remaining == remaining,
		"real physics pause freezes both saved clocks")
	_check(flow.resume_game(), "session resumes")
	await create_timer(0.1, true).timeout
	_check(world.game_session.elapsed_seconds > elapsed and spawner.seconds_remaining < remaining,
		"real simulation resumes without wall clock time skipping")
	flow.pause_game()
	var snapshot: Dictionary = world.serialize()
	_check(snapshot.has("game_session") and snapshot.game_session.mode == Rules.Mode.INVASION,
		"world checkpoint includes the selected mode")
	var old_worker: Node = world.get_workers()[0]
	for key: String in ["mode", "elapsed_seconds", "seed", "status", "rules_version"]:
		var corrupt := snapshot.duplicate(true)
		corrupt.game_session[key] = "bad"
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and is_instance_valid(old_worker),
			"malformed %s rejects before teardown" % key)
	var corrupt := snapshot.duplicate(true)
	corrupt.game_session.seed += 1
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "inconsistent map seed rejects")
	corrupt = snapshot.duplicate(true)
	corrupt.game_session.mode = Rules.Mode.SANDBOX
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "Sandbox cannot restore an active spawner")
	for bad: Variant in [-1.0, NAN, INF, true]:
		corrupt = snapshot.duplicate(true)
		corrupt.game_session.elapsed_seconds = bad
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "invalid elapsed time rejects")
	corrupt = snapshot.duplicate(true)
	corrupt.game_session.status = Session.Status.DEFEAT
	corrupt.spawner.spawning_enabled = false
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "defeat with a living crystal rejects")
	corrupt = snapshot.duplicate(true)
	corrupt.crystal.active = false
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "normal session requires its active crystal")
	var manager := root.get_node("SaveManager")
	var original_path: String = manager.save_path
	manager.save_path = TEST_SAVE # Safe also when launched without the regression harness.
	_check(manager.save_game(world) == OK, "session is written through the actual save envelope")
	world.game_session.elapsed_seconds += 99.0
	spawner.seconds_remaining = 0.1
	_check(manager.load_game(world) == OK and world.game_session.serialize() == snapshot.game_session
		and is_equal_approx(world.get_enemy_spawner().seconds_remaining, snapshot.spawner.seconds_remaining),
		"file load preserves mode, elapsed time, seed and threat countdown")
	print("Session test: Invasion checkpoint restored.")
	spawner = world.get_enemy_spawner()
	flow.resume_game()
	world.wave_director.phase = world.WaveDirector.Phase.SPAWNING
	world.wave_director.remaining = 0.001
	await create_timer(0.2, true).timeout
	_check(spawner.alive_count() == 1, "Invasion spawns an actual enemy on native physics ticks")
	corrupt = world.serialize()
	corrupt.game_session.mode = Rules.Mode.SANDBOX
	corrupt.spawner.spawning_enabled = false
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "Sandbox cannot import existing hostile actors")
	world.get_home_crystal().take_damage(10000)
	_check(flow.state == Flow.State.GAME_OVER and paused and world.game_session.status == Session.Status.DEFEAT
		and not spawner.spawning_enabled, "crystal destruction ends the session and stops spawning")
	var defeat: Dictionary = world.serialize()
	_check(world.deserialize(defeat) == OK and world.game_session.status == Session.Status.DEFEAT,
		"defeat checkpoint restores a finished session")
	flow.restart_game()
	world = await _wait_game()
	_check(world.game_session.mode == Rules.Mode.INVASION and world.game_session.status == Session.Status.RUNNING
		and world.game_session.elapsed_seconds < 1.0 and world.get_enemy_spawner().spawning_enabled,
		"restart keeps the chosen mode and creates fresh clocks")
	flow = current_scene.get_node("GameFlowManager")
	flow.pause_game()
	var legacy: Dictionary = world.serialize()
	legacy.erase("game_session")
	legacy.erase("tutorial_progress")
	legacy.erase("wave_director")
	_check(world.deserialize(legacy) == OK and not world.game_session.active and world.new_game_mode == Rules.Mode.SANDBOX,
		"legacy checkpoint retains its spawner without inventing a party history")
	world.preset = 3
	world._generate_demo()
	_check(not world.game_session.active, "developer demonstrator is distinct from a normal session")
	flow.return_to_menu()
	await process_frame
	await process_frame
	_check(not paused and current_scene.get_node("Center/Card/Content/Mode").get_selected_id() == Rules.Mode.SANDBOX,
		"return to title clears the former mode and pause")
	manager.save_path = original_path
	for suffix: String in ["", ".bak", ".tmp"]:
		var test_file := TEST_SAVE + suffix
		if FileAccess.file_exists(test_file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_file))
	print("%s: game session (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
