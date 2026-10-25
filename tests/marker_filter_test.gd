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
func _command(world: VoxelWorldManager, marker: TaskMarker3D, mask: int) -> Dictionary:
	return world.make_game_command(Cmd.Kind.SET_MARKER_FILTER, [], Vector3i.ZERO, world.get_entity_id(marker), marker.revision, {"mask": mask})
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var top := Vector3i(8, 2, 8)
	var bottom := top - Vector3i(0, 1, 0)
	Fixture.set_cell(world, top, C.BlockType.DIRT)
	Fixture.set_cell(world, bottom, C.BlockType.ORE)
	var marker := Fixture.marker(world, top, Vector3i(1, 2, 1))
	_check(marker.material_filter == 15, "default mines all existing blocks")
	var command := _command(world, marker, 4)
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1, "owned filter command enables ore only")
	_check(world.execute_game_command(command).reason == "duplicate", "filter replay is rejected")
	_check(marker.get_next_subtask(501) == TaskMarker3D.INVALID_CELL, "excluded dirt blocks access to deeper ore")
	_check(marker.has_remaining_blocks() and not marker.check_completion(), "filtered solids retain the flag for future changes")
	_check(marker.filter_blocks_upper_layer(), "diagnosis identifies filtered top layer")
	world.execute_game_command(_command(world, marker, 5))
	_check(marker.get_next_subtask(501) == top, "enabling dirt unlocks its top-layer target")
	world.execute_game_command(_command(world, marker, 4))
	_check(marker.get_next_subtask(501) == top, "new filter preserves started claim")
	_check(marker.get_next_subtask(502) == TaskMarker3D.INVALID_CELL, "second worker cannot bypass started top layer")
	Fixture.set_cell(world, top, C.BlockType.AIR)
	_check(marker.get_next_subtask(501) == bottom, "removed dirt opens ore layer")
	marker.release_claim(501)
	world.execute_game_command(_command(world, marker, 0))
	_check(marker.get_next_subtask(502) == TaskMarker3D.INVALID_CELL and marker.has_remaining_blocks(), "empty filter waits without completing or mining")
	for material: int in [C.BlockType.STONE, C.BlockType.ORE, C.BlockType.DIRT, C.BlockType.FORGE]:
		_check(not marker.accepts_material(material), "empty mask excludes %d" % material)
	marker.set_material_filter(8)
	_check(marker.accepts_material(C.BlockType.FORGE) and not marker.accepts_material(C.BlockType.STONE), "other category covers structures separately from stone")
	for value: Variant in [true, 1.5, -1, C.Economy.all_group_mask()+1, "4", null]:
		var bad := _command(world, marker, 4)
		bad.payload.mask = value
		_check(not Cmd.valid(bad), "invalid mask rejects %s" % str(value))
	var resource_only := _command(world, marker, 1 << C.Economy.stack_group_for_material(208))
	_check(Cmd.valid(resource_only) and world.execute_game_command(resource_only).accepted == 0 and marker.material_filter == 8, "registered resource bit is valid in envelope but quarry rejects it before mutation")
	var old := _command(world, marker, 4)
	old.version = 12
	_check(not Cmd.valid(old), "v12 cannot use new filter opcode")
	var stale := _command(world, marker, 4)
	stale.target_revision += 1
	_check(world.execute_game_command(stale).accepted == 0 and marker.material_filter == 8, "stale filter leaves state intact")
	marker.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(_command(world, marker, 4)).accepted == 0, "foreign marker rejects filter edit")
	marker.faction_id = Faction.Id.PLAYER
	paused = true
	_check(world.execute_game_command(_command(world, marker, 4)).reason == "unavailable", "game pause rejects filter command")
	paused = false
	marker.set_material_filter(4)
	var snapshot := world.serialize()
	var id: int = world.get_entity_id(marker)
	for value: Variant in [true, 1.5, -1, 16, "4"]:
		var bad := snapshot.duplicate(true)
		bad.task_markers[0].material_filter = value
		_check(world.deserialize(bad) != OK and world.resolve_entity(id) == marker, "invalid saved filter rejects before teardown")
	_check(world.deserialize(snapshot) == OK, "checkpoint restores filtered quarry")
	marker = world.resolve_entity(id) as TaskMarker3D
	_check(marker.material_filter == 4 and marker.get_assigned_worker_count() == 0, "load retains filter and manual crew assignment")
	var legacy := world.serialize()
	legacy.task_markers[0].erase("material_filter")
	_check(world.deserialize(legacy) == OK and world.get_task_markers()[0].material_filter == 15, "old checkpoint defaults to all materials")
	scene.free()
	print("%s: marker filters (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
