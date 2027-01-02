extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Recipes = preload("res://tests/station_recipe_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Balance = preload("res://scripts/economy/material_balance.gd")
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
func _until(condition: Callable, seconds := 90.0) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	_check(E.load_data(Recipes.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "two recipes register for one native station")
	var station := Vector3i(8,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	for point: Vector3i in [Vector3i(2,0,3),Vector3i(5,0,3),Vector3i(8,0,3),Vector3i(11,0,3),Vector3i(2,0,5),Vector3i(5,0,5)]:
		world._register_block(point,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for point: Vector3i in [Vector3i(2,0,3),Vector3i(5,0,3),Vector3i(8,0,3)]:
		var quantity := 4 if point.x < 8 else 2
		for index in range(quantity):
			var body := world.deposit_resource(32 as C.BlockType,point)
			if body != null: original_ids.append(body.resource_id)
	_check(original_ids.size() == 10, "ten distinct physical input IDs are present before ordering")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = false
	var tasks := world.get_task_manager()
	var next_id: int = world._entity_registry.next_id
	for key: String in ["unknown","forge.sword"]:
		var result := world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station,{"batches":1,"recipe_key":key}))
		_check(result.accepted == 0 and result.reason == "recipe" and world._entity_registry.next_id == next_id, "foreign recipe rejects before allocating order IDs: " + key)
	var command := world.make_world_command(Cmd.Kind.CRAFT,station,{"batches":1,"recipe_key":"test.fabric"})
	var old := command.duplicate(true)
	old.version = 21
	_check(not Cmd.valid(old) and Cmd.valid(command), "explicit recipe payload requires command version 22")
	_check(world.execute_game_command(command).accepted == 1, "ordinary command queues the second station product")
	var intent: Dictionary = world.serialize().task_intents[0]
	_check(intent.version == 2 and intent.recipe_key == "test.fabric", "persistent intent pins the selected recipe key")
	var task := tasks.find_intent(intent.id)
	_check(task.requirements.size() == 10 and task.requirements.all(func(value: int): return value == 32), "worker must deliver the selected recipe's ten ingredients")
	_check(tasks._production_total(34) == 1 and tasks._production_total(33) == 0 and tasks._dependency_supply().get(34,0) == 1, "forecast credits the selected output only")
	var balance := Balance.capture(tasks,preload("res://scripts/ui/work_diagnostics.gd").capture(tasks))
	_check(balance.any(func(row: Dictionary): return row.material_id == 34 and row.ordered == 1) and balance.any(func(row: Dictionary): return row.material_id == 32 and row.required == 10) and balance.all(func(row: Dictionary): return row.material_id != 33 or row.ordered == 0), "material ledger shows ten inputs and one chosen product without crediting default rope")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		var panel: Control = scene.get_node("MainHUD").production_queue_panel
		panel.show()
		panel.refresh(tasks)
		await process_frame
		await process_frame
		var row: HBoxContainer = panel.rows.get_child(0)
		_check(row.get_node("Title").text.to_lower().contains("testowa tkanina") and row.tooltip_text.contains("10") and row.tooltip_text.contains("testowa tkanina"), "rendered queue labels the selected second recipe and its own ingredients")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/station-recipe-queue.png") == OK, "GPU captures selected product in the ordinary production queue")
		panel.hide()
	var checkpoint := world.serialize()
	for mutation: Array in [["recipe_key","unknown"],["recipe_key","forge.sword"],["recipe_key",23],["kind",5],["work_seconds",0.76]]:
		var bad := checkpoint.duplicate(true)
		bad.task_intents[0][mutation[0]] = mutation[1]
		_check(world.deserialize(bad) != OK and tasks.find_intent(intent.id).get("recipe_key") == "test.fabric", "invalid selected intent rejects atomically: " + str(mutation))
	_check(world.deserialize(checkpoint) == OK, "queued selection restores without changing product")
	worker = world.get_workers()[0]
	var worker_id := world.get_entity_id(worker)
	worker.autonomy_enabled = true
	worker.move_speed = 7.0
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING and worker._work_time >= 0.15)
	_check(working, "native worker delivers all ten inputs before starting the selected work")
	if working:
		var live := world.serialize()
		_check(live.task_intents.size() == 1 and live.task_intents[0].recipe_key == "test.fabric" and live.task_intents[0].work_seconds >= 0.15, "in-progress save retains explicit product identity and actual partial work")
		_check(world.deserialize(live) == OK, "normal Save/Load accepts the selected in-progress recipe")
		worker = world.resolve_entity(worker_id)
	var finished := await _until(func(): return world.get_warehouse().material_count(34 as C.BlockType) == 1)
	_check(finished, "restored physical worker finishes and stores fabric rather than default rope")
	var final := world.serialize()
	_check(final.debris.filter(func(item: Dictionary): return item.material_id == 34).size() == 1 and final.debris.all(func(item: Dictionary): return item.material_id != 33), "exactly one selected product and no default product exist")
	_check(final.debris.all(func(item: Dictionary): return item.resource_id not in original_ids) and final.workers.all(func(item: Dictionary): return item.carried_material == 0), "ten original ingredients are consumed without hidden copies")
	_check(world.deserialize(final) == OK and world.get_warehouse().material_count(34 as C.BlockType) == 1, "finished selected inventory restores exactly once")
	# Historical intents retain the default recipe meaning; new intents pin it.
	worker = world.get_workers()[0]
	worker.autonomy_enabled = false
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station)).accepted == 1, "omitted recipe preserves the legacy default")
	var legacy := world.serialize()
	_check(legacy.task_intents[0].get("recipe_key") == "test.loom", "new default intent also records its stable recipe key")
	legacy.task_intents[0].erase("recipe_key")
	legacy.task_intents[0].version = 1
	_check(world.deserialize(legacy) == OK and world.get_task_manager().tasks.any(func(row: Dictionary): return row.get("recipe_key") == "test.loom"), "historical version-one intent restores the station default")
	if not finished:
		print("RECIPE TRACE: ",world.get_task_manager().tasks," worker=",worker.state," cell=",worker.current_cell," cargo=",worker.carried_material)
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: station recipes native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
