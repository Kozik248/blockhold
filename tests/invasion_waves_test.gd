extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Rules = preload("res://scripts/system/mode_rules.gd")
const Director = preload("res://scripts/combat/wave_director.gd")
const Session = preload("res://scripts/system/game_session.gd")
const Flow = preload("res://scripts/system/game_flow_manager.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	print("Wave integration %d: %s" % [checks, message])
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		if name in ["victory", "defeat"]:
			var card := current_scene.get_node("GameFlowManager/GameOverScreen/Center/Card") as ScrollContainer
			_check(card.size.y < 600.0, "result card fits its content at 1280 x 800: " + name)
		_check(root.get_texture().get_image().save_png("res://output/invasion-%s.png" % name) == OK, "result rendered: " + name)

func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var flow := scene.get_node("GameFlowManager") as CanvasLayer
	world.preset = 7
	world.last_island_seed = 12345
	world.new_game_mode = Rules.Mode.INVASION
	world.start_game_session()
	var spawner := world.get_enemy_spawner()
	_check(world.wave_director != null and world.game_session.uses_waves(), "normal Invasion owns a director")
	_check(spawner.spawn_enemy() == null, "legacy/manual timer cannot bypass wave composition")
	var preparation := world.serialize()
	_check(world.deserialize(preparation) == OK and world.wave_director.serialize() == preparation.wave_director,
		"preparation checkpoint preserves phase and countdown")
	var threat_status := scene.get_node("HUD/Panel/Text/ThreatStatus") as Label
	world._show_threat_status()
	_check(threat_status.visible and threat_status.text.ends_with("Fala 1/3 za 05:00 · liczba wrogów: 2"),
		"restored preparation shows the upcoming wave in the HUD")
	await _capture("preparation")
	spawner = world.get_enemy_spawner()
	world.advance_session_waves(300.0)
	world.set_physics_process(true)
	await create_timer(0.15, true).timeout
	world.set_physics_process(false)
	_check(spawner.alive_count() == 1 and world.wave_director.issued == 1, "native world physics spawns a tracked EnemyAI")
	for enemy: Node in world.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	var attack := world.serialize()
	var old_worker: Node = world.get_workers()[0]
	for change: String in ["missing", "identity", "clock", "result"]:
		var corrupt := attack.duplicate(true)
		match change:
			"missing": corrupt.erase("wave_director")
			"identity": corrupt.wave_director.active_ids[0] = corrupt.workers[0].entity_id
			"clock": corrupt.spawner.seconds_remaining += 1.0
			"result": corrupt.game_session.status = Session.Status.VICTORY
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and is_instance_valid(old_worker), "inconsistent wave rejects before teardown: " + change)
	_check(world.deserialize(attack) == OK and world.wave_director.serialize() == attack.wave_director,
		"mid-attack restore preserves receipts and remaining wave members")
	world._show_threat_status()
	_check(threat_status.text.contains("Wprowadzeni wrogowie: 1/2") and threat_status.text.contains("Następny za"),
		"restored wave shows issued enemies and the next arrival in the actual HUD")
	spawner = world.get_enemy_spawner()
	for enemy: Node in world.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	world.advance_session_waves(5.0)
	_check(spawner.alive_count() == 2 and world.wave_director.phase == Director.Phase.CLEARING, "first wave emits its finite composition")
	world.advance_session_waves(300.0)
	_check(world.wave_director.phase == Director.Phase.CLEARING and world.game_session.status == Session.Status.RUNNING,
		"survivors block both break and victory")
	spawner.clear_enemies()
	_check(world.wave_director.phase == Director.Phase.SPAWNING and world.wave_director.total_defeated == 0,
		"developer clear cannot complete a wave")
	await process_frame
	world.advance_session_waves(1.0)
	world.advance_session_waves(5.0)
	_check(spawner.alive_count() == 2 and world.wave_director.issued == 2, "director replaces cleared members")
	for enemy: Node in world.get_node("Enemies").get_children():
		enemy.take_damage(10000)
	world.advance_session_waves(0.01)
	_check(world.wave_director.phase == Director.Phase.INTERMISSION and world.wave_director.total_defeated == 2,
		"actual EnemyAI damage deaths clear the wave exactly once")
	var intermission := world.serialize()
	_check(world.deserialize(intermission) == OK and world.wave_director.serialize() == intermission.wave_director,
		"break checkpoint preserves completed wave and statistics")
	world._show_threat_status()
	_check(threat_status.text.ends_with("Fala 2/3 za 01:00 · liczba wrogów: 4"),
		"restored break shows the next wave in the HUD")
	await _capture("intermission")
	spawner = world.get_enemy_spawner()
	var steps_left := 600 # About fifteen are needed.
	while world.game_session.status == Session.Status.RUNNING and steps_left > 0:
		steps_left -= 1
		world.advance_session_waves(300.0)
		for enemy: Node in world.get_node("Enemies").get_children():
			enemy.set_physics_process(false)
			if enemy.is_alive():
				enemy.take_damage(10000)
		await process_frame
	_check(world.game_session.status == Session.Status.VICTORY and world.wave_director.completed_waves == 3
		and world.wave_director.total_defeated == 12 and spawner.alive_count() == 0, "final real wave resolves to victory")
	_check(paused and flow.state == Flow.State.GAME_OVER and flow.get_node("GameOverScreen").visible,
		"victory freezes simulation and displays the result screen")
	_check(flow.get_node("GameOverScreen/Center/Card/Content/Title").text == "ZWYCIĘSTWO"
		and "Pokonani: 12" in flow.get_node("GameOverScreen/Center/Card/Content/Results").text,
		"result shows victory and actual party statistics")
	_check(not flow.resume_game(), "finished Invasion cannot resume")
	paused = false # Exercise authority independently of the result screen's pause.
	var finished_actor := world.get_entity_id(world.get_workers()[0])
	var terminal_command := world.make_game_command(GameCommand.Kind.MOVE, [finished_actor], Vector3i(4, 0, 3))
	_check(world.execute_game_command(terminal_command).reason == "unavailable", "finished session rejects fresh commands even without UI pause")
	paused = true
	await _capture("victory")
	var victory := world.serialize()
	_check(world.deserialize(victory) == OK and world.game_session.status == Session.Status.VICTORY
		and paused and flow.state == Flow.State.GAME_OVER, "victory checkpoint restores a frozen result")
	var health: int = world.get_home_crystal().health
	world.get_home_crystal().take_damage(10000)
	_check(world.get_home_crystal().health == health and world.game_session.status == Session.Status.VICTORY,
		"late damage cannot replace the final result")
	var manager := root.get_node("SaveManager")
	var original: String = manager.save_path
	manager.save_path = "user://invasion-waves-test.sav"
	_check(manager.save_game(world) == OK, "victory writes through the compressed save envelope")
	world.game_session.elapsed_seconds = 99.0
	var result_load := flow.get_node("GameOverScreen/Center/Card/Content/Load") as Button
	flow._refresh_save_availability()
	_check(result_load.is_visible_in_tree() and not result_load.disabled, "result offers the selected checkpoint")
	result_load.pressed.emit()
	_check(world.game_session.serialize() == victory.game_session and flow.state == Flow.State.GAME_OVER,
		"loading a victory from the result screen restores its frozen outcome")
	_check(world.deserialize(attack) == OK, "unfinished checkpoint may replace a result")
	flow._set_state(Flow.State.RUNNING)
	_check(manager.save_game(world) == OK, "active battle writes the selected checkpoint before defeat")
	world.get_home_crystal().take_damage(10000)
	_check(world.game_session.status == Session.Status.DEFEAT and world.wave_director.phase == Director.Phase.DEFEAT
		and paused and flow.get_node("GameOverScreen/Center/Card/Content/Title").text == "PORAŻKA", "crystal death ends the active wave with defeat")
	await _capture("defeat")
	var defeat := world.serialize()
	_check(world.deserialize(defeat) == OK and world.wave_director.phase == Director.Phase.DEFEAT,
		"unfinished defeated wave remains loadable")
	var before_failed_load := world.serialize()
	var checkpoint: PackedByteArray = FileAccess.get_file_as_bytes(manager.save_path)
	var file := FileAccess.open(manager.save_path, FileAccess.WRITE)
	file.store_string("corrupt checkpoint")
	file.close()
	result_load.pressed.emit()
	var notice := flow.get_node("GameOverScreen/Center/Card/Content/Error") as Label
	_check(notice.is_visible_in_tree() and notice.text.begins_with("Nie udało się wczytać zapisu")
		and flow.state == Flow.State.GAME_OVER and paused and world.serialize() == before_failed_load,
		"failed result-screen load explains the error and preserves the defeated session")
	file = FileAccess.open(manager.save_path, FileAccess.WRITE)
	file.store_buffer(checkpoint)
	file.close()
	result_load.pressed.emit()
	_check(flow.state == Flow.State.PAUSED and paused and world.game_session.serialize() == attack.game_session
		and world.wave_director.serialize() == attack.wave_director,
		"result-screen load restores the saved battle and waits for explicit resume")
	_check(flow.resume_game() and not paused, "recovered battle resumes through the ordinary pause menu")
	manager.save_path = original
	for suffix: String in ["", ".bak", ".tmp"]:
		var path := "user://invasion-waves-test.sav" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var legacy := preparation.duplicate(true)
	legacy.erase("wave_director")
	legacy.game_session.version = 1
	legacy.game_session.rules_version = 1
	legacy.spawner.spawn_interval = 60.0
	legacy.spawner.seconds_remaining = 12.0
	_check(world.deserialize(legacy) == OK and world.wave_director == null and not world.game_session.uses_waves()
		and world.game_session.format_version == 1, "BH-002 saves preserve their original timer without fabricating progress")
	_check(world.serialize().game_session.version == 1, "legacy session keeps its format when re-saved")
	scene.free()
	paused = false
	await _training_attack_restore()
	print("%s: Invasion waves (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _training_attack_restore() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.preset = 7
	world.last_island_seed = 42
	world.new_game_mode = Rules.Mode.INVASION
	world.new_game_rule_profile = Rules.PROFILE_TRAINING
	world.start_game_session()
	world.advance_session_waves(900.0)
	world.set_physics_process(true)
	await create_timer(0.15, true).timeout
	world.set_physics_process(false)
	var attack := world.serialize()
	_check(world.get_enemy_spawner().alive_count() == 1 and world.wave_director.phase == Director.Phase.CLEARING,
		"Training first wave has one live attacker before save")
	_check(world.deserialize(attack) == OK and world.game_session.rule_profile == Rules.PROFILE_TRAINING
		and world.wave_director.serialize() == attack.wave_director, "Training attack restores its own wave and profile")
	world.advance_session_waves(5.0)
	_check(world.get_enemy_spawner().alive_count() == 1 and world.wave_director.issued == 1,
		"restored Training wave does not spawn a Standard reinforcement")
	for enemy: Node in world.get_node("Enemies").get_children():
		enemy.take_damage(10000)
	world.advance_session_waves(0.01)
	_check(world.wave_director.total_defeated == 1 and world.wave_director.phase == Director.Phase.INTERMISSION,
		"restored attacker death advances Training exactly once")
	world._show_threat_status()
	var label := scene.get_node("HUD/Panel/Text/ThreatStatus") as Label
	_check(label.visible and label.text.ends_with("Fala 2/3 za 01:30 · liczba wrogów: 2"),
		"Training HUD gives the registered break and second wave size after restored combat")
	await _capture_training(label)
	scene.free()


func _capture_training(_label: Label) -> void:
	pass
