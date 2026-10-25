extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/equipment_loadout_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Loadout = preload("res://scripts/economy/equipment_loadout.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(Data.install(),"version two catalog installs beside locked single sword")
	_check(Equipment.key_for_role(1) == Equipment.KNIGHT_KEY and Equipment.material_for(Data.KEY) == 7,"canonical role lookup remains legacy sword")
	for index in range(10):
		var bad := Data.catalog()
		match index:
			0: bad.version = true
			1: bad.equipment[1].items[1].slot = "weapon"
			2: bad.equipment[1].items[1].item = "ore"
			3: bad.equipment[1].items[1].quantity = 2
			4: bad.equipment[0].items.append({"slot":"head","item":"fixture_helmet"})
			5: bad.equipment[1].items[0].item = "fixture_shield"
			6: bad.equipment[1].legacy_role = true
			7: bad.equipment[1].role = "unknown"
			8: bad.equipment[1].items = []
			9: bad.equipment[1].items[1].slot = "unknown"
		_check(not Equipment.load_data(bad) and Equipment.items_for(Data.KEY).size() == 3,"catalog corruption rejects atomically %d"%index)
	var valid_command := world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,1,0,{"key":Data.KEY})
	_check(Cmd.valid(valid_command),"new loadout command has a value-only DTO")
	for index in range(7):
		var bad := valid_command.duplicate(true)
		match index:
			0: bad.version = 25
			1: bad.payload.key = true
			2: bad.payload.extra = 1
			3: bad.actors = [1]
			4: bad.target_id = 0
			5: bad.payload.key = ""
			6: bad.cell = Vector3i.ONE
		_check(not Cmd.valid(bad),"malformed command rejects %d"%index)
	var rack := world.get_weapon_rack()
	rack.set_active(true)
	_check(rack.configure_loadout(Data.KEY),"empty rack selects custom kit")
	var snapshot := world.serialize()
	_check(snapshot.racks[0].equipment_loadout.items.is_empty() and world.deserialize(snapshot) == OK,"empty configured rack survives real checkpoint")
	rack = world.get_weapon_rack()
	var items: Array = []
	for item: Dictionary in Equipment.items_for(Data.KEY):
		var row := item.duplicate(true)
		row.resource_id = world.reserve_resource_id()
		items.append(row)
	rack._loadout_items = items.duplicate(true)
	rack.charges = 1
	rack.equipment_resource_id = int(items[0].resource_id)
	snapshot = world.serialize()
	_check(world.deserialize(snapshot) == OK,"fully owned rack manifest validates and restores")
	var worker := world.get_workers()[0] as WorkerAI
	for index in range(12):
		var bad := snapshot.duplicate(true)
		match index:
			0: bad.racks[0].equipment_loadout.version = true
			1: bad.racks[0].equipment_loadout.items[1].resource_id = items[0].resource_id
			2: bad.racks[0].equipment_loadout.items[1].resource_id = bad.workers[0].entity_id
			3: bad.racks[0].equipment_loadout.items[1].item = "ore"
			4: bad.racks[0].equipment_loadout.items[1].slot = "weapon"
			5: bad.racks[0].equipment_resource_id = 0
			6: bad.racks[0].charges = 0
			7: bad.racks[0].equipment_loadout.key = "missing"
			8: bad.racks[0].equipment_loadout.items[1].resource_id = true
			9: bad.racks[0].equipment_key = Equipment.KNIGHT_KEY
			10: bad.racks[0].equipment_loadout.items[1].extra = 1
			11: bad.entity_identity.version = 4
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(worker),"manifest corruption rejects before teardown %d"%index)
	_check(not world.get_weapon_rack().configure_loadout(Equipment.KNIGHT_KEY),"occupied rack cannot discard kit through reconfiguration")
	scene.free()
	print("%s: equipment loadout (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
