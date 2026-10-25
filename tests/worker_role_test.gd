extends SceneTree
const Data = preload("res://tests/halberdier_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _initialize() -> void:
	check(Data.install(),"version4 accepts an explicitly named melee role and equipment weapon")
	check(Equipment.definition(Data.KEY).legacy_role == WorkerRole.HALBERDIER,"catalog role is not inferred from item order or key spelling")
	for role_id in range(-2,10):
		check(WorkerRole.is_military(role_id) == (role_id >= 1 and role_id <= 6),"military helper rejects out-of-domain IDs %s"%role_id)
	for index in range(9):
		var bad := Data.catalog()
		match index:
			0: bad.version = 3
			1: bad.equipment[2].role = "knight"
			2: bad.equipment[2].legacy_role = 2
			3: bad.equipment[2].legacy_role = true
			4: bad.equipment[2].items[0].slot = "head"
			5: bad.equipment[2].items[0].item = "ore"
			6: bad.equipment[0].items[0].item = "fixture_polearm"
			7: bad.equipment[2].legacy_role = 7
			8: bad.version = 7 # Schema6 is supported; future schema7 must reject atomically.
		check(not Equipment.load_data(bad) and Equipment.definition(Data.KEY).legacy_role == 3,"bad role/catalog rejects atomically %d"%index)
	var legacy: Dictionary = {"version":1,"equipment":[{"key":"knight.sword","name":"Uzbrojenie rycerza","item":"sword","role":"knight","legacy_role":1,"quantity":1}]}
	var forged: Dictionary = legacy.equipment[0].duplicate(true)
	forged.key = "legacy.forged"
	forged.role = "halberdier"
	forged.legacy_role = 3
	forged.item = "fixture_polearm"
	legacy.equipment.append(forged)
	check(not Equipment.valid(legacy),"old catalog schema cannot smuggle an extended class without its manifest contract")
	check(Equipment.valid(JSON.parse_string(JSON.stringify(Data.catalog()))),"JSON integer decoding is supported")
	print("%s: worker role (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
