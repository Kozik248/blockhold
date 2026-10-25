extends SceneTree
const E = preload("res://scripts/economy/equipment_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	var data: Variant = {"version":1,"equipment":[{"key":"knight.sword","name":"Uzbrojenie rycerza","item":"sword","role":"knight","legacy_role":1,"quantity":1}]}
	_check(E.valid(data) and E.load_data(data), "authored equipment definitions load independently of voxel catalog")
	_check(E.key_for_role(1) == "knight.sword" and E.material_for(E.KNIGHT_KEY) == 7,
		"current knight maps to the established sword bridge")
	_check(E.key_for_role(0).is_empty() and E.material_for("missing") == 0 and E.definition("missing").is_empty(),
		"civilian and unknown equipment cannot manufacture an item definition")
	var copy := E.definition(E.KNIGHT_KEY)
	copy.item = "ore"
	_check(E.definition(E.KNIGHT_KEY).item == "sword", "mutable caller copy cannot alter active equipment catalog")
	for corruption: int in range(12):
		var bad: Dictionary = data.duplicate(true)
		match corruption:
			0: bad.version = true
			1: bad.equipment[0].legacy_role = true
			2: bad.equipment[0].quantity = 2
			3: bad.equipment[0].item = "ore"
			4: bad.equipment[0].item = "missing"
			5: bad.equipment[0].role = "civilian"
			6: bad.equipment[0].legacy_role = 0
			7: bad.equipment.append(bad.equipment[0].duplicate(true))
			8: bad.equipment[0].key = "other"
			9: bad.equipment[0].name = ""
			10: bad.equipment[0].unknown = 1
			11: bad.equipment = []
		_check(not E.valid(bad) and not E.load_data(bad) and E.definition(E.KNIGHT_KEY).item == "sword",
			"invalid equipment reload rejects atomically %d" % corruption)
	var modern: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
	_check(E.valid(modern) and E.load_data(modern) and E.key_for_role(3) == "halberdier.poleaxe", "shipped modern catalog adds paid melee kit")
	_check(E.items_for(E.KNIGHT_KEY) == [{"slot":"weapon","item":"sword"}], "modern default preserves exact historical sword payment")
	print("%s: equipment catalog (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
