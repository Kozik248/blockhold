extends "res://tests/blueprint_library_physics_test.gd"
## Build access must emerge from paid construction, including after a checkpoint.
var highest_feet := 0.0
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for x in [2, 4, 6, 8, 10, 12]:
		world._register_block(Vector3i(x, 0, 3), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var entries: Array = []
	for x in [7, 8]:
		for y in range(1, 4 if x == 7 else 6):
			entries.append({"cell": Vector3i(x, y, 6), "block": int(C.BlockType.STONE), "rotation": 0})
	for step in range(3):
		var z := 9 - step
		for y in range(1, step + 1):
			entries.append({"cell": Vector3i(7, y, z), "block": int(C.BlockType.STONE), "rotation": 0})
		entries.append({"cell": Vector3i(7, step + 1, z), "block": int(C.BlockType.STAIRS), "rotation": 0})
	var cost := Library.cost(entries)
	var original_ids: Array[int] = []
	for material: int in cost:
		for index in range(int(cost[material])):
			var stock := world.deposit_resource(material as C.BlockType)
			_check(stock != null, "fixture supplies exact physical construction cost")
			if stock != null: original_ids.append(world.get_resource_id(stock))
	_check(world.place_blueprint_design(Vector3i.ZERO, entries) == entries.size(), "complete staircase and five-level tower plan atomically")
	var planned: Dictionary = {}
	for anchor: Vector3i in world.blueprint_states:
		planned[anchor] = world.get_construction_id(anchor, true)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	var watch_height := func():
		if is_instance_valid(world):
			for actor: WorkerAI in world.get_workers():
				highest_feet = maxf(highest_feet, world.to_local(actor.global_position).y)
	physics_frame.connect(watch_height)
	_check(await _until(func(): return world.blueprint_states.size() <= entries.size() - 4), "builder completes first paid foundation stage")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK, "unfinished high-level construction survives checkpoint")
	worker = world.get_workers()[0] as WorkerAI
	var built := await _until(func(): return world.blueprint_states.is_empty())
	_check(built, "builder creates its own stair access and finishes fifth level after Load")
	if not built:
		print("UNFINISHED: ", world.blueprint_states.keys(), " worker=", worker.current_cell, " state=", worker.state, " task=", worker.current_task)
	else:
		_check(highest_feet >= 3.9, "real capsule climbs to upper landing to build fifth level")
		for anchor: Vector3i in planned:
			_check(world.get_construction_id(anchor) == planned[anchor], "each completed construction retains its planned identity")
		for id: int in original_ids:
			_check(world.resolve_resource(id) == null, "each original payment is consumed exactly once across Load")
		_check(world.get_warehouse().total_count() == 0 and worker.carried_material == C.BlockType.AIR, "exact payment leaves no stock or carried residue")
		var home := Vector3i(3, 0, 7)
		var result := world.execute_game_command(world.make_game_command(GameCommand.Kind.MOVE, [world.get_entity_id(worker)], home))
		_check(result.accepted == 1 and await _until(func(): return worker.current_cell == home and not worker.is_moving), "builder physically descends to ground after high construction")
		if DisplayServer.get_name() != "headless":
			await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/multistorey-built.png") == OK, "GPU captures paid staircase and completed tower")
	physics_frame.disconnect(watch_height)
	scene.free()
	print("%s: multistorey construction native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
