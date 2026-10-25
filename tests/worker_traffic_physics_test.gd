extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
var checks := 0
var failures := 0
var closest := INF
var first: WorkerAI
var second: WorkerAI
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 15.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		closest = minf(closest, first.global_position.distance_to(second.global_position))
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	first = world.get_workers()[0] as WorkerAI
	first.reset_to(Vector3i(4, 0, 8))
	second = Fixture.extra_worker(world, Vector3i(5, 0, 8), true)
	first.move_speed = 2.5
	second.move_speed = 2.5
	var first_id := world.get_entity_id(first)
	var second_id := world.get_entity_id(second)
	second.command_stop()
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, [first_id], Vector3i(5, 0, 8))).accepted == 1,
		"first native mover keeps occupied goal without entering peer capsule")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, [second_id], Vector3i(4, 0, 8))).accepted == 1,
		"opposing native mover retains swapped original goal")
	_check(await _until(func(): return first._traffic_waiting and second._traffic_waiting, 2.0), "both peers recognize blocked opposite steps")
	_check(Help.worker_reason(first).contains("pracownik"), "traffic wait has a concrete worker-blockage explanation")
	var snapshot := world.serialize()
	_check(not snapshot.has("traffic_claims") and world.deserialize(snapshot) == OK, "waiting swap restores intent without stale traffic reservations")
	first = world.resolve_entity(first_id) as WorkerAI
	second = world.resolve_entity(second_id) as WorkerAI
	first.move_speed = 2.5
	second.move_speed = 2.5
	_check(await _until(func(): return first.current_cell == Vector3i(5, 0, 8) and second.current_cell == Vector3i(4, 0, 8) \
		and not first.is_moving and not second.is_moving), "lower-ID detour resolves swapped goals through native physics after checkpoint")
	_check(closest >= 0.55, "opposing native capsules never overlap during detour")
	second.autonomy_enabled = true
	second.unit_order = Orders.create()
	second.state = WorkerAI.State.IDLE
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, [first_id], Vector3i(4, 0, 8))).accepted == 1,
		"moving past idle autonomous peer begins courtesy scenario")
	_check(await _until(func(): return first.current_cell == Vector3i(4, 0, 8) and not first.is_moving), "idle civilian gives way and restores ordinary autonomy after arrival")
	_check(closest >= 0.55 and second.current_cell != Vector3i(4, 0, 8), "courtesy uses real separate supported position without collision")
	_check(await _until(func(): return not second.is_moving, 3.0), "courtesy segment completes before explicit Stop")
	second.command_stop()
	var fixed: Vector3i = second.current_cell
	world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, [first_id], fixed))
	_check(await _until(func(): return first._traffic_waiting, 3.0), "explicitly stopped peer blocks occupied endpoint")
	await create_timer(0.8).timeout
	_check(second.current_cell == fixed and second.unit_order.kind == Orders.Kind.STOP and first.current_cell != fixed,
		"traffic never overrides user Stop or enters its occupied endpoint")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP, [first_id])).accepted == 1
		and not first._traffic_waiting, "new Stop releases transient traffic wait")
	scene.free()
	print("%s: worker traffic physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
