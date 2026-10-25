extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Command = preload("res://scripts/system/game_command.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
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
	var worker := world.get_workers()[0]
	var other := Fixture.extra_worker(world, Vector3i(5, 0, 5))
	world.get_enemy_spawner().spawn_cell = Vector3i(15, 0, 15)
	var enemy := world.get_enemy_spawner().spawn_enemy()
	enemy.set_physics_process(false)
	var enemy_id := world.get_entity_id(enemy)
	var marker := world.create_quarry_marker(Vector3i(8, 0, 8), Vector3i.ONE, false)
	var worker_id := world.get_entity_id(worker)
	var other_id := world.get_entity_id(other)
	var marker_id := world.get_entity_id(marker)
	_check(worker_id > 0 and other_id > worker_id and marker_id > other_id,
		"actors and flags receive unique IDs on creation")
	_check(world.get_entity_id(worker) == worker_id, "repeated lookup preserves identity")
	_check(enemy_id > other_id and enemy_id < marker_id and enemy.faction_id == Faction.Id.HOSTILE,
		"enemy receives its own ID and hostile faction")
	var command := world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(7, 0, 3))
	var result := world.execute_game_command(command)
	_check(result.accepted == 1 and worker.state == WorkerAI.State.DIRECT_MOVE,
		"valid command starts the existing physical move motor")
	_check(world.execute_game_command(command).reason == "duplicate", "retry cannot execute the same command twice")
	var old_state := worker.state
	var old_path := worker._path.duplicate()
	other.faction_id = Faction.Id.HOSTILE
	command = world.make_game_command(Command.Kind.MOVE, [worker_id, other_id], Vector3i(9, 0, 3))
	_check(world.execute_game_command(command).reason == "ownership" and worker.state == old_state and worker._path == old_path,
		"mixed ownership rejects the whole group before interrupting any worker")
	command = world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(9, 0, 3))
	command.sender = Faction.Id.HOSTILE
	_check(world.execute_game_command(command).reason == "sender", "untrusted sender field cannot grant authority")
	command = world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(-1, 0, 3))
	_check(world.execute_game_command(command).reason == "target" and worker.state == old_state,
		"invalid grid target does not erase an existing order")
	command = world.make_game_command(Command.Kind.MOVE, [worker_id, worker_id], Vector3i(9, 0, 3))
	_check(world.execute_game_command(command).reason == "format", "duplicate actors reject malformed envelope")
	command = world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(9, 0, 3))
	command.extra_handle = worker
	_check(world.execute_game_command(command).reason == "format", "unversioned object handle cannot enter value-only command format")
	command = world.make_game_command(Command.Kind.ASSIGN_MARKER, [worker_id], Vector3i.ZERO, marker_id, marker.revision)
	_check(world.execute_game_command(command).accepted == 1 and worker.assigned_marker() == marker,
		"ID-based flag command delegates to the existing mining cycle")
	command = world.make_game_command(Command.Kind.ASSIGN_MARKER, [worker_id], Vector3i.ZERO, marker_id, marker.revision + 1)
	_check(world.execute_game_command(command).reason == "target" and worker.assigned_marker() == marker,
		"stale flag revision cannot replace the current assignment")
	marker.faction_id = Faction.Id.HOSTILE
	command = world.make_game_command(Command.Kind.ASSIGN_MARKER, [worker_id], Vector3i.ZERO, marker_id, marker.revision)
	_check(world.execute_game_command(command).reason == "target", "foreign faction flag is rejected")
	marker.faction_id = Faction.Id.PLAYER
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_selected_workers([worker, other])
	_check(player.selected_workers == [worker], "selection excludes hostile civilians")
	var foreign_scene := Fixture.create(self)
	var foreign_world := foreign_scene.get_node("VoxelWorldManager") as VoxelWorldManager
	command = foreign_world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(7, 0, 3))
	_check(world.execute_game_command(command).reason == "epoch", "command from another world context is rejected even with matching IDs")
	foreign_scene.free()
	# Snapshot boundary: identities survive replacement of Godot objects.
	var snapshot := world.serialize()
	var stale := world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(7, 0, 3))
	var corrupt := snapshot.duplicate(true)
	corrupt.workers[1].entity_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.get_workers()[0] == worker,
		"duplicate persisted identity is rejected before tearing down current world")
	corrupt = snapshot.duplicate(true)
	corrupt.entity_identity.next_id = worker_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and is_instance_valid(worker),
		"allocator behind a live identity cannot corrupt the current world")
	corrupt = snapshot.duplicate(true)
	corrupt.workers[0].faction_id = 99
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "unknown persisted faction is rejected")
	corrupt = snapshot.duplicate(true)
	corrupt.enemies[0].entity_id = corrupt.task_markers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "identity uniqueness spans enemies and flags")
	_check(world.deserialize(snapshot) == OK, "extended save restores successfully")
	worker = world.resolve_entity(worker_id) as WorkerAI
	other = world.resolve_entity(other_id) as WorkerAI
	marker = world.resolve_entity(marker_id) as TaskMarker3D
	_check(worker != null and other != null and marker != null, "saved IDs resolve to restored actors and flag")
	_check(other.faction_id == Faction.Id.HOSTILE, "ownership survives save/load")
	enemy = world.resolve_entity(enemy_id) as EnemyAI
	_check(enemy != null and enemy.faction_id == Faction.Id.HOSTILE, "enemy identity and ownership survive replacement on load")
	_check(world.execute_game_command(stale).reason == "epoch", "pre-load command cannot affect the restored world")
	var fresh := Fixture.extra_worker(world, Vector3i(6, 0, 6))
	_check(world.get_entity_id(fresh) >= snapshot.entity_identity.next_id, "new ID never reuses saved allocator history")
	var removed_id := world.get_entity_id(fresh)
	fresh.free()
	_check(world.resolve_entity(removed_id) == null, "deleted entity cannot resolve through a stale ID")
	fresh = Fixture.extra_worker(world, Vector3i(6, 0, 6))
	_check(world.get_entity_id(fresh) > removed_id, "deleted ID is never recycled")
	command = world.make_game_command(Command.Kind.MOVE, [worker_id], Vector3i(7, 0, 3))
	world._generate_demo()
	_check(world.execute_game_command(command).reason == "epoch", "reset invalidates all previous commands")
	# Old saves have neither identity header nor record fields.
	var legacy := snapshot.duplicate(true)
	legacy.erase("entity_identity")
	for record: Dictionary in legacy.block_states + legacy.blueprint_states:
		record.erase("construction_id")
	legacy.crystal.erase("entity_id")
	legacy.crystal.erase("faction_id")
	for key in ["workers", "enemies", "task_markers"]:
		for record: Dictionary in legacy[key]:
			record.erase("entity_id")
			record.erase("faction_id")
	for record: Dictionary in legacy.task_markers:
		# Pre-identity saves also predate crew references to those identities.
		record.erase("manual_workers")
	corrupt = legacy.duplicate(true)
	corrupt.entity_identity = null
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "explicit null identity header is corrupt, not a legacy schema")
	_check(world.deserialize(legacy) == OK, "legacy save migrates identities without losing the world")
	_check(world.get_entity_id(world.get_workers()[0]) > removed_id, "legacy migration allocates fresh IDs")
	scene.free()
	print("%s: game commands/identity (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
