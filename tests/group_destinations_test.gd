extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Planner = preload("res://scripts/system/group_destinations.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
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
	var third := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	var outside := Fixture.extra_worker(world, Vector3i(10, 0, 10))
	var actors: Array[WorkerAI] = [first, second, third]
	var ids: Array[int] = []
	for worker: WorkerAI in actors: ids.append(world.get_entity_id(worker))
	var target := Vector3i(10, 0, 10)
	var allocator: int = world._entity_registry.next_id
	var planned: Dictionary = Planner.plan(world, actors, target)
	_check(planned.reason == "" and planned.cells.size() == 3, "group planner allocates one destination per live actor")
	var distinct: Dictionary = {}
	for cell: Vector3i in planned.cells.values():
		distinct[cell] = true
		_check(world.get_node("VoxelPathfinder").is_walkable(cell) and cell != outside.current_cell,
			"destination has real navigation support and avoids outside worker")
	_check(distinct.size() == 3 and world._entity_registry.next_id == allocator, "destinations are distinct and read-only planning does not allocate identities")
	actors.reverse()
	_check(Planner.plan(world, actors, target).cells == planned.cells, "actor order does not change stable-ID assignment")
	var command := world.make_game_command(Cmd.Kind.MOVE, ids, target)
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 3, "latest group command applies prepared destinations")
	for worker: WorkerAI in actors:
		_check(worker.unit_order.kind == Order.Kind.MOVE and worker.unit_order.cell == planned.cells[world.get_entity_id(worker)],
			"each actor stores its own full assigned destination")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "distinct group goals restore through actual checkpoint")
	for id: int in ids:
		var worker := world.resolve_entity(id) as WorkerAI
		_check(worker.unit_order.cell == planned.cells[id], "restored actor retains its original assigned slot")
	actors.clear()
	for id: int in ids: actors.append(world.resolve_entity(id) as WorkerAI)
	command = world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(11, 0, 11))
	command.version = 7
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 3, "previous envelope retains exact single target behavior")
	_check(actors.all(func(worker: WorkerAI): return worker.unit_order.cell == Vector3i(11, 0, 11)), "legacy actors all retain former shared-cell semantics")
	command = world.make_game_command(Cmd.Kind.MOVE, ids, target, 0, 0, {"spread": false})
	_check(Cmd.valid(command), "latest envelope permits explicit legacy shared-target option")
	command.version = 7
	_check(not Cmd.valid(command), "old envelope cannot claim a new spread payload")
	var before := actors[0].unit_order.duplicate(true)
	actors[1].state = WorkerAI.State.FALLING
	command = world.make_game_command(Cmd.Kind.MOVE, ids, target)
	_check(world.execute_game_command(command).reason == "state" and actors[0].unit_order == before,
		"one falling member rejects formation before interrupting any other's order")
	actors[1].state = WorkerAI.State.IDLE
	world.get_node("VoxelPathfinder")._ordinary_pending = true
	_check(Planner.plan(world, actors, target).reason == "navigation_pending", "incomplete graph is identified as pending rather than permanently unreachable")
	world.get_node("VoxelPathfinder")._ordinary_pending = false
	for z in range(1, 17):
		for y in [1, 2]: world._register_block(Vector3i(8, y, z), C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	before = actors[0].unit_order.duplicate(true)
	command = world.make_game_command(Cmd.Kind.MOVE, ids, Vector3i(12, 0, 10))
	_check(world.execute_game_command(command).reason == "path" and actors[0].unit_order == before,
		"disconnected target rejects full preflight without aborting existing orders")
	scene.free()
	print("%s: group destinations (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
