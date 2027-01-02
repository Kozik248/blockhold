extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _wait_work(worker: WorkerAI) -> bool:
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while worker.state != WorkerAI.State.WORKING and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return worker.state == WorkerAI.State.WORKING

func _run() -> void:
	await _chop()
	await _summon()
	print("%s: durable chop/summon (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _chop() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var cell := Vector3i(5, 0, 3)
	var tree := world.spawn_tree(cell)
	_check(tree != null and world.request_chop(tree), "manual chop targets a physical tree")
	var pending := world.serialize()
	var target_id: int = pending.task_intents[0].target_id
	_check(world.deserialize(pending) == OK, "pending chop checkpoint restores")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var working: bool = await _wait_work(worker)
	_check(working, "restored drwal reaches the original tree through Jolt")
	if not working:
		scene.free()
		return
	await create_timer(0.2).timeout
	var partial := world.serialize()
	_check(partial.task_intents.size() == 1 and partial.task_intents[0].target_id == target_id
		and partial.task_intents[0].work_seconds > 0.0, "partial chopping has durable target and progress")
	_check(world.deserialize(partial) == OK, "partial chopping checkpoint restores")
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var last_tick := Engine.get_physics_frames() + 15 * Engine.physics_ticks_per_second
	while world.tree_at(cell) != null and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	var final := world.serialize()
	_check(world.resolve_entity(target_id) == null and final.task_intents.is_empty(), "restored chopping retires its original intention")
	_check(final.debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.WOOD_LOG).size() == 3,
		"partial chop produces exactly the original three logs")
	scene.free()

func _summon() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var pallet := Vector3i(5, 0, 3)
	world._register_block(pallet, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ore := world.deposit_resource(C.BlockType.ORE, pallet)
	_check(ore != null and world.request_summon(), "one stored ore supports one deliberate paid ritual")
	if ore == null:
		scene.free()
		return
	var resource_id := world.get_resource_id(ore)
	var old_command := world.make_world_command(Cmd.Kind.SUMMON)
	var pending := world.serialize()
	_check(world.deserialize(pending) == OK, "pending ritual checkpoint restores")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var working: bool = await _wait_work(worker)
	_check(working, "restored ritual retrieves its paid ingredient and reaches the crystal")
	if not working:
		scene.free()
		return
	await create_timer(0.5).timeout
	var partial := world.serialize()
	_check(partial.task_intents.size() == 1 and partial.task_intents[0].work_seconds > 0.0
		and partial.task_intents[0].quantity == 1, "partial ritual keeps one remaining paid birth")
	_check(world.deserialize(partial) == OK, "working ritual checkpoint restores")
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while world.get_workers().size() == 1 and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	_check(world.get_workers().size() == 2 and world.serialize().task_intents.is_empty(), "restored partial ritual creates exactly one additional civilian")
	_check(world.resolve_resource(resource_id) == null, "the exact paid ore is consumed once")
	_check(world.execute_game_command(old_command).reason == "epoch" and world.get_workers().size() == 2,
		"late command from before load cannot duplicate the birth")
	scene.free()
