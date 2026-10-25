extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Recipes = preload("res://tests/station_recipe_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const P = preload("res://scripts/economy/production_policy.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Recipes.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "two products share one registered station")
	var cell := Vector3i(8,1,8)
	world._register_block(cell,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var manager := world.get_task_manager()
	var supply := {32:10}
	var planned: Array[Dictionary] = []
	_check(manager._plan_material(34 as C.BlockType,1,supply,planned,cell,[]) and planned.size() == 1 and planned[0].recipe_key == "test.fabric" and supply[32] == 0, "dependency planner selects the second recipe and spends its ten input credits")
	_check(manager._production_stations(34 as C.BlockType,cell) == [cell], "producer lookup includes a station's non-default product")
	planned.clear()
	supply = {32:9}
	_check(not manager._plan_material(34 as C.BlockType,1,supply,planned,cell,[]) and planned.is_empty() and supply == {32:9}, "insufficient selected recipe inputs leave the trial unchanged")
	var command := world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,cell,{"mode":P.Mode.TARGET,"limit":1,"active":true,"recipe_key":"test.fabric"})
	var old := command.duplicate(true)
	old.version = 22
	_check(Cmd.valid(command) and not Cmd.valid(old), "explicit policy product requires command version 23")
	_check(world.execute_game_command(command).accepted == 1, "normal command creates selected target policy")
	_check(manager._resolve_production_policies() and manager.tasks.size() == 1 and manager.tasks[0].recipe_key == "test.fabric", "selected target creates exactly one corresponding batch")
	_check(not manager._resolve_production_policies() and manager.tasks.size() == 1, "repeated policy polling cannot duplicate the selected batch")
	manager.tasks[0].work_seconds = 0.35
	_check(manager.set_production_policy(cell,P.Mode.TARGET,1,false) and manager.production_policies[cell].recipe_key == "test.fabric" and is_equal_approx(manager.production_policies[cell].work_seconds,0.35), "legacy pause operation retains recipe identity and its earned work")
	var saved := world.serialize()
	_check(saved.production_policies[0].version == 2 and P.valid(saved.production_policies[0]), "selected policy is a strict version-two value DTO")
	for mutation: Array in [["recipe_key","forge.sword"],["recipe_key","unknown"],["recipe_key",false],["work_seconds",0.76]]:
		var bad := saved.duplicate(true)
		bad.production_policies[0][mutation[0]] = mutation[1]
		_check(world.deserialize(bad) != OK and manager.production_policies[cell].recipe_key == "test.fabric", "invalid policy selection rejects atomically: " + str(mutation))
	_check(world.deserialize(saved) == OK and manager.production_policies[cell].recipe_key == "test.fabric", "selected paused policy survives ordinary Load")
	_check(manager.set_production_policy(cell,P.Mode.TARGET,1,true) and manager._resolve_production_policies() and is_equal_approx(manager.tasks[0].work_seconds,0.35), "resume seeds earned work once into the selected product")
	_check(manager.set_production_policy(cell,P.Mode.CONTINUOUS,1,false,"test.loom") and manager.production_policies[cell].work_seconds == 0.0 and manager.tasks.is_empty(), "switching product resets incompatible progress and retires the old derived batch")
	var before: Dictionary = manager.production_policies[cell].duplicate(true)
	_check(not manager.set_production_policy(cell,P.Mode.TARGET,1,true,"forge.sword") and manager.production_policies[cell] == before, "foreign product cannot destroy an existing policy")
	manager.set_production_policy(cell,P.Mode.MANUAL,1,false)
	manager.add_craft_task(cell,"test.loom")
	manager.set_production_policy(cell,P.Mode.TARGET,1,true,"test.fabric")
	_check(manager._resolve_production_policies() and manager.tasks.size() == 2 and manager._production_total(34) == 1 and manager._production_total(33) == 2, "manual promises of another product do not satisfy the selected stock target")
	manager.set_production_policy(cell,P.Mode.MANUAL,1,false)
	manager.clear_tasks()
	manager.rebuild_workstations()
	manager.set_production_policy(cell,P.Mode.TARGET,1,true,"test.fabric")
	world.get_debris_pool().activations_per_frame = 0
	world.spawn_debris(34 as C.BlockType,world.to_global(Vector3(12.5,1.5,12.5)))
	_check(not manager._resolve_production_policies() and manager.tasks.is_empty() and manager._dependency_supply().get(34,0) == 1, "physical pending output of a non-default recipe satisfies target and dependency credit")
	var legacy := saved.duplicate(true)
	legacy.production_policies[0].erase("recipe_key")
	legacy.production_policies[0].version = 1
	_check(world.deserialize(legacy) == OK and manager.set_production_policy(cell,P.Mode.TARGET,1,true) and manager._resolve_production_policies() and manager.tasks[0].recipe_key == "test.loom", "historical policy restores the original default recipe")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: recipe policies (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
