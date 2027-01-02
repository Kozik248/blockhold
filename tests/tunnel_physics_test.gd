extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
var furthest := 0.0
var unsafe_height := false
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, worker: WorkerAI, world: VoxelWorldManager) -> bool:
	var last_tick := Engine.get_physics_frames() + 60 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		furthest = maxf(furthest, world.to_local(worker.global_position).x)
		unsafe_height = unsafe_height or worker.current_cell.y > 0 or world.to_local(worker.global_position).y > 1.1
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for y in range(1, 4):
		for z in range(6, 9):
			for x in range(7, 13): Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.STONE)
	Fixture.sync(world)
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.TUNNEL_AREA, Vector3i(7, 1, 7), {"end": Vector3i(10, 1, 7), "height": 2}))
	var marker := world.resolve_entity(result.entity_id) as TaskMarker3D
	var worker := world.get_workers()[0] as WorkerAI
	var worker_id: int = world.get_entity_id(worker)
	var marker_id: int = world.get_entity_id(marker)
	worker.reset_to(Vector3i(3, 0, 7))
	worker.command_assign_marker(marker)
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING, worker, world)
	_check(working, "native miner approaches first wall block from ground-level entry")
	if working:
		marker.set_work_enabled(false)
		var task_id: int = worker.current_task.id
		var elapsed: float = worker._work_time
		await create_timer(1.5).timeout
		_check(worker.current_task.id == task_id and worker._work_time == elapsed and world.get_voxel_material(Vector3i(7, 1, 7)) == C.BlockType.STONE,
			"paused tunnel preserves actual excavation and entry block")
		var snapshot := world.serialize()
		_check(world.deserialize(snapshot) == OK, "checkpoint taken during paused native tunnel excavation restores safely")
		worker = world.resolve_entity(worker_id) as WorkerAI
		marker = world.resolve_entity(marker_id) as TaskMarker3D
		_check(not marker.work_enabled and marker.get_assigned_worker_count() == 1 and world.get_voxel_material(Vector3i(7, 1, 7)) == C.BlockType.STONE,
			"load retains paused corridor, original stone and manual crew without a stale mine claim")
		marker.set_work_enabled(true)
		worker.command_assign_marker(marker)
		var excavated := await _until(func(): return world.get_voxel_material(Vector3i(10, 2, 7)) == C.BlockType.AIR, worker, world)
		_check(excavated, "miner physically opens eight-block corridor from successive frontiers")
		_check(furthest > 8.0 and not unsafe_height, "miner enters open corridor and never uses roof as work platform")
		await create_timer(1.5).timeout
		for x in range(7, 11):
			_check(world.get_voxel_material(Vector3i(x, 0, 7)) == C.BlockType.DIRT and world.get_voxel_material(Vector3i(x, 3, 7)) == C.BlockType.STONE,
				"tunnel preserves original floor and roof outside exact excavation volume")
		var identities: Dictionary = {}
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.STONE: identities[body.resource_id] = true
		_check(identities.size() == 8 and not identities.has(0), "eight excavated blocks yield exactly eight distinct physical stone resources")
		_check(world.get_task_markers().is_empty() and worker.assigned_marker() == null, "completed tunnel closes claim and released-drop cycle before removing flag")
		worker.command_direct_move(Vector3i(10, 0, 7))
		_check(await _until(func(): return worker.current_cell == Vector3i(10, 0, 7) and not worker.is_moving, worker, world), "actual capsule traverses finished corridor under intact roof")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280, 720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(9, 1.3, 7.5)), -90.0, -12.0, 9.0, true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/tunnel-corridor.png")
	scene.free()
	await _capacity_race()
	await _pending_drop_checkpoint()
	print("%s: tunnel native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _capacity_race() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for y in range(1, 4):
		for z in range(6, 9): Fixture.set_cell(world, Vector3i(7, y, z), C.BlockType.STONE)
	Fixture.sync(world)
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.TUNNEL_AREA, Vector3i(7, 1, 7), {"end": Vector3i(7, 1, 7), "height": 2}))
	var marker := world.resolve_entity(result.entity_id) as TaskMarker3D
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(3, 0, 7))
	worker.command_assign_marker(marker)
	var carrying := await _until(func(): return worker.carried_material == C.BlockType.STONE, worker, world)
	_check(carrying, "native tunnel miner picks actual resource before storage capacity race")
	if not carrying:
		scene.free()
		return
	var id: int = worker.carried_resource_id
	for index in range(4): _check(world.deposit_resource(C.BlockType.STONE, Vector3i(2, 0, 2)) != null, "fixture fills original stack after actual pickup")
	await create_timer(1.0).timeout
	var retained := worker.assigned_marker() == marker and worker.carried_resource_id == id and worker.carried_material == C.BlockType.STONE
	_check(retained, "full warehouse after pickup retains tunnel assignment and original physical cargo")
	if retained:
		world._register_block(Vector3i(3, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
		Fixture.sync(world)
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 5, worker, world), "new compatible storage resumes held tunnel delivery")
		var found := false
		for stored: Node3D in world.get_warehouse()._stock:
			if stored.resource_id == id: found = true
		_check(found and worker.assigned_marker() == marker, "capacity-race recovery stores exact original ID without crew reassignment")
	scene.free()

func _pending_drop_checkpoint() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for y in range(1, 4):
		for z in range(6, 9): Fixture.set_cell(world, Vector3i(7, y, z), C.BlockType.STONE)
	Fixture.sync(world)
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.TUNNEL_AREA, Vector3i(7, 1, 7), {"end": Vector3i(7, 1, 7), "height": 2}))
	var marker := world.resolve_entity(result.entity_id) as TaskMarker3D
	var marker_id: int = world.get_entity_id(marker)
	var worker := world.get_workers()[0] as WorkerAI
	var worker_id: int = world.get_entity_id(worker)
	world.get_debris_pool().activations_per_frame = 0
	worker.reset_to(Vector3i(3, 0, 7))
	worker.command_assign_marker(marker)
	var pending := await _until(func(): return world.get_voxel_material(Vector3i(7, 1, 7)) == C.BlockType.AIR and world.get_debris_pool().pending_count() == 1, worker, world)
	_check(pending and worker._marker_spawn_pending, "committed tunnel excavation waits for actual pooled resource activation")
	if pending:
		var snapshot := world.serialize()
		_check(world.deserialize(snapshot) == OK, "checkpoint preserves committed tunnel block and delayed resource custody")
		marker = world.resolve_entity(marker_id) as TaskMarker3D
		worker = world.resolve_entity(worker_id) as WorkerAI
		world.get_debris_pool().activations_per_frame = 8
		worker.command_assign_marker(marker)
		_check(await _until(func(): return world.get_voxel_material(Vector3i(7, 2, 7)) == C.BlockType.AIR and world.get_debris_pool().pending_count() == 0, worker, world), "restored tunnel continues at remaining upper block without repeating committed lower block")
		await create_timer(1.0).timeout
		var ids: Dictionary = {}
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.STONE: ids[body.resource_id] = true
		_check(ids.size() == 2 and not ids.has(0), "pending-drop checkpoint yields exactly two distinct physical resources for two excavated blocks")
	scene.free()
