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

func _command(world: VoxelWorldManager, id: int) -> Dictionary:
	return world.make_game_command(Cmd.Kind.CHOP, [], Vector3i.ZERO, id)

func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_task_manager()
	var cell := Vector3i(8, 0, 8)
	var tree := world.spawn_tree(cell)
	var id := world.get_entity_id(tree)
	_check(id > 0 and world.resolve_entity(id) == tree, "tree receives a world-owned stable identity")
	var command := _command(world, id)
	command.sender = Faction.Id.HOSTILE
	_check(world.execute_game_command(command).reason == "sender" and manager.tasks.is_empty(), "untrusted sender cannot order tree work")
	command.sender = Faction.Id.PLAYER
	_check(world.execute_game_command(command).accepted == 1 and tree.is_available(), "CHOP schedules work without instantly deleting the tree")
	var count := manager.tasks.size()
	_check(world.execute_game_command(command).reason == "duplicate" and manager.tasks.size() == count, "retry never creates a second chop job")
	tree.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(_command(world, id)).reason == "target", "hostile tree ownership rejects work")
	tree.faction_id = Faction.Id.NEUTRAL
	var snapshot := world.serialize()
	_check(snapshot.entity_identity.version >= 4 and snapshot.trees[0].entity_id == id, "snapshot includes tree identity extension")
	var corrupt := snapshot.duplicate(true)
	corrupt.trees[0].entity_id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.tree_at(cell) == tree, "tree/worker ID collision rejects before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.trees[0].faction_id = 99
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "unknown tree faction is rejected")
	_check(world.deserialize(snapshot) == OK, "new tree snapshot restores")
	tree = world.resolve_entity(id) as TreeEntity
	_check(tree != null and world.tree_at(cell) == tree and tree.faction_id == Faction.Id.NEUTRAL, "restored tree keeps its ID and ownership")
	_check(world.execute_game_command(_command(world, id)).accepted == 1, "restored tree can receive an ID-based command")
	command = _command(world, id)
	var drops := world.get_node("Debris").get_child_count()
	_check(tree.chop() and world.get_node("Debris").get_child_count() == drops + 3, "existing completion produces exactly three physical logs")
	_check(world.resolve_entity(id) == null and not tree.chop(), "completed tree cannot resolve or yield again")
	var replacement := world.spawn_tree(cell)
	_check(world.get_entity_id(replacement) != id, "new tree in the same cell has a new identity")
	_check(world.execute_game_command(command).reason == "target" and replacement.is_available(), "old target cannot chop its replacement")
	# Former identity v1 knows actors/flags, but not trees.
	var former := snapshot.duplicate(true)
	former.erase("task_intents") # This former schema did not store manual intentions.
	former.entity_identity.version = 1
	former.crystal.erase("entity_id")
	former.crystal.erase("faction_id")
	for record: Dictionary in former.trees:
		record.erase("entity_id")
		record.erase("faction_id")
	_check(world.deserialize(former) == OK, "identity v1 save migrates trees without losing the world")
	tree = world.tree_at(cell)
	_check(world.get_entity_id(tree) != id and tree.faction_id == Faction.Id.NEUTRAL, "former save allocates a fresh neutral tree identity")
	var legacy := former.duplicate(true)
	legacy.erase("entity_identity")
	for record: Dictionary in legacy.block_states + legacy.blueprint_states:
		record.erase("construction_id")
	for key in ["workers", "enemies", "task_markers"]:
		for record: Dictionary in legacy[key]:
			record.erase("entity_id")
			record.erase("faction_id")
	_check(world.deserialize(legacy) == OK and world.tree_at(cell) != null, "pre-identity save still restores its trees")
	scene.free()
	print("%s: chop commands/tree identity (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
