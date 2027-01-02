extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var world: VoxelWorldManager
var checks := 0
var failures := 0
var reached_original:Dictionary={}
var courtesy_overrode_completed_goal:=false
var closest := INF
var ids: Array[int] = []
var goals: Array[Vector3i] = [Vector3i(8,0,5),Vector3i(7,0,13),Vector3i(8,0,4),Vector3i(7,0,14)]
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _workers() -> Array[WorkerAI]:
	var actors: Array[WorkerAI] = []
	for id: int in ids: actors.append(world.resolve_entity(id) as WorkerAI)
	return actors
func _arrived() -> bool:
	var actors := _workers()
	for i in range(actors.size()):
		if actors[i].current_cell != goals[i] or actors[i].is_moving: return false
	return true
func _until(condition: Callable, seconds: int) -> bool:
	var last_tick := Engine.get_physics_frames() + seconds * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		var actors := _workers()
		for index in range(actors.size()):
			var actor:WorkerAI=actors[index]
			if actor.current_cell==goals[index] and not actor.is_moving:reached_original[ids[index]]=true
			if reached_original.has(ids[index]) and actor.unit_order.kind==1 and actor.unit_order.cell!=goals[index]:courtesy_overrode_completed_goal=true
		for a in range(actors.size()):
			for b in range(a+1,actors.size()): closest = minf(closest,actors[a].global_position.distance_to(actors[b].global_position))
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	for z in range(3,12): world._register_block(Vector3i(8,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
	for z in range(11,15):
		for x in [7,9]: world._register_block(Vector3i(x,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(Vector3i(8,0,14),C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(Vector3i(7,0,9),C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(Vector3i(8,0,12),C.BlockType.STONE,0,C.BlockType.STONE)
	world._register_block(Vector3i(8,1,12),C.BlockType.STAIRS,2,C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(8,1,10),C.BlockType.GATE_OPEN,0,C.BlockType.WOOD_PLANK,[6,6,6])
	Fixture.sync(world)
	var starts: Array[Vector3i] = [Vector3i(7,0,11),Vector3i(8,0,11),Vector3i(9,0,11),Vector3i(8,0,10)]
	var first := world.get_workers()[0] as WorkerAI
	first.reset_to(starts[0])
	for i in range(1,4): Fixture.extra_worker(world,starts[i],true)
	var actors := world.get_workers()
	for actor: WorkerAI in actors:
		actor.autonomy_enabled = true
		ids.append(world.get_entity_id(actor))
	for i in range(4):
		_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[ids[i]],goals[i])).accepted == 1,"individual movement accepts original junction goal")
	_check(await _until(func(): return _workers().all(func(actor: WorkerAI): return actor._traffic_waiting),2), "all four actors reach the blocked entrance before checkpoint")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK,"blocked junction checkpoint restores four original goals")
	_check(await _until(_arrived,12),"temporary siding lets outgoing actors pass and all four finish original goals after Load")
	_check(not courtesy_overrode_completed_goal,"passing traffic returns an idle actor instead of issuing a new permanent Move over its completed destination")
	_check(closest >= 0.55,"junction and siding preserve capsule spacing")
	if not _arrived():
		for actor: WorkerAI in _workers(): print("WAITING: ",actor.current_cell," path=",actor._path," traffic=",actor._traffic_waiting)
	if DisplayServer.get_name()!="headless":
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,0,9)),40.0,-55.0,15.0,true)
		scene.get_node("MainHUD").hide()
		scene.get_node("HUD").hide()
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/traffic-idle-courtesy.png")==OK,"native GPU captures actual junction and final actor positions")
	scene.free()
	print("%s: worker traffic siding native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
