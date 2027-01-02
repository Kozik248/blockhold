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
	world._register_block(Vector3i(3, 0, 5), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var identities: Dictionary = {}
	for index in range(2):
		var stock := world.deposit_resource(C.BlockType.STONE)
		identities[world.get_resource_id(stock)] = true
	var target := Vector3i(9, 1, 8)
	_check(world.place_blueprint(target, C.BlockType.FORGE), "two-input construction plans exact forge recipe")
	var old_id: int = world.get_construction_id(target, true)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.reset_to(Vector3i(3, 0, 7))
	var split := await _until(func(): return worker.current_task.get("delivered", []).size() == 1 and worker.carried_resource_id > 0)
	_check(split, "native builder has one ingredient in escrow and second physically carried")
	if split:
		var escrow_id: int = worker.current_task.delivered_resource_ids[0]
		var carried_id: int = worker.carried_resource_id
		_check(escrow_id != carried_id and identities.has(escrow_id) and identities.has(carried_id), "escrow and cargo retain the two original stock identities")
		world.get_debris_pool().activations_per_frame = 0
		var cancel := world.make_world_command(Cmd.Kind.CANCEL_BLUEPRINTS, Vector3i.ZERO,
			{"targets": [{"cell": target, "construction_id": old_id}]})
		_check(world.execute_game_command(cancel).accepted == 1 and not world.has_blueprint(target), "cancel removes plan while builder is carrying reserved second ingredient")
		_check(await _until(func(): return worker.current_task.is_empty() and worker.carried_resource_id == 0), "ordinary invalid-task cleanup returns carried input after cancellation")
		_check(world.get_debris_pool().pending_count() == 2 and worker.carried_material == C.BlockType.AIR, "both escrow and cargo refund exactly once into bounded pool queue")
		_check(world.execute_game_command(cancel).accepted == 0 and world.get_debris_pool().pending_count() == 2, "replayed cancel cannot duplicate pending refunds")
		worker.autonomy_enabled = false
		var saved := world.serialize()
		_check(world.deserialize(saved) == OK and not world.has_blueprint(target), "checkpoint restores canceled plan and delayed refund custody")
		worker = world.get_workers()[0] as WorkerAI
		worker.autonomy_enabled = false
		world.get_debris_pool().activations_per_frame = 8
		_check(await _until(func(): return world.get_debris_pool().pending_count() == 0), "restored pool activates both pending refunds")
		var actual: Dictionary = {}
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.STONE: actual[body.resource_id] = true
		_check(actual == identities and actual.size() == 2, "post-load world owns exactly the original two material IDs")
		_check(world.planning_history.undo_steps.is_empty(), "load clears session undo receipts instead of resurrecting canceled construction")
		_check(world.place_blueprint(target, C.BlockType.FORGE) and world.get_construction_id(target, true) != old_id, "same location may receive fresh plan after full refund")
		var undo := world.make_world_command(Cmd.Kind.UNDO_PLANNING)
		var undone: int = world.execute_game_command(undo).accepted
		actual.clear()
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.STONE: actual[body.resource_id] = true
		_check(undone == 1 and actual == identities, "undo unstarted replacement preserves already refunded material set")
	scene.free()
	print("%s: blueprint history native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
