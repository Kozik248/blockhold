extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const Vision = preload("res://scripts/combat/unit_line_of_sight.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _until(condition: Callable, seconds: float = 40.0) -> bool:
	for frame in range(ceili(seconds*60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _gate_case(rotation: int) -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var gate := Vector3i(8,1,8)
	world._register_block(gate,C.BlockType.GATE,rotation,C.BlockType.WOOD_PLANK,[6,6,6])
	Fixture.sync(world)
	var placement := C.placement_transform(C.BlockType.GATE,rotation,gate)
	var start := placement*Vector3(0.5,0.85,-1.5)
	var finish := placement*Vector3(0.5,0.85,1.5)
	_check(not Vision.clear_segment(world,start,finish),"closed rotated gate blocks logical sight %d"%rotation)
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":true})).accepted == 1,"owned command opens rotated gate %d"%rotation)
	_check(Vision.clear_segment(world,start,finish),"open center permits logical sight %d"%rotation)
	_check(not Vision.clear_segment(world,placement*Vector3(0.075,0.85,-1.5),placement*Vector3(0.075,0.85,1.5)),"actual thin gate post still occludes %d"%rotation)
	scene.free()
func _native_case() -> void:
	var scene := Fixture.create(self,true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var gate := Vector3i(8,1,8)
	world._register_block(gate,C.BlockType.GATE,0,C.BlockType.WOOD_PLANK,[6,6,6])
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	var rack := world.get_weapon_rack()
	rack.set_active(true)
	_check(RackFixture.supply(world,rack),"fighter fixture pays one physical sword")
	worker.reset_to(rack.get_access_cell(worker.current_cell))
	worker.autonomy_enabled = true
	_check(rack.request_equip(worker) and rack.equip(worker),"equipment ownership commits before visibility checks")
	worker.set_physics_process(true)
	var approach := Vector3i(8,0,6)
	_check(worker.command_direct_move(approach) and await _until(func(): return worker.current_cell == approach and not worker.is_moving),"native knight reaches gate approach without changing paid role")
	worker.set_physics_process(false)
	world.get_enemy_spawner().spawn_cell = Vector3i(8,0,10)
	var hidden := world.get_enemy_spawner().spawn_enemy()
	_check(hidden != null,"actual hostile spawns beyond closed gate")
	if hidden == null:
		scene.free()
		return
	hidden.set_physics_process(false)
	_check(not Vision.visible(worker,hidden),"real closed gate hides enemy torso segment")
	var queries: int = worker.polling_metrics.path_queries
	_check(worker._select_enemy() == null and worker.polling_metrics.path_queries == queries,"occluded new target is rejected before an intercept path query")
	world.get_enemy_spawner().spawn_cell = Vector3i(3,0,6)
	var alternate := world.get_enemy_spawner().spawn_enemy()
	_check(alternate != null,"visible alternate hostile spawns farther away")
	if alternate != null:
		alternate.set_physics_process(false)
		_check(Vision.visible(worker,alternate) and worker._select_enemy() == alternate,"closer hidden enemy cannot eclipse farther visible reachable target")
		alternate.despawn()
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":true})).accepted == 1,"ordinary command opens gate between actors")
	_check(Vision.visible(worker,hidden) and worker._select_enemy() == hidden,"same enemy becomes an automatic target through actual open portal")
	worker.knight_sense_radius = 2.0
	_check(worker._select_enemy() == null,"clear geometry does not enlarge configured sense range")
	worker.knight_sense_radius = 8.0
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":false})).accepted == 1,"vacant gate closes again")
	worker.automatic_targeting = false
	var worker_id := world.get_entity_id(worker)
	var hidden_id := world.get_entity_id(hidden)
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,hidden_id)).accepted == 1,"explicit Attack retains its existing command semantics despite automatic acquisition occlusion")
	worker.set_physics_process(true)
	await physics_frame
	await physics_frame
	worker.set_physics_process(false)
	_check(worker.unit_order.kind == Orders.Kind.ATTACK and worker.unit_order.target_id == hidden_id and worker._knight_target != null and worker._knight_target.get_ref() == hidden,"existing explicit pursuit is not discarded by automatic sight filter")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		var selected: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selected)
		scene.get_node("CameraBase").set_process(false)
		var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
		camera.global_position = world.to_global(Vector3(14.5,8,13.5))
		camera.look_at(world.to_global(Vector3(8.5,0.0,8.5)))
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/unit-line-of-sight.png") == OK,"GPU captures actual actors and occluding gate")
	_check(world.deserialize(world.serialize()) == OK,"ordinary save restores explicit actor intent without serializing visibility caches")
	worker = world.resolve_entity(worker_id) as WorkerAI
	_check(worker.unit_order.kind == Orders.Kind.ATTACK and worker.unit_order.target_id == hidden_id and not worker.automatic_targeting,"save preserves manual intent and automatic targeting preference")
	scene.free()
func _run() -> void:
	await _native_case()
	for rotation in range(4): _gate_case(rotation)
	print("%s: unit line of sight physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
