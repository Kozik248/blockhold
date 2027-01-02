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
func _policy(world: VoxelWorldManager, marker: TaskMarker3D, count: int) -> void:
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_STAFFING, [], Vector3i.ZERO,
		world.get_entity_id(marker), marker.revision, {"count": count, "priority": 3})).accepted == 1, "native staffing edit accepted")
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for x in range(8, 10): Fixture.set_cell(world, Vector3i(x, 1, 8), C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(2, 1, 1))
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(4, 0, 8))
	worker.autonomy_enabled = true
	_policy(world, marker, 1)
	var carrying := await _until(func(): return worker.carried_material == C.BlockType.STONE)
	_check(carrying and worker.assigned_marker() == marker and worker._auto_marker_assignment, "real idle civilian mines, collects and carries without explicit actor assignment")
	if carrying:
		var cargo_id: int = worker.carried_resource_id
		var task_id: int = worker.current_task.get("id", -1)
		_policy(world, marker, 0)
		_check(worker.carried_resource_id == cargo_id and worker.current_task.get("id", -1) == task_id and worker.assigned_marker() == marker,
			"turning auto off retains in-flight cargo ID, task and membership")
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 1 and worker.assigned_marker() == null),
			"delivery completes before automatic crew is released")
		_check(world.get_warehouse()._stock[0].resource_id == cargo_id, "warehouse receives exact physical cargo identity")
		_check(world.get_voxel_material(Vector3i(9, 1, 8)) == C.BlockType.STONE, "disabled automatic crew starts no next excavation")
		_policy(world, marker, 1)
		var id: int = world.get_entity_id(marker)
		var worker_id: int = world.get_entity_id(worker)
		var snapshot := world.serialize()
		_check(world.deserialize(snapshot) == OK, "automatic recruitment checkpoint loads")
		marker = world.resolve_entity(id) as TaskMarker3D
		worker = world.resolve_entity(worker_id) as WorkerAI
		_check(marker.auto_workers == 1 and marker.get_assigned_worker_count() == 0, "load restores intent with no stale actor reservation")
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 2), "real post-load idle polling recruits civilian and completes remaining work")
		var identities: Dictionary = {}
		for body: Node3D in world.get_warehouse()._stock: identities[body.resource_id] = true
		_check(identities.size() == 2 and identities.has(cargo_id) and not identities.has(0), "post-load economy contains exactly two distinct original resources")
		_check(await _until(func(): return world.get_task_markers().is_empty() and worker.assigned_marker() == null), "completed automatic quarry removes itself after last delivery")
	scene.free()
	print("%s: automatic staffing native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
