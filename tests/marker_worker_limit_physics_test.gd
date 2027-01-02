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
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _edit(world: VoxelWorldManager, marker: TaskMarker3D, kind: Cmd.Kind, payload: Dictionary) -> Dictionary:
	return world.execute_game_command(world.make_game_command(kind, [], Vector3i.ZERO, world.get_entity_id(marker), marker.revision, payload))
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for x in range(8, 11): Fixture.set_cell(world, Vector3i(x, 1, 8), C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(3, 1, 1))
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3), true)
	var third := Fixture.extra_worker(world, Vector3i(5, 0, 3), true)
	third.autonomy_enabled = false
	_edit(world, marker, Cmd.Kind.SET_MARKER_LIMIT, {"limit": 2})
	var actors: Array[int] = [world.get_entity_id(first), world.get_entity_id(second)]
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER, actors, Vector3i.ZERO, world.get_entity_id(marker), marker.revision)).accepted == 2,
		"two native miners enter bounded crew")
	if not await _until(func(): return first.state == WorkerAI.State.WORKING or second.state == WorkerAI.State.WORKING):
		_check(false, "native crew reaches excavation")
		scene.free()
		_finish()
		return
	_edit(world, marker, Cmd.Kind.SET_MARKER_ACTIVE, {"active": false})
	var ready := await _until(func(): return first.state == WorkerAI.State.WORKING and second.state == WorkerAI.State.WORKING)
	_check(ready, "paused crew finishes actual approach with distinct reserved stones")
	if not ready:
		scene.free()
		_finish()
		return
	var first_task: int = first.current_task.id
	var second_task: int = second.current_task.id
	var first_time: float = first._work_time
	var second_time: float = second._work_time
	_check(_edit(world, marker, Cmd.Kind.SET_MARKER_LIMIT, {"limit": 1}).accepted == 1, "live crew cap can be lowered below actual count")
	await create_timer(0.3).timeout
	_check(marker.get_assigned_worker_count() == 2 and first.current_task.id == first_task and second.current_task.id == second_task
		and first._work_time == first_time and second._work_time == second_time, "lowered cap changes neither paid work nor reservations and composes with quarry pause")
	var new_actor: Array[int] = [world.get_entity_id(third)]
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER, new_actor, Vector3i.ZERO, world.get_entity_id(marker), marker.revision)).reason == "marker_capacity"
		and third.assigned_marker() == null, "third live miner cannot enter above cap")
	_edit(world, marker, Cmd.Kind.SET_MARKER_ACTIVE, {"active": true})
	var mined := await _until(func(): return world.get_voxel_material(Vector3i(8, 1, 8)) == C.BlockType.AIR and world.get_voxel_material(Vector3i(9, 1, 8)) == C.BlockType.AIR)
	_check(mined, "both existing miners continue despite lower cap and remove their original stones")
	if is_instance_valid(marker) and not marker.is_queued_for_deletion(): _edit(world, marker, Cmd.Kind.SET_MARKER_ACTIVE, {"active": false})
	await create_timer(1.0).timeout
	var drops := 0
	for body: Node in world.get_node("Debris").get_children():
		if body is DebrisBlock and not body.picked_up and body.material_id == C.BlockType.STONE: drops += 1
	_check(drops == 2, "two completed excavations produce exactly two physical stones")
	scene.free()
	_finish()
func _finish() -> void:
	print("%s: marker worker limit native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
