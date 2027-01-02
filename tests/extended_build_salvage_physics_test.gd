extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/economy_extensions_test.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds := 30.0) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Data.extended()) and C.register_scene(load("res://scenes/fixtures/test_rope_block.tscn")),"named extended construction cost registers independently of recipe")
	var plate := Vector3i(2,0,3)
	var target := Vector3i(8,1,8)
	world._register_block(plate,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original := world.deposit_resource(33 as C.BlockType,plate)
	_check(original != null,"one original extended material physically funds construction")
	if original == null:
		scene.free()
		quit(1)
		return
	var original_id: int = original.resource_id
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 3.0
	_check(world.place_blueprint(target,47 as C.BlockType),"normal blueprint plans prefab with named extended cost")
	var construction_id: int = world.get_blueprint_state(target).construction_id
	_check(await _until(func(): return worker.state == WorkerAI.State.WORKING and worker.carried_material == 33),"native builder pays through actual extended cargo")
	_check(world.deserialize(world.serialize()) == OK,"unfinished extended-cost blueprint and carried material survive checkpoint")
	_check(await _until(func(): return world.get_voxel_material(target) == 47),"restored native builder completes original funded construction")
	var state := world.get_block_state(target)
	_check(state.get("construction_id") == construction_id and state.get("materials") == [33],"completed prefab retains its original ID and actual extended payment")
	var built := world.serialize()
	_check(built.debris.all(func(item: Dictionary): return item.resource_id != original_id) and built.workers.all(func(item: Dictionary): return item.carried_material == 0),"original construction input is consumed exactly once")
	_check(world.deserialize(built) == OK and world.get_block_state(target).materials == [33],"completed extended payment validates after ordinary Load")
	world.get_debris_pool().activations_per_frame = 0
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.DECONSTRUCT,target)).accepted == 1,"normal deconstruction command targets extended-funded prefab")
	_check(await _until(func(): return world.get_voxel_material(target) == C.BlockType.AIR),"native deconstruction removes the complete paid object")
	var salvaged := world.serialize()
	var refunds: Array = salvaged.debris.filter(func(item: Dictionary): return item.material_id == 33)
	_check(refunds.size() == 1 and refunds[0].resource_id != original_id and refunds[0].resource_type == E.stack_group_for_material(33),"salvage produces one new correct-group material without resurrecting spent identity")
	_check(world.deserialize(salvaged) == OK,"activation-budget-free extended salvage survives checkpoint")
	world.get_debris_pool().activations_per_frame = world.get_debris_pool().DEFAULT_ACTIVATIONS_PER_FRAME
	_check(await _until(func(): return world.get_warehouse().material_count(33 as C.BlockType) == 1),"restored salvage is physically hauled back into storage")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/extended-salvage.png") == OK,"GPU captures completed extended construction lifecycle")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: extended build salvage native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
