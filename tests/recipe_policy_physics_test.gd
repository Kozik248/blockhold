extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Recipes = preload("res://tests/station_recipe_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const P = preload("res://scripts/economy/production_policy.gd")
var checks := 0
var failures := 0
var world: VoxelWorldManager
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds := 120.0) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	_check(E.load_data(Recipes.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "native multi-recipe station registers")
	var station := Vector3i(8,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	for x in [2,5,8,11]: world._register_block(Vector3i(x,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for x in [2,5,8]:
		for index in range(4 if x < 8 else 2):
			var body := world.deposit_resource(32 as C.BlockType,Vector3i(x,0,3))
			if body != null: original_ids.append(body.resource_id)
	_check(original_ids.size() == 10, "selected policy has ten distinct real inputs")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 7.0
	var manager := world.get_task_manager()
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,station,{"mode":P.Mode.TARGET,"limit":1,"active":true,"recipe_key":"test.fabric"})).accepted == 1, "normal target command selects second recipe")
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING and worker._work_time >= 0.15)
	_check(working, "native policy worker delivers ten ingredients and earns actual selected work")
	if working:
		var escrow: Array = worker.current_task.delivered_resource_ids
		_check(escrow.size() == 10 and original_ids.all(func(id: int): return id in escrow), "selected policy escrow contains exactly the ten original IDs")
		_check(manager.set_production_policy(station,P.Mode.CONTINUOUS,1,false,"test.loom"), "switching product interrupts the real working civilian")
		var returned := world.serialize()
		var fibers: Array = returned.debris.filter(func(item: Dictionary): return item.material_id == 32)
		_check(fibers.size() == 10 and fibers.all(func(item: Dictionary): return item.resource_id in original_ids) and returned.workers.all(func(item: Dictionary): return item.carried_material == 0), "switch returns all original ingredients once with no hidden cargo")
		_check(manager.production_policies[station].work_seconds == 0.0 and not manager.production_policies[station].active and manager.production_policies[station].recipe_key == "test.loom", "different product inherits no fabric progress or active demand")
		_check(manager.set_production_policy(station,P.Mode.TARGET,1,false,"test.fabric") and world.deserialize(world.serialize()) == OK, "switched-back paused selected policy and real refunds survive Save/Load")
		worker = world.get_workers()[0]
		worker.autonomy_enabled = true
		_check(manager.set_production_policy(station,P.Mode.TARGET,1,true), "legacy resume keeps the restored selected recipe")
	var complete := await _until(func(): return world.get_warehouse().material_count(34 as C.BlockType) == 1)
	_check(complete, "native resumed policy stores exactly one selected product")
	if complete:
		var saved := world.serialize()
		_check(saved.debris.all(func(item: Dictionary): return item.material_id not in [32,33]) and saved.debris.filter(func(item: Dictionary): return item.material_id == 34).size() == 1, "refund inputs are consumed once and default rope never appears")
		_check(world.deserialize(saved) == OK, "fulfilled selected stock target restores")
		for index in range(10): manager._resolve_production_policies()
		_check(not manager.tasks.any(func(task: Dictionary): return task.has("policy_cell")), "fulfilled selected target creates no duplicate batch after Load")
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(1280,720)
			var panel: Control = scene.get_node("MainHUD").production_queue_panel
			panel.policy_view = true
			panel.view_option.select(1)
			panel.show()
			panel.refresh(manager)
			await process_frame
			await process_frame
			_check(panel.rows.get_child(0).get_node("Title").text.to_lower().contains("testowa tkanina"), "GPU policy row names the selected product")
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/recipe-policy.png") == OK, "GPU captures fulfilled selected stock policy")
	if not working or not complete: print("POLICY TRACE: ",manager.production_policies," tasks=",manager.tasks," worker=",worker.state," cargo=",worker.carried_material," cell=",worker.current_cell)
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: recipe policy native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
