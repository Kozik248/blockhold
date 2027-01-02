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
func _filter(world: VoxelWorldManager, marker: TaskMarker3D, mask: int) -> void:
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_FILTER, [], Vector3i.ZERO,
		world.get_entity_id(marker), marker.revision, {"mask": mask})).accepted == 1, "native filter command accepted")
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for x in range(8, 11): Fixture.set_cell(world, Vector3i(x, 1, 8), C.BlockType.ORE if x == 10 else C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(3, 1, 1))
	var worker := world.get_workers()[0] as WorkerAI
	_filter(world, marker, 0)
	worker.command_assign_marker(marker)
	await create_timer(1.5).timeout
	_check(worker.current_task.is_empty() and marker.get_assigned_worker_count() == 1, "empty filter keeps real miner assigned with no excavation")
	_filter(world, marker, 2)
	var reached := await _until(func(): return worker.state == WorkerAI.State.WORKING)
	_check(reached, "enabling stone lets real miner reach working position")
	if reached:
		var task_id: int = worker.current_task.id
		_filter(world, marker, 4)
		_check(worker.current_task.id == task_id, "changing filter preserves reserved work")
		_check(await _until(func(): return world.get_voxel_material(Vector3i(10, 1, 8)) == C.BlockType.AIR), "real miner finishes old stone then new ore target")
		await create_timer(1.5).timeout
		_check(world.get_voxel_material(Vector3i(9, 1, 8)) == C.BlockType.STONE and marker.get_assigned_worker_count() == 1,
			"new stone target stays excluded and crew stays assigned")
		var counts := {C.BlockType.STONE: 0, C.BlockType.ORE: 0}
		for body: Node in world.get_node("Debris").get_children():
			if body is DebrisBlock and not body.picked_up and counts.has(body.material_id): counts[body.material_id] += 1
		_check(counts[C.BlockType.STONE] == 1 and counts[C.BlockType.ORE] == 1, "exactly one physical resource per allowed excavation")
	scene.free()
	print("%s: marker filters native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
