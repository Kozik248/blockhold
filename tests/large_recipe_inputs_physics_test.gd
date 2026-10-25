extends "res://tests/station_recipe_physics_test.gd"
func _data() -> Dictionary:
	var result := Recipes.data()
	result.recipes.append({"key":"test.bulk","version":1,"station_block":46,"station_scene":"res://scenes/fixtures/test_loom.tscn","inputs":[{"resource":"test_fiber","quantity":40},{"resource":"wood_plank","quantity":1},{"resource":"ore","quantity":1}],"outputs":[{"resource":"test_fabric","quantity":1}],"work_seconds":0.75})
	return result

func _run() -> void:
	var data := _data()
	_check(E.valid(data),"42 physical ingredients fit the bounded recipe catalogue")
	if not E.valid(data):
		print("FAIL: large recipe inputs (%d checks, %d failures)." % [checks,failures])
		quit(1)
		return
	var boundary := data.duplicate(true)
	boundary.recipes[-1].inputs = [{"resource":"test_fiber","quantity":64}]
	_check(E.valid(boundary),"64 inputs remain a supported bounded maximum")
	boundary.recipes[-1].inputs[0].quantity = 65
	_check(not E.valid(boundary),"65 inputs reject")
	boundary = data.duplicate(true)
	boundary.recipes[-1].inputs[0].quantity = 64
	_check(not E.valid(boundary),"aggregate 66 inputs reject even when each ingredient fits")
	boundary = data.duplicate(true)
	boundary.recipes[-1].outputs[0].quantity = 17
	_check(not E.valid(boundary),"output allocation remains bounded to sixteen")
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	_check(E.load_data(data) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")),"large selected recipe binds the ordinary station")
	var revision: int = E.revision
	_check(not E.load_data(boundary) and E.revision == revision and E.recipe("test.bulk").inputs[0].quantity == 40,"invalid reload preserves the complete active catalogue")
	var station := Vector3i(8,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	var plates: Array[Vector3i] = []
	for z in [2,5,11,14]:
		for x in [2,5,8,11]:
			var point := Vector3i(x,0,z)
			plates.append(point)
			world._register_block(point,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for i in range(40):
		var body: Node3D = world.deposit_resource(32 as C.BlockType,plates[i / 4])
		if body != null: original_ids.append(body.resource_id)
	for pair: Array in [[C.BlockType.WOOD_PLANK,10],[C.BlockType.ORE,11]]:
		var body: Node3D = world.deposit_resource(pair[0],plates[pair[1]])
		if body != null: original_ids.append(body.resource_id)
	_check(original_ids.size() == 42,"forty-two separate original physical IDs are stocked")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = false
	var worker_id := world.get_entity_id(worker)
	var tasks := world.get_task_manager()
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station,{"batches":1,"recipe_key":"test.bulk"})).accepted == 1,"ordinary manual command queues the high-input recipe")
	var task: Dictionary = tasks.tasks[0]
	var intent_id: int = task.intent_id
	_check(task.requirements.size() == 42 and task.requirements.count(32) == 40,"worker contract preserves every required ingredient")
	var balance := Balance.capture(tasks,preload("res://scripts/ui/work_diagnostics.gd").capture(tasks))
	_check(balance.any(func(row: Dictionary): return row.material_id == 32 and row.required == 40),"material ledger accounts for all forty repeated inputs")
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	var partial := await _until(func(): return tasks.find_intent(intent_id).get("delivered",[]).size() >= 17 and worker.carried_material == C.BlockType.AIR,90.0)
	_check(partial,"native Jolt worker delivers beyond the historical sixteen-input bound")
	if partial:
		var checkpoint := world.serialize()
		var ids: Array[int] = []
		for body: Dictionary in checkpoint.debris:
			if body.resource_id in original_ids: ids.append(body.resource_id)
		for actor: Dictionary in checkpoint.workers:
			if actor.get("carried_resource_id",0) in original_ids: ids.append(actor.carried_resource_id)
		_check(ids.size() == 42 and original_ids.all(func(id: int): return ids.count(id) == 1),"partial Save contains every original ID once, including escrow")
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(1280,720)
			scene.get_node("CameraBase").set_view(Vector3(8,1,8),40,-60,28,true)
			var panel: Control = scene.get_node("MainHUD").production_queue_panel
			panel.show()
			panel.refresh(tasks)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/large-recipe-inputs.png") == OK,"GPU captures the real forty-two-input production queue")
			panel.hide()
		_check(world.deserialize(checkpoint) == OK,"normal Save/Load accepts the high-input partial batch")
		worker = world.resolve_entity(worker_id)
		worker.autonomy_enabled = true
		worker.move_speed = 8.0
	var finished := await _until(func(): return world.get_warehouse().material_count(34 as C.BlockType) == 1,120.0)
	_check(finished,"restored worker consumes the full batch and stores exactly one chosen product")
	var final := world.serialize()
	_check(final.debris.filter(func(body: Dictionary): return body.material_id == 34).size() == 1 and final.debris.all(func(body: Dictionary): return body.resource_id not in original_ids),"all forty-two original ingredients are consumed without duplicates")
	_check(final.workers.all(func(actor: Dictionary): return actor.carried_material == 0) and world.get_warehouse()._reservations.is_empty(),"no hidden cargo or warehouse reservation remains")
	_check(world.deserialize(final) == OK and world.get_warehouse().material_count(34 as C.BlockType) == 1,"finished large batch reloads exactly once")
	if not finished: print("LARGE INPUT TRACE: ",world.get_task_manager().tasks," worker=",worker.state," cell=",worker.current_cell)
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: large recipe inputs (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
