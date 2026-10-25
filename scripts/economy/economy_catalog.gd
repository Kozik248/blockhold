extends RefCounted
## Independent material/item/recipe definitions. Integer IDs are a legacy bridge.
const SOURCE := "res://data/economy_catalog.json"
const VERSION := 1
const MAX_RECIPE_INPUTS := 64
const MAX_BUILD_INPUTS := 64
const CONSTRUCTION_MATERIALS_VERSION := 1
const CORE_IDS := {"stone": 2, "ore": 3, "wood_log": 5, "wood_plank": 6, "sword": 7}
const CORE_KINDS := {"stone": "raw", "ore": "raw", "wood_log": "raw", "wood_plank": "processed", "sword": "equipment"}
static var _loaded := false
static var _resources: Dictionary = {}
static var _aliases: Dictionary = {}
static var _groups: Dictionary = {}
static var _recipes: Dictionary = {}
static var _bundles: Dictionary = {}
static var revision := 0

static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high and float(value) == floorf(float(value))

static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != (4 if data.has("bundles") else 3) or not _whole(data.get("version"), VERSION, VERSION) \
			or not data.get("resources") is Array or data.resources.size() < 5 or data.resources.size() > 32 \
			or not data.get("recipes") is Array or data.recipes.size() > 256:
		return false
	var keys: Dictionary = {}
	var aliases: Dictionary = {}
	var groups: Dictionary = {}
	for entry: Variant in data.resources:
		if not entry is Dictionary or entry.size() != 7 or not entry.get("key") is String \
				or entry.key.strip_edges().is_empty() or entry.key.length() > 64 or keys.has(entry.key) \
				or not _whole(entry.get("legacy_id"), 1, 239) or not entry.get("name") is String \
				or entry.name.strip_edges().is_empty() or entry.name.length() > 64 \
				or not entry.get("aliases") is Array or entry.aliases.is_empty() or entry.aliases.size() > 7 \
				or not _whole(entry.get("stack_group"), 0, 31) or groups.has(int(entry.stack_group)) \
				or entry.get("kind") not in ["raw", "processed", "equipment"] \
				or not entry.get("collider_size") is Array or entry.collider_size.size() != 3:
			return false
		if CORE_IDS.has(entry.key):
			if int(entry.legacy_id) != int(CORE_IDS[entry.key]) or entry.kind != CORE_KINDS[entry.key] \
					or int(entry.stack_group) != [2,3,5,6,7].find(int(entry.legacy_id)):
				return false
		elif not _whole(entry.legacy_id,16,239) or entry.stack_group < 5 or entry.aliases != [entry.legacy_id]:
			return false # Extension IDs never reinterpret terrain/legacy slots or gate states.
		keys[entry.key] = true
		groups[int(entry.stack_group)] = true
		for size: Variant in entry.collider_size:
			if not (size is int or size is float) or not is_finite(float(size)) or size <= 0.0 or size > 1.0:
				return false
		if entry.legacy_id not in entry.aliases:
			return false
		for alias: Variant in entry.aliases:
			if not _whole(alias, 1, 239) or aliases.has(int(alias)):
				return false
			aliases[int(alias)] = entry.key
	# Dirt/gold PoC aliases retain their old physical groups and saved integers.
	for material: int in [1,2,3,4,5,6,7]:
		if aliases.get(material, "") != {1:"stone",2:"stone",3:"ore",4:"ore",5:"wood_log",6:"wood_plank",7:"sword"}[material]:
			return false
	for key: String in CORE_IDS:
		if not keys.has(key): return false
	for group in range(data.resources.size()):
		if not groups.has(group):
			return false
	var recipe_keys: Dictionary = {}
	var stations: Dictionary = {}
	for recipe: Variant in data.recipes:
		if not recipe is Dictionary or recipe.size() != 7 or not recipe.get("key") is String \
				or recipe.key.is_empty() or recipe.key.length() > 64 or recipe_keys.has(recipe.key) \
				or not _whole(recipe.get("version"), 1, 3) or not _whole(recipe.get("station_block"), 1, 255) \
				or not recipe.get("station_scene") is String \
				or not recipe.station_scene.begins_with("res://scenes/") or not recipe.station_scene.ends_with(".tscn") \
				or ".." in recipe.station_scene or not recipe.get("inputs") is Array or recipe.inputs.is_empty() \
				or recipe.inputs.size() > 16 or not recipe.get("outputs") is Array or recipe.outputs.size() != 1 \
				or not _valid_recipe_work(recipe):
			return false
		if aliases.has(int(recipe.station_block)): return false
		# One physical station may offer several recipes, but its byte ID must
		# always refer to the same prefab. Array order defines the legacy default.
		if stations.has(int(recipe.station_block)) and stations[int(recipe.station_block)] != recipe.station_scene:
			return false
		var total := 0
		for items_group: Array in [[recipe.inputs, MAX_RECIPE_INPUTS], [recipe.outputs, 16]]:
			for item: Variant in items_group[0]:
				if (not item is Dictionary or item.size() != 2 or not item.get("resource") is String or not keys.has(item.resource)
						or not _whole(item.get("quantity"), 1, int(items_group[1]))):
					return false
		for item: Dictionary in recipe.inputs:
			total += int(item.quantity)
		if total > MAX_RECIPE_INPUTS:
			return false
		recipe_keys[recipe.key] = true
		stations[int(recipe.station_block)] = recipe.station_scene
	if not recipe_keys.has("carpentry.planks") or not recipe_keys.has("forge.sword"):
		return false
	# This migration keeps the original two recipes exactly; rebalance/new chains
	# need a subsequent recipe version and an explicit save migration.
	for recipe: Dictionary in data.recipes:
		if recipe.key == "carpentry.planks":
			if recipe.version != 1 or int(recipe.station_block) != 13 or recipe.station_scene != "res://scenes/blocks/chopping_block.tscn" \
					or recipe.inputs.size() != 1 or recipe.inputs[0].resource != "wood_log" or int(recipe.inputs[0].quantity) != 1 \
					or recipe.outputs[0].resource != "wood_plank" or int(recipe.outputs[0].quantity) != 2 or float(recipe.work_seconds) != 2.0:
				return false
		elif recipe.key == "forge.sword":
			if recipe.version != 1 or int(recipe.station_block) != 14 or recipe.station_scene != "res://scenes/blocks/forge.tscn" \
					or recipe.inputs.size() != 2 or recipe.inputs[0].resource != "ore" or int(recipe.inputs[0].quantity) != 1 \
					or recipe.inputs[1].resource != "wood_plank" or int(recipe.inputs[1].quantity) != 1 \
					or recipe.outputs[0].resource != "sword" or int(recipe.outputs[0].quantity) != 1 or float(recipe.work_seconds) != 2.0:
				return false
	if data.has("bundles"):
		if not data.bundles is Array or data.bundles.size() > 128: return false
		var bundle_keys: Dictionary = {}
		for bundle: Variant in data.bundles:
			if not bundle is Dictionary or bundle.size() != 3 or not bundle.get("key") is String \
					or bundle.key.strip_edges().is_empty() or bundle.key.length() > 64 or bundle_keys.has(bundle.key) \
					or not bundle.get("name") is String or bundle.name.strip_edges().is_empty() or bundle.name.length() > 64 \
					or not bundle.get("recipes") is Array or bundle.recipes.is_empty() or bundle.recipes.size() > 20:
				return false
			bundle_keys[bundle.key] = true
			var seen: Dictionary = {}
			var count := 0
			var station := -1
			for item: Variant in bundle.recipes:
				if not item is Dictionary or item.size() != 2 or not item.get("recipe_key") is String \
						or not recipe_keys.has(item.recipe_key) or seen.has(item.recipe_key) or not _whole(item.get("batches"),1,20):
					return false
				seen[item.recipe_key] = true
				count += int(item.batches)
				for recipe: Dictionary in data.recipes:
					if recipe.key != item.recipe_key: continue
					if station != -1 and station != int(recipe.station_block): return false
					station = int(recipe.station_block)
			if count > 20: return false

	return true

static func load_data(data: Variant) -> bool:
	if not valid(data):
		return false # Preserve the previous, complete catalog on failed reload.
	var resources: Dictionary = {}
	var aliases: Dictionary = {}
	var groups: Dictionary = {}
	var recipes: Dictionary = {}
	for raw: Dictionary in data.resources:
		var entry := raw.duplicate(true)
		entry.legacy_id = int(raw.legacy_id)
		entry.stack_group = int(raw.stack_group)
		entry.collider_size = Vector3(float(raw.collider_size[0]), float(raw.collider_size[1]), float(raw.collider_size[2]))
		resources[entry.key] = entry
		groups[entry.stack_group] = entry.key
		for alias in raw.aliases:
			aliases[int(alias)] = entry.key
	for raw: Dictionary in data.recipes:
		var recipe := raw.duplicate(true)
		recipe.station_block = int(raw.station_block)
		recipe.version = int(raw.version)
		if recipe.version == 2: recipe.work_units = int(raw.work_units)
		for item: Dictionary in recipe.inputs + recipe.outputs:
			item.quantity = int(item.quantity)
		recipes[recipe.key] = recipe
	_resources = resources
	_aliases = aliases
	_groups = groups
	_recipes = recipes
	_bundles = {}
	for raw: Dictionary in data.get("bundles", []):
		var entry := raw.duplicate(true)
		for item: Dictionary in entry.recipes: item.batches = int(item.batches)
		_bundles[entry.key] = entry
	_loaded = true
	revision += 1
	return true

static func _ensure() -> void:
	if not _loaded:
		if OS.get_thread_caller_id() != OS.get_main_thread_id():
			push_error("Economy catalog initialization requires the main thread.")
			return
		if not load_data(JSON.parse_string(FileAccess.get_file_as_string(SOURCE))):
			push_error("Invalid economy catalog: " + SOURCE)

static func resource(key: String) -> Dictionary:
	_ensure()
	return (_resources.get(key, {}) as Dictionary).duplicate(true)

static func resource_for_material(material: int) -> Dictionary:
	return resource(key_for_material(material))

static func key_for_material(material: int) -> String:
	_ensure()
	return str(_aliases.get(material, ""))

static func material_for_key(key: String) -> int:
	_ensure()
	return int(_resources.get(key, {}).get("legacy_id", 0))

static func stack_group_for_material(material: int) -> int:
	_ensure()
	return int(_resources.get(_aliases.get(material, ""), {}).get("stack_group", 0))

static func name_for_material(material: int) -> String:
	_ensure()
	var definition: Dictionary = _resources.get(_aliases.get(material, ""), {})
	return str(definition.name) if not definition.is_empty() and int(definition.legacy_id) == material else "surowiec"

static func recipe(key: String) -> Dictionary:
	_ensure()
	return (_recipes.get(key, {}) as Dictionary).duplicate(true)

static func recipe_for_station(block: int, scene_path: String) -> Dictionary:
	var choices := recipes_for_station(block, scene_path)
	return choices[0] if not choices.is_empty() else {}

static func recipes_for_station(block: int, scene_path: String) -> Array[Dictionary]:
	_ensure()
	var result: Array[Dictionary] = []
	for definition: Dictionary in _recipes.values():
		if definition.station_block == block and definition.station_scene == scene_path:
			result.append(definition.duplicate(true))
	return result

static func bundle(key: String) -> Dictionary:
	_ensure()
	return (_bundles.get(key, {}) as Dictionary).duplicate(true)

static func bundles_for_station(block: int, scene_path: String) -> Array[Dictionary]:
	_ensure()
	var result: Array[Dictionary] = []
	for definition: Dictionary in _bundles.values():
		var first: Dictionary = _recipes[definition.recipes[0].recipe_key]
		if first.station_block == block and first.station_scene == scene_path:
			result.append(definition.duplicate(true))
	return result

static func legacy_inputs(definition: Dictionary) -> Array[int]:
	var result: Array[int] = []
	for item: Dictionary in definition.get("inputs", []):
		for index in range(int(item.quantity)):
			result.append(material_for_key(item.resource))
	return result

static func header() -> Dictionary:
	return {"version": VERSION}

static func valid_header(value: Variant) -> bool:
	return value is Dictionary and value.size() == 1 and value.get("version") is int and value.version == VERSION

static func valid_material_key(material: Variant, key: Variant) -> bool:
	return material is int and key is String and not key.is_empty() and key == key_for_material(material)

static func key_for_group(group: int) -> String:
	_ensure()
	return str(_groups.get(group,""))

static func group_count() -> int:
	_ensure()
	return _groups.size()

static func material_for_group(group: int) -> int:
	return material_for_key(key_for_group(group))

static func resource_keys() -> Array[String]:
	var result: Array[String] = []
	for group in range(group_count()): result.append(key_for_group(group))
	return result

static func all_group_mask() -> int:
	return (1 << group_count()) - 1

static func augment_snapshot(data: Dictionary) -> void:
	data.economy_catalog = header()
	for body: Dictionary in data.debris:
		body.material_key = key_for_material(int(body.material_id))
	for worker: Dictionary in data.workers:
		worker.carried_material_key = key_for_material(int(worker.carried_material))
	for block: Dictionary in data.block_states:
		var keys: Array[String] = []
		for material: int in block.get("materials", [block.material]):
			keys.append(key_for_material(material))
		block.material_keys = keys
	for stack: Dictionary in data.warehouses:
		stack.stored_key = key_for_group(int(stack.stored_type))
	data.pending_material_keys = {}
	for cell: Vector3i in data.pending_salvage:
		var keys: Array[String] = []
		for material: int in data.pending_salvage[cell]:
			keys.append(key_for_material(material))
		data.pending_material_keys[cell] = keys

static func _material_pair(record: Variant, integer_field: String, key_field: String, required: bool, allow_empty: bool = false) -> bool:
	if not record is Dictionary:
		return false
	if not required and not record.has(key_field):
		return true
	var material: Variant = record.get(integer_field)
	var key: Variant = record.get(key_field)
	if allow_empty and material is int and material == 0:
		return key is String and key.is_empty()
	return valid_material_key(material, key)

static func _material_list(materials: Variant, keys: Variant, maximum: int = 16) -> bool:
	if not materials is Array or not keys is Array or materials.size() != keys.size() or materials.size() > maximum:
		return false
	for index in range(materials.size()):
		if not valid_material_key(materials[index], keys[index]):
			return false
	return true

static func valid_snapshot(data: Dictionary) -> bool:
	if data.has("construction_materials_version") and (not data.construction_materials_version is int or data.construction_materials_version != CONSTRUCTION_MATERIALS_VERSION): return false
	var maximum := MAX_BUILD_INPUTS if data.has("construction_materials_version") else 16
	var required := data.has("economy_catalog")
	if required and not valid_header(data.economy_catalog):
		return false
	for name in ["debris", "workers", "block_states", "warehouses"]:
		if not data.get(name) is Array:
			return false
	for body: Variant in data.debris:
		if not _material_pair(body, "material_id", "material_key", required):
			return false
	for worker: Variant in data.workers:
		if not _material_pair(worker, "carried_material", "carried_material_key", required, true):
			return false
	for block: Variant in data.block_states:
		if not block is Dictionary:
			return false
		if (required or block.has("material_keys")) and not _material_list(block.get("materials", [block.get("material")]), block.get("material_keys"),maximum):
			return false
	for stack: Variant in data.warehouses:
		if not stack is Dictionary:
			return false
		if required or stack.has("stored_key"):
			if not stack.get("stored_type") is int or not stack.get("stored_key") is String \
					or stack.stored_key != key_for_group(stack.stored_type):
				return false
	if required or data.has("pending_material_keys"):
		var originals: Variant = data.get("pending_salvage")
		var keys: Variant = data.get("pending_material_keys")
		if not originals is Dictionary or not keys is Dictionary or originals.size() != keys.size():
			return false
		for cell: Variant in originals:
			if not keys.has(cell) or not _material_list(originals[cell], keys[cell],maximum):
				return false
	return true

static func strip_snapshot_keys(data: Dictionary) -> void:
	# Used by historical fixtures/exporters that deliberately represent legacy data.
	data.erase("economy_catalog")
	data.erase("pending_material_keys")
	for body: Dictionary in data.debris: body.erase("material_key")
	for worker: Dictionary in data.workers: worker.erase("carried_material_key")
	for block: Dictionary in data.block_states: block.erase("material_keys")
	for stack: Dictionary in data.warehouses: stack.erase("stored_key")

static func _valid_recipe_work(recipe: Dictionary) -> bool:
	if recipe.get("version") == 3:
		if recipe.has("work_units") or recipe.has("work_seconds") or not recipe.get("processing") is Dictionary: return false
		var profile: Dictionary = recipe.processing
		if profile.size() != 4 or profile.get("kind") != "heat" or not profile.get("fuel_resource") is String: return false
		if not preload("res://scripts/economy/heat_process.gd").valid_profile({"version":1,"units":profile.get("units"),"seconds_per_unit":profile.get("seconds_per_unit")}): return false
		var fuel_entries := 0
		var cold_entries := 0
		for item: Variant in recipe.get("inputs",[]):
			if not item is Dictionary: return false
			if item.get("resource") == profile.fuel_resource:
				if not _whole(item.get("quantity"),1,MAX_RECIPE_INPUTS) or item.quantity != profile.units: return false
				fuel_entries += 1
			else: cold_entries += 1
		return fuel_entries == 1 and cold_entries > 0
	if recipe.get("version") == 2:
		return not recipe.has("processing") and recipe.has("work_units") and not recipe.has("work_seconds") and _whole(recipe.work_units,1,10000)
	return not recipe.has("processing") and not recipe.has("work_units") and (recipe.get("work_seconds") is float or recipe.get("work_seconds") is int) and is_finite(float(recipe.work_seconds)) and recipe.work_seconds > 0.0 and recipe.work_seconds <= 300.0
