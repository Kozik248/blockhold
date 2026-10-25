extends "res://tests/extended_build_salvage_physics_test.gd"
const Balance = preload("res://scripts/economy/material_balance.gd")
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")
func _balance(world: VoxelWorldManager, material: int) -> Dictionary:
	var manager := world.get_node("TaskManager") as TaskManager
	for row: Dictionary in Balance.capture(manager,Diagnostics.capture(manager)):
		if row.material_id == material: return row
	return {}
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Data.extended()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn"))
		and C.register_scene(load("res://scenes/fixtures/test_rope_block.tscn")),"named extension installs producer and consumer without a WorkerAI branch")
	var plates: Array[Vector3i] = [Vector3i(2,1,5),Vector3i(4,1,5),Vector3i(6,1,5)]
	for plate: Vector3i in plates: world._register_block(plate,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	var station := Vector3i(8,1,5)
	var target := Vector3i(10,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for material: int in [32,32,32,6]:
		var body := world.deposit_resource(material as C.BlockType)
		_check(body != null,"fixture stores an original physical recipe ingredient")
		if body != null: original_ids.append(world.get_resource_id(body))
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(3,0,7))
	worker.autonomy_enabled = true
	worker.move_speed = 3.0
	_check(world.place_blueprint(target,47 as C.BlockType),"build demand alone requests a missing extended product")
	var construction_id: int = world.get_blueprint_state(target).construction_id
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING and worker.current_task.get("station_id",0) == 46 and worker.current_task.get("delivered",[]).size() == 4,120.0)
	_check(working,"automatic extended recipe physically receives three stored fibers and one plank")
	if working:
		var escrow: Array = worker.current_task.delivered_resource_ids
		_check(escrow.size() == 4 and original_ids.all(func(id: int): return id in escrow),"automatic task escrow holds the original four ingredient IDs")
		_check(_balance(world,32).required == 0 and _balance(world,32).delivered == 3,
			"real native escrow removes delivered fibers from remaining material demand")
		_check(world.deserialize(world.serialize()) == OK,"checkpoint returns automatic escrow and reconstructs demand from the saved build")
		world.get_debris_pool().activations_per_frame = 0
		var queued := await _until(func(): return world.get_debris_pool().pending_material_counts().get(33,0) == 2,120.0)
		_check(queued,"completed automatic batch can wait as two real pool outputs")
		if queued:
			var output_ids: Array[int] = []
			for item: Dictionary in world.get_debris_pool().serialize_pending():
				if item.material_id == 33: output_ids.append(int(item.resource_id))
			_check(output_ids.size() == 2 and output_ids[0] != output_ids[1],"queued output custody has two distinct original product IDs")
			_check(_balance(world,33).pending == 2 and _balance(world,33).shortfall == 0 and _balance(world,33).ordered == 0,
				"completed pool outputs count as physical custody, not an unfulfilled order")
			_check(world.deserialize(world.serialize()) == OK,"unactivated automatic products survive normal checkpoint")
			var restored_ids: Array[int] = []
			for item: Dictionary in world.get_debris_pool().serialize_pending():
				if item.material_id == 33: restored_ids.append(int(item.resource_id))
			_check(restored_ids == output_ids,"restored pending products retain their exact two IDs")
			var manager := world.get_node("TaskManager") as TaskManager
			for index in range(10): manager._resolve_crafting_dependencies()
			_check(world.get_debris_pool().pending_material_counts().get(33,0) == 2 and not manager.tasks.any(func(task: Dictionary): return task.get("station_id",0) == 46),
				"repeated resolver polls cannot duplicate products waiting for activation")
		world.get_debris_pool().activations_per_frame = world.get_debris_pool().DEFAULT_ACTIVATIONS_PER_FRAME
	var completed := await _until(func(): return world.get_voxel_material(target) == 47 and world.get_warehouse().material_count(33 as C.BlockType) == 1,120.0)
	_check(completed,"restored native production builds one product and stores the single surplus from its two-item batch")
	if completed:
		var snapshot := world.serialize()
		_check(world.get_construction_id(target) == construction_id and world.get_block_state(target).materials == [33],"original construction receives exactly one extended payment")
		_check(original_ids.all(func(id: int): return world.resolve_resource(id) == null),"original ingredient resources are consumed once")
		var rope: Array = snapshot.debris.filter(func(item: Dictionary): return item.material_id == 33)
		_check(rope.size() == 1 and rope[0].stored and rope[0].resource_type == E.stack_group_for_material(33),"one surplus remains under a real extended stock group")
		_check(snapshot.workers.all(func(item: Dictionary): return item.carried_material == 0)
			and world.get_warehouse().total_count() == 1,"complete chain has no ingredient, escrow or cargo remainder")
		_check(_balance(world,33).required == 0 and _balance(world,33).stored == 1 and _balance(world,33).ordered == 0,
			"native completed chain exposes physical surplus without lingering demand or promise")
		_check(world.deserialize(snapshot) == OK and world.get_warehouse().material_count(33 as C.BlockType) == 1,"completed automatic chain preserves its surplus on Load")
		await create_timer(2.0).timeout
		_check(world.serialize().debris.filter(func(item: Dictionary): return item.material_id == 33).size() == 1
			and not world.get_node("TaskManager").tasks.any(func(task: Dictionary): return task.get("station_id",0) == 46),"idle resolver does not duplicate extended batches after fulfilment")
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(1280,720)
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/extended-auto-production.png") == OK,"GPU captures completed automatic extended chain")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: automatic extended production native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
