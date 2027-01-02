extends "res://tests/flat_walk_profile_test.gd"
const Job = preload("res://scripts/world/voxel_integrity_job.gd")

const BRIDGE: C.BlockType = 205 as C.BlockType
func _deck() -> BlockDefinition:
	return load("res://scenes/blocks/rope_bridge.tscn").instantiate() as BlockDefinition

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
	_check(C.reload_defaults(),"shipped ID205 remains registered without runtime fixture registration")
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	world._block_owners.clear()
	var anchor := Vector3i(8,1,8)
	var contacts := C.required_support_cells(BRIDGE,rotation)
	var left := anchor + contacts[0]
	var right := anchor + contacts[1]
	_check(not world.can_place_blueprint(anchor,BRIDGE,rotation),"floating span is rejected")
	world._register_block(left,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(left+Vector3i.DOWN,C.BlockType.STONE,0,C.BlockType.STONE)
	_check(not world.can_place_blueprint(anchor,BRIDGE,rotation),"one rooted end cannot plan the whole span")
	world._register_block(right,C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(right+Vector3i.DOWN,C.BlockType.STONE,0,C.BlockType.STONE)
	_check(world.can_place_blueprint(anchor,BRIDGE,rotation),"both rotated real end contacts permit planning")
	_check(world.place_blueprint(anchor,BRIDGE,rotation),"normal planning command creates the span")
	var construction_id: int = world.blueprint_states[anchor].construction_id
	_check(world.deserialize(world.serialize()) == OK and world.blueprint_states[anchor].construction_id == construction_id,
		"planned support rules and identity survive Save/Load")
	# Remove the actual contact while its foundation remains: prune as an object.
	world.block_states.erase(right)
	world._block_owners.erase(right)
	Fixture.set_cell(world,right,C.BlockType.AIR)
	world._prune_blueprints()
	_check(not world.has_blueprint(anchor),"loss of either required contact prunes all planned cells")
	var design: Array = [{"cell":Vector3i.ZERO,"block":int(BRIDGE),"rotation":rotation},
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
	world._register_block(anchor,BRIDGE,rotation,C.BlockType.WOOD_PLANK)
	var objects := world._required_support_objects()
	var data := world.voxels.duplicate()
	_check(Integrity.compute_detached(data,[],true,objects).is_empty(),"two independent grounded ends support the real span")
	data[Integrity.index_of(right+Vector3i.DOWN)] = C.BlockType.AIR
	var detached := Integrity.compute_detached(data,[],true,objects)
	var span := world._footprint(anchor,BRIDGE,rotation)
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
	_check(world._pending_salvage.get(anchor,[]) == C.build_materials(BRIDGE),"multi-cell span pays one five-input salvage receipt, not one per reserved cell")
	var resource_ids: Array = world._pending_resource_ids.get(anchor,[]).duplicate()
	_check(resource_ids.size() == 5 and world.deserialize(world.serialize()) == OK and world._pending_resource_ids.get(anchor,[]) == resource_ids,
		"collapse checkpoint keeps the five original salvage IDs")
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
	_check(C.reload_defaults(),"shipped ID205 remains registered without runtime fixture registration")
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
	world._register_block(Vector3i(4,1,10),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	world.base_cell = Vector3i(2,0,6)
	world.get_home_crystal().cell = world.base_cell
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(5,0,8))
	worker.autonomy_enabled = true
	var worker_id := world.get_entity_id(worker)
	var original_ids:Array[int] = []
	for material:int in [6,6,6,209,209]:
		var stock := world.deposit_resource(material as C.BlockType)
		_check(stock != null,"actual stocked plank or rope funds normal bridge construction")
		if stock != null:original_ids.append(world.get_resource_id(stock))
	_check(original_ids.size() == 5,"all five real inputs are present before planning")
	await _choose_bridge(scene)
	var commands = preload("res://scripts/system/game_command.gd")
	_check(world.execute_game_command(world.make_world_command(commands.Kind.BLUEPRINT,anchor,{"block":int(BRIDGE),"rotation":0})).accepted == 1,"ordinary GameCommand plans shipped bridge over a real void")
	var construction_id: int = world.blueprint_states.get(anchor,{}).get("construction_id",0)
	var working := await _until_native(func(): return worker.state == WorkerAI.State.MOVING_TO_TASK and worker.carried_material in [C.BlockType.WOOD_PLANK,209])
	_check(working,"native civilian carries an original plank or rope toward the supported construction face")
	if working:
		_check(worker.get_carried_resource_id() in original_ids and world.deserialize(world.serialize()) == OK,
			"in-transit checkpoint preserves original cargo and span plan")
		ground.collision_layer = 0
		ground.get_node("CollisionShape3D").disabled = true
		worker = world.resolve_entity(worker_id) as WorkerAI
	var completed := await _until_native(func(): return not world.has_blueprint(anchor))
	_check(completed and world.get_construction_id(anchor) == construction_id,"restored civilian completes span with original construction identity")
	if completed and world.get_voxel_material(anchor) == BRIDGE:
		_check(original_ids.all(func(id:int):return world.resolve_resource(id) == null) and world.get_warehouse().total_count() == 0,
			"all five inputs are consumed once with no unpaid warehouse stock")
		worker.autonomy_enabled = false
		worker.reset_to(left)
		_check(worker.command_direct_move(right),"built span accepts a native crossing")
		var cells := world._footprint(anchor,BRIDGE,0)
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
		if ids.size() != 5 or load_error != OK or world._pending_resource_ids.get(anchor,[]) != ids:
			print("TRACE falling checkpoint: ids=%s load=%d after=%s pending=%s debris=%s" % [ids,load_error,world._pending_resource_ids.get(anchor,[]),checkpoint.pending_resource_ids,checkpoint.debris])
		_check(ids.size() == 5 and load_error == OK and world._pending_resource_ids.get(anchor,[]) == ids,
			"native falling checkpoint preserves five paid salvage identities")
		ground.collision_layer = 0
		ground.get_node("CollisionShape3D").disabled = true
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(1280,720)
			scene.get_node("CameraBase").set_view(world.to_global(Vector3(9,1,8.5)),-45.0,-40.0,14.0,true)
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/rope-bridge-collapse.png") == OK,"GPU captures native floor loss and pending salvage")
	scene.free()
	C.reload_defaults()

func _run() -> void:
	_support_validation()
	_dependency_cases()
	for rotation in range(4):
		_supports(rotation)
		await _rotation(rotation)
	await _native_build()
	print("%s: shipped rope bridge (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)

func _rotation(rotation: int) -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var ground := scene.get_node("Ground") as StaticBody3D
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	_check(C.reload_defaults(),"shipped ID205 remains registered without runtime fixture registration")
	_check(is_equal_approx(C.walk_surface_height(C.BlockType.STOCKPILE),0.15) and is_equal_approx(C.walk_surface_height(C.BlockType.STONE),1.0),"stockpile and cube profiles keep legacy heights")
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	var anchor := Vector3i(8,1,8)
	world._register_block(anchor,BRIDGE,rotation,C.BlockType.WOOD_PLANK)
	var cells := world._footprint(anchor,BRIDGE,rotation)
	var axis := Vector3i.RIGHT if rotation % 2 == 0 else Vector3i.BACK
	cells.sort_custom(func(a: Vector3i,b: Vector3i): return Vector3(a).dot(Vector3(axis)) < Vector3(b).dot(Vector3(axis)))
	var first := cells[0] - axis
	var last: Vector3i = cells.back() + axis
	for cell: Vector3i in [first,last]:
		world._register_block(cell,C.BlockType.STONE,0,C.BlockType.STONE)
		world._register_block(cell-Vector3i.UP,C.BlockType.STONE,0,C.BlockType.STONE)
	Fixture.sync(world)
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var route := nav.find_path(first,last)
	_check(route.size() == 5 and cells.all(func(cell: Vector3i): return cell in route),"ordinary navigation crosses all deck cells over the unsupported gap")
	_check(cells.all(func(cell: Vector3i): return is_equal_approx(nav.surface_position(cell).y,1.15)),"every rotated deck cell uses physical top rather than reserved-cell ceiling")
	_check(not nav.find_siege_path(first,last).is_empty(),"siege navigation uses the same flat crossing")
	var solid_ids: Dictionary = {}
	for cell: Vector3i in cells: solid_ids[Integrity.index_of(cell)] = true
	for cell: Vector3i in [first,last,first-Vector3i.UP,last-Vector3i.UP]: solid_ids[Integrity.index_of(cell)] = true
	var walkable_ids := PackedInt32Array()
	for cell: Vector3i in route: walkable_ids.append(Integrity.index_of(cell))
	nav.begin_generated_rebuild(world.voxels,solid_ids,walkable_ids,{})
	nav.flush_updates()
	_check(is_equal_approx(nav.astar.get_point_position(Integrity.index_of(cells[1])).y,1.15),"time-sliced generated graph records authored deck height too")
	_check(nav.find_path(first,last).size() == 5,"generated graph preserves the complete flat crossing")
	var ceiling: Vector3i = cells[1] + Vector3i.UP
	world._register_block(ceiling,C.BlockType.STONE,0,C.BlockType.STONE)
	var edited: Array[Vector3i] = [ceiling]
	nav.update_cells(world.voxels,edited)
	nav.flush_updates()
	_check(nav.find_path(first,last).is_empty(),"low deck does not grant walking through a newly built ceiling")
	world.block_states.erase(ceiling)
	Fixture.set_cell(world,ceiling,C.BlockType.AIR)
	nav.update_cells(world.voxels,edited)
	nav.flush_updates()
	_check(nav.find_path(first,last).size() == 5,"local graph repair restores the same authored floor heights")
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(first)
	worker.move_speed = 3.0
	_check(worker.command_direct_move(last),"native mover accepts the entire custom crossing")
	_check(await _until(func(): return worker.current_cell in cells),"native mover reaches a real intermediate deck cell")
	_check(absf(world.to_local(worker.global_position).y - 1.15) < 0.05 and ground.collision_layer == 0,"native feet follow actual deck with the demonstrator floor disabled")
	var id := world.get_entity_id(worker)
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK,"flat deck and in-flight original move restore through normal Save/Load")
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	worker = world.resolve_entity(id) as WorkerAI
	_check(await _until(func(): return worker.current_cell == last and not worker.is_moving),"restored native capsule completes original crossing without falling")
	_check(worker.command_direct_move(first) and await _until(func(): return worker.current_cell == first and not worker.is_moving),"native capsule crosses the same deck in the opposite direction")
	if DisplayServer.get_name() != "headless" and rotation == 0:
		root.size = Vector2i(1280,720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(9.5,1.0,8.5)),-45.0,-40.0,14.0,true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/rope-bridge-crossing.png") == OK,"GPU captures deck geometry and real mover")
	scene.free()
	C.reload_defaults()

func _bridge_click(point:Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	await process_frame
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame
	for frame in range(3):await process_frame
func _choose_bridge(scene:Node3D) -> void:
	if DisplayServer.get_name() == "headless":return
	root.size = Vector2i(1280,720)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(true)
	var hud := scene.get_node("MainHUD") as MainHUD
	var settings := root.get_node("SettingsManager")
	var original:Dictionary = settings.get_settings()
	for scale_value in [0.75,1.0,1.25,1.5]:
		var values := original.duplicate(true)
		values.ui_scale = scale_value
		_check(settings.apply_settings(values,false) == OK,"real bridge build-menu scale applies")
		player.set_mode(PlayerController.Mode.SELECT)
		for frame in range(3):await process_frame
		await _bridge_click(hud._category_buttons["Drewno"].get_global_rect().get_center())
		_check(hud._build_panel.visible and hud._block_buttons.has(BRIDGE),"actual Wood category exposes shipped rope bridge")
		if not hud._block_buttons.has(BRIDGE):continue
		var button:Button = hud._block_buttons[BRIDGE]
		hud._catalog_scroll.ensure_control_visible(button)
		for frame in range(3):await process_frame
		_check(root.get_visible_rect().encloses(hud._build_panel.get_global_rect()) and hud._catalog_scroll.get_global_rect().encloses(button.get_global_rect()),"bridge build button remains inside viewport at each scale")
		await _bridge_click(button.get_global_rect().get_center())
		_check(player.selected_block == BRIDGE and player.mode == PlayerController.Mode.BUILD and button.button_pressed,"actual bridge button selects stable ID205 and Build mode while the catalog remains available")
		_check(world.blueprint_states.is_empty(),"catalog selection creates no unpaid world plan")
	settings.apply_settings(original,false)
	world.enable_controls = false
	player.set_physics_process(false)
