extends SceneTree
const Rules = preload("res://scripts/system/mode_rules.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
	return ok
func await_world() -> VoxelWorldManager:
	await process_frame
	await process_frame
	if not is_instance_valid(current_scene):
		check(false, "scene exists after normal scene transition")
		return null
	var world := current_scene.get_node_or_null("VoxelWorldManager") as VoxelWorldManager
	if not check(world != null, "normal scene owns its live world"):
		return null
	var deadline := Time.get_ticks_msec() + 1200000
	while (world.is_world_generating() or world.is_world_loading() or not world.game_session.active) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not world.is_world_generating() and not world.is_world_loading() and world.game_session.active, "normal configured world finishes generation")
	return world
func finish() -> void:
	paused = false
	if is_instance_valid(current_scene):
		var scene := current_scene
		current_scene = null
		scene.free()
	await process_frame
	print("%s: training menu/save/restart flow (%d checks,%d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
func capture_profile(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://output/invasion-profile-%s.png" % name) == OK,
			"profile description rendered: " + name)

func run() -> void:
	root.size = Vector2i(1024, 768)
	check(change_scene_to_file("res://scenes/main_menu.tscn") == OK, "normal main menu loads")
	await process_frame
	await process_frame
	var menu := current_scene as MainMenu
	menu._mode.select(1)
	menu._mode.item_selected.emit(1)
	var profile := menu.get_node_or_null("Center/Card/Content/InvasionProfile") as OptionButton
	if not check(profile != null and profile.visible, "Invasion exposes registered profile choice"):
		await finish()
		return
	check(menu._mode_description.text == "Przygotowanie: 5 min · Przerwy: 60 s\nWrogowie w kolejnych falach: 2 / 4 / 6",
		"Standard describes its preparation, breaks and actual wave composition")
	await capture_profile("standard")
	profile.select(1)
	profile.item_selected.emit(1)
	check(profile.get_item_metadata(profile.selected) == Rules.PROFILE_TRAINING
		and menu._mode_description.text == "Przygotowanie: 15 min · Przerwy: 90 s\nWrogowie w kolejnych falach: 1 / 2 / 3",
		"Training describes its distinct preparation, breaks and wave composition")
	await capture_profile("training")
	menu._mode.select(0)
	menu._mode.item_selected.emit(0)
	check(not profile.visible and menu._mode_description.text == "Buduj i rozwijaj osadę bez najazdów.",
		"Sandbox hides the profile and restores the peaceful mode description")
	menu._mode.select(1)
	menu._mode.item_selected.emit(1)
	menu._seed_input.text = "12345"
	for index in range(menu._layout.item_count):
		if menu._layout.get_item_metadata(index) == "siege.v1":
			menu._layout.select(index)
	menu.start_game()
	var world: VoxelWorldManager = await await_world()
	if not is_instance_valid(world):
		await finish()
		return
	check(world.game_session.rule_profile == Rules.PROFILE_TRAINING and world.wave_director.rule_profile == Rules.PROFILE_TRAINING, "actual Start transfers the chosen profile to session and wave owner")
	check(is_equal_approx(world.game_session.elapsed_seconds + world.wave_director.remaining, 900.0), "initialization consumes actual game time from training preparation")
	check(Rules.INVASION_PREPARATION == 300.0 and Rules.WAVE_COUNTS == [2, 4, 6], "training start preserves Standard global rules")
	var flow := current_scene.get_node("GameFlowManager") as GameFlowManager
	check(flow.pause_game(), "normal pause freezes save configuration")
	var saved := world.serialize()
	check(Validator.validate(saved) == OK, "generated training checkpoint validates through extracted serializer")
	var manager := root.get_node("SaveManager")
	check(manager.save_game(world) == OK, "normal isolated slot writes generated training checkpoint")
	var info: Dictionary = manager.slot_summary(manager.active_slot)
	check(info.error == OK and info.get("rule_profile") == Rules.PROFILE_TRAINING, "verified slot summary carries registered training profile")
	var seconds := ceili(saved.wave_director.remaining)
	var forecast := "Fala 1/3 za %02d:%02d · liczba wrogów: 1" % [seconds / 60, seconds % 60]
	check(info.get("wave_caption") == forecast, "verified slot summary forecasts from the saved preparation clock")
	flow.save_options.open_details()
	await process_frame
	check(flow.save_options.details_label.text.contains("Profil: Trening\n" + forecast), "actual slot details identify Training and display the saved forecast")
	await capture_profile("saved-training")
	flow.save_options.close_details()
	flow.restart_game()
	world = await await_world()
	if not is_instance_valid(world):
		await finish()
		return
	check(world.game_session.rule_profile == Rules.PROFILE_TRAINING and world.map_layout == "siege.v1" and world.last_island_seed == 12345, "ordinary Restart preserves profile, layout and seed")
	check(is_equal_approx(world.game_session.elapsed_seconds + world.wave_director.remaining, 900.0), "restarted training owns a fresh coherent preparation clock")
	world._show_threat_status()
	var status := current_scene.get_node("HUD/Panel/Text/ThreatStatus") as Label
	check(status.text.contains("Invasion / Trening"), "live HUD text distinguishes the current profile")
	var saved_ids: Array[int] = []
	for entry: Dictionary in saved.workers:
		saved_ids.append(entry.entity_id)
	saved_ids.sort()
	flow = current_scene.get_node("GameFlowManager") as GameFlowManager
	flow.return_to_menu()
	await process_frame
	await process_frame
	var returned_menu := current_scene as MainMenu
	if not check(returned_menu != null, "normal Return to menu opens the real main menu"):
		await finish()
		return
	check(returned_menu._mode.selected == 0 and not returned_menu._profile.visible, "returned menu defaults to Sandbox without inheriting a hidden training selection")
	returned_menu.load_game()
	world = await await_world()
	if not is_instance_valid(world):
		await finish()
		return
	check(world.game_session.rule_profile == Rules.PROFILE_TRAINING and world.wave_director.rule_profile == Rules.PROFILE_TRAINING, "ordinary menu Load restores saved Training independently of current Sandbox choice")
	check(world.new_game_rule_profile == Rules.PROFILE_TRAINING and world.map_layout == "siege.v1" and world.last_island_seed == 12345, "menu Load restores profile, saved layout and seed together")
	var loaded_ids: Array[int] = []
	for actor: WorkerAI in world.get_workers():
		loaded_ids.append(world.get_entity_id(actor))
	loaded_ids.sort()
	check(loaded_ids == saved_ids, "ordinary menu Load restores the exact saved worker identities")
	check(not manager.has_pending_load() and Validator.validate(world.serialize()) == OK, "pending slot state is consumed once and yields a valid live world")
	flow = current_scene.get_node("GameFlowManager") as GameFlowManager
	flow.restart_game()
	world = await await_world()
	if not is_instance_valid(world):
		await finish()
		return
	check(world.game_session.rule_profile == Rules.PROFILE_TRAINING and world.map_layout == "siege.v1" and world.last_island_seed == 12345, "Restart after menu Load keeps the saved training configuration")
	check(is_equal_approx(world.game_session.elapsed_seconds + world.wave_director.remaining, 900.0), "restart after menu Load gets its own registered preparation clock")
	await finish()
