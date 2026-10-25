extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var ids: Array[int] = [world.get_entity_id(first), world.get_entity_id(second)]
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	nav._ordinary_pending = true
	var command := world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(10, 0, 10))
	var result: Dictionary = world.execute_game_command(command)
	_check(result.accepted == 2 and result.reason == "navigation_pending", "incomplete graph accepts persistent waiting intent for whole group")
	_check(first.unit_order.kind == Order.Kind.STOP and second.unit_order.kind == Order.Kind.STOP,
		"waiting group stops prior work without pretending to have a usable partial graph")
	_check(world.group_orders.requests.size() == 1 and world.execute_game_command(command).reason == "duplicate", "retry does not duplicate accepted deferred goal")
	paused = true
	nav._ordinary_pending = false
	world.group_orders.advance(1.0)
	_check(world.group_orders.requests.size() == 1 and first.unit_order.kind == Order.Kind.STOP, "pause prevents deferred execution even when advance is requested directly")
	paused = false
	nav._ordinary_pending = true
	var snapshot := world.serialize()
	_check(snapshot.pending_group_orders.size() == 1, "pending group target has object-free persistent record")
	var bad := snapshot.duplicate(true)
	bad.pending_group_orders[0].actors[0] = 999999
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(first), "unknown deferred actor rejects before teardown")
	bad = snapshot.duplicate(true)
	bad.pending_group_orders.append(bad.pending_group_orders[0].duplicate(true))
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "two deferred goals cannot own the same actor")
	bad = snapshot.duplicate(true)
	bad.pending_group_orders[0].kind = Cmd.Kind.BLUEPRINT
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "deferred group DTO cannot smuggle arbitrary world command")
	bad = snapshot.duplicate(true)
	bad.pending_group_orders[0].spread = 1
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "deferred spread uses strict boolean rather than integer")
	bad = snapshot.duplicate(true)
	bad.pending_group_orders[0].kind = Cmd.Kind.DEFEND
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "deferred military goal cannot command civilian actors")
	bad = snapshot.duplicate(true)
	bad.workers[0].faction_id = Faction.Id.HOSTILE
	_check(world.deserialize(bad) == ERR_FILE_CORRUPT, "foreign actor cannot retain player deferred order")
	nav._ordinary_pending = false
	_check(world.deserialize(snapshot) == OK and world.group_orders.requests.size() == 1, "pending formation survives actual checkpoint")
	world.group_orders.advance(1.0)
	first = world.resolve_entity(ids[0]) as WorkerAI
	second = world.resolve_entity(ids[1]) as WorkerAI
	_check(world.group_orders.requests.is_empty() and first.unit_order.kind == Order.Kind.MOVE
		and second.unit_order.kind == Order.Kind.MOVE and first.unit_order.cell != second.unit_order.cell,
		"coherent restored graph resumes group into distinct full destinations")
	nav._ordinary_pending = true
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(11, 0, 11))).accepted == 2, "second pending target accepted")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP, [ids[0]])).accepted == 1
		and world.group_orders.requests[0].actors == [ids[1]], "STOP removes only its selected actor from pending formation")
	nav._ordinary_pending = false
	world.group_orders.advance(1.0)
	_check(first.unit_order.kind == Order.Kind.STOP and second.unit_order.cell == Vector3i(11, 0, 11), "remaining member resumes without overriding stopped actor")
	nav._ordinary_pending = true
	world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(9, 0, 9)))
	world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(12, 0, 12)))
	_check(world.group_orders.requests.size() == 1 and world.group_orders.requests[0].cell == Vector3i(12, 0, 12),
		"new waiting command supersedes prior target instead of accumulating conflicting requests")
	world.execute_game_command(world.make_game_command(Cmd.Kind.STOP, ids))
	var single := world.make_game_command(Cmd.Kind.MOVE, [ids[0]], Vector3i(7, 0, 7))
	_check(world.execute_game_command(single).accepted == 1 and not world.group_orders.requests[0].spread,
		"single actor waits for graph while retaining exact target semantics")
	var single_snapshot := world.serialize()
	_check(world.deserialize(single_snapshot) == OK and world.group_orders.requests.size() == 1,
		"single waiting target survives actual checkpoint")
	world.group_orders.advance(1.0)
	first = world.resolve_entity(ids[0]) as WorkerAI
	_check(first.unit_order.cell == Vector3i(7, 0, 7) and world.group_orders.requests.is_empty(), "single resumes at exact saved clicked cell")
	nav._ordinary_pending = false
	var legacy := snapshot.duplicate(true)
	legacy.erase("pending_group_orders")
	_check(world.deserialize(legacy) == OK and world.group_orders.requests.is_empty(), "older snapshot invents no deferred group requests")
	scene.free()
	print("%s: group navigation wait (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
