extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _command(world: VoxelWorldManager, kind: Cmd.Kind, payload: Dictionary = {}) -> int:
	return int(world.execute_game_command(world.make_world_command(kind, Vector3i.ZERO, payload)).accepted)
func _run() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var a := Vector3i(5, 1, 5)
	_check(world.place_bulk_blueprints([a, a + Vector3i.RIGHT], C.BlockType.STONE) == 2, "one line creates one undo step")
	var first: int = world.get_construction_id(a, true)
	_check(world.planning_history.undo_steps.size() == 1, "line retains one batch with exact construction IDs")
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 2 and world.blueprint_states.is_empty(), "undo removes whole unbuilt line")
	_check(_command(world, Cmd.Kind.REDO_PLANNING) == 2 and world.blueprint_states.size() == 2, "redo restores supported line")
	_check(world.get_construction_id(a, true) != first, "redo allocates fresh identities instead of recycling removed construction")
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 2, "second undo validates the new IDs")
	world.place_blueprint(Vector3i(9, 1, 5))
	_check(_command(world, Cmd.Kind.REDO_PLANNING) == 0 and world.blueprint_states.size() == 1, "new planning clears old redo branch")
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 1 and world.blueprint_states.is_empty(), "new branch remains independently undoable")
	world.place_blueprint(a)
	world.place_blueprint(a + Vector3i.UP)
	var targets: Array = [{"cell": a, "construction_id": world.get_construction_id(a, true)}]
	_check(_command(world, Cmd.Kind.CANCEL_BLUEPRINTS, {"targets": targets}) == 0 and world.blueprint_states.size() == 2, "canceling support alone rejects before pruning unselected upper plan")
	targets.append({"cell": a + Vector3i.UP, "construction_id": world.get_construction_id(a + Vector3i.UP, true)})
	var cancel := world.make_world_command(Cmd.Kind.CANCEL_BLUEPRINTS, Vector3i.ZERO, {"targets": targets})
	_check(world.execute_game_command(cancel).accepted == 2 and world.blueprint_states.is_empty(), "cancel whole selected support group atomically")
	_check(world.execute_game_command(cancel).accepted == 0, "replayed cancel cannot refund or remove twice")
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 2 and world.blueprint_states.size() == 2, "undo cancel restores lower and upper plans")
	_check(_command(world, Cmd.Kind.REDO_PLANNING) == 2 and world.blueprint_states.is_empty(), "redo cancellation validates restored identities")
	world.planning_history.clear()
	world.place_blueprint(a)
	var stale: Array = [{"cell": a, "construction_id": world.get_construction_id(a, true)}]
	world._erase_blueprint(a)
	world.place_blueprint(a)
	var replacement: int = world.get_construction_id(a, true)
	_check(_command(world, Cmd.Kind.CANCEL_BLUEPRINTS, {"targets": stale}) == 0 and world.get_construction_id(a, true) == replacement, "stale selection cannot cancel replacement plan in same cell")
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 1, "new replacement can be undone")
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 0, "older stale history cannot remove vanished plan")
	world.planning_history.clear()
	world.place_blueprint(a)
	world._erase_blueprint(a)
	world._register_block(a, C.BlockType.STONE, 0, C.BlockType.STONE)
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 0 and world.get_voxel_material(a) == C.BlockType.STONE, "completed construction cannot be undone as planning")
	world.planning_history.clear()
	world.place_blueprint(Vector3i(7, 1, 10))
	_check(_command(world, Cmd.Kind.UNDO_PLANNING) == 1, "prepare redo collision")
	Fixture.set_cell(world, Vector3i(7, 1, 10), C.BlockType.STONE)
	_check(_command(world, Cmd.Kind.REDO_PLANNING) == 0 and world.blueprint_states.is_empty() and world.planning_history.redo_steps.size() == 1, "redo collision preserves redo step without partial placement")
	Fixture.set_cell(world, Vector3i(7, 1, 10), C.BlockType.AIR)
	_check(_command(world, Cmd.Kind.REDO_PLANNING) == 1, "redo retries successfully when obstruction disappears")
	var cmd := world.make_world_command(Cmd.Kind.UNDO_PLANNING)
	cmd.version = 17
	_check(not Cmd.valid(cmd), "old command version rejects planning history operations")
	var bad := world.make_world_command(Cmd.Kind.CANCEL_BLUEPRINTS, Vector3i.ZERO, {"targets": [{"cell": a, "construction_id": 0}]})
	_check(not Cmd.valid(bad), "cancel rejects missing construction identity")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.planning_history.undo_steps.is_empty() and world.planning_history.redo_steps.is_empty(), "world checkpoint starts fresh history without replaying old session handles")
	var baseline: int = world.blueprint_states.size()
	for index in range(33):
		var cell := Vector3i(1 + index % 11, 1, 11 + index / 11)
		world.place_blueprint(cell)
	_check(world.planning_history.undo_steps.size() == 32, "history retains bounded newest 32 planning operations")
	for index in range(32): _command(world, Cmd.Kind.UNDO_PLANNING)
	_check(world.blueprint_states.size() == baseline + 1 and world.has_blueprint(Vector3i(1, 1, 11)), "history cap forgets oldest receipt without deleting its world plan")
	print("%s: blueprint history (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
