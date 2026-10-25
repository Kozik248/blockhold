extends SceneTree
const Catalog = preload("res://scripts/system/reference_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	var data := Catalog.build()
	_check(Catalog.validate(data), "extracted catalogue satisfies provenance schema")
	_check(data.records.size() == 92, "current prototype including Loom and Workbench products and named reference inventory covered")
	var records := {}
	for record: Dictionary in data.records:
		records[record.id] = record
	var blocks := 0
	var recipes := 0
	for record: Dictionary in data.records:
		if record.id.begins_with("BH-BLOCK-"):
			blocks += 1
			_check(record.blockhold.values.dimensions.size() == 3 and not record.blockhold.values.geometry.is_empty(),
				"prefab record includes footprint and physical geometry")
		if record.id.begins_with("BH-RECIPE-"):
			recipes += 1
	_check(blocks == C.BUILDABLE_IDS.size() and recipes == 20, "every active prefab and recipe has a record")
	for pair: Array in [["BH-RECIPE-200", "loom.fabric", 210], ["BH-RECIPE-200-loom.rope", "loom.rope", 209]]:
		var values: Dictionary = records.get(pair[0], {}).get("blockhold", {}).get("values", {})
		_check(values.get("recipe_key") == pair[1] and values.get("inputs") == [208,208,208,208,208,208,208,208,208,208] and values.get("output_byte_id") == pair[2] and values.get("output_count") == 1 and values.get("work_units") == 10 and values.get("seconds", -1) == null, "both Loom products retain quantities and work units without invented seconds")
	for material: int in [208,209,210]:
		var values: Dictionary = records.get("BH-RESOURCE-%d" % material, {}).get("blockhold", {}).get("values", {})
		_check(values.get("byte_id") == material and values.get("resource_key") == C.Economy.key_for_material(material) and values.get("normal_economy") == true, "new canonical resource appears in prototype inventory without reference measurements")
	_check(records["BH-BLOCK-14"].blockhold.values.build_cost == [2, 2], "forge receipt comes from the actual scene catalogue")
	_check(records["BH-RECIPE-13"].blockhold.values.inputs == [5]
		and records["BH-RECIPE-13"].blockhold.values.output_byte_id == 6, "plank recipe reads actual material byte IDs")
	_check(not records["BH-RESOURCE-1"].blockhold.values.normal_economy
		and records["BH-RESOURCE-5"].blockhold.values.normal_economy, "legacy resource compatibility is distinguished from normal economy")
	_check(records["BH-RESOURCE-5"].blockhold.values.stack_count == WarehouseInventory.MAX_STACK_SIZE,
		"stock capacity reads the implementation constant")
	_check(data.source_sha256["res://scripts/economy/block_catalog.gd"] == FileAccess.get_sha256("res://scripts/economy/block_catalog.gd"),
		"artifact carries a fingerprint of the configuration source")
	_check(data.records == Catalog.build().records, "repeated extraction preserves record IDs and values")
	_check(records["CS-KNIGHT"].blockhold.related_prototype == "BH-KNIGHT"
		and records["CS-KNIGHT"].reference.measurements.hp.value == null,
		"prototype counterpart is linked without promoting its stats to reference measurements")
	_check(records["BH-BLOCK-240"].blockhold.values.build_cost == [6, 6, 6]
		and records["CS-RICKETY"].blockhold.related_prototype == "BH-BLOCK-240"
		and records["CS-RICKETY"].reference.measurements.hp.value == null, "wooden gate has three-plank receipt without inventing reference HP")
	var bad := data.duplicate(true)
	bad.records.append(bad.records[0].duplicate(true))
	_check(not Catalog.validate(bad), "duplicate record identity rejects")
	bad = data.duplicate(true)
	bad.records[0].reference.measurements.hp = {"status": "verified", "value": 100, "evidence": []}
	_check(not Catalog.validate(bad), "an unobserved target number cannot masquerade as a verified measurement")
	bad = data.duplicate(true)
	bad.records[0].reference.measurements.hp.value = 100
	_check(not Catalog.validate(bad), "prototype values cannot silently populate unknown reference fields")
	bad = data.duplicate(true)
	bad.records[0].reference.measurements.erase("hp")
	_check(not Catalog.validate(bad), "missing mandatory observation field rejects")
	bad = data.duplicate(true)
	bad.records[0].reference.measurements.invented_stat = {"status": "verified", "value": 99, "evidence": []}
	_check(not Catalog.validate(bad), "unknown target field cannot bypass observation validation")
	bad = data.duplicate(true)
	bad.historical_facts[0].source_id = "UNKNOWN"
	_check(not Catalog.validate(bad), "historical fact must refer to a known primary source")
	bad = data.duplicate(true)
	bad.records[0].reference.historical_facts = ["UNKNOWN"]
	_check(not Catalog.validate(bad), "unknown historical fact link rejects")
	bad = data.duplicate(true)
	bad.records[0].erase("id")
	_check(not Catalog.validate(bad), "missing record ID rejects without a script error")
	var serialized := JSON.stringify(data)
	_check(Catalog.validate(JSON.parse_string(serialized)), "plain JSON round trip preserves provenance validation")
	for extension: String in ["json", "md"]:
		var path := "user://reference-catalog." + extension
		var file := FileAccess.open(path, FileAccess.WRITE)
		var open_error: int = FileAccess.get_open_error()
		_check(file != null, "isolated artifact output can be opened: %s (error=%d)" % [path,open_error])
		if file != null:
			var encoded := JSON.stringify(data, "\t") if extension == "json" else Catalog.markdown(data)
			file.store_string(encoded)
			file.flush()
			_check(file.get_error() == OK,"isolated artifact flush succeeds: " + extension)
			file.close()
			_check(FileAccess.get_file_as_string(path) == encoded,"fresh artifact bytes match this extraction: " + extension)
	_check(Catalog.validate(JSON.parse_string(FileAccess.get_file_as_string("user://reference-catalog.json"))),
		"saved artifact remains readable and validated")
	print("%s: reference catalogue (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
