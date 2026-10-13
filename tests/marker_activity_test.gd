extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/game_command.gd")
const Validator = preload("res://scripts/save_state_validator.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _command(world: VoxelWorldManager, marker: TaskMarker3D, active: bool) -> Dictionary:
	return world.make_game_command(Cmd.Kind.SET_MARKER_ACTIVE, [], Vector3i.ZERO, world.get_entity_id(marker), marker.revision, {"active": active})
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i.ONE)
	var worker := world.get_workers()[0] as WorkerAI
	_check(worker.command_assign_marker(marker), "worker can join quarry before pause")
	var command := _command(world, marker, false)
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1 and not marker.work_enabled, "typed activity command pauses owned flag")
	_check(world.execute_game_command(command).reason == "duplicate", "activity replay cannot toggle again")
	_check(marker.get_assigned_worker_count() == 1 and worker.assigned_marker() == marker, "pause retains crew assignment")
	_check(marker.get_next_subtask(worker.get_instance_id()) == Vector3i(-1, -1, -1), "paused flag issues no new excavation claim")
	_check(preload("res://scripts/first_game_help.gd").worker_reason(worker).contains("wstrzymana"), "help identifies paused quarry")
	var next_id: int = world._entity_registry.next_id
	_check(preload("res://scripts/work_diagnostics.gd").marker_reason(worker, {}).contains("wstrzymana")
		and world._entity_registry.next_id == next_id, "paused quarry diagnosis is accurate without work planning or new identity")
	for value: Variant in [0, 1, "false", null]:
		var bad := command.duplicate(true)
		bad.payload.active = value
		_check(not Cmd.valid(bad), "non-boolean activity rejects %s" % str(value))
	var old := command.duplicate(true)
	old.version = 10
	_check(not Cmd.valid(old), "v10 cannot claim new marker opcode")
	var stale := _command(world, marker, true)
	stale.target_revision += 1
	_check(world.execute_game_command(stale).accepted == 0 and not marker.work_enabled, "stale geometry revision cannot resume flag")
	var foreign := _command(world, marker, true)
	marker.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(foreign).accepted == 0, "foreign flag rejects mutation")
	marker.faction_id = Faction.Id.PLAYER
	var snapshot := world.serialize()
	_check(Validator.validate(snapshot) == OK and snapshot.task_markers[0].work_enabled == false, "paused flag has valid value-only snapshot")
	var invalid := snapshot.duplicate(true)
	invalid.task_markers[0].work_enabled = 0
	_check(world.deserialize(invalid) != OK and worker.assigned_marker() == marker, "invalid activity rejects before current crew teardown")
	var id: int = world.get_entity_id(marker)
	_check(world.deserialize(snapshot) == OK, "actual checkpoint restores paused flag")
	marker = world.resolve_entity(id) as TaskMarker3D
	_check(not marker.work_enabled and marker.get_assigned_worker_count() == 0, "load preserves pause while retaining existing manual-reassignment rule")
	_check(world.execute_game_command(_command(world, marker, true)).accepted == 1 and marker.work_enabled, "restored flag resumes through new command context")
	var legacy := world.serialize()
	legacy.task_markers[0].erase("work_enabled")
	_check(world.deserialize(legacy) == OK and world.get_task_markers()[0].work_enabled, "legacy marker snapshot defaults to active")
	marker = world.get_task_markers()[0]
	paused = true
	_check(world.execute_game_command(_command(world, marker, false)).reason == "unavailable" and marker.work_enabled, "whole-game pause blocks marker edit")
	paused = false
	scene.free()
	print("%s: marker activity (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
