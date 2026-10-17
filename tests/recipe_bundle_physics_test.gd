extends "res://tests/station_recipe_physics_test.gd"
const Bundles = preload("res://tests/recipe_bundle_catalog_test.gd")
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	_check(E.load_data(Bundles.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "bundle fixture installs for native physics")
	var station := Vector3i(8,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	var plates: Array[Vector3i] = [Vector3i(2,0,3),Vector3i(5,0,3),Vector3i(8,0,3),Vector3i(11,0,3),Vector3i(2,0,5),Vector3i(5,0,5),Vector3i(11,0,5)]
	for point: Vector3i in plates: world._register_block(point,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for i in range(13):
		var body: Node3D = world.deposit_resource(32 as C.BlockType,plates[i / 4])
		if body != null: original_ids.append(body.resource_id)
	var plank: Node3D = world.deposit_resource(C.BlockType.WOOD_PLANK,plates[4])
	if plank != null: original_ids.append(plank.resource_id)
	_check(original_ids.size() == 14, "fourteen paid physical inputs exist before compound order")
	var worker := world.get_workers()[0] as WorkerAI
	var worker_id := world.get_entity_id(worker)
	worker.move_speed = 8.0
	var tasks := world.get_task_manager()
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station,{"batches":1,"bundle_key":"test.textiles"})).accepted == 2, "one named bundle creates two normal jobs")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK and world.serialize().task_intents == checkpoint.task_intents, "queued bundle needs no new save schema")
	worker = world.resolve_entity(worker_id)
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	var partial := await _until(func(): return tasks.tasks.size() == 1 and tasks.tasks[0].get("recipe_key") == "test.fabric")
	_check(partial, "native worker finishes the first recipe while the second remains independently pending before output hauling")
	if partial:
		var saved := world.serialize()
		_check(saved.task_intents.size() == 1 and saved.task_intents[0].recipe_key == "test.fabric", "partial save retains only the unfinished component")
		_check(world.deserialize(saved) == OK, "partial compound progress restores normally")
	var finished := await _until(func(): return world.get_warehouse().material_count(34 as C.BlockType) == 1 and world.get_warehouse().material_count(33 as C.BlockType) == 2)
	_check(finished, "restored worker produces and stores the second distinct output")
	var final := world.serialize()
	_check(final.task_intents.is_empty() and final.debris.filter(func(t: Dictionary): return t.material_id == 33).size() == 2 and final.debris.filter(func(t: Dictionary): return t.material_id == 34).size() == 1, "exactly two ropes and one fabric exist with no extra kit output")
	_check(final.debris.all(func(t: Dictionary): return t.resource_id not in original_ids) and final.workers.all(func(t: Dictionary): return t.carried_material == 0), "all fourteen ingredients are consumed with no hidden copy or cargo")
	_check(world.deserialize(final) == OK and world.get_warehouse().material_count(33 as C.BlockType) == 2 and world.get_warehouse().material_count(34 as C.BlockType) == 1, "finished compound inventory restores exactly once")
	if DisplayServer.get_name() != "headless":
		var panel: Control = scene.get_node("MainHUD").production_queue_panel
		panel.show()
		panel.refresh(tasks)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/recipe-bundle-products.png") == OK, "GPU captures completed physical bundle products")
	if not finished: print("BUNDLE TRACE: ",tasks.tasks)
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: recipe bundle native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
