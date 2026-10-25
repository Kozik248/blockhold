extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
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
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	worker.set_physics_process(false)
	worker.autonomy_enabled = true
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(8, 0, 8)
	rack.set_active(true)
	rack.set_physics_process(false)
	_check(RackFixture.supply(world, rack), "fixture delivers one physical sword through the supply ownership API")
	var worker_id := world.get_entity_id(worker)
	var rack_id := world.get_entity_id(rack)
	_check(rack_id > 0 and world.resolve_entity(rack_id) == rack, "rack receives a stable identity")
	var snapshot := world.serialize()
	var corrupt := snapshot.duplicate(true)
	corrupt.racks[0].entity_id = worker_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.get_workers()[0] == worker, "rack/worker identity collision rejects before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.racks[0].faction_id = 99
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "unknown rack faction is rejected")
	var command := world.make_rearm_command(worker, rack)
	worker.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(command).reason == "ownership" and rack.charges == 1, "foreign worker cannot reserve the sword")
	worker.faction_id = Faction.Id.PLAYER
	rack.faction_id = Faction.Id.HOSTILE
	_check(world.execute_game_command(command).reason == "target" and rack.charges == 1, "foreign rack cannot be used for equipment")
	rack.faction_id = Faction.Id.PLAYER
	var foreign_snapshot := snapshot.duplicate(true)
	foreign_snapshot.racks[0].faction_id = Faction.Id.HOSTILE
	_check(world.deserialize(foreign_snapshot) == OK and world.get_weapon_rack().faction_id == Faction.Id.HOSTILE,
		"identity v3 preserves an explicitly saved foreign rack faction")
	_check(world.execute_game_command(world.make_rearm_command(world.get_workers()[0], world.get_weapon_rack())).reason == "target"
		and world.get_weapon_rack().charges == 1, "restored foreign ownership still blocks use without spending its sword")
	_check(world.deserialize(snapshot) == OK, "identity v3 rack snapshot restores")
	worker = world.resolve_entity(worker_id) as WorkerAI
	rack = world.resolve_entity(rack_id) as WeaponRack
	worker.set_physics_process(false)
	_check(worker != null and rack != null and rack.charges == 1 and rack.faction_id == Faction.Id.PLAYER, "saved rack identity, ownership and sword survive load")
	_check(world.execute_game_command(command).reason == "epoch", "pre-load equipment command cannot execute after restore")
	var second := Fixture.extra_worker(world, Vector3i(5, 0, 5))
	command = world.make_rearm_command(worker, rack)
	_check(world.execute_game_command(command).accepted == 1 and worker.state == WorkerAI.State.EQUIPPING,
		"command reserves the sword and starts the existing equipment route")
	_check(world.execute_game_command(command).reason == "duplicate" and rack.charges == 1,
		"retry neither reopens the reservation nor consumes equipment remotely")
	_check(world.execute_game_command(world.make_rearm_command(second, rack)).accepted == 0
		and second.role == WorkerAI.Role.CIVILIAN, "another civilian cannot promise the same sword")
	worker.abort_task("test interrupt")
	_check(rack.charges == 1 and world.execute_game_command(world.make_rearm_command(second, rack)).accepted == 1,
		"interrupt preserves the sword and makes it reservable by another civilian")
	second.set_physics_process(true)
	for frame in range(600):
		await physics_frame
		if second.role == WorkerAI.Role.KNIGHT:
			break
	_check(second.role == WorkerAI.Role.KNIGHT and rack.charges == 0, "actual physics arrival promotes exactly one knight and spends one sword")
	_check(world.execute_game_command(world.make_rearm_command(second, rack)).accepted == 0,
		"already promoted knight cannot spend equipment again")
	# A completed rack may keep its node during a voxel replacement. Generation
	# validates the underlying structure independently of the rack's identity.
	var cell := Vector3i(10, 1, 10)
	world._register_block(cell, C.BlockType.WEAPON_RACK, 0, C.BlockType.WOOD_PLANK)
	world._sync_functional_blocks()
	var built := world.get_rack_at(cell)
	command = world.make_rearm_command(worker, built)
	world._register_block(cell, C.BlockType.WEAPON_RACK, 0, C.BlockType.WOOD_PLANK)
	_check(world.execute_game_command(command).reason == "target", "replacement structure invalidates an old equipment target even if node survives")
	for version in [2, 1]:
		var former := snapshot.duplicate(true)
		former.entity_identity.version = version
		former.crystal.erase("entity_id")
		former.crystal.erase("faction_id")
		for record: Dictionary in former.racks:
			record.erase("entity_id")
			record.erase("faction_id")
		if version == 1:
			for record: Dictionary in former.trees:
				record.erase("entity_id")
				record.erase("faction_id")
		world.get_weapon_rack().faction_id = Faction.Id.HOSTILE
		_check(world.deserialize(former) == OK and world.get_weapon_rack().charges == 1,
			"former identity version restores the rack's delivered sword")
		_check(world.get_weapon_rack().faction_id == Faction.Id.PLAYER,
			"former save restores default rack ownership even when the scene node is reused")
		_check(world.get_entity_id(world.get_weapon_rack()) != rack_id,
			"former identity version assigns a fresh rack ID")
	scene.free()
	print("%s: rearm commands/rack identity (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
