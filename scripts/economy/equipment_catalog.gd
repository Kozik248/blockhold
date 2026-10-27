extends RefCounted
## Equipment definitions own semantic keys; voxel material IDs are only a bridge.
const SOURCE := "res://data/equipment_catalog.json"
const KNIGHT_KEY := "knight.sword"
const AMMUNITION_SLOTS := ["ammunition","ammunition_2","ammunition_3","ammunition_4"]
const Economy = preload("res://scripts/economy/economy_catalog.gd")
const Roles = preload("res://scripts/ai/worker_role.gd")
const ProjectileProfile = preload("res://scripts/combat/projectile_profile.gd")
static var revision := 0
static var _loaded := false
static var _definitions: Dictionary = {}
static var _roles: Dictionary = {}
static var _item_health: Dictionary = {}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != (3 if Economy._whole(data.get("version"),3,6) else 2) or not Economy._whole(data.get("version"), 1, 6) \
			or not data.get("equipment") is Array or data.equipment.is_empty() or data.equipment.size() > 32: return false
	var keys: Dictionary = {}
	var roles: Dictionary = {}
	var items: Dictionary = {}
	var modern: bool = int(data.version) >= 2
	if int(data.version) >= 3 and not _valid_item_health(data.get("item_health")): return false
	for entry: Variant in data.equipment:
		if not entry is Dictionary or entry.size() != (6 if int(data.version) >= 5 and entry.has("projectile") else (5 if modern else 6)) or not entry.get("key") is String \
				or entry.key.is_empty() or entry.key.length() > 64 or keys.has(entry.key) \
				or not entry.get("name") is String or entry.name.strip_edges().is_empty() or entry.name.length() > 64 \
				or not entry.get("role") is String or entry.role.is_empty() or entry.role.length() > 32 \
				or not Economy._whole(entry.get("legacy_role"), 1, 255) : return false
		if modern:
			var role_id := int(entry.legacy_role)
			if int(data.version) < 4 and (entry.role != "knight" or role_id != 1): return false
			if not Roles.is_equippable(role_id) or entry.role != Roles.semantic_key(role_id) or not _valid_items(entry.get("items"),role_id,int(data.version)): return false
			if Roles.is_ranged(role_id):
				if int(data.version) < 5 or not ProjectileProfile.valid(entry.get("projectile")) or not _ranged_items(entry.items,data.get("item_health",{})): return false
			elif entry.has("projectile"): return false
		else:
			if entry.role != "knight" or int(entry.legacy_role) != 1 or not entry.get("item") is String or items.has(entry.item) or Economy.resource(entry.item).get("kind", "") != "equipment" \
					or roles.has(int(entry.legacy_role)) or not Economy._whole(entry.get("quantity"),1,1): return false
		keys[entry.key] = entry
		roles[int(entry.legacy_role)] = true
		if not modern: items[entry.item] = true
	# Version one migrates the existing single-sword knight without changing cost.
	var knight: Dictionary = keys.get(KNIGHT_KEY, {})
	if knight.is_empty() or knight.role != "knight" or int(knight.legacy_role) != 1: return false
	return knight.items == [{"slot":"weapon","item":"sword"}] if modern else knight.item == "sword"

static func load_data(data: Variant) -> bool:
	if not valid(data): return false
	var definitions: Dictionary = {}
	var roles: Dictionary = {}
	for raw: Dictionary in data.equipment:
		var definition := raw.duplicate(true)
		definition.legacy_role = int(raw.legacy_role)
		if definition.has("quantity"): definition.quantity = int(raw.quantity)
		definitions[definition.key] = definition
		if definition.key == KNIGHT_KEY or not roles.has(definition.legacy_role): roles[definition.legacy_role] = definition.key
	_definitions = definitions
	_roles = roles
	_item_health = data.get("item_health",{}).duplicate(true)
	_loaded = true
	revision += 1
	return true

static func _ensure() -> void:
	if _loaded: return
	if not load_data(JSON.parse_string(FileAccess.get_file_as_string(SOURCE))):
		push_error("Invalid equipment catalog: " + SOURCE)

static func definition(key: String) -> Dictionary:
	_ensure()
	return _definitions.get(key, {}).duplicate(true)

static func key_for_role(role: int) -> String:
	_ensure()
	return String(_roles.get(role, ""))

static func material_for(key: String) -> int:
	_ensure()
	var items := items_for(key)
	return Economy.material_for_key(String(items[0].item)) if not items.is_empty() else 0

static func _valid_items(value: Variant, role_id: int = 1, catalog_version: int = 5) -> bool:
	if not value is Array or value.is_empty() or value.size() > 8: return false
	var slots: Dictionary = {}
	for entry: Variant in value:
		if not entry is Dictionary or entry.size() != 2 or not entry.get("slot") is String \
				or (entry.slot not in ["weapon","off_hand","head","body","back","accessory_1","accessory_2","ammunition"] and (catalog_version < 6 or entry.slot not in AMMUNITION_SLOTS)) \
				or slots.has(entry.slot) or not entry.get("item") is String \
				or Economy.resource(entry.item).get("kind","") != "equipment": return false
		slots[entry.slot] = true
	return value[0].slot == "weapon" and (role_id != 1 or value[0].item == "sword")

static func items_for(key: String) -> Array:
	var value := definition(key)
	if value.is_empty(): return []
	return value.items.duplicate(true) if value.has("items") else [{"slot":"weapon","item":value.item}]

static func _valid_item_health(value: Variant) -> bool:
	if not value is Dictionary or value.size() > 32: return false
	for key: Variant in value:
		if not key is String or Economy.resource(key).get("kind","") != "equipment" or not Economy._whole(value[key],0,1000): return false
		if key == "sword" and value[key] != 0: return false # The legacy one-sword cost and HP remain locked.
	return true

static func health_bonus_for(manifest: Dictionary) -> int:
	_ensure()
	var result := 0
	for item: Dictionary in manifest.get("items",[]): result += int(_item_health.get(item.item,0))
	return result

static func all_definitions() -> Array[Dictionary]:
	_ensure()
	var result: Array[Dictionary] = []
	var keys := _definitions.keys()
	keys.sort()
	for key: String in keys: result.append(_definitions[key].duplicate(true))
	return result


static func _ranged_items(items: Array, health: Dictionary) -> bool:
	var found := false
	for item: Dictionary in items:
		if is_ammunition_slot(item.slot):
			found = true
			if int(health.get(item.item,0)) != 0: return false
	return found

static func projectile_profile(key: String) -> Dictionary:
	return definition(key).get("projectile",{}).duplicate(true)

static func is_ammunition_slot(slot: String) -> bool:
	return slot in AMMUNITION_SLOTS
