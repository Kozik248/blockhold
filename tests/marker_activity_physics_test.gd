extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const TARGET := Vector3i(8, 1, 8)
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
func _until(condition: Callable) -> bool:
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _toggle(world: VoxelWorldManager, marker: TaskMarker3D, active: bool) -> Dictionary:
	return world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_ACTIVE, [], Vector3i.ZERO,
		world.get_entity_id(marker), marker.revision, {"active": active}))
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	Fixture.set_cell(world, TARGET, C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, TARGET, Vector3i.ONE)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	var working := await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(working, "native miner physically reaches stone before pause")
	if not working:
		scene.free()
		_finish()
		return
	await create_timer(0.2).timeout
	_check(_toggle(world, marker, false).accepted == 1, "live marker pauses during actual excavation")
	var elapsed: float = worker._work_time
	var owner: int = worker.current_task.id
	await create_timer(1.5).timeout
	_check(world.get_voxel_material(TARGET) == C.BlockType.STONE and worker._work_time == elapsed,
		"more than excavation duration in pause removes no block and earns no work")
	_check(not worker._feedback._working, "paused quarry stops excavation animation and work-stroke sounds")
	_check(worker.assigned_marker() == marker and worker.current_task.id == owner and marker.get_assigned_worker_count() == 1,
		"paused live worker retains same assignment and reserved mine")
	_check(_toggle(world, marker, true).accepted == 1, "native excavation resumes")
	_check(await _until(func(): return world.get_voxel_material(TARGET) == C.BlockType.AIR), "resumed mine actually removes original stone")
	await create_timer(1.0).timeout
	var drops := 0
	for body: Node in world.get_node("Debris").get_children():
		if body is DebrisBlock and not body.picked_up and body.material_id == C.BlockType.STONE: drops += 1
	_check(drops == 1, "pause/resume produces exactly one physical stone")
	scene.free()
	await _queued_confirmation()
	_finish()
func _queued_confirmation() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	Fixture.set_cell(world, TARGET, C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, TARGET, Vector3i.ONE)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	if not await _until(func(): return worker.state == WorkerAI.State.WORKING):
		_check(false, "queued-confirmation miner reaches target")
		scene.free()
		return
	world.set_physics_process(false)
	_check(await _until(func(): return worker._marker_spawn_pending), "actual completed excavation queues a confirmation before world application")
	_check(world._marker_mine_orders.size() == 1 and _toggle(world, marker, false).accepted == 1, "pause precedes queued world commit")
	var next_id: int = world._entity_registry.next_id
	world._physics_process(1.0 / 240.0)
	_check(world._marker_mine_orders.size() == 1 and world.get_voxel_material(TARGET) == C.BlockType.STONE
		and world._entity_registry.next_id == next_id, "paused commit remains pending without removing stone or allocating drop ID")
	_toggle(world, marker, true)
	world.set_physics_process(true)
	_check(await _until(func(): return world.get_voxel_material(TARGET) == C.BlockType.AIR), "resumed pending confirmation commits once")
	await create_timer(1.0).timeout
	var drops := 0
	for body: Node in world.get_node("Debris").get_children():
		if body is DebrisBlock and not body.picked_up and body.material_id == C.BlockType.STONE: drops += 1
	_check(drops == 1, "resumed confirmation creates no duplicate drop")
	scene.free()
func _finish() -> void:
	print("%s: marker activity native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
