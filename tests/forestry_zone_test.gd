extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _area(world: VoxelWorldManager, first: Vector3i, last: Vector3i) -> Dictionary:
	return world.make_world_command(Cmd.Kind.FORESTRY_AREA, first, {"end": last})
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var first := world.spawn_tree(Vector3i(7, 0, 7))
	var second := world.spawn_tree(Vector3i(9, 0, 9))
	world.spawn_tree(Vector3i(13, 0, 13))
	var foreign := world.spawn_tree(Vector3i(8, 0, 8))
	foreign.faction_id = Faction.Id.HOSTILE
	Fixture.sync(world)
	var command := _area(world, Vector3i(10, 0, 10), Vector3i(6, 0, 6))
	var result := world.execute_game_command(command)
	var marker := world.resolve_entity(result.get("entity_id", 0)) as TaskMarker3D
	_check(Cmd.valid(command) and result.accepted == 1 and marker != null, "area command creates one persistent forestry flag")
	_check(marker.task_type == TaskMarker3D.TaskType.FORESTRY and marker.anchor == Vector3i(6, 0, 6) and marker.volume == Vector3i(5, 1, 5), "reversed rectangle defines horizontal zone")
	_check(not marker.set_material_filter(0), "quarry terrain filters cannot silence forest work")
	_check(world.execute_game_command(command).reason == "duplicate" and marker.zone_trees().size() == 2, "replay cannot create second flag and zone excludes foreign/outside trees")
	var worker := world.get_workers()[0] as WorkerAI
	var other := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	worker.command_assign_marker(marker)
	var manager := world.get_task_manager()
	_check(worker.current_task.type == TaskManager.TaskType.CHOP_TREE and manager.get_tree_target(worker.current_task) == first, "assigned crew takes typed tree task in stable identity order")
	_check(not worker.current_task.has("intent_id"), "zone checkpoint stores area instead of transient per-tree intent")
	var overlapping_result := world.execute_game_command(_area(world, Vector3i(6, 0, 6), Vector3i(10, 0, 10)))
	var overlap := world.resolve_entity(overlapping_result.entity_id) as TaskMarker3D
	other.command_assign_marker(overlap)
	_check(manager.get_tree_target(other.current_task) == second, "overlapping zone cannot duplicate reserved tree")
	_check(world.request_chop(first), "manual command finds existing tree reservation")
	_check(manager.tasks.size() == 2, "manual and zone requests share same tree identity")
	marker.set_work_enabled(false)
	var task_id: int = worker.current_task.id
	_check(worker.current_task.id == task_id and marker.get_assigned_worker_count() == 1, "zone pause retains claim and crew")
	marker.relocate(Vector3i(12, 0, 12), Vector3i(2, 1, 2))
	_check(worker.current_task.is_empty() and manager.tasks.size() == 1 and marker.get_assigned_worker_count() == 1, "relocation cancels old tree task but retains crew")
	marker.set_volume(Vector3i(1, 20, 1))
	_check(marker.volume.y == 1, "forestry editing remains horizontal")
	marker.relocate(Vector3i(15, 0, 15))
	_check(not marker.check_completion() and marker.zone_trees().is_empty(), "empty persistent zone remains on map")
	marker.set_worker_limit(1)
	_check(not marker.can_accept_workers([other]), "forestry obeys crew capacity")
	var snapshot := world.serialize()
	var marker_id: int = world.get_entity_id(marker)
	for change: Dictionary in [{"task_type": 4}, {"volume": Vector3i(1, 2, 1)}, {"preserve_stairs": true}, {"material_filter": 0}]:
		var bad := snapshot.duplicate(true)
		for key: String in change: bad.task_markers[0][key] = change[key]
		_check(world.deserialize(bad) != OK and world.resolve_entity(marker_id) == marker, "malformed forestry definition rejects before teardown")
	_check(world.deserialize(snapshot) == OK, "forestry checkpoint restores world")
	marker = world.resolve_entity(marker_id) as TaskMarker3D
	_check(marker.task_type == TaskMarker3D.TaskType.FORESTRY and marker.worker_limit == 1 and not marker.work_enabled
		and marker.get_assigned_worker_count() == 1 and not marker.check_completion(), "loaded empty flag retains type, pause, capacity and explicit crew intent")
	var old := _area(world, Vector3i(1, 0, 1), Vector3i(2, 0, 2))
	old.version = 13
	_check(not Cmd.valid(old), "v13 cannot claim forestry operation")
	var count := world.get_task_markers().size()
	_check(world.execute_game_command(_area(world, Vector3i(-1, 0, 1), Vector3i(2, 0, 2))).accepted == 0 and world.get_task_markers().size() == count, "out-of-world zone rejects without flag")
	var next_id: int = world._entity_registry.next_id
	world._entity_registry.next_id = world._entity_registry.MAX_ID
	_check(world.execute_game_command(_area(world, Vector3i(1, 0, 1), Vector3i(2, 0, 2))).reason == "identity_capacity", "full identity registry rejects before spawning flag")
	world._entity_registry.next_id = next_id
	paused = true
	_check(world.execute_game_command(_area(world, Vector3i(1, 0, 1), Vector3i(2, 0, 2))).reason == "unavailable", "game pause blocks zone creation")
	paused = false
	marker.remove_marker()
	_check(world.get_task_markers().size() == count - 1, "persistent empty flag can be removed manually")
	scene.free()
	print("%s: forestry zones (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
