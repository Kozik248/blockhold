extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 35.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3), true)
	first.move_speed = 2.5
	second.move_speed = 2.5
	var ids: Array[int] = [world.get_entity_id(first), world.get_entity_id(second)]
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	nav.synchronous_update_limit = 1
	nav.navigation_operations_per_frame = 4
	var changed: Array[Vector3i] = []
	for z in range(3, 13):
		var cell := Vector3i(15, 1, z)
		world._register_block(cell, C.BlockType.STONE, 0, C.BlockType.STONE)
		changed.append(cell)
	world._rebuild_static()
	world.flush_chunk_updates()
	nav.update_cells(world.voxels, changed)
	_check(nav._ordinary_pending, "real edited cells trigger time-sliced navigation update")
	var target := Vector3i(11, 0, 10)
	var result: Dictionary = world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, target))
	_check(result.accepted == 2 and result.reason == "navigation_pending", "group goal accepted during genuine incomplete graph")
	_check(Help.worker_reason(first).contains("graf nawigacji"), "selected worker explains automatic navigation wait instead of Stop")
	var snapshot := world.serialize()
	_check(snapshot.pending_group_orders.size() == 1 and world.deserialize(snapshot) == OK,
		"waiting goal survives checkpoint taken during actual graph transaction")
	first = world.resolve_entity(ids[0]) as WorkerAI
	second = world.resolve_entity(ids[1]) as WorkerAI
	first.move_speed = 2.5
	second.move_speed = 2.5
	_check(await _until(func(): return world.group_orders.requests.is_empty() and (first.is_moving or second.is_moving), 5.0),
		"restored coherent graph automatically starts native group without another command")
	var a: Vector3i = first.unit_order.cell
	var b: Vector3i = second.unit_order.cell
	_check(a != b and (a == target or b == target), "deferred group receives separate slots around original target")
	_check(await _until(func(): return first.current_cell == a and second.current_cell == b and not first.is_moving and not second.is_moving),
		"both native workers complete automatically resumed movement")
	_check(first.global_position.distance_to(second.global_position) >= 0.9, "resumed capsules end at separate physical positions")
	# A second real transaction is resumed live, without using the restore rebuild.
	changed = [Vector3i(15, 1, 3), Vector3i(15, 1, 4)]
	for cell: Vector3i in changed: world._register_block(cell + Vector3i.UP, C.BlockType.STONE, 0, C.BlockType.STONE)
	world._rebuild_static()
	world.flush_chunk_updates()
	var upper: Array[Vector3i] = []
	for cell: Vector3i in changed: upper.append(cell + Vector3i.UP)
	nav.update_cells(world.voxels, upper)
	_check(nav._ordinary_pending and world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(7, 0, 10))).accepted == 2,
		"new genuine transaction retains second group goal")
	_check(await _until(func(): return not nav._ordinary_pending and world.group_orders.requests.is_empty(), 10.0),
		"live budgeted graph completion drains waiting goal automatically")
	a = first.unit_order.cell
	b = second.unit_order.cell
	_check(await _until(func(): return first.current_cell == a and second.current_cell == b \
		and not first.is_moving and not second.is_moving), "native group reaches newly assigned slots after live graph transaction")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(4, 0, 5))).accepted == 2,
		"new group begins real movement before mid-route graph update")
	a = first.unit_order.cell
	b = second.unit_order.cell
	_check(await _until(func(): return first.is_moving and not first._at_anchor, 2.0), "worker enters an actual partial physical step")
	var position := first.global_position
	var edited := Vector3i(15, 2, 5)
	world._register_block(edited, C.BlockType.STONE, 0, C.BlockType.STONE)
	world._rebuild_static()
	world.flush_chunk_updates()
	nav.update_cells(world.voxels, [edited, Vector3i(15, 2, 4)])
	_check(nav._ordinary_pending and first.unit_order.kind == Order.Kind.MOVE and first.unit_order.cell == a
		and second.unit_order.cell == b, "mid-march partial graph preserves both already assigned individual goals")
	_check(first.global_position.distance_to(position) < 0.05 and Help.worker_reason(first).contains("graf nawigacji"),
		"pending graph cancels motion without teleportation or permanent no-route diagnosis")
	_check(await _until(func(): return first.current_cell == a and second.current_cell == b and not first.is_moving and not second.is_moving),
		"already moving group resumes automatically after coherent graph returns")
	scene.free()
	print("%s: group navigation wait physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
