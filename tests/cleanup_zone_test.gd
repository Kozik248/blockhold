extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _area(world: VoxelWorldManager) -> Dictionary:
	return world.make_world_command(Cmd.Kind.CLEANUP_AREA, Vector3i(6, 0, 6), {"end": Vector3i(11, 0, 11)})
func _body(world: VoxelWorldManager, cell: Vector3i, material: C.BlockType) -> DebrisBlock:
	var body := world.spawn_debris(material, world.to_global(Vector3(cell) + Vector3(0.5, 1.4, 0.5))) as DebrisBlock
	body.freeze = true
	body.sleeping = true
	world.get_task_manager().add_haul_task(body)
	return body
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var first := _body(world, Vector3i(7, 0, 7), C.BlockType.STONE)
	var second := _body(world, Vector3i(7, 0, 7), C.BlockType.STONE)
	var reserved := _body(world, Vector3i(10, 0, 7), C.BlockType.STONE)
	var ore := _body(world, Vector3i(8, 0, 8), C.BlockType.ORE)
	var outside := _body(world, Vector3i(14, 0, 14), C.BlockType.WOOD_LOG)
	var command := _area(world)
	var result := world.execute_game_command(command)
	var marker := world.resolve_entity(result.get("entity_id", 0)) as TaskMarker3D
	_check(result.accepted == 1 and Cmd.valid(command) and marker.task_type == TaskMarker3D.TaskType.CLEANUP, "area command creates typed cleanup flag")
	_check(marker.material_filter == C.Economy.all_group_mask() and marker.zone_resources().size() == 4 and outside not in marker.zone_resources(), "default resource filter includes all registered types and exact horizontal bounds")
	_check(marker.get_next_subtask(500) == TaskMarker3D.INVALID_CELL and marker._claims.is_empty(), "cleanup flag cannot produce terrain excavation through voxel adapter")
	_check(world.execute_game_command(command).reason == "duplicate", "cleanup replay cannot duplicate zone")
	marker.set_material_filter(1)
	_check(marker.zone_resources().size() == 3 and not marker.accepts_material(C.BlockType.ORE), "stone filter omits ore before reservation")
	var worker := world.get_workers()[0] as WorkerAI
	var other := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var global_worker := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	var waiting := Fixture.extra_worker(world, Vector3i(6, 0, 3))
	worker.command_assign_marker(marker)
	var manager := world.get_task_manager()
	_check(worker.current_task.type == TaskManager.TaskType.HAUL and manager.get_resource(worker.current_task) == first, "collector claims first stable resource identity")
	_check(manager.get_marker_task(worker).is_empty() and manager._marker_drops[worker.get_instance_id()].size() == 1, "repeated adapter request cannot reserve another resource before delivery")
	var global_task := manager.get_next_task(Vector3i(10, 0, 7), global_worker.get_instance_id())
	_check(manager.get_resource(global_task) == reserved, "ordinary logistics owns third stone before zone claims it")
	var overlap_result := world.execute_game_command(_area(world))
	var overlap := world.resolve_entity(overlap_result.entity_id) as TaskMarker3D
	overlap.set_material_filter(1)
	other.command_assign_marker(overlap)
	_check(manager.get_resource(other.current_task) == second, "overlapping collectors can reserve distinct bodies at the same cell")
	waiting.command_assign_marker(marker)
	_check(waiting.current_task.is_empty() and manager.owns_task(global_task.id, global_worker.get_instance_id()), "zone cannot steal ordinary reserved haul")
	marker.set_material_filter(2)
	waiting._claim_marker_work()
	_check(manager.get_resource(waiting.current_task) == ore and manager.get_resource(worker.current_task) == first, "new filter selects ore while preserving reserved stone delivery")
	marker.set_work_enabled(false)
	_check(manager.get_marker_task(global_worker).is_empty(), "unassigned actor cannot claim cleanup task")
	var snapshot := world.serialize()
	var id: int = world.get_entity_id(marker)
	for value: Variant in [true, 1.5, -1, C.Economy.all_group_mask()+1, "31"]:
		var bad := snapshot.duplicate(true)
		bad.task_markers[0].material_filter = value
		_check(world.deserialize(bad) != OK and world.resolve_entity(id) == marker, "bad resource-filter checkpoint rejects before teardown")
	_check(world.deserialize(snapshot) == OK, "cleanup checkpoint restores current material positions and area")
	marker = world.resolve_entity(id) as TaskMarker3D
	_check(marker.task_type == TaskMarker3D.TaskType.CLEANUP and marker.material_filter == 2 and not marker.work_enabled and marker.get_assigned_worker_count() == 2, "load retains cleanup filter, pause and both explicit collectors without resource reservations")
	var legacy := world.serialize()
	legacy.task_markers[0].erase("material_filter")
	_check(world.deserialize(legacy) == OK and world.resolve_entity(id).material_filter == C.Economy.all_group_mask(), "missing cleanup filter defaults to all registered resources")
	marker = world.resolve_entity(id) as TaskMarker3D
	marker.relocate(Vector3i(15, 0, 15), Vector3i.ONE)
	_check(marker.zone_resources().is_empty() and not marker.check_completion(), "empty cleanup zone remains available for future drops")
	var old := _area(world)
	old.version = 14
	_check(not Cmd.valid(old), "v14 cannot claim cleanup opcode")
	var filter := world.make_game_command(Cmd.Kind.SET_MARKER_FILTER, [], Vector3i.ZERO, id, marker.revision, {"mask": 31})
	filter.version = 14
	_check(not Cmd.valid(filter), "older envelope cannot claim expanded resource mask")
	var quarry := Fixture.marker(world, Vector3i(3, 0, 8), Vector3i.ONE)
	var wrong := world.make_game_command(Cmd.Kind.SET_MARKER_FILTER, [], Vector3i.ZERO, world.get_entity_id(quarry), quarry.revision, {"mask": 16})
	_check(Cmd.valid(wrong) and world.execute_game_command(wrong).accepted == 0 and quarry.material_filter == 15, "terrain flag rejects resource-only filter bit before mutation")
	marker.remove_marker()
	scene.free()
	print("%s: cleanup zones (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
