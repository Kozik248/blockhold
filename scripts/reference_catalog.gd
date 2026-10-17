extends RefCounted
## Audit tooling only: read live catalogue/default scenes, never change gameplay.
const C = preload("res://scripts/block_catalog.gd")
const Equipment = preload("res://scripts/equipment_catalog.gd")
const INPUT := "res://data/castle_story_reference.json"
const FIELDS := {
	"block": ["dimensions", "geometry", "build_cost", "hp", "salvage", "support", "worker_access"],
	"resource": ["source", "drop_count", "carry_count", "stack_count", "death_return"],
	"recipe": ["inputs", "outputs", "seconds", "station", "cancellation", "production_modes"],
	"unit": ["hp", "armor", "speed", "damage", "range", "cadence", "ammo", "regeneration"],
	"enemy": ["hp", "speed", "damage", "cadence", "building_damage", "targeting", "loot"],
	"crystal": ["hp", "summon_cost", "summon_seconds", "energy", "population_limit", "capture"],
	"system": ["behavior", "parameters", "input", "save_load"]}

static func _record(id: String, name: String, kind: String, values: Dictionary,
		paths: Array, acceptance: String, facts: Array = []) -> Dictionary:
	var measurements := {}
	for field: String in FIELDS[kind]:
		measurements[field] = {"status": "do_pomiaru", "value": null, "evidence": []}
	return {"id": id, "name": name, "kind": kind,
		"blockhold": {"origin": "runtime_configuration_read" if not values.is_empty() else "not_implemented",
			"values": values, "source_paths": paths},
		"reference": {"target_version": "1.1.10a", "measurements": measurements, "historical_facts": facts},
		"acceptance": acceptance}

static func _vector(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func build() -> Dictionary:
	var inputs: Variant = JSON.parse_string(FileAccess.get_file_as_string(INPUT))
	if not inputs is Dictionary or inputs.get("schema_version") != 1:
		return {}
	C.reload_defaults()
	var records: Array[Dictionary] = []
	var ids := C.BUILDABLE_IDS.duplicate()
	ids.sort()
	for id: int in ids:
		var type := id as C.BlockType
		var definition := C.definition(type)
		var dimensions := C.dimensions(type)
		var boxes: Array = []
		for box: AABB in C.geometry_boxes(type):
			boxes.append({"position": _vector(box.position), "size": _vector(box.size)})
		var path: String = C.get_scene(type).resource_path
		records.append(_record("BH-BLOCK-%d" % id, C.display_name(type), "block",
			{"byte_id": id, "dimensions": [dimensions.x, dimensions.y, dimensions.z], "geometry": boxes,
			"build_cost": C.build_materials(type), "rotations": C.ROTATION_COUNT,
			"functional": C.is_functional(type), "navigation_obstacle": C.navigation_obstacle(type),
			"hp_model": null}, [path, "res://scripts/block_definition.gd"],
			"Obróć cztery razy; sprawdź obrys, kolizję, koszt, dostęp i odzysk po rozbiórce/odczycie.",
			["H-STOCKPILE"] if id == C.BlockType.STOCKPILE else []))
		if not C.craft_inputs(type).is_empty():
			records.append(_record("BH-RECIPE-%d" % id, C.craft_text(type), "recipe",
				{"station_byte_id": id, "inputs": C.craft_inputs(type),
				"output_byte_id": int(C.craft_output_material(type)), "output_count": C.craft_output_count(type),
				"seconds": C.craft_seconds(type) if C.craft_work_units(type) == 0 else null, "work_units": C.craft_work_units(type) if C.craft_work_units(type) > 0 else null, "recipe_key": str(definition.get("recipe_key", ""))},
				[path, "res://scripts/economy_catalog.gd", "res://data/economy_catalog.json"],
				"Dostarcz składniki; zmierz czas, policz wynik i zwrot po anulowaniu oraz odczycie."))
	var names := {1: "Ziemia — zgodność dawnych zapisów", 2: "Kamień", 3: "Ruda", 4: "Historyczny złoty blok",
		5: "Kłoda", 6: "Deska", 7: "Miecz"}
	for id: int in names:
		var shape := C.resource_shape(id as C.BlockType) as BoxShape3D
		records.append(_record("BH-RESOURCE-%d" % id, names[id], "resource",
			{"byte_id": id, "normal_economy": id in C.RESOURCE_TO_MATERIAL, "shape_size": _vector(shape.size),
			"stack_count": WarehouseInventory.MAX_STACK_SIZE, "resource_key": C.Economy.key_for_material(id)},
			["res://scripts/block_catalog.gd", "res://scripts/warehouse_inventory.gd", "res://scripts/economy_catalog.gd", "res://data/economy_catalog.json"],
			"Policz źródło/drop, transport, stos i zwrot po śmierci, pełnym magazynie oraz odczycie."))
	var worker := load("res://scenes/worker.tscn").instantiate() as WorkerAI
	for knight: bool in [false, true]:
		records.append(_record("BH-KNIGHT" if knight else "BH-CIVILIAN", "Rycerz" if knight else "Cywil", "unit",
			{"max_health": worker.max_health, "move_speed": worker.move_speed,
			"damage": worker.knight_damage if knight else null,
			"attack_seconds": worker.knight_attack_seconds if knight else null,
			"sense_radius": worker.knight_sense_radius if knight else null, "armor_model": null,
			"equipment_key": Equipment.KNIGHT_KEY if knight else "",
			"equipment_item": Equipment.definition(Equipment.KNIGHT_KEY).item if knight else "",
			"equipment_quantity": Equipment.definition(Equipment.KNIGHT_KEY).quantity if knight else 0},
			["res://scenes/worker.tscn", "res://scripts/worker_ai.gd", "res://scripts/equipment_catalog.gd", "res://data/equipment_catalog.json"],
			"Zmierz marsz, rolę i starcie; sprawdź koszt wyposażenia i powrót do pracy.", ["H-CLASSES"] if knight else []))
	worker.free()
	var enemy := load("res://scenes/enemy.tscn").instantiate() as EnemyAI
	records.append(_record("BH-ENEMY", "Przeciwnik prototypu", "enemy",
		{"max_health": enemy.max_health, "move_speed": enemy.move_speed, "melee_damage": enemy.melee_damage,
		"melee_seconds": enemy.melee_attack_seconds, "wall_seconds": enemy.wall_attack_seconds,
		"crystal_damage": enemy.crystal_damage, "crystal_seconds": enemy.crystal_attack_seconds},
		["res://scenes/enemy.tscn", "res://scripts/enemy_ai.gd"], "Zmierz ruch, starcie, przebicie muru i atak Kryształu."))
	enemy.free()
	var crystal := HomeCrystal.new()
	records.append(_record("BH-CRYSTAL", "Kryształ prototypu — domyślne ustawienia skryptu", "crystal",
		{"max_health": crystal.max_health, "emergency_seconds": crystal.emergency_seconds,
		"summon_seconds": HomeCrystal.SUMMON_SECONDS}, ["res://scripts/home_crystal.gd"],
		"Policz koszt przywołania, zmierz rytuał i ratunek po utracie cywilów; sprawdź przejęcie i wynik."))
	crystal.free()
	for planned: Dictionary in inputs.planned_records:
		var record := _record(planned.id, planned.name, planned.kind, {}, [],
			"Na referencji 1.1.10a uzupełnij każde pole pomiaru; następnie odtwórz zachowanie i zapis/odczyt w Blockhold.", planned.facts)
		record.reference.existence_source = planned.source_id
		record.blockhold.origin = "reference_inventory"
		if planned.id == "CS-KNIGHT":
			record.blockhold.related_prototype = "BH-KNIGHT"
		if planned.id == "CS-RICKETY": record.blockhold.related_prototype = "BH-BLOCK-240"
		records.append(record)
	var fingerprints := {}
	for record: Dictionary in records:
		for path: String in record.blockhold.source_paths:
			fingerprints[path] = FileAccess.get_sha256(path)
	fingerprints[INPUT] = FileAccess.get_sha256(INPUT)
	fingerprints[C.DEFAULT_CATALOG] = FileAccess.get_sha256(C.DEFAULT_CATALOG)
	fingerprints["res://scripts/reference_catalog.gd"] = FileAccess.get_sha256("res://scripts/reference_catalog.gd")
	return {"schema_version": 1, "target_version": inputs.target_version, "checked_on": inputs.checked_on,
		"engine": Engine.get_version_info().string, "sources": inputs.sources,
		"historical_facts": inputs.historical_facts, "source_sha256": fingerprints, "records": records,
		"scope": "Katalog aktualnego prototypu i wybranych nazw potwierdzonych w komunikatach; pełny katalog referencji nadal otwarty."}

static func validate(data: Dictionary) -> bool:
	if data.get("schema_version") != 1 or data.get("target_version") != "1.1.10a" \
			or not data.get("sources") is Array or not data.get("historical_facts") is Array or not data.get("records") is Array:
		return false
	var sources := {}
	for source: Variant in data.sources:
		if not source is Dictionary or not source.get("id") is String or sources.has(source.id) \
				or not source.get("url") is String or not source.url.begins_with("https://") \
				or not source.get("article") is String or not source.get("version") is String:
			return false
		sources[source.id] = true
	var facts := {}
	for fact: Variant in data.historical_facts:
		if not fact is Dictionary or not fact.get("id") is String or fact.id.is_empty() \
				or facts.has(fact.id) or not sources.has(fact.get("source_id")) \
				or not fact.get("locator") is String or not fact.get("values") is Dictionary:
			return false
		facts[fact.id] = true
	var seen := {}
	for record: Variant in data.records:
		if not record is Dictionary or not record.get("id") is String or record.id.is_empty() \
				or not record.get("name") is String or seen.has(record.id) or not FIELDS.has(record.get("kind")) \
				or not record.get("blockhold") is Dictionary or not record.get("reference") is Dictionary \
				or not record.get("acceptance") is String or record.acceptance.is_empty():
			return false
		if not record.blockhold.get("values") is Dictionary or not record.blockhold.get("source_paths") is Array \
				or record.blockhold.get("origin") not in ["runtime_configuration_read", "not_implemented", "reference_inventory"]:
			return false
		seen[record.id] = true
		var ref: Dictionary = record.reference
		if ref.get("target_version") != data.target_version or not ref.get("measurements") is Dictionary \
				or ref.measurements.size() != FIELDS[record.kind].size() or not ref.get("historical_facts") is Array:
			return false
		if ref.has("existence_source") and not sources.has(ref.existence_source):
			return false
		for fact: Variant in ref.historical_facts:
			if not facts.has(fact):
				return false
		for field: String in FIELDS[record.kind]:
			var measurement: Variant = ref.measurements.get(field)
			if not measurement is Dictionary or measurement.size() != 3 or measurement.get("status") != "do_pomiaru" \
					or not measurement.has("value") or measurement.value != null or measurement.get("evidence") != []:
				return false # No approved target observations exist in this initial catalogue.
	for record: Dictionary in data.records:
		if record.blockhold.has("related_prototype") and not seen.has(record.blockhold.related_prototype):
			return false
	return not seen.is_empty()

static func markdown(data: Dictionary) -> String:
	var text := "# Katalog parametrów — punkt startowy M0\n\n"
	text += "Odczyt konfiguracji Blockhold; nie jest pomiarem zachowania Castle Story. Cel: 1.1.10a.\n\n"
	text += "Pełne dane, receptury, geometria i odciski źródeł: [JSON](reference-catalog.json).\n\n"
	text += "Obrys jest podany w komórkach siatki 1 m; rozmiary kolizji w metrach. Numery materiałów oznaczają trwałe byte_id rekordów BH-RESOURCE.\n\n"
	text += "| ID | Obiekt | Dane Blockhold (JSON) | Pola referencji do pomiaru |\n|---|---|---|---|\n"
	for record: Dictionary in data.records:
		text += "| %s | %s | %s | %s |\n" % [record.id, record.name,
			JSON.stringify(record.blockhold.values), ", ".join(FIELDS[record.kind])]
	text += "\n## Dowody historyczne\n\nWartości komunikatów pozostają w historical_facts; nie zatwierdzają parametrów wersji docelowej.\n\n"
	for source: Dictionary in data.sources:
		text += "- %s: [%s](%s), %s; wersja %s.\n" % [source.id, source.article, source.url, source.published_on, source.version]
	return text
