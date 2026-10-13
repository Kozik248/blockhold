extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _limit(world: VoxelWorldManager, marker: TaskMarker3D, limit: int) -> Dictionary:
	return world.make_game_command(Cmd.Kind.SET_MARKER_LIMIT, [], Vector3i.ZERO, world.get_entity_id(marker), marker.revision, {"limit": limit})
func _assign(world: VoxelWorldManager, marker: TaskMarker3D, actors: Array[int]) -> Dictionary:
	return world.make_game_command(Cmd.Kind.ASSIGN_MARKER, actors, Vector3i.ZERO, world.get_entity_id(marker), marker.revision)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	var old_marker := Fixture.marker(world, Vector3i(12, 0, 12), Vector3i.ONE)
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var third := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	var first_id: int = world.get_entity_id(first)
	var second_id: int = world.get_entity_id(second)
	var third_id: int = world.get_entity_id(third)
	_check(marker.worker_limit == 0, "default retains unlimited crew")
	first.command_assign_marker(old_marker)
	second.command_direct_move(Vector3i(6, 0, 3))
	var original_task := first.current_task.duplicate(true)
	var original_order := second.unit_order.duplicate(true)
	var command := _limit(world, marker, 1)
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1 and marker.worker_limit == 1, "owned command sets crew limit")
	_check(world.execute_game_command(command).reason == "duplicate", "limit replay is deduplicated")
	var rejected := world.execute_game_command(_assign(world, marker, [first_id, second_id]))
	_check(rejected.reason == "marker_capacity" and marker.get_assigned_worker_count() == 0, "oversized group is rejected before first assignment")
	_check(first.assigned_marker() == old_marker and first.current_task == original_task and second.unit_order == original_order,
		"rejected group keeps old flag task and existing movement order")
	_check(world.execute_game_command(_assign(world, marker, [first_id])).accepted == 1 and first.assigned_marker() == marker, "single actor fills available slot")
	_check(not second.command_assign_marker(marker) and second.unit_order == original_order, "direct worker adapter also rejects full flag without abort")
	_check(not world.get_task_manager().assign_marker(third, marker) and third.assigned_marker() == null, "manager adapter enforces same capacity")
	world._pathfinder._ordinary_pending = true
	var deferred := world.make_game_command(Cmd.Kind.MOVE, [second_id], Vector3i(7, 0, 3))
	_check(world.execute_game_command(deferred).reason == "navigation_pending", "capacity fixture contains a pending navigation order")
	var waiting := world.group_orders.serialize()
	_check(world.execute_game_command(_assign(world, marker, [second_id])).reason == "marker_capacity" and world.group_orders.serialize() == waiting,
		"full flag rejection retains existing pending group order")
	world._pathfinder._ordinary_pending = false
	world.group_orders.cancel([second_id])
	world.execute_game_command(_limit(world, marker, 2))
	_check(world.execute_game_command(_assign(world, marker, [first_id, second_id])).accepted == 2 and marker.get_assigned_worker_count() == 2,
		"existing member consumes no extra slot in mixed group")
	world.execute_game_command(_limit(world, marker, 1))
	var task_id: int = first.current_task.get("id", -1)
	_check(marker.get_assigned_worker_count() == 2 and first.assigned_marker() == marker and second.assigned_marker() == marker,
		"lowering cap preserves all existing members")
	_check(world.execute_game_command(_assign(world, marker, [first_id])).accepted == 1 and first.current_task.get("id", -1) == task_id,
		"repeat assignment above lowered cap preserves current work")
	_check(world.execute_game_command(_assign(world, marker, [third_id])).accepted == 0, "new member cannot enter over-limit crew")
	first.command_stop()
	_check(not third.command_assign_marker(marker), "equal-to-limit crew still has no spare slot")
	second.command_stop()
	_check(third.command_assign_marker(marker), "released member makes one real slot available")
	for value: Variant in [true, 1.5, -1, 4097, "2"]:
		var bad := _limit(world, marker, 1)
		bad.payload.limit = value
		_check(not Cmd.valid(bad), "invalid limit rejects %s" % str(value))
	var legacy_command := _limit(world, marker, 1)
	legacy_command.version = 11
	_check(not Cmd.valid(legacy_command), "v11 cannot claim limit opcode")
	var stale := _limit(world, marker, 0)
	stale.target_revision += 1
	_check(world.execute_game_command(stale).accepted == 0 and marker.worker_limit == 1, "stale revision cannot remove cap")
	var foreign := _limit(world, marker, 0)
	marker.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(foreign).accepted == 0 and marker.worker_limit == 1, "foreign marker cannot change capacity")
	marker.faction_id = Faction.Id.PLAYER
	paused = true
	_check(world.execute_game_command(_limit(world, marker, 0)).reason == "unavailable" and marker.worker_limit == 1, "global pause rejects capacity command")
	paused = false
	var snapshot := world.serialize()
	var marker_id: int = world.get_entity_id(marker)
	var invalid := snapshot.duplicate(true)
	invalid.task_markers[0].worker_limit = true
	_check(world.deserialize(invalid) != OK and third.assigned_marker() == marker, "invalid checkpoint cap rejects before teardown")
	_check(world.deserialize(snapshot) == OK, "limited marker checkpoint restores")
	marker = world.resolve_entity(marker_id) as TaskMarker3D
	_check(marker.worker_limit == 1 and marker.get_assigned_worker_count() == 0, "load preserves limit with manual-reassignment rule")
	var legacy := world.serialize()
	for record: Dictionary in legacy.task_markers:
		record.erase("worker_limit")
		record.max_workers = 1
	_check(world.deserialize(legacy) == OK and world.get_task_markers()[0].worker_limit == 0, "legacy missing cap and obsolete max_workers retain unlimited behavior")
	scene.free()
	print("%s: marker worker limit (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
