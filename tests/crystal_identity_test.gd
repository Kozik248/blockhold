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

func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var crystal := world.get_home_crystal()
	var id := world.get_entity_id(crystal)
	_check(id > 0 and world.resolve_entity(id) == crystal, "crystal has a stable world identity")
	var command := world.make_world_command(Cmd.Kind.SUMMON)
	_check(command.target_id == id and command.target_revision == crystal.lifecycle_id, "SUMMON captures identity and lifecycle")
	crystal.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(command).reason == "target" and world.get_task_manager().tasks.is_empty(), "foreign crystal cannot receive a paid ritual")
	crystal.faction_id = Faction.Id.PLAYER
	crystal.reset_crystal(true)
	_check(world.execute_game_command(command).reason == "target", "restarted crystal rejects command from its earlier lifecycle")
	command = world.make_world_command(Cmd.Kind.SUMMON)
	_check(world.execute_game_command(command).accepted == 1, "fresh addressed ritual uses existing task API")
	var count := world.get_task_manager().tasks.size()
	_check(world.execute_game_command(command).reason == "duplicate" and world.get_task_manager().tasks.size() == count, "addressed ritual retry never adds another task")
	var snapshot := world.serialize()
	_check(snapshot.entity_identity.version >= 4 and snapshot.crystal.entity_id == id
		and snapshot.entity_identity.next_id > id, "snapshot includes crystal before recording allocator high-water mark")
	var corrupt := snapshot.duplicate(true)
	corrupt.crystal.entity_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.get_home_crystal() == crystal, "crystal/worker ID collision rejects before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.crystal.faction_id = 99
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "invalid crystal ownership rejects save")
	var foreign := snapshot.duplicate(true)
	foreign.crystal.faction_id = Faction.Id.HOSTILE
	_check(world.deserialize(foreign) == ERR_FILE_CORRUPT, "foreign ownership cannot retain a player's paid ritual intention")
	foreign.erase("task_intents") # The ownership fixture has no valid player ritual after transfer.
	_check(world.deserialize(foreign) == OK and world.resolve_entity(id) == crystal
		and crystal.faction_id == Faction.Id.HOSTILE, "saved crystal identity and foreign ownership survive node reuse")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SUMMON)).reason == "target", "restored foreign ownership still blocks rituals")
	_check(world.deserialize(snapshot) == OK and crystal.faction_id == Faction.Id.PLAYER, "player crystal restores its identity and ownership")
	_check(world.execute_game_command(command).reason == "epoch", "pre-load ritual cannot execute in a restored world")
	command = world.make_game_command(Cmd.Kind.SUMMON, [], Vector3i.ZERO, world.get_entity_id(world.get_workers()[0]), crystal.lifecycle_id)
	_check(world.execute_game_command(command).reason == "target", "worker identity cannot masquerade as a crystal target")
	for version in [3, 2, 1, 0]:
		var legacy := snapshot.duplicate(true)
		legacy.erase("task_intents") # Historical crystal schemas omitted the manual queue.
		for record: Dictionary in legacy.block_states + legacy.blueprint_states:
			record.erase("construction_id")
		legacy.crystal.erase("entity_id")
		legacy.crystal.erase("faction_id")
		if version == 0:
			legacy.erase("entity_identity")
		else:
			legacy.entity_identity.version = version
		for key in ["workers", "enemies", "task_markers", "trees", "racks"]:
			if version == 0 or key == "trees" and version < 2 or key == "racks" and version < 3:
				for record: Dictionary in legacy[key]:
					record.erase("entity_id")
					record.erase("faction_id")
		crystal.faction_id = Faction.Id.HOSTILE
		_check(world.deserialize(legacy) == OK and crystal.faction_id == Faction.Id.PLAYER,
			"former save assigns default player ownership to the reused crystal")
		_check(world.get_entity_id(crystal) != id, "former save allocates a fresh crystal identity")
	scene.free()
	print("%s: crystal identity/addressed summon (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
