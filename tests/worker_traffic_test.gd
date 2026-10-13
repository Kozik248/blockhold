extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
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
	var traffic = world.worker_traffic
	var allocator: int = world._entity_registry.next_id
	_check(traffic.blocker(first, second.current_cell) == second, "standing peer owns its current logical cell")
	_check(traffic.blocker(first, first.current_cell) == null, "actor does not block its own cell")
	second.command_stop()
	_check(not traffic.request_step(first, second.current_cell) and second.unit_order.kind == second.Orders.Kind.STOP,
		"explicit Stop cannot be overridden to give way")
	second.unit_order = second.Orders.create()
	second.state = WorkerAI.State.IDLE
	_check(not traffic.request_step(first, second.current_cell) and second.is_moving,
		"idle autonomous civilian receives a supported courtesy step instead of overlapping")
	_check(traffic.blocker(first, second._segment_to) == second, "begun segment reserves both source and destination")
	_check(world._entity_registry.next_id == allocator, "traffic lookup and courtesy do not allocate identities")
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var start := Vector3i(3, 0, 8)
	var goal := Vector3i(7, 0, 8)
	var obstacle := Vector3i(4, 0, 8)
	var before := nav.astar.get_point_connections(nav.Integrity.index_of(start)).duplicate()
	before.sort()
	var route: Array[Vector3i] = nav.find_path_avoiding_cells(start, goal, [obstacle], obstacle)
	_check(not route.is_empty() and obstacle not in route and route.back() == goal, "detour avoids occupied cell and still reaches original goal")
	var after := nav.astar.get_point_connections(nav.Integrity.index_of(start)).duplicate()
	after.sort()
	_check(before == after and not nav.astar.is_point_disabled(nav.Integrity.index_of(obstacle)), "temporary search restores all navigation nodes and edges")
	var neighbor := Vector3i(4, 0, 8)
	route = nav.find_path_avoiding_cells(start, neighbor, [], neighbor)
	_check(route.size() > 2 and route.back() == neighbor, "swapping movers can detour around temporarily blocked first edge to same final goal")
	_check(nav.astar.are_points_connected(nav.Integrity.index_of(start), nav.Integrity.index_of(neighbor)), "first edge restored after swap detour")
	scene.free()
	print("%s: worker traffic (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
