extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Library = preload("res://scripts/system/blueprint_library.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var entries: Array = [{"cell": Vector3i(0, 1, 0), "block": int(C.BlockType.STONE), "rotation": 0},
		{"cell": Vector3i.ZERO, "block": int(C.BlockType.STONE), "rotation": 0},
		{"cell": Vector3i(1, 0, 0), "block": int(C.BlockType.STOCKPILE), "rotation": 1}]
	_check(Library.valid_entries(entries), "mixed portable design has value-only bounded entries")
	var origin := Vector3i(7, 1, 7)
	_check(world.preview_blueprint_design(origin, entries), "upper-first serialized design derives support from lower prefab")
	var before := world.serialize()
	var next_id: int = world._entity_registry.next_id
	for i in range(5): world.preview_blueprint_design(origin, entries)
	_check(world.serialize() == before and world._entity_registry.next_id == next_id, "repeated group preview has no world mutation or ID allocation")
	var command := world.make_world_command(Cmd.Kind.BUILD_DESIGN, origin, {"entries": entries})
	_check(Cmd.valid(command), "v17 accepts mixed group envelope")
	var old := command.duplicate(true)
	old.version = 16
	_check(not Cmd.valid(old), "v16 cannot introduce design command")
	_check(world.execute_game_command(command).accepted == 3, "whole group commits once with three plans")
	_check(world.execute_game_command(command).accepted == 0 and world.blueprint_states.size() == 3, "replay cannot duplicate group")
	var ids: Dictionary = {}
	for state: Dictionary in world.blueprint_states.values(): ids[state.construction_id] = true
	_check(ids.size() == 3 and not ids.has(0), "each pasted prefab receives fresh construction identity")
	var count: int = world.blueprint_states.size()
	next_id = world._entity_registry.next_id
	_check(world.place_blueprint_design(origin, entries) == 0 and world.blueprint_states.size() == count and world._entity_registry.next_id == next_id, "collision rejects all group plans without IDs")
	_check(not world.preview_blueprint_design(Vector3i(30, 20, 30), entries), "floating cycle cannot provide its own support")
	_check(not world.preview_blueprint_design(Vector3i(127, 1, 127), entries), "whole footprint crossing map edge is rejected")
	var partial := entries.duplicate(true)
	partial.append({"cell": Vector3i(4, 8, 0), "block": int(C.BlockType.STONE), "rotation": 0})
	_check(world.place_blueprint_design(Vector3i(5, 1, 10), partial) == 0 and world.blueprint_states.size() == count, "one unsupported disconnected prefab rejects otherwise valid group")
	var captured := Library.capture(world, [origin, origin + Vector3i.UP, origin + Vector3i.RIGHT, origin + Vector3i.RIGHT])
	_check(captured.size() == 3 and Library.valid_entries(captured), "capture resolves whole prefab anchors and deduplicates selected footprint cells")
	_check(Library.cost(captured) == Library.cost(entries), "group cost uses current individual prefab recipes")
	for turns in range(4):
		var rotated := Library.rotated(captured, turns)
		_check(Library.valid_entries(rotated) and Library.cost(rotated) == Library.cost(captured), "quarter turn preserves prefab count, nonoverlap and material cost")
	_check(Library.rotated(Library.rotated(captured, 1), 3) == captured, "inverse whole-group rotation restores exact anchors and directions")
	var designs: Array = [{"name": "Mur i magazyn", "entries": captured}]
	_check(Library.write_file(designs) == OK, "versioned JSON library persists atomically")
	_check(Library.read_file().get("designs") == designs, "JSON integers decode into portable vector anchors")
	var corrupt := Library.encode(designs)
	corrupt.designs[0].entries[0].cell[0] = 0.5
	_check(Library.decode(corrupt).error != OK, "fractional offset is rejected without rounding")
	corrupt = Library.encode(designs)
	corrupt.designs[0].entries[0].block = int(C.BlockType.DIRT)
	_check(Library.decode(corrupt).error != OK, "natural terrain cannot become a library prefab")
	corrupt = Library.encode(designs)
	corrupt.designs.append(corrupt.designs[0].duplicate(true))
	_check(Library.decode(corrupt).error != OK, "duplicate design names reject entire import")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and world.blueprint_states.size() == 3, "world checkpoint retains independently pasted construction plans")
	_check(Library.read_file().get("designs") == designs, "library survives world load without copying resource custody")
	var extended := designs.duplicate(true)
	extended.append({"name": "Drugi", "entries": captured.duplicate(true)})
	_check(Library.write_file(extended) == OK and Library.read_file().get("designs") == extended, "atomic replacement preserves old and new design on Windows")
	_check(Library.write_file([{"name": "Błędny"}]) == ERR_INVALID_DATA and Library.read_file().get("designs") == extended, "invalid write leaves previous library intact")
	var long_brick: Array = [{"cell": Vector3i.ZERO, "block": int(C.BlockType.LARGE_BLOCK), "rotation": 1},
		{"cell": Vector3i(2, 0, 1), "block": int(C.BlockType.STAIRS), "rotation": 3}]
	for turns in range(4):
		var turn := Library.rotated(long_brick, turns)
		var expected: Dictionary = {}
		var minimum := Vector3i(100, 100, 100)
		for entry: Dictionary in long_brick:
			for offset: Vector3i in C.footprint(entry.block as C.BlockType, entry.rotation): minimum = minimum.min(C._rotate_cell(entry.cell + offset, turns))
		for entry: Dictionary in long_brick:
			for offset: Vector3i in C.footprint(entry.block as C.BlockType, entry.rotation): expected[C._rotate_cell(entry.cell + offset, turns) - minimum] = true
		var actual: Dictionary = {}
		for entry: Dictionary in turn:
			for offset: Vector3i in C.footprint(entry.block as C.BlockType, entry.rotation): actual[entry.cell + offset] = true
		_check(actual == expected, "multi-cell brick group quarter turn preserves exact occupied cell set")
	var overlap := long_brick.duplicate(true)
	overlap.append(overlap[0].duplicate(true))
	_check(not Library.valid_entries(overlap), "overlapping whole prefab footprints reject import")
	world._entity_registry.next_id = world._entity_registry.MAX_ID - 2
	_check(world.place_blueprint_design(Vector3i(4, 1, 12), entries) == 0 and world.blueprint_states.size() == 3, "insufficient identity capacity rejects group before allocating first prefab")
	scene.free()
	var other_scene := Fixture.create(self)
	current_scene = other_scene
	var other_world := other_scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var tool := other_scene.get_node("PlayerController/BlueprintLibraryTool")
	_check(tool.designs == extended and other_world.blueprint_states.is_empty(), "fresh map loads same library without importing original world")
	_check(other_world.place_blueprint_design(Vector3i(5, 1, 5), Library.rotated(tool.designs[0].entries, 2)) == 3, "project recreates in another map and rotation")
	other_scene.free()
	var file := FileAccess.open(Library.PATH, FileAccess.WRITE)
	file.store_string("{invalid")
	file.close()
	var protected_scene := Fixture.create(self)
	current_scene = protected_scene
	var protected_tool := protected_scene.get_node("PlayerController/BlueprintLibraryTool")
	_check(protected_tool.load_error != OK and protected_tool.save_button.disabled and protected_tool.use_button.disabled, "malformed existing library disables writes instead of replacing saved content")
	_check(FileAccess.get_file_as_string(Library.PATH) == "{invalid", "failed library read preserves exact corrupt bytes for recovery")
	protected_scene.free()
	print("%s: blueprint library (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
