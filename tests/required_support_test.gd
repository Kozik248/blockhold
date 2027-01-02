extends "res://tests/flat_walk_profile_test.gd"
const Job = preload("res://scripts/world/voxel_integrity_job.gd")

func _deck() -> BlockDefinition:
	var block := super._deck()
	block.required_support_cells.assign([Vector3i(-1,0,0),Vector3i(3,0,0)])
	return block

func _support_validation() -> void:
	var block := _deck()
	_check(not Definition.read_scene(_pack(block)).has("error"),"span accepts two independently required end contacts")
	for bad: Array in [[Vector3i(-1,0,0)], [Vector3i(-1,0,0),Vector3i(-1,0,0)],
		[Vector3i.ZERO,Vector3i(3,0,0)], [Vector3i(-2,0,0),Vector3i(3,0,0)]]:
		block.required_support_cells.assign(bad)
		_check(Definition.read_scene(_pack(block)).has("error"),"missing, repeated, internal and remote contacts reject")
	block.free()

func _supports(rotation: int) -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var block := _deck()
	var packed := _pack(block)
	block.free()
	var registry: Node = load(C.DEFAULT_CATALOG).instantiate()
	var scenes: Array[PackedScene] = registry.block_scenes.duplicate()
	registry.free()
	scenes.append(packed)
	_check(C.rebuild_registry(scenes),"required support metadata registers with the default catalogue")
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	world._block_owners.clear()
	var anchor := Vector3i(8,1,8)
	var contacts := C.required_support_cells(CUSTOM,rotation)
	var left := anchor + contacts[0]
	var right := anchor + contacts[1]
	_check(not world.can_place_blueprint(anchor,CUSTOM,rotation),"floating span is rejected")
	world._register_block(left,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(left+Vector3i.DOWN,C.BlockType.STONE,0,C.BlockType.STONE)
	_check(not world.can_place_blueprint(anchor,CUSTOM,rotation),"one rooted end cannot plan the whole span")
	world._register_block(right,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(right+Vector3i.DOWN,C.BlockType.STONE,0,C.BlockType.STONE)
	_check(world.can_place_blueprint(anchor,CUSTOM,rotation),"both rotated real end contacts permit planning")
	_check(world.place_blueprint(anchor,CUSTOM,rotation),"normal planning command creates the span")
	var construction_id: int = world.blueprint_states[anchor].construction_id
	_check(world.deserialize(world.serialize()) == OK and world.blueprint_states[anchor].construction_id == construction_id,
		"planned support rules and identity survive Save/Load")
	# Remove the actual contact while its foundation remains: prune as an object.
	world.block_states.erase(right)
	world._block_owners.erase(right)
	Fixture.set_cell(world,right,C.BlockType.AIR)
	world._prune_blueprints()
	_check(not world.has_blueprint(anchor),"loss of either required contact prunes all planned cells")
	var design: Array = [{"cell":Vector3i.ZERO,"block":int(CUSTOM),"rotation":rotation},
		{"cell":right-anchor,"block":int(C.BlockType.STONE),"rotation":0}]
	var minimum := Vector3i.ZERO.min(right-anchor)
	var origin := anchor + minimum
	for entry: Dictionary in design: entry.cell -= minimum
	_check(world.preview_blueprint_design(origin,design),"library resolves a missing end supplied by a rooted planned pier")
	design.reverse()
	_check(world.preview_blueprint_design(origin,design),"required groups resolve independently of serialization order")
	Fixture.set_cell(world,right+Vector3i.DOWN,C.BlockType.AIR)
	world.block_states.erase(right+Vector3i.DOWN)
	world._block_owners.erase(right+Vector3i.DOWN)
	_check(not world.preview_blueprint_design(origin,design),"span and floating pier cannot prop each other up in a library cycle")
	_check(world.place_blueprint_design(origin,design) == 0 and not world.has_blueprint(anchor),"invalid group is atomic")
	world._register_block(right,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(right+Vector3i.DOWN,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(anchor,CUSTOM,rotation,C.BlockType.WOOD_PLANK)
	var objects := world._required_support_objects()
	var data := world.voxels.duplicate()
	_check(Integrity.compute_detached(data,[],true,objects).is_empty(),"two independent grounded ends support the real span")
	data[Integrity.index_of(right+Vector3i.DOWN)] = C.BlockType.AIR
	var detached := Integrity.compute_detached(data,[],true,objects)
	var span := world._footprint(anchor,CUSTOM,rotation)
	_check(span.all(func(cell: Vector3i): return cell in detached) and right in detached and not left in detached,
		"cut foundation detaches the complete span and far pier despite a path through the deck")
	var job := Job.new(data,[],true,objects)
	_check(job.matches_snapshot(data,[],true,objects),"job validates the complete support snapshot")
	var original := objects.duplicate(true)
	objects[0].required.clear()
	_check(not job.matches_snapshot(data,[],true,objects),"support metadata mutation invalidates an in-flight result")
	var task := WorkerThreadPool.add_task(job.run,false,"required end contacts")
	_check(WorkerThreadPool.wait_for_task_completion(task) == OK and job.take_result() == detached,
		"background job owns its support rules and agrees with pure BFS")
	world.voxels = data
	world.block_states.erase(right+Vector3i.DOWN)
	world._block_owners.erase(right+Vector3i.DOWN)
	world._debris_pool.activations_per_frame = 0
	var changed: Array[Vector3i] = [right+Vector3i.DOWN]
	world._begin_collapse(changed)
	world._notify_grid_changed(changed)
	_check(span.all(func(cell: Vector3i): return world.get_voxel_material(cell) == C.BlockType.AIR),"real collapse removes every static span cell")
	_check(world._pending_salvage.get(anchor,[]) == [int(C.BlockType.WOOD_PLANK)],"multi-cell span pays one salvage receipt, not one per reserved cell")
	var resource_ids: Array = world._pending_resource_ids.get(anchor,[]).duplicate()
	_check(resource_ids.size() == 1 and world.deserialize(world.serialize()) == OK and world._pending_resource_ids.get(anchor,[]) == resource_ids,
		"collapse checkpoint keeps the one original salvage ID")
	_check(world._required_support_objects().is_empty() and original.size() == 1,"collapsed span retires its support record")
	scene.free()
	C.reload_defaults()

func _dependency_cases() -> void:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	var a: Array[Vector3i] = [Vector3i(5,1,5),Vector3i(6,1,5),Vector3i(7,1,5)]
	var b: Array[Vector3i] = [Vector3i(6,2,5)]
	var left := Vector3i(4,1,5)
	var right := Vector3i(8,1,5)
	var column := Vector3i(6,2,6)
	for cell: Vector3i in a + b + [left,right,column,left+Vector3i.DOWN,right+Vector3i.DOWN,
		column+Vector3i.DOWN,column+Vector3i.DOWN*2]: data[Integrity.index_of(cell)] = C.BlockType.STONE
	var rules: Array = [{"cells":a,"required":[left,right]}, {"cells":b,"required":[a[1],column]}]
	_check(Integrity.compute_detached(data,[],true,rules).is_empty(),"rooted span can activate a dependent span in the same BFS")
	rules.reverse()
	_check(Integrity.compute_detached(data,[],true,rules).is_empty(),"dependent activation is independent of record order")
	data[Integrity.index_of(right+Vector3i.DOWN)] = C.BlockType.AIR
	var detached := Integrity.compute_detached(data,[],true,rules)
	_check((a+b).all(func(cell: Vector3i): return cell in detached) and not column in detached,
		"loss of a required root cascades through both spans while retaining independent column")
	data[Integrity.index_of(right+Vector3i.DOWN)] = C.BlockType.STONE
	rules = [{"cells":a,"required":[left,b[0]]}, {"cells":b,"required":[a[1],column]}]
	detached = Integrity.compute_detached(data,[],true,rules)
	_check((a+b).all(func(cell: Vector3i): return cell in detached),"mutually dependent real objects cannot manufacture independent support")

func _until_native(condition: Callable) -> bool:
	var last_tick := Engine.get_physics_frames() + 30 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())

func _native_build() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var ground := scene.get_node("Ground") as StaticBody3D
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	var block := _deck()
	var packed := _pack(block)
	block.free()
	var registry: Node = load(C.DEFAULT_CATALOG).instantiate()
	var scenes: Array[PackedScene] = registry.block_scenes.duplicate()
	registry.free()
	scenes.append(packed)
	_check(C.rebuild_registry(scenes),"native builder loads ordinary authored span")
	world._clear_debris()
	world.get_node("TaskManager").clear_tasks()
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	world._block_owners.clear()
	for x in range(2,8):
		for z in range(6,11): Fixture.set_cell(world,Vector3i(x,0,z),C.BlockType.DIRT)
	var anchor := Vector3i(8,1,8)
	var left := Vector3i(7,1,8)
	var right := Vector3i(11,1,8)
	world._register_block(left,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(right,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(right+Vector3i.DOWN,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(Vector3i(4,1,8),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	world.base_cell = Vector3i(2,0,6)
	world.get_home_crystal().cell = world.base_cell
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(5,0,8))
	worker.autonomy_enabled = true
	var worker_id := world.get_entity_id(worker)
	var stock := world.deposit_resource(C.BlockType.WOOD_PLANK)
	_check(stock != null,"fixture deposits exactly one synthetic span input")
	var original_id: int = world.get_resource_id(stock) if stock != null else 0
	_check(world.place_blueprint(anchor,CUSTOM,0),"normal planner accepts span over a real void")
	var construction_id: int = world.blueprint_states.get(anchor,{}).get("construction_id",0)
	var working := await _until_native(func(): return worker.state == WorkerAI.State.WORKING and worker.carried_material == C.BlockType.WOOD_PLANK)
	_check(working,"native civilian fetches original material and reaches supported construction face")
	if working:
		_check(worker.get_carried_resource_id() == original_id and world.deserialize(world.serialize()) == OK,
			"working checkpoint preserves original cargo and span plan")
		ground.collision_layer = 0
		ground.get_node("CollisionShape3D").disabled = true
		worker = world.resolve_entity(worker_id) as WorkerAI
	var completed := await _until_native(func(): return not world.has_blueprint(anchor))
	_check(completed and world.get_construction_id(anchor) == construction_id,"restored civilian completes span with original construction identity")
	if completed and world.get_voxel_material(anchor) == CUSTOM:
		_check(world.resolve_resource(original_id) == null and world.get_warehouse().total_count() == 0,
			"one input is consumed once with no unpaid warehouse stock")
		worker.autonomy_enabled = false
		worker.reset_to(left)
		_check(worker.command_direct_move(right),"built span accepts a native crossing")
		var cells := world._footprint(anchor,CUSTOM,0)
		_check(await _until_native(func(): return worker.current_cell == cells[1]),"capsule reaches the actual middle of built span")
		world._debris_pool.activations_per_frame = 0
		world._wave_time = 9.0
		world.preset = 7
		world.threaded_chunk_updates = true
		var roots: Array[Vector3i] = [Vector3i(2,0,6),right+Vector3i.DOWN]
		world._integrity.set_anchors(roots,false)
		world.request_remove_voxel(right+Vector3i.DOWN)
		_check(await _until_native(func(): return world.get_voxel_material(anchor) == C.BlockType.AIR),"normal queued edit collapses span after one foundation is cut")
		_check(world.last_integrity_worker_usec > 0 and world._integrity_job.is_empty(),"real floating-island edit publishes completed background support job")
		_check(await _until_native(func(): return worker.state == WorkerAI.State.FALLING),"capsule detects loss of actual floor during crossing")
		world.get_node("VoxelPathfinder").flush_updates()
		_check(world.get_node("VoxelPathfinder").find_path(left,right).is_empty(),"ordinary navigation retires destroyed crossing")
		var ids: Array = world._pending_resource_ids.get(anchor,[]).duplicate()
		var checkpoint := world.serialize()
		var load_error := world.deserialize(checkpoint)
		if ids.size() != 1 or load_error != OK or world._pending_resource_ids.get(anchor,[]) != ids:
			print("TRACE falling checkpoint: ids=%s load=%d after=%s pending=%s debris=%s" % [ids,load_error,world._pending_resource_ids.get(anchor,[]),checkpoint.pending_resource_ids,checkpoint.debris])
		_check(ids.size() == 1 and load_error == OK and world._pending_resource_ids.get(anchor,[]) == ids,
			"native falling checkpoint preserves one paid salvage identity")
		ground.collision_layer = 0
		ground.get_node("CollisionShape3D").disabled = true
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(1280,720)
			scene.get_node("CameraBase").set_view(world.to_global(Vector3(9,1,8.5)),-45.0,-40.0,14.0,true)
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/required-support-collapse.png") == OK,"GPU captures native floor loss and pending salvage")
	scene.free()
	C.reload_defaults()

func _run() -> void:
	_support_validation()
	_dependency_cases()
	for rotation in range(4):
		_supports(rotation)
		await _rotation(rotation)
	await _native_build()
	print("%s: required support contacts (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
