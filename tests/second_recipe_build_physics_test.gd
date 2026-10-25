extends "res://tests/station_recipe_physics_test.gd"
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	_check(E.load_data(Recipes.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")) and C.register_scene(load("res://scenes/fixtures/test_fabric_block.tscn")), "producer with two recipes and consumer of the second product register")
	var station := Vector3i(8,1,8)
	var target := Vector3i(11,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	for x in [2,5,8,11]: world._register_block(Vector3i(x,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for x in [2,5,8]:
		for index in range(4 if x < 8 else 2):
			var body := world.deposit_resource(32 as C.BlockType,Vector3i(x,0,3))
			if body != null: original_ids.append(body.resource_id)
	_check(original_ids.size() == 10, "all ten original inputs start as real warehouse stock")
	var manager := world.get_task_manager()
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,target,{"block":48,"rotation":0})).accepted == 1, "ordinary blueprint command creates second-product demand without a craft click")
	var construction_id: int = world.get_blueprint_state(target).construction_id
	var parent: Dictionary = manager.tasks.filter(func(row: Dictionary): return row.type == TaskManager.TaskType.BUILD)[0]
	_check(manager._resolve_crafting_dependencies(), "consumer demand automatically selects a production candidate")
	var batches: Array = manager.tasks.filter(func(row: Dictionary): return manager._is_crafting(row))
	_check(batches.size() == 1 and batches[0].recipe_key == "test.fabric" and batches[0].dependency_of == parent.id and not batches[0].has("intent_id"), "one derived batch uses the non-default recipe for this parent")
	for index in range(10): manager._resolve_crafting_dependencies()
	_check(manager.tasks.filter(func(row: Dictionary): return manager._is_crafting(row)).size() == 1, "repeated demand polls do not duplicate the selected promise")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 7.0
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING and worker.current_task.get("station_id",0) == 46 and worker._work_time >= 0.15,120.0)
	_check(working, "derived worker physically delivers ten inputs and starts the correct recipe")
	if working:
		var escrow: Array = worker.current_task.delivered_resource_ids
		_check(escrow.size() == 10 and original_ids.all(func(id: int): return id in escrow), "automatic escrow contains the original ten resource IDs")
		_check(world.deserialize(world.serialize()) == OK, "Load reconstructs automatic recipe demand from the original unpaid blueprint")
		_check(world.get_blueprint_state(target).construction_id == construction_id, "consumer identity survives reconstruction of its production dependency")
		_check(await _until(func(): return world.get_debris_pool().pending_material_counts().get(32,0) == 0,10.0), "all ten restored inputs activate across the pool's eight-per-frame budget before output is blocked")
		world.get_debris_pool().activations_per_frame = 0
		var queued := await _until(func(): return world.get_debris_pool().pending_material_counts().get(34,0) == 1,120.0)
		_check(queued, "selected automatic product can wait as one physical pending pool entry")
		if queued:
			var product: Dictionary = world.get_debris_pool().serialize_pending().filter(func(row: Dictionary): return row.material_id == 34)[0]
			_check(product.resource_id not in original_ids, "product receives its own single physical identity")
			for index in range(10): manager._resolve_crafting_dependencies()
			_check(not manager.tasks.any(func(row: Dictionary): return manager._is_crafting(row)), "pending non-default product prevents replacement production")
			var rows := Balance.capture(manager,Diagnostics.capture(manager))
			_check(rows.any(func(row: Dictionary): return row.material_id == 34 and row.pending == 1 and row.ordered == 0 and row.shortfall == 0), "material balance sees actual pending fabric rather than an unfulfilled promise")
			_check(world.deserialize(world.serialize()) == OK, "pending selected product passes ordinary Save/Load")
			var restored: Array = world.get_debris_pool().serialize_pending().filter(func(row: Dictionary): return row.material_id == 34)
			_check(restored.size() == 1 and restored[0].resource_id == product.resource_id, "pending selected product keeps its exact original ID")
		world.get_debris_pool().activations_per_frame = world.get_debris_pool().DEFAULT_ACTIVATIONS_PER_FRAME
	var complete := await _until(func(): return world.get_voxel_material(target) == 48,120.0)
	_check(complete, "native worker uses the selected automatic product to finish the consumer")
	if complete:
		var saved := world.serialize()
		_check(world.get_construction_id(target) == construction_id and world.get_block_state(target).materials == [34], "original construction is paid with exactly one second-recipe product")
		_check(saved.debris.is_empty() and saved.workers.all(func(row: Dictionary): return row.carried_material == 0) and original_ids.all(func(id: int): return world.resolve_resource(id) == null), "ten inputs and the product are consumed once without loose, hidden or default output")
		_check(world.deserialize(saved) == OK and world.get_block_state(target).materials == [34], "completed second-product construction restores its exact payment")
		for index in range(10): manager._resolve_crafting_dependencies()
		_check(not manager.tasks.any(func(row: Dictionary): return manager._is_crafting(row)) and world.get_debris_pool().serialize_pending().is_empty(), "fulfilled consumer creates no duplicate automatic production after Load")
	if not working or not complete: print("SECOND RECIPE TRACE: tasks=",manager.tasks," stock=",world.get_warehouse().total_count()," pending=",world.get_debris_pool().serialize_pending())
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: automatic second-recipe build (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
