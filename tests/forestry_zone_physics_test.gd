extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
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
func _until(condition: Callable) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _zone(world: VoxelWorldManager) -> TaskMarker3D:
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.FORESTRY_AREA, Vector3i(6, 0, 6), {"end": Vector3i(10, 0, 10)}))
	return world.resolve_entity(result.entity_id) as TaskMarker3D
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var tree := world.spawn_tree(Vector3i(7, 0, 7))
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var marker := _zone(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	var reached := await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(reached, "real forester walks to live tree")
	if reached:
		marker.set_work_enabled(false)
		var elapsed: float = worker._work_time
		await create_timer(1.5).timeout
		_check(tree.is_available() and worker._work_time == elapsed and not worker._feedback._working, "paused forest retains tree and work progress with silent animation")
		marker.set_work_enabled(true)
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.WOOD_LOG) == 3), "same forester physically transports all three logs to completed stockpile")
		_check(marker.get_assigned_worker_count() == 1 and marker.zone_trees().is_empty() and not marker.check_completion(), "exhausted zone retains assigned crew")
		var fresh := world.spawn_tree(Vector3i(8, 0, 8))
		_check(fresh != null, "new live tree appears inside persisted zone")
		# Full stockpile has only one free slot; three new logs must stay physical.
		_check(await _until(func(): return world.tree_at(Vector3i(8, 0, 8)) == null), "persistent zone notices new tree without another command")
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.WOOD_LOG) == 4), "available last storage slot receives one more physical log")
		await create_timer(1.0).timeout
		_check(marker.get_assigned_worker_count() == 1 and world.get_warehouse().material_count(C.BlockType.WOOD_LOG) == 4, "full stockpile preserves forest crew and material")
		var loose := 0
		for body: Node in world.get_node("Debris").get_children():
			if body is DebrisBlock and not body.picked_up and body.material_id == C.BlockType.WOOD_LOG: loose += 1
		_check(loose == 2, "six harvested logs remain conserved as four stored and two loose")
	scene.free()
	await _pending()
	await _pending_load()
	print("%s: forestry zones native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
func _pending() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.spawn_tree(Vector3i(7, 0, 7))
	Fixture.sync(world)
	var marker := _zone(world)
	var worker := world.get_workers()[0] as WorkerAI
	world.get_debris_pool().activations_per_frame = 0
	worker.command_assign_marker(marker)
	_check(await _until(func(): return world.tree_at(Vector3i(7, 0, 7)) == null), "tree commits while resource activations wait")
	_check(worker._marker_spawn_pending and world.get_debris_pool().pending_count() == 3, "forester waits for all three delayed pool drops")
	marker.remove_marker()
	world.get_debris_pool().activations_per_frame = 8
	_check(await _until(func(): return world.get_debris_pool().pending_count() == 0), "removed flag leaves delayed resources available globally")
	await create_timer(1.0).timeout
	_check(worker.assigned_marker() == null and not worker._marker_spawn_pending, "late activation cannot restore deleted forest assignment")
	var loose := 0
	for body: Node in world.get_node("Debris").get_children():
		if body is DebrisBlock and not body.picked_up and body.material_id == C.BlockType.WOOD_LOG: loose += 1
	_check(loose == 3, "deleted flag yields exactly three ordinary logs from delayed tree")
	scene.free()

func _pending_load() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.spawn_tree(Vector3i(7, 0, 7))
	Fixture.sync(world)
	var marker := _zone(world)
	var id: int = world.get_entity_id(marker)
	var worker := world.get_workers()[0] as WorkerAI
	world.get_debris_pool().activations_per_frame = 0
	worker.command_assign_marker(marker)
	_check(await _until(func(): return world.tree_at(Vector3i(7, 0, 7)) == null), "checkpoint fixture commits tree before delayed activation")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "checkpoint safely restores pending forestry drops")
	marker = world.resolve_entity(id) as TaskMarker3D
	_check(marker != null and marker.task_type == TaskMarker3D.TaskType.FORESTRY and marker.get_assigned_worker_count() == 1,
		"load restores forest area and explicit crew without stale pool callbacks")
	world.get_debris_pool().activations_per_frame = 8
	_check(await _until(func(): return world.get_debris_pool().pending_count() == 0), "restored pending logs activate once")
	await create_timer(1.0).timeout
	var identities: Dictionary = {}
	for body: Node in world.get_node("Debris").get_children():
		if body is DebrisBlock and not body.picked_up and body.material_id == C.BlockType.WOOD_LOG:
			identities[body.resource_id] = true
	_check(identities.size() == 3 and not identities.has(0) and world.tree_at(Vector3i(7, 0, 7)) == null, "loaded committed tree keeps exactly three unique physical logs without respawning tree")
	scene.free()

