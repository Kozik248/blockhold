extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const A := Vector3i(5, 0, 3)
const B := Vector3i(12, 0, 3)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 40.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _rule(world: VoxelWorldManager, cell: Vector3i, key: String) -> int:
	return int(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER, cell,
		{"material_key": key, "max_count": 1})).accepted)
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var inventory := world.get_warehouse()
	world._register_block(A, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(B, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(_rule(world, A, "wood_plank") == 1 and _rule(world, B, "wood_plank") == 1, "both real palettes exclude ore initially")
	var body := world.spawn_debris(C.BlockType.ORE, Vector3(3.5, 1.3, 3.5)) as DebrisBlock
	body.freeze = true
	body.sleeping = true
	var id := world.get_resource_id(body)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	world.get_node("TaskManager").add_haul_task(body)
	await create_timer(0.8).timeout
	_check(worker.carried_material == C.BlockType.AIR and world.resolve_resource(id) == body,
		"native courier leaves original ore untouched when every destination rejects it")
	_check(_rule(world, A, "ore") == 1, "compatible filter reopens the first destination")
	var hauling: bool = await _until(func(): return worker.state == WorkerAI.State.HAULING and worker.carried_material == C.BlockType.ORE, 12.0)
	_check(hauling, "native courier retries and picks up preserved ore")
	if not hauling:
		_finish(scene); return
	_check(worker.carried_resource_id == id and worker._warehouse == A, "first destination is nearer palette and cargo keeps original ID")
	_check(_rule(world, B, "ore") == 1 and _rule(world, A, "wood_plank") == 1, "destination filter changes and alternate opens while ore is actually carried")
	var delivered: bool = await _until(func():
		var resource := world.resolve_resource(id)
		return is_instance_valid(resource) and resource.get("stored") == true)
	_check(delivered, "courier retargets to allowed palette and physically completes delivery")
	var resource := world.resolve_resource(id)
	_check(is_instance_valid(resource) and resource in inventory.get_stack(B).items and inventory.get_stack(A).current_count == 0,
		"changed palette receives no forbidden ore; original item arrives at alternate destination")
	_check(inventory.material_count(C.BlockType.ORE) == 1 and worker.carried_material == C.BlockType.AIR,
		"filter retargeting conserves exactly one item and clears cargo")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "post-delivery filter/cargo snapshot restores")
	inventory = world.get_warehouse()
	_check(inventory.stockpile_filters[A].material_key == "wood_plank" and inventory.stockpile_filters[B].material_key == "ore"
		and inventory.material_count(C.BlockType.ORE) == 1, "filters and delivered quantity persist together")
	_finish(scene)
func _finish(scene: Node3D) -> void:
	scene.free()
	print("%s: stockpile filter physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
