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
func _command(world: VoxelWorldManager, height: int = 2) -> Dictionary:
	return world.make_world_command(Cmd.Kind.TUNNEL_AREA, Vector3i(7, 1, 7), {"end": Vector3i(10, 1, 7), "height": height})
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for y in range(1, 4):
		for z in range(6, 9):
			for x in range(7, 13): Fixture.set_cell(world, Vector3i(x, y, z), C.BlockType.STONE)
	Fixture.sync(world)
	var command := _command(world)
	var result := world.execute_game_command(command)
	var marker := world.resolve_entity(result.get("entity_id", 0)) as TaskMarker3D
	_check(Cmd.valid(command) and result.accepted == 1 and marker.task_type == TaskMarker3D.TaskType.TUNNEL, "tunnel command creates typed flag")
	_check(marker.anchor == Vector3i(7, 2, 7) and marker.volume == Vector3i(4, 2, 1) and marker.tunnel_floor() == 0, "bottom endpoint converts to top anchor without including floor")
	_check(not marker.preserve_stairs and marker.global_position.y == 1.0 and marker.global_position.x < 7.0, "tunnel flag is placed at clear entrance rather than inside roof")
	_check(world.execute_game_command(command).reason == "duplicate", "tunnel creation replay is rejected")
	var first := marker.get_next_subtask(501)
	_check(first == Vector3i(7, 1, 7) and marker.get_next_subtask(501) == first, "front iterator starts with bottom entry block and preserves its claim")
	_check(marker.tunnel_stands(first) == [Vector3i(6, 0, 7)], "frontier exposes only actual floor-level entrance")
	marker.release_claim(501)
	marker.set_material_filter(0)
	_check(marker.get_next_subtask(501) == TaskMarker3D.INVALID_CELL and marker.has_remaining_blocks() and not marker.check_completion(), "empty filter retains blocked tunnel rather than treating it as complete")
	marker.set_material_filter(15)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	_check(worker.current_task.type == TaskManager.TaskType.MINE and worker._find_approach(worker.current_task).y == 0, "miner work approach stays on tunnel floor")
	var protection := Fixture.marker(world, Vector3i(7, 2, 7), Vector3i(3, 2, 3), true)
	_check(marker.is_mine_target_protected(first), "tunnel respects neighboring quarry's protected stair support")
	worker.command_stop()
	protection.remove_marker()
	var edge := Vector3i(13, 1, 10)
	world._register_block(edge, C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var narrow := world._spawn_quarry_marker(Vector3i(13, 2, 10), Vector3i(1, 2, 1), false, TaskMarker3D.TaskType.TUNNEL)
	_check(narrow.get_next_subtask(502) == TaskMarker3D.INVALID_CELL and narrow.has_remaining_blocks(), "partial prefab stays intact outside narrow tunnel boundary")
	narrow.set_volume(Vector3i(2, 2, 1))
	_check(narrow.get_next_subtask(502) == edge, "including full prefab footprint permits one anchored mine")
	narrow.release_claim(502)
	var broad := world._spawn_quarry_marker(Vector3i(0, 2, 0), Vector3i(128, 2, 128), false, TaskMarker3D.TaskType.TUNNEL)
	broad.set_material_filter(0)
	_check(broad.get_next_subtask(503) == TaskMarker3D.INVALID_CELL and broad._tunnel_scan.has(503), "large blocked frontier returns within budget and keeps continuation cursor")
	var scan: Dictionary = broad._tunnel_scan[503].duplicate()
	broad.get_next_subtask(503)
	_check(broad._tunnel_scan[503] != scan, "next polling slice advances bounded frontier search")
	broad.set_volume(Vector3i(1, 2, 1))
	_check(broad._tunnel_scan.is_empty(), "geometry change invalidates transient tunnel search")
	broad.remove_marker()
	narrow.remove_marker()
	marker.set_work_enabled(false)
	marker.set_worker_limit(2)
	var id: int = world.get_entity_id(marker)
	var snapshot := world.serialize()
	var record_index := -1
	for index in range(snapshot.task_markers.size()):
		if snapshot.task_markers[index].entity_id == id: record_index = index
	for change: Dictionary in [{"volume": Vector3i(4, 1, 1)}, {"volume": Vector3i(4, 3, 1)}, {"preserve_stairs": true}, {"material_filter": 31}, {"task_type": 4}]:
		var bad := snapshot.duplicate(true)
		for key: String in change: bad.task_markers[record_index][key] = change[key]
		_check(world.deserialize(bad) != OK and world.resolve_entity(id) == marker, "invalid tunnel checkpoint rejects before teardown")
	_check(world.deserialize(snapshot) == OK, "tunnel checkpoint restores")
	marker = world.resolve_entity(id) as TaskMarker3D
	_check(marker.task_type == TaskMarker3D.TaskType.TUNNEL and marker.volume == Vector3i(4, 2, 1)
		and not marker.work_enabled and marker.worker_limit == 2 and marker.get_assigned_worker_count() == 0, "restored tunnel retains geometry, activity and limit with manual crew assignment")
	for value: Variant in [true, 1.5, -1, 1, 64, "2"]:
		var bad := _command(world)
		bad.payload.height = value
		_check(not Cmd.valid(bad), "invalid tunnel height rejects %s" % str(value))
	var old := _command(world)
	old.version = 15
	_check(not Cmd.valid(old), "old envelope cannot claim tunnel operation")
	var floor_command := _command(world)
	floor_command.cell.y = 0
	_check(world.execute_game_command(floor_command).accepted == 0, "tunnel cannot include missing floor below world boundary")
	var ceiling_command := _command(world)
	ceiling_command.cell.y = 63
	_check(world.execute_game_command(ceiling_command).accepted == 0, "tunnel height cannot exceed world ceiling")
	scene.free()
	print("%s: tunnel frontiers (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
