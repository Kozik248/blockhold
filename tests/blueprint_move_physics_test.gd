extends "res://tests/blueprint_history_physics_test.gd"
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
	var source := Vector3i(8, 1, 8)
	var destination := Vector3i(12, 1, 8)
	_check(world.place_blueprint(source, C.BlockType.FORGE), "native relocation starts a two-input forge")
	var old_id: int = world.get_construction_id(source, true)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.reset_to(Vector3i(3, 0, 7))
	var split := await _until(func(): return worker.current_task.get("delivered", []).size() == 1 and worker.carried_resource_id > 0)
	_check(split, "moving builder owns escrow and physically carried second ingredient")
	if split:
		var targets: Array = [{"cell": source, "construction_id": old_id}]
		world.get_debris_pool().activations_per_frame = 0
		var move := world.make_world_command(Cmd.Kind.MOVE_BLUEPRINTS, destination, {"targets": targets, "rotation": 1})
		_check(world.execute_game_command(move).accepted == 1 and not world.has_blueprint(source) and world.has_blueprint(destination), "move replaces entire active construction plan at new destination")
		_check(await _until(func(): return worker.current_task.is_empty() and worker.carried_resource_id == 0), "old builder drops original cargo safely after task invalidation")
		worker.autonomy_enabled = false
		_check(world.get_debris_pool().pending_count() == 2 and world.get_construction_id(destination, true) != old_id, "relocated plan has new ID and exactly two pending refunds")
		_check(world.execute_game_command(move).accepted == 0 and world.get_debris_pool().pending_count() == 2, "replayed move cannot refund ingredients twice")
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.UNDO_PLANNING)).accepted == 1 and world.has_blueprint(source) and not world.has_blueprint(destination), "undo active relocation restores unpaid source without cloning escrow")
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.REDO_PLANNING)).accepted == 1 and world.has_blueprint(destination) and world.get_debris_pool().pending_count() == 2, "redo preserves the same two delayed resources")
		var saved := world.serialize()
		_check(world.deserialize(saved) == OK and world.has_blueprint(destination) and not world.has_blueprint(source), "checkpoint restores relocated plan with pending material custody")
		var planned_id: int = world.get_construction_id(destination, true)
		worker = world.get_workers()[0] as WorkerAI
		worker.autonomy_enabled = false
		world.get_debris_pool().activations_per_frame = 8
		_check(await _until(func(): return world.get_debris_pool().pending_count() == 0), "restored bounded pool activates returned construction ingredients")
		var actual: Dictionary = {}
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.STONE: actual[body.resource_id] = true
		_check(actual == identities, "checkpoint retains exactly two original ingredients after relocation undo/redo")
		worker.autonomy_enabled = true
		var finished := await _until(func(): return not world.has_blueprint(destination) and world.can_deconstruct(destination))
		_check(finished, "real civilian collects refunded loose stock and completes relocated forge")
		if finished:
			_check(world.get_construction_id(destination) == planned_id and world.get_block_state(destination).rotation == 1, "completed destination retains fresh plan identity and moved orientation")
			var consumed := true
			for id: int in identities: consumed = consumed and world.resolve_resource(id) == null
			_check(consumed and world.get_warehouse().total_count() == 0 and worker.carried_material == C.BlockType.AIR, "moved construction consumes only original two resources once")
	scene.free()
	print("%s: blueprint move native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
