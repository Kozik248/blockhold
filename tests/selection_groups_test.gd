extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var foreign := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	foreign.faction_id = Faction.Id.HOSTILE
	var groups = world.selection_groups
	var chosen: Array[WorkerAI] = [first, second]
	_check(groups.store(1, chosen) == 2 and groups.members(1).size() == 2, "group stores two own live stable actor IDs")
	var ids: Array = groups.slots[1].duplicate()
	_check(groups.store(0, chosen) == 0 and groups.store(10, chosen) == 0, "slots are bounded to one through nine")
	var mixed: Array[WorkerAI] = [first, foreign, first]
	_check(groups.store(2, mixed) == 1 and groups.members(2) == [first], "foreign and duplicate actors never enter player selection group")
	var snapshot := world.serialize()
	_check(snapshot.selection_groups.size() == 2 and world.deserialize(snapshot) == OK, "actual world checkpoint restores stored selection groups")
	_check(groups.slots[1] == ids and groups.members(1).size() == 2, "restored group resolves stable IDs into newly created actors")
	for corruption: int in range(4):
		var bad := snapshot.duplicate(true)
		match corruption:
			0: bad.selection_groups[0].slot = true
			1: bad.selection_groups[0].actors = [999999]
			2: bad.selection_groups[0].actors = [bad.workers[-1].entity_id]
			3: bad.selection_groups.append(bad.selection_groups[0].duplicate(true))
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and groups.members(1).size() == 2,
			"corrupt slot/actor ownership rejects before current group teardown %d" % corruption)
	first = world.resolve_entity(ids[0]) as WorkerAI
	first.take_damage(10000)
	_check(groups.members(1).size() == 1 and world.serialize().selection_groups[0].actors.size() == 1,
		"death removes stale member from recall and saved groups without reallocating an identity")
	var legacy := snapshot.duplicate(true)
	legacy.erase("selection_groups")
	_check(world.deserialize(legacy) == OK and groups.slots.is_empty(), "older snapshot has no invented saved groups")
	scene.free()
	print("%s: selection groups (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
