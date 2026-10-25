extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Library = preload("res://scripts/system/blueprint_library.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _targets(world: VoxelWorldManager) -> Array:
	var result: Array = []
	for anchor: Vector3i in world.blueprint_states: result.append({"cell": anchor, "construction_id": world.get_construction_id(anchor, true)})
	return result
func _run() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var source := Vector3i(5, 1, 7)
	var entries: Array = [{"cell": Vector3i.ZERO, "block": int(C.BlockType.LARGE_BLOCK), "rotation": 0},
		{"cell": Vector3i(0, 1, 0), "block": int(C.BlockType.STONE), "rotation": 0},
		{"cell": Vector3i(3, 0, 0), "block": int(C.BlockType.STOCKPILE), "rotation": 1}]
	_check(world.place_blueprint_design(source, entries) == 3, "mixed move fixture contains multi-cell base, upper block and station")
	var targets := _targets(world)
	var snapshot := world.serialize()
	var next_id: int = world._entity_registry.next_id
	_check(world.preview_move_blueprints(source + Vector3i.RIGHT, targets, 0), "translation can overlap its own old footprint")
	_check(world.serialize() == snapshot and world._entity_registry.next_id == next_id, "move preview preserves source, tasks, material custody and IDs")
	_check(world.move_blueprint_targets(source, targets, 0) == 0 and world.get_construction_id(source, true) == targets[0].construction_id, "same-location zero-turn move preserves progress and identity")
	var command := world.make_world_command(Cmd.Kind.MOVE_BLUEPRINTS, source + Vector3i.RIGHT, {"targets": targets, "rotation": 0})
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 3, "v19 moves whole overlapping group atomically")
	_check(not world.has_blueprint(source) and world.has_blueprint(source + Vector3i.RIGHT) and world.blueprint_states.size() == 3, "overlap leaves only translated plans without extra source ghosts")
	_check(world.execute_game_command(command).accepted == 0, "move replay cannot shift or refund twice")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.UNDO_PLANNING)).accepted == 3 and world.has_blueprint(source), "undo move restores original group and supports")
	_check(world.get_construction_id(source, true) != targets[0].construction_id, "undo relocation uses fresh construction IDs")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.REDO_PLANNING)).accepted == 3 and world.has_blueprint(source + Vector3i.RIGHT), "redo relocation uses current restored group IDs")
	targets = _targets(world)
	var destination := Vector3i(7, 1, 11)
	_check(world.move_blueprint_targets(destination, targets, 1) == 3, "quarter-turn relocation moves all prefab orientations")
	var expected := Library.rotated(entries, 1)
	for entry: Dictionary in expected:
		var state := world.get_blueprint_state(destination + entry.cell)
		_check(state.get("id") == entry.block and state.get("rotation") == entry.rotation, "rotated group matches exact prefab anchor and direction")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.UNDO_PLANNING)).accepted == 3 and world.has_blueprint(source + Vector3i.RIGHT), "undo quarter turn restores complete prior geometry")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.REDO_PLANNING)).accepted == 3 and world.has_blueprint(destination), "redo quarter turn restores target geometry")
	targets = _targets(world)
	snapshot = world.serialize()
	Fixture.set_cell(world, Vector3i(4, 1, 4), C.BlockType.STONE)
	_check(world.move_blueprint_targets(Vector3i(4, 1, 4), targets, 0) == 0 and world.blueprint_states.size() == 3, "destination collision leaves all original plans")
	_check(world.move_blueprint_targets(Vector3i(30, 20, 30), targets, 0) == 0 and world.has_blueprint(destination), "floating destination cannot borrow support from source group")
	_check(world.move_blueprint_targets(Vector3i(127, 1, 127), targets, 1) == 0, "rotated whole footprint beyond world rejects")
	var old := world.make_world_command(Cmd.Kind.MOVE_BLUEPRINTS, source, {"targets": targets, "rotation": 0})
	old.version = 18
	_check(not Cmd.valid(old), "v18 cannot relocate plans")
	var stale := targets.duplicate(true)
	stale[0].construction_id += 500
	_check(world.move_blueprint_targets(source, stale, 0) == 0 and world.has_blueprint(destination), "stale selection rejects entire relocation")
	var base: Vector3i = destination + expected[0].cell
	var alone: Array = [{"cell": base, "construction_id": world.get_construction_id(base, true)}]
	_check(not world.preview_move_blueprints(source, alone, 0), "base move cannot orphan unselected upper plan")
	var saved := world.serialize()
	_check(world.deserialize(saved) == OK and world.blueprint_states.size() == 3 and world.has_blueprint(destination), "relocated group survives checkpoint without history replay")
	for turns in range(1, 4):
		var before_move := world.blueprint_states.duplicate(true)
		var current_targets := _targets(world)
		var low: Vector3i = current_targets[0].cell
		for target: Dictionary in current_targets: low = low.min(target.cell)
		_check(world.move_blueprint_targets(low, current_targets, turns) == 3, "in-place quarter turn handles all four prefab directions")
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.UNDO_PLANNING)).accepted == 3, "each in-place rotation has atomic undo")
		var same_geometry := true
		for anchor: Vector3i in before_move:
			var state := world.get_blueprint_state(anchor)
			same_geometry = same_geometry and state.get("id") == before_move[anchor].id and state.get("rotation") == before_move[anchor].rotation
		_check(same_geometry, "inverse whole-group turn restores exact anchors and directions")
	print("%s: blueprint move (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
