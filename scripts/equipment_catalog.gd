extends RefCounted
## Equipment definitions own semantic keys; voxel material IDs are only a bridge.
const SOURCE := "res://data/equipment_catalog.json"
const KNIGHT_KEY := "knight.sword"
const Economy = preload("res://scripts/economy_catalog.gd")
static var _loaded := false
static var _definitions: Dictionary = {}
static var _roles: Dictionary = {}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 2 or not Economy._whole(data.get("version"), 1, 1) \
			or not data.get("equipment") is Array or data.equipment.is_empty() or data.equipment.size() > 32: return false
	var keys: Dictionary = {}
	var roles: Dictionary = {}
	var items: Dictionary = {}
	for entry: Variant in data.equipment:
		if not entry is Dictionary or entry.size() != 6 or not entry.get("key") is String \
				or entry.key.is_empty() or entry.key.length() > 64 or keys.has(entry.key) \
				or not entry.get("name") is String or entry.name.strip_edges().is_empty() or entry.name.length() > 64 \
				or not entry.get("item") is String or items.has(entry.item) \
				or Economy.resource(entry.item).get("kind", "") != "equipment" \
				or not entry.get("role") is String or entry.role.is_empty() or entry.role.length() > 32 \
				or not Economy._whole(entry.get("legacy_role"), 1, 255) or roles.has(int(entry.legacy_role)) \
				or not Economy._whole(entry.get("quantity"), 1, 1): return false
		keys[entry.key] = entry
		roles[int(entry.legacy_role)] = true
		items[entry.item] = true
	# Version one migrates the existing single-sword knight without changing cost.
	var knight: Dictionary = keys.get(KNIGHT_KEY, {})
	return not knight.is_empty() and knight.item == "sword" and knight.role == "knight" and int(knight.legacy_role) == 1

static func load_data(data: Variant) -> bool:
	if not valid(data): return false
	var definitions: Dictionary = {}
	var roles: Dictionary = {}
	for raw: Dictionary in data.equipment:
		var definition := raw.duplicate(true)
		definition.legacy_role = int(raw.legacy_role)
		definition.quantity = int(raw.quantity)
		definitions[definition.key] = definition
		roles[definition.legacy_role] = definition.key
	_definitions = definitions
	_roles = roles
	_loaded = true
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
	return Economy.material_for_key(String(_definitions.get(key, {}).get("item", "")))
