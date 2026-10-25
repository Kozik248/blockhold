extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _policy(world: VoxelWorldManager, marker: TaskMarker3D, count: int, priority: int) -> Dictionary:
	return world.make_game_command(Cmd.Kind.SET_MARKER_STAFFING, [], Vector3i.ZERO,
		world.get_entity_id(marker), marker.revision, {"count": count, "priority": priority})
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_task_manager()
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var low := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i.ONE)
	var high := Fixture.marker(world, Vector3i(12, 1, 8), Vector3i.ONE)
	for marker: TaskMarker3D in [low, high]:
		Fixture.set_cell(world, marker.anchor, C.BlockType.STONE)
		marker.set_process(false)
	Fixture.sync(world)
	_check(manager.claim_auto_marker(worker) == null, "legacy default cannot silently take civilian")
	var command := _policy(world, high, 2, 9)
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1, "owned staffing command accepted")
	_check(world.execute_game_command(command).reason == "duplicate", "staffing command replay deduplicated")
	world.execute_game_command(_policy(world, low, 1, -3))
	_check(manager.claim_auto_marker(worker) == high and worker._auto_marker_assignment, "higher priority recruits one real idle civilian")
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	_check(manager.claim_auto_marker(second) == high, "target two is filled without duplicating membership")
	var third := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	_check(manager.claim_auto_marker(third) == low, "full high-priority crew leaves slot for lower priority")
	_check(high.get_assigned_worker_count() == 2 and low.get_assigned_worker_count() == 1, "physical actors belong to exactly one flag")
	worker.command_assign_marker(high)
	_check(not worker._auto_marker_assignment, "manual reissue converts automatic membership without cancelling current work")
	world.execute_game_command(_policy(world, high, 0, 0))
	second._claim_marker_work()
	_check(second.assigned_marker() == null and second.state == WorkerAI.State.IDLE and worker.assigned_marker() == high,
		"disabled auto policy releases safe automatic member and preserves manual member")
	third.command_stop()
	_check(manager.claim_auto_marker(third) == null, "Stop cannot be overridden by auto staffing")
	third.command_return_work()
	third.autonomy_enabled = false
	_check(manager.claim_auto_marker(third) == null, "disabled autonomy cannot be recruited")
	third.autonomy_enabled = true
	third.carried_material = C.BlockType.STONE
	_check(manager.claim_auto_marker(third) == null, "unassigned physical cargo prevents recruitment")
	third.carried_material = C.BlockType.AIR
	world._pathfinder._ordinary_pending = true
	_check(manager.claim_auto_marker(third) == null, "incomplete navigation cannot recruit")
	world._pathfinder._ordinary_pending = false
	low.set_work_enabled(false)
	_check(manager.claim_auto_marker(third) == null, "paused flag cannot recruit")
	low.set_work_enabled(true)
	low.faction_id = Faction.Id.HOSTILE
	_check(manager.claim_auto_marker(third) == null, "foreign flag cannot recruit")
	low.faction_id = Faction.Id.PLAYER
	low.set_worker_limit(1)
	low.set_staffing(3, -3)
	worker.command_assign_marker(low)
	_check(manager.claim_auto_marker(third) == null, "manual crew consumes hard capacity even below larger auto target")
	worker.command_stop()
	low.set_staffing(1, -3)
	third._claim_task()
	_check(third.assigned_marker() == low and not third.current_task.is_empty(), "production idle polling recruits and actually starts mining")
	third.command_stop()
	third.command_return_work()
	third.reset_to(Vector3i(5, 0, 3))
	low.task_type = TaskMarker3D.TaskType.FORESTRY
	low.preserve_stairs = false
	third._claim_task()
	_check(third.assigned_marker() == null and third._auto_marker_cooldowns.has(world.get_entity_id(low)), "empty forestry releases automatic civilian with retry cooldown")
	_check(manager.claim_auto_marker(third) == null, "empty high-priority zone cannot immediately reclaim same idle civilian")
	low.task_type = TaskMarker3D.TaskType.QUARRY
	for key: String in ["count", "priority"]:
		for value: Variant in [true, 1.5, "2", -11 if key == "priority" else -1, 11 if key == "priority" else 4097]:
			var bad := _policy(world, low, 1, 1)
			bad.payload[key] = value
			_check(not Cmd.valid(bad), "strict staffing payload rejects %s=%s" % [key, str(value)])
	var legacy := _policy(world, low, 1, 1)
	legacy.version = 19
	_check(not Cmd.valid(legacy), "old command version cannot claim new opcode")
	var stale := _policy(world, low, 3, 5)
	stale.target_revision += 1
	_check(world.execute_game_command(stale).accepted == 0 and low.auto_workers == 1, "stale edit cannot alter policy")
	paused = true
	_check(world.execute_game_command(_policy(world, low, 3, 5)).reason == "unavailable", "pause rejects staffing edit")
	paused = false
	var snapshot := world.serialize()
	for key: String in ["auto_workers", "staffing_priority"]:
		var invalid := snapshot.duplicate(true)
		invalid.task_markers[0][key] = true
		_check(world.deserialize(invalid) != OK and world.get_task_markers().has(low), "invalid policy rejected before teardown")
	var id: int = world.get_entity_id(low)
	_check(world.deserialize(snapshot) == OK, "staffing checkpoint accepted")
	low = world.resolve_entity(id) as TaskMarker3D
	_check(low.auto_workers == 1 and low.staffing_priority == -3 and low.get_assigned_worker_count() == 0, "load restores policy without stale crew reservations")
	var old := world.serialize()
	for record: Dictionary in old.task_markers:
		record.erase("auto_workers")
		record.erase("staffing_priority")
	_check(world.deserialize(old) == OK and world.get_task_markers()[0].auto_workers == 0, "old checkpoint preserves exclusively manual staffing")
	scene.free()
	_test_global_queue()
	_test_reentrancy()
	print("%s: automatic marker staffing (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _test_global_queue() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_task_manager()
	var worker := world.get_workers()[0] as WorkerAI
	var first := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i.ONE)
	var second := Fixture.marker(world, Vector3i(12, 1, 8), Vector3i.ONE)
	for marker: TaskMarker3D in [first, second]:
		Fixture.set_cell(world, marker.anchor, C.BlockType.STONE)
		marker.set_staffing(1, 10)
		marker.set_process(false)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	var station := Vector3i(10, 1, 12)
	world._register_block(station, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	Fixture.sync(world)
	world.deposit_resource(C.BlockType.WOOD_LOG)
	var craft := manager.add_craft_task(station)
	worker.autonomy_enabled = true
	worker._claim_task()
	_check(worker.current_task.get("id", -1) == craft and worker.assigned_marker() == null,
		"available global craft reserves ingredients before even highest-priority auto flag")
	_check(manager.claim_auto_marker(worker) == null, "active global reservation cannot be interrupted by staffing API")
	worker.reset_to(Vector3i(3, 0, 3))
	_check(manager.claim_auto_marker(worker) == first, "equal priority tie selects stable entity ID rather than dictionary order")
	worker.command_stop()
	worker.role = WorkerAI.Role.KNIGHT
	worker.unit_order = preload("res://scripts/combat/unit_order.gd").create()
	_check(manager.claim_auto_marker(worker) == null, "military class cannot join automatic civilian crew")
	worker.role = WorkerAI.Role.CIVILIAN
	worker.state = WorkerAI.State.FALLING
	_check(manager.claim_auto_marker(worker) == null, "falling physical civilian cannot be recruited")
	worker.state = WorkerAI.State.IDLE
	paused = true
	_check(manager.claim_auto_marker(worker) == null, "direct staffing API cannot recruit while game is paused")
	paused = false
	scene.free()

func _test_reentrancy() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_task_manager()
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i.ONE)
	marker.set_staffing(1, 0)
	var nested: Array = []
	marker.allocation_changed.connect(func(_current: TaskMarker3D): nested.append(manager.claim_auto_marker(worker)), CONNECT_ONE_SHOT)
	_check(manager.claim_auto_marker(worker) == marker and nested == [null] and worker.assigned_marker() == marker,
		"synchronous allocation callback cannot reenter staffing before worker attachment")
	worker.command_stop()
	worker.command_return_work()
	manager._claiming = true
	_check(manager.claim_auto_marker(worker) == null and worker.assigned_marker() == null, "global atomic reservation excludes reentrant automatic staffing")
	manager._claiming = false
	scene.free()
