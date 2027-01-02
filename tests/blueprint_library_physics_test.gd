extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Library = preload("res://scripts/system/blueprint_library.gd")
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
	var last_tick := Engine.get_physics_frames() + 60 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 5), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(Vector3i(4, 0, 5), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.reset_to(Vector3i(3, 0, 7))
	var entries: Array = [{"cell": Vector3i(0, 1, 0), "block": int(C.BlockType.STONE), "rotation": 0},
		{"cell": Vector3i.ZERO, "block": int(C.BlockType.LARGE_BLOCK), "rotation": 0},
		{"cell": Vector3i(3, 0, 0), "block": int(C.BlockType.STOCKPILE), "rotation": 2}]
	var cost := Library.cost(entries)
	var original_ids: Dictionary = {}
	for material: int in cost:
		for index in range(cost[material]):
			var body := world.deposit_resource(material as C.BlockType)
			_check(body != null, "fixture deposits exact recipe stock")
			if body != null: original_ids[world.get_resource_id(body)] = true
	var origin := Vector3i(7, 1, 7)
	_check(world.place_blueprint_design(origin, entries) == 3, "native mixed design plans lower brick, upper stone and wood palette")
	_check(not world.is_build_ready(origin + Vector3i.UP), "upper prefab waits for actual lower construction despite full-group planning")
	var planned_ids: Dictionary = {}
	for anchor: Vector3i in world.blueprint_states: planned_ids[anchor] = world.blueprint_states[anchor].construction_id
	var finished := await _until(func(): return world.blueprint_states.is_empty())
	_check(finished, "real Jolt civilian fetches stock and completes mixed two-level design")
	if finished:
		for anchor: Vector3i in planned_ids:
			_check(world.get_construction_id(anchor) == planned_ids[anchor] and world.can_deconstruct(anchor), "construction preserves each fresh plan ID into completed prefab")
		for id: int in original_ids:
			_check(world.resolve_resource(id) == null, "each required input leaves physical stock exactly once")
		_check(world.get_warehouse().total_count() == 0 and worker.carried_material == C.BlockType.AIR, "completed group has no unpaid stock or leftover cargo")
		var copy := Library.capture(world, [origin, origin + Vector3i.UP, origin + Vector3i(3, 0, 0)])
		_check(copy.size() == 3 and world.place_blueprint_design(Vector3i(7, 1, 12), Library.rotated(copy, 1)) == 3, "completed layout can be captured and pasted in another direction")
		await create_timer(2.0).timeout
		_check(world.blueprint_states.size() == 3, "copying paid construction creates unpaid plans without cloning materials")
		var saved := world.serialize()
		_check(world.deserialize(saved) == OK and world.blueprint_states.size() == 3 and world.get_warehouse().total_count() == 0, "checkpoint preserves second group's unmet cost without duplication")
	scene.free()
	print("%s: blueprint library native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
