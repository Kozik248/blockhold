extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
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
	var worker := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world,Vector3i(5,0,3))
	var ids: Array[int] = [world.get_entity_id(worker),world.get_entity_id(second)]
	var old_order := worker.unit_order.duplicate(true)
	var next: int = world._entity_registry.next_id
	var command := world.make_game_command(40 as Cmd.Kind,ids,Vector3i.ZERO,0,0,{"enabled":false})
	var accepted := world.execute_game_command(command)
	_check(accepted.accepted == 2, "one command configures automatic target acquisition for the selected group")
	if accepted.accepted != 2:
		scene.free()
		print("FAIL: automatic targeting (%d checks, %d failures)." % [checks,failures])
		quit(1)
		return
	_check(not worker.get("automatic_targeting") and not second.get("automatic_targeting") and worker.unit_order == old_order and world._entity_registry.next_id == next, "preference changes no work order, movement or stable IDs")
	_check(world.execute_game_command(command).accepted == 0, "preference command replay is deduplicated")
	var old := command.duplicate(true)
	old.version = 24
	_check(not Cmd.valid(old), "new preference opcode is not accepted in historical envelopes")
	for payload: Variant in [{},{"enabled":1},{"enabled":"false"},{"enabled":false,"extra":0}]:
		var bad := world.make_game_command(40 as Cmd.Kind,ids,Vector3i.ZERO,0,0,payload)
		_check(not Cmd.valid(bad) and world.execute_game_command(bad).accepted == 0, "malformed preference payload rejects: " + str(payload))
	second.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(world.make_game_command(40 as Cmd.Kind,ids,Vector3i.ZERO,0,0,{"enabled":true})).accepted == 0 and not worker.get("automatic_targeting"), "foreign member rejects the whole group before changing the first member")
	second.faction_id = Faction.Id.PLAYER
	var snapshot := world.serialize()
	_check(snapshot.workers.all(func(row: Dictionary): return row.get("automatic_targeting") == false) and world.deserialize(snapshot) == OK, "per-unit preference survives ordinary Save/Load")
	for value: Variant in [null,0,1,"false",[]]:
		var bad := snapshot.duplicate(true)
		bad.workers[0].automatic_targeting = value
		_check(world.deserialize(bad) != OK and world.get_workers()[0].get("automatic_targeting") == false, "invalid preference rejects before live world teardown")
	var legacy := snapshot.duplicate(true)
	for row: Dictionary in legacy.workers: row.erase("automatic_targeting")
	_check(world.deserialize(legacy) == OK and world.get_workers().all(func(unit: WorkerAI): return unit.get("automatic_targeting") == true), "historical records default to the previous automatic behavior")
	scene.free()
	print("%s: automatic targeting (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
