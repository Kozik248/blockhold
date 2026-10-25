extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)

func _command(world: VoxelWorldManager, marker: TaskMarker3D, kind: Cmd.Kind,
		cell: Vector3i = Vector3i.ZERO, payload: Dictionary = {}) -> Dictionary:
	return world.make_game_command(kind, [], cell, world.get_entity_id(marker), marker.revision, payload)

func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var marker := world.create_quarry_marker(Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	var origin := marker.anchor
	var size := marker.volume
	var command := _command(world, marker, Cmd.Kind.MARKER_BEGIN)
	_check(world.execute_game_command(command).accepted == 1 and marker._relocation_in_progress, "begin captures a world-owned drag transaction")
	_check(world.execute_game_command(command).reason == "duplicate", "repeated begin cannot replace the original snapshot")
	var stale := _command(world, marker, Cmd.Kind.MARKER_RESIZE, Vector3i.ZERO, {"size": Vector3i(4, 1, 3)})
	command = _command(world, marker, Cmd.Kind.MARKER_MOVE, Vector3i(10, 0, 10), {"size": size})
	_check(world.execute_game_command(command).accepted == 1 and marker.anchor == Vector3i(10, 0, 10), "move changes the existing flag through its stable ID")
	var stale_revision: int = stale.target_revision
	stale = _command(world, marker, Cmd.Kind.MARKER_RESIZE, Vector3i.ZERO, {"size": Vector3i(4, 1, 3)})
	stale.target_revision = stale_revision # Fresh stream number, stale captured target.
	_check(world.execute_game_command(stale).reason == "target" and marker.volume == size, "outdated slider command cannot edit a changed flag")
	command = _command(world, marker, Cmd.Kind.MARKER_RESIZE, Vector3i.ZERO, {"size": Vector3i(4, 1, 3)})
	_check(world.execute_game_command(command).accepted == 1 and marker.volume == Vector3i(4, 1, 3), "resize retains the existing clipping rules")
	var revision := marker.revision
	_check(world.execute_game_command(command).reason == "duplicate" and marker.revision == revision, "resize retry does not reset worker claims twice")
	command = _command(world, marker, Cmd.Kind.MARKER_FINISH, Vector3i.ZERO, {"restore": true})
	paused = true
	_check(world.execute_game_command(command).accepted == 1 and marker.anchor == origin
		and marker.volume == size and not marker._relocation_in_progress, "pause permits only rollback of an already accepted gesture")
	command = _command(world, marker, Cmd.Kind.MARKER_MOVE, Vector3i(12, 0, 12), {"size": size})
	_check(world.execute_game_command(command).reason == "unavailable" and marker.anchor == origin, "pause cannot admit a new relocation")
	command = _command(world, marker, Cmd.Kind.MARKER_FINISH, Vector3i.ZERO, {"restore": true})
	_check(world.execute_game_command(command).reason == "gesture", "cleanup without an active gesture cannot mutate the flag")
	paused = false
	world.execute_game_command(_command(world, marker, Cmd.Kind.MARKER_BEGIN))
	world.execute_game_command(_command(world, marker, Cmd.Kind.MARKER_MOVE, Vector3i(10, 0, 10), {"size": size}))
	marker.set_volume(Vector3i(5, 1, 3)) # A newer change outside the drag adapter.
	command = _command(world, marker, Cmd.Kind.MARKER_FINISH, Vector3i.ZERO, {"restore": true})
	var result := world.execute_game_command(command)
	_check(result.reason == "conflict" and marker.anchor == Vector3i(10, 0, 10)
		and marker.volume == Vector3i(5, 1, 3) and not marker._relocation_in_progress,
		"cancel preserves a newer external edit and releases gesture completion blocking")
	marker.faction_id = Faction.Id.HOSTILE
	var player := scene.get_node("PlayerController") as PlayerController
	player._select_task_marker(marker)
	_check(player.get_selected_task_marker() == null, "foreign marker cannot enter the editable player panel")
	command = _command(world, marker, Cmd.Kind.MARKER_DELETE)
	_check(world.execute_game_command(command).reason == "target" and not marker.is_queued_for_deletion(), "foreign faction flag cannot be deleted")
	marker.faction_id = Faction.Id.PLAYER
	world.execute_game_command(_command(world, marker, Cmd.Kind.MARKER_BEGIN))
	command = _command(world, marker, Cmd.Kind.MARKER_MOVE, Vector3i(11, 0, 11), {"size": size})
	world.execute_game_command(command)
	command = _command(world, marker, Cmd.Kind.MARKER_FINISH, Vector3i.ZERO, {"restore": false})
	_check(world.execute_game_command(command).accepted == 1 and marker.anchor == Vector3i(11, 0, 11)
		and not marker._relocation_in_progress, "release commits the latest anchor without restoring the old area")
	var worker := world.get_workers()[0]
	worker.command_assign_marker(marker)
	var id := world.get_entity_id(marker)
	command = _command(world, marker, Cmd.Kind.MARKER_DELETE)
	_check(world.execute_game_command(command).accepted == 1 and world.resolve_entity(id) == null
		and worker.assigned_marker() == null, "delete removes the ID target and releases its assigned worker")
	_check(world.execute_game_command(command).reason == "duplicate", "delete retry cannot repeat cancellation or refund work")
	var replacement := world.create_quarry_marker(origin, size)
	_check(world.get_entity_id(replacement) != id, "replacement flag cannot inherit the deleted target identity")
	var replacement_id := world.get_entity_id(replacement)
	world.execute_game_command(_command(world, replacement, Cmd.Kind.MARKER_BEGIN))
	replacement.remove_marker()
	_check(not world._marker_drag_states.has(replacement_id), "external deletion clears the pending gesture snapshot")
	scene.free()
	print("%s: marker commands (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
