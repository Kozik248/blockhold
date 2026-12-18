extends SceneTree
const T = preload("res://scripts/system/tutorial_progress.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
const Rules = preload("res://scripts/system/mode_rules.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Policy = preload("res://scripts/economy/production_policy.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	var progress := T.new()
	_check(T.valid(progress.serialize()), "empty progress is a strict versioned DTO")
	_check(not progress.step_complete(0) and not progress.step_complete(4), "previewing guide does not complete exercises")
	progress.mark(T.Goal.STOCKPILE)
	_check(not progress.step_complete(1), "completed warehouse alone does not prove delivery")
	progress.mark(T.Goal.DELIVERY)
	_check(not progress.step_complete(1), "warehouse and delivery do not bypass initial carpenter production setup")
	progress.mark(T.Goal.CHOPPING)
	_check(progress.step_complete(1), "completed setup plus successful delivery completes warehouse exercise")
	var flags_before: int = progress.flags
	progress.mark(T.Goal.CHOPPING)
	_check(progress.flags == flags_before, "repeated completion is idempotent")
	for invalid in [0, -1, 3, 1024]:
		progress.mark(invalid)
	_check(progress.flags == flags_before, "unknown/composite achievement marks do not corrupt mask")
	progress.step = 3
	progress.collapsed = true
	var record := progress.serialize()
	var restored := T.new()
	restored.restore(record)
	_check(restored.serialize() == record, "navigation and dismissal restore along with historical goals")
	for mutation: Array in [["flags", -1], ["flags", 1024], ["flags", true], ["flags", 1.0],
		["step", -1], ["step", 5], ["step", true], ["collapsed", 1], ["version", 2], ["version", true]]:
		var invalid := record.duplicate()
		invalid[mutation[0]] = mutation[1]
		_check(not T.valid(invalid), "invalid tutorial field rejects: %s" % str(mutation))
	var extra := record.duplicate()
	extra.injected = Node.new()
	_check(not T.valid(extra), "extra object field cannot enter tutorial save DTO")
	extra.injected.free()
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	world.record_tutorial_goal(worker, T.Goal.HARVEST)
	_check(world.tutorial_progress.flags == 0, "demonstrator work does not award tutorial goals")
	world.preset = 7
	world.last_island_seed = 17
	world.start_game_session()
	worker.faction_id = Faction.Id.HOSTILE
	world.record_tutorial_goal(worker, T.Goal.HARVEST)
	_check(world.tutorial_progress.flags == 0, "foreign worker cannot award player goals")
	worker.faction_id = Faction.Id.PLAYER
	world.record_tutorial_goal(worker, T.Goal.HARVEST)
	world.tutorial_progress.step = 2
	world.tutorial_progress.collapsed = true
	var snapshot := world.serialize()
	_check(Validator.validate(snapshot) == OK, "normal world includes valid optional tutorial progress")
	var original_worker_id := worker.get_instance_id()
	var original_record: Dictionary = world.tutorial_progress.serialize()
	var corrupt := snapshot.duplicate(true)
	corrupt.tutorial_progress.flags = -1
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and worker.get_instance_id() == original_worker_id
		and world.tutorial_progress.serialize() == original_record, "malformed progress rejects before changing scene or UI history")
	world.tutorial_progress.flags = 0
	world.tutorial_progress.step = 0
	world.tutorial_progress.collapsed = false
	_check(world.deserialize(snapshot) == OK and world.tutorial_progress.serialize() == original_record,
		"real world restore retains earned goal and dismissed guide")
	var hud := scene.get_node("MainHUD") as MainHUD
	hud.configure_task_tracking(world)
	hud.refresh_general_cards()
	_check(hud.first_game_panel.step == 2 and not hud.first_game_panel.content.visible,
		"restored HUD adopts persistent navigation and dismissal")
	var legacy := snapshot.duplicate(true)
	legacy.erase("tutorial_progress")
	_check(world.deserialize(legacy) == OK and world.tutorial_progress.flags == 0
		and world.tutorial_progress.step == 0 and not world.tutorial_progress.collapsed,
		"legacy session without tutorial history starts unearned open guide")
	var entries := Help.steps(world)
	_check(entries[2].title == "3. Uruchom magazyn" and entries[4].title == "5. Utrzymuj zapas desek"
		and not entries[4].complete, "Sandbox guide builds toward the warehouse and plank production")
	var stone_cell := Vector3i(7, 1, 7)
	_check(world.place_blueprint(stone_cell, Catalog.BlockType.STONE) and not Help.steps(world)[3].complete,
		"a planned block does not complete the Sandbox construction step")
	_check(world.commit_build(stone_cell, Catalog.BlockType.STONE) and Help.steps(world)[3].complete,
		"a built stone block completes the Sandbox construction step")
	var station := Vector3i(8, 1, 7)
	_check(world.place_blueprint(station, Catalog.BlockType.CHOPPING_BLOCK)
		and world.commit_build(station, Catalog.BlockType.STONE), "fixture builds a valid carpenter station")
	_check(world.get_task_manager().set_production_policy(station, Policy.Mode.TARGET, 4, true)
		and Help.steps(world)[4].complete, "only a configured active target completes the last Sandbox step")
	hud.configure_task_tracking(world)
	hud.first_game_panel.step = 4
	hud.first_game_panel.refresh(world)
	_check(hud.first_game_panel.instruction.text.contains("Zapas osady: 0 · Zamówione: 0")
		and hud.first_game_panel.instruction.text.contains("Do celu brakuje: 4"), "the empty island reports its real plank shortfall")
	_check(hud.first_game_panel.instruction.text.contains("Utrzymuj zapas desek")
		and hud.first_game_panel.instruction.text.contains("Najwyższy docelowy zapas desek: 4 szt.")
		and hud.first_game_panel.instruction.text.contains("Brak miejsca na deski w magazynie")
		and hud.first_game_panel.instruction.text.contains("Ćwiczenie wykonane"), "Sandbox guide renders its own completion rules")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/sandbox-first-game-guide.png") == OK,
			"Sandbox production guide renders in the game HUD")
	var stockpile := Vector3i(7, 1, 9)
	_check(world.place_blueprint(stockpile, Catalog.BlockType.STOCKPILE)
		and world.commit_build(stockpile, Catalog.BlockType.WOOD_PLANK), "build a usable stockpile")
	var warehouse := world.get_warehouse()
	_check(warehouse.set_stockpile_filter(stockpile, "ore", 4)
		and Help.steps(world)[4].text.contains("Brak miejsca na deski"),
		"a stockpile filtered to ore cannot receive planks")
	_check(warehouse.set_stockpile_filter(stockpile, "wood_plank", 4), "allow planks at the stockpile")
	hud.refresh_general_cards()
	_check(not hud.first_game_panel.instruction.text.contains("Brak miejsca na deski")
		and hud.first_game_panel.instruction.text.contains("Najwyższy docelowy zapas desek: 4 szt."),
		"an eligible stockpile clears the storage hint while preserving the target")
	_check(world.get_task_manager().set_production_policy(station, Policy.Mode.TARGET, 4, false),
		"the plank stock target can be disabled")
	hud.refresh_general_cards()
	_check(not Help.steps(world)[4].complete
		and not hud.first_game_panel.instruction.text.contains("Ćwiczenie wykonane")
		and hud.first_game_panel.instruction.text.contains("Do zapasu"),
		"the ordinary HUD refresh restores setup instructions for a disabled target")
	var stock_checkpoint := world.serialize()
	_check(world.get_task_manager().set_production_policy(station, Policy.Mode.TARGET, 9, true),
		"change the live target before loading the saved state")
	_check(Validator.validate(stock_checkpoint) == OK and world.deserialize(stock_checkpoint) == OK,
		"a checkpoint with a disabled plank target validates and restores")
	hud.refresh_general_cards()
	_check(hud.first_game_panel.step == 4 and not Help.steps(world)[4].complete
		and hud.first_game_panel.instruction.text.contains("Do zapasu"),
		"the loaded disabled target restores the setup instructions")
	world.game_session.mode = Rules.Mode.INVASION
	_check(Help.steps(world)[4].title == "5. Wyznacz obronę" and not Help.steps(world)[4].has("complete"),
		"Invasion guide keeps its defense objective and original progress checks")
	_check(Help.steps(world)[4].text.contains("Standard · Wrogowie w kolejnych falach: 2 / 4 / 6"),
		"Standard guide displays the current profile's waves")
	_check(Help.steps(world)[4].text.contains("Na przygotowanie: 5 min · Przerwy między falami: 60 s"),
		"Standard guide displays its preparation time and wave break")
	world.game_session.rule_profile = Rules.PROFILE_TRAINING
	_check(Help.steps(world)[4].text.contains("Trening · Wrogowie w kolejnych falach: 1 / 2 / 3"),
		"Training guide displays its own waves")
	_check(Help.steps(world)[4].text.contains("Na przygotowanie: 15 min · Przerwy między falami: 90 s"),
		"Training guide displays its preparation time and wave break")
	if DisplayServer.get_name() != "headless":
		world._show_threat_status()
		hud.first_game_panel.refresh(world)
		for frame in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		_check(hud.first_game_panel.instruction.is_visible_in_tree()
			and hud.first_game_panel.instruction.text.contains("1 / 2 / 3"),
			"the live Training guide displays the wave counts")
		_check(root.get_texture().get_image().save_png("res://output/invasion-training-guide.png") == OK,
			"capture the Training guide in the HUD")
	world.game_session.format_version = 1
	_check(not Help.steps(world)[4].text.contains("Wrogowie w kolejnych falach"),
		"legacy timer sessions do not show a wave schedule")
	world.game_session.defeat()
	world.record_tutorial_goal(world.get_workers()[0], T.Goal.SWORD)
	_check(world.tutorial_progress.flags == 0, "terminal session does not earn new goals")
	scene.free()
	await process_frame
	print("%s: tutorial progress (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
