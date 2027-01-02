extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(3, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var stone := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(8.5, 2, 8.5))) as DebrisBlock
	var ore := world.spawn_debris(C.BlockType.ORE, world.to_global(Vector3(9.5, 2, 9.5))) as DebrisBlock
	var stone_id: int = stone.resource_id
	var ore_id: int = ore.resource_id
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.CLEANUP_AREA, Vector3i(7, 0, 7), {"end": Vector3i(11, 0, 11)}))
	var marker := world.resolve_entity(result.entity_id) as TaskMarker3D
	marker.set_material_filter(1)
	marker.set_work_enabled(false)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	await create_timer(1.5).timeout
	_check(worker.current_task.is_empty() and world.get_warehouse().total_count() == 0, "paused cleanup waits while real resources settle")
	marker.set_work_enabled(true)
	_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 1), "collector physically transports selected stone")
	_check(world.get_warehouse().material_count(C.BlockType.ORE) == 0 and ore.is_available(), "excluded ore remains real loose resource")
	marker.set_material_filter(2)
	_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.ORE) == 1), "changing resource filter wakes collector for ore")
	var ids: Dictionary = {}
	for body: Node3D in world.get_warehouse()._stock: ids[body.resource_id] = true
	_check(ids.has(stone_id) and ids.has(ore_id) and ids.size() == 2, "physical collection preserves both logical resource identities")
	marker.set_material_filter(1)
	var stone_plate := Vector3i(-1, -1, -1)
	for plate: Vector3i in world.get_warehouse().stacks:
		if world.get_warehouse().stacks[plate].stored_type == DebrisBlock.ResourceType.STONE_CHUNK: stone_plate = plate
	for index in range(3):
		_check(world.deposit_resource(C.BlockType.STONE, stone_plate) != null, "fixture fills actual stone stack")
	var extra := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(10.5, 2, 8.5))) as DebrisBlock
	_check(await _until(func(): return extra.is_available()), "additional real stone settles in persistent zone")
	await create_timer(1.5).timeout
	_check(worker.assigned_marker() == marker and worker.current_task.is_empty() and extra.is_available(), "full compatible stockpile makes collector wait without stealing or dropping cargo")
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 5), "new storage capacity resumes actual collection without another assignment")
	_check(marker.get_assigned_worker_count() == 1 and not marker.check_completion(), "exhausted physical cleanup remains a persistent assigned zone")
	marker.set_material_filter(2)
	var next_ore := world.spawn_debris(C.BlockType.ORE, world.to_global(Vector3(9.5, 2, 8.5))) as DebrisBlock
	var next_ore_id: int = next_ore.resource_id
	var carrying := await _until(func(): return worker.carried_material == C.BlockType.ORE)
	_check(carrying, "new ore is physically picked up before pause")
	if carrying:
		marker.set_work_enabled(false)
		marker.set_material_filter(1)
		_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.ORE) == 2), "pause and filter change still finish already-carried ore delivery")
		var delivered := false
		for body: Node3D in world.get_warehouse()._stock:
			if body.resource_id == next_ore_id: delivered = true
		_check(delivered and worker.assigned_marker() == marker, "paused delivery retains resource identity and collector assignment")
	scene.free()
	print("%s: cleanup zones native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
