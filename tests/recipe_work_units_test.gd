extends "res://tests/recipe_policy_test.gd"
const Intent = preload("res://scripts/ai/task_intent.gd")
const Clock = preload("res://scripts/economy/recipe_work_cycle.gd")
func _run() -> void:
	var data := Recipes.data()
	var recipe: Dictionary = data.recipes.back()
	recipe.version = 2
	recipe.erase("work_seconds")
	recipe.work_units = 10
	data.bundles = [{"key":"test.units_bundle","name":"Testowe jednostki pracy","recipes":[{"recipe_key":"test.fabric","batches":2}]}]
	_check(E.valid(data) and E.load_data(data), "version two recipe accepts measured work units without seconds")
	_check(C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "unit recipe joins the native multi-product station")
	_check(C.craft_work_units(46 as C.BlockType,"test.fabric") == 10 and C.craft_seconds(46 as C.BlockType,"test.fabric") == 0.0, "work units never masquerade as elapsed seconds")
	_check(C.craft_work_text(46 as C.BlockType,"test.fabric").contains("10") and not C.craft_work_text(46 as C.BlockType,"test.fabric").ends_with(" s"), "picker label identifies work count")
	_check(C.craft_work_units(C.BlockType.FORGE) == 0 and C.craft_seconds(C.BlockType.FORGE) == 2.0, "locked timed core recipes preserve authored contract")
	for value: Variant in [true,0,-1,1.5,10001,INF,"10"]:
		var bad := data.duplicate(true)
		bad.recipes.back().work_units = value
		_check(not E.load_data(bad) and E.recipe("test.fabric").work_units == 10, "malformed work-unit catalog reload rejects atomically")
	var ambiguous := data.duplicate(true)
	ambiguous.recipes.back().work_seconds = 2.0
	_check(not E.valid(ambiguous), "one recipe cannot mix seconds and unit count")
	var clock := Clock.advance(0.0,0.249,0.5)
	_check(clock.contacts == 0 and clock.phase < 0.5, "simulation clock cannot report contact before tool peak")
	clock = Clock.advance(clock.phase,0.001,0.5)
	_check(clock.contacts == 1 and is_equal_approx(clock.phase,0.5), "simulation contact occurs exactly at peak phase")
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var cell := Vector3i(8,1,8)
	world._register_block(cell,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var manager := world.get_task_manager()
	manager.add_craft_task(cell,"test.fabric")
	var saved := world.serialize()
	_check(saved.task_intents[0].version == 3 and saved.task_intents[0].work_units == 0 and saved.task_intents[0].work_seconds == 0.0 and Intent.valid(saved.task_intents[0]), "manual unit intent is explicit strict version three")
	var task := manager.find_intent(saved.task_intents[0].id)
	task.work_units = 3
	saved = world.serialize()
	_check(saved.task_intents[0].work_units == 3 and world.deserialize(saved) == OK and manager.find_intent(saved.task_intents[0].id).work_units == 3, "completed units survive normal restore without time conversion")
	for value: Variant in [true,-1,11,0.5,NAN]:
		var bad := saved.duplicate(true)
		bad.task_intents[0].work_units = value
		_check(world.deserialize(bad) != OK and manager.find_intent(saved.task_intents[0].id).work_units == 3, "corrupt completed unit count rejects before teardown")
	for value: Variant in [true,NAN,0.01,2.01]:
		var bad := saved.duplicate(true)
		bad.workers[0].work_cycle_seconds = value
		_check(world.deserialize(bad) != OK and manager.find_intent(saved.task_intents[0].id).work_units == 3, "invalid authored simulation pacing rejects before teardown")
	for version: Variant in [true,false,null,"3",4]:
		var bad := saved.duplicate(true)
		bad.task_intents[0].version = version
		_check(world.deserialize(bad) != OK and manager.find_intent(saved.task_intents[0].id).work_units == 3, "malformed unit-intent version rejects before typed comparisons")
	var mismatched := saved.duplicate(true)
	mismatched.task_intents[0].version = 2
	mismatched.task_intents[0].erase("work_units")
	_check(world.deserialize(mismatched) != OK, "timed historical intent cannot silently reinterpret a unit recipe")
	manager.clear_tasks()
	manager.rebuild_workstations()
	_check(manager.set_production_policy(cell,P.Mode.TARGET,1,true,"test.fabric") and manager._resolve_production_policies(), "target policy creates unit-count production")
	manager.tasks[0].work_units = 4
	_check(manager.set_production_policy(cell,P.Mode.TARGET,1,false) and manager.production_policies[cell].version == 3 and manager.production_policies[cell].work_units == 4, "policy pause captures completed units")
	var paused := world.serialize()
	for version: Variant in [true,false,null,"3",4]:
		var bad := paused.duplicate(true)
		bad.production_policies[0].version = version
		_check(world.deserialize(bad) != OK and manager.production_policies[cell].work_units == 4, "malformed unit-policy version rejects before typed comparisons")
	for value: Variant in [true,-1,11,0.5,INF]:
		var corrupt := paused.duplicate(true)
		corrupt.production_policies[0].work_units = value
		_check(world.deserialize(corrupt) != OK and manager.production_policies[cell].work_units == 4, "malformed saved policy counter rejects atomically")
	_check(world.deserialize(paused) == OK and manager.production_policies[cell].work_units == 4, "paused unit policy survives save/load")
	_check(manager.set_production_policy(cell,P.Mode.TARGET,1,true) and manager._resolve_production_policies() and manager.tasks[0].work_units == 4 and manager.production_policies[cell].work_units == 0, "resume seeds unit progress exactly once")
	_check(manager.set_production_policy(cell,P.Mode.TARGET,1,false,"test.loom") and not manager.production_policies[cell].has("work_units") and manager.production_policies[cell].work_seconds == 0.0, "switching to timed recipe discards incompatible unit progress")
	manager.set_production_policy(cell,P.Mode.MANUAL,1,false)
	manager.clear_tasks()
	manager.rebuild_workstations()
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,cell,{"batches":1,"bundle_key":"test.units_bundle"})).accepted == 2, "normal named bundle creates two separate unit-count intents")
	var bundled := world.serialize()
	_check(bundled.task_intents.size() == 2 and bundled.task_intents.all(func(row: Dictionary): return row.version == 3 and row.work_units == 0 and row.recipe_key == "test.fabric") and world.deserialize(bundled) == OK, "bundled unit recipes preserve independent progress and strict snapshot mode")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: recipe work units (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
