extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/economy_extensions_test.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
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
func _until(condition: Callable, seconds := 15.0) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event,true)
	await process_frame
	await physics_frame
	await process_frame
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Data.extended()),"extended resource catalogue loads before physical objects")
	_check(C.register_scene(load("res://scenes/fixtures/test_loom.tscn")),"named prefab costs and recipe bind extended logical resources")
	if not C.is_buildable(46 as C.BlockType):
		scene.free()
		quit(1)
		return
	_check(C.build_cost(46 as C.BlockType) == {C.BlockType.WOOD_PLANK:1} and C.craft_inputs(46 as C.BlockType) == [32,32,32,6] and C.craft_output_material(46 as C.BlockType) == 33,"recipe quantities reach existing generic worker contract")
	_check((C.resource_shape(32 as C.BlockType) as BoxShape3D).size == Vector3(0.3,0.2,0.3),"extended collision shape uses declared resource dimensions")
	var station := Vector3i(8,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	for x in [2,5,8,11]: world._register_block(Vector3i(x,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for index in range(3):
		var body := world.deposit_resource(32 as C.BlockType,Vector3i(2,0,3))
		_check(body != null and body.resource_type == E.stack_group_for_material(32),"physical new input stores in its independent stack group")
		if body != null: original_ids.append(body.resource_id)
	var plank := world.deposit_resource(C.BlockType.WOOD_PLANK,Vector3i(5,0,3))
	_check(plank != null,"real existing plank completes generic recipe payment")
	if plank != null: original_ids.append(plank.resource_id)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 3.0
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station)).accepted == 1,"normal production command queues named third recipe")
	_check(await _until(func(): return worker.state == WorkerAI.State.WORKING,60.0),"native worker delivers every actual extended input and starts station work")
	if worker.state != WorkerAI.State.WORKING:
		print("EXTENSION TRACE: cell=",worker.current_cell," state=",worker.state," cargo=",worker.carried_material," moving=",worker.is_moving," task=",worker.current_task," path=",worker._path," interrupt=",worker.last_interrupt_reason," queue=",world.get_task_manager().tasks)
	var worker_id := world.get_entity_id(worker)
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK,"in-progress new material recipe passes ordinary Save/Load validation")
	worker = world.resolve_entity(worker_id) as WorkerAI
	_check(await _until(func(): return world.get_warehouse().material_count(33 as C.BlockType) == 2,60.0),"restored generic worker crafts and stores two extended outputs through Jolt")
	if world.get_warehouse().material_count(33 as C.BlockType) != 2:
		print("OUTPUT TRACE: cell=",worker.current_cell," state=",worker.state," cargo=",worker.carried_material," moving=",worker.is_moving," task=",worker.current_task," path=",worker._path," interrupt=",worker.last_interrupt_reason," queue=",world.get_task_manager().tasks," debris=",world.serialize().debris)
	var final := world.serialize()
	var products: Array = final.debris.filter(func(item: Dictionary): return item.material_id == 33)
	_check(products.size() == 2 and products[0].resource_id != products[1].resource_id,"two new products have two distinct physical identities")
	_check(final.debris.all(func(item: Dictionary): return item.resource_id not in original_ids),"all original extended and core inputs are consumed without resurrection")
	_check(final.workers.all(func(item: Dictionary): return item.carried_material == 0),"finished station leaves no hidden input copy on workers")
	_check(world.deserialize(final) == OK and world.get_warehouse().material_count(33 as C.BlockType) == 2,"finished extended inventory restores exact quantity and logical type")
	var corrupt := final.duplicate(true)
	corrupt.debris[0].material_key = "wood_plank"
	_check(world.deserialize(corrupt) != OK and world.get_warehouse().material_count(33 as C.BlockType) == 2,"mismatched extended semantic key rejects without replacing current world")
	world.get_debris_pool().activations_per_frame = 0
	world.spawn_debris(32 as C.BlockType,world.to_global(Vector3(13.5,1.5,13.5)))
	var pending: Array = world.get_debris_pool().serialize_pending()
	_check(pending.size() == 1 and pending[0].material_id == 32 and pending[0].resource_type == E.stack_group_for_material(32),"activation-free extended drop retains correct group and physical identity")
	_check(world.deserialize(world.serialize()) == OK,"queued extended resource passes normal pool checkpoint")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CLEANUP_AREA,Vector3i(12,0,12),{"end":Vector3i(15,0,15)})).accepted == 1,"normal cleanup command creates an extended resource zone")
	var marker := world.get_task_markers()[0] as TaskMarker3D
	_check(marker.accepts_material(32) and marker.accepts_material(33),"default cleanup includes both extra resource groups")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_FILTER,[],Vector3i.ZERO,world.get_entity_id(marker),marker.revision,{"mask":1 << E.stack_group_for_material(32)})).accepted == 1,"normal filter command accepts extension group bit")
	_check(marker.accepts_material(32) and not marker.accepts_material(33),"extended cleanup mask chooses logical input without merging output group")
	_check(world.deserialize(world.serialize()) == OK and world.get_task_markers()[0].material_filter == 1 << E.stack_group_for_material(32),"extended cleanup filter survives normal Save/Load")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		world.enable_controls = true
		scene.get_node("PlayerController").set_physics_process(true)
		var hud := scene.get_node("MainHUD") as MainHUD
		await process_frame
		await process_frame
		await _click(hud._tool_buttons[MainHUD.STORAGE].get_global_rect().get_center())
		hud.stockpile_filter_panel.open_for(world,Vector3i(8,0,3))
		await process_frame
		await process_frame
		_check(hud.stockpile_filter_panel.keys.has("test_fiber") and hud.stockpile_filter_panel.keys.has("test_rope"),"real warehouse selector lists all named extension materials")
		hud.stockpile_filter_panel.kinds.select(hud.stockpile_filter_panel.keys.find("test_rope"))
		var requested: Array = []
		hud.stockpile_filter_requested.connect(func(cell: Vector3i, id: int, key: String, cap: int): requested.append([cell,id,key,cap]))
		await _click(hud.stockpile_filter_panel.apply_button.get_global_rect().get_center())
		if world.get_warehouse().stockpile_filters.get(Vector3i(8,0,3),{}).get("material_key","") != "test_rope":
			print("FILTER TRACE: requested=",requested," clicks=",scene.get_node("PlayerController")._clicks," mode=",scene.get_node("PlayerController").mode," visible=",hud.stockpile_filter_panel.visible," point=",hud.stockpile_filter_panel.apply_button.get_global_rect()," can_orders=",world.can_issue_orders()," inputmode=",Input.mouse_mode)
		_check(world.get_warehouse().stockpile_filters.get(Vector3i(8,0,3),{}).get("material_key","") == "test_rope","actual Apply button stores selected extended resource through normal command boundary")
		var cards: Array = hud._marker_cards.values()
		_check(not cards.is_empty() and cards[0].filter_buttons.size() == E.group_count(),"cleanup card renders extended groups in a wrapping filter row")
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/extended-economy.png") == OK,"GPU captures physical extended outputs and warehouse filter")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: extended economy native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
