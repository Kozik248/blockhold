extends RefCounted
## Pure manifest contract; alias IDs are counted once, never allocated here.
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Economy = preload("res://scripts/economy/economy_catalog.gd")
static func create(key: String, items: Array = []) -> Dictionary:
	return {"version":1,"key":key,"items":items.duplicate(true)}
static func valid(value: Variant, complete: bool = false) -> bool:
	if not value is Dictionary or value.size() != 3 or not value.get("version") is int or value.version != 1 \
			or not value.get("key") is String or not value.get("items") is Array: return false
	var expected := Equipment.items_for(value.key)
	if expected.is_empty() or value.items.size() > expected.size() or complete and value.items.size() != expected.size(): return false
	var seen: Dictionary = {}
	var ids: Dictionary = {}
	for item: Variant in value.items:
		if not item is Dictionary or item.size() != 3 or not item.get("slot") is String or seen.has(item.slot) \
				or not item.get("item") is String or not item.get("resource_id") is int \
				or item.resource_id < 1 or item.resource_id > 9007199254740991 or ids.has(item.resource_id): return false
		var matches := false
		for wanted: Dictionary in expected:
			if wanted.slot == item.slot and wanted.item == item.item: matches = true
		if not matches: return false
		seen[item.slot] = true
		ids[item.resource_id] = true
	return true
static func weapon_id(value: Dictionary) -> int:
	for item: Dictionary in value.get("items",[]):
		if item.slot == "weapon": return int(item.resource_id)
	return 0
static func next_item(value: Dictionary) -> Dictionary:
	for wanted: Dictionary in Equipment.items_for(value.key):
		var found := false
		for owned: Dictionary in value.items:
			if owned.slot == wanted.slot: found = true
		if not found: return wanted.duplicate(true)
	return {}
static func material(item: Dictionary) -> int:
	return Economy.material_for_key(String(item.get("item","")))


## A fired physical round leaves its slot; all durable gear remains mandatory.
## Racks still require valid(..., true) before any equipment transfer.
static func valid_owned(value: Variant) -> bool:
	if not valid(value,false): return false
	if Equipment.projectile_profile(value.key).is_empty(): return valid(value,true)
	for wanted: Dictionary in Equipment.items_for(value.key):
		if Equipment.is_ammunition_slot(wanted.slot): continue
		var present := false
		for item: Dictionary in value.items:
			if item.slot == wanted.slot: present = true
		if not present: return false
	return weapon_id(value) > 0

## Canonical slot order makes the next paid round independent of saved array order.
static func next_ammunition(value: Dictionary) -> Dictionary:
	for slot:String in Equipment.AMMUNITION_SLOTS:
		for item:Dictionary in value.get("items",[]):
			if item.slot == slot:return item.duplicate(true)
	return {}
static func ammunition_count(value: Dictionary) -> int:
	var count := 0
	for item:Dictionary in value.get("items",[]):
		if Equipment.is_ammunition_slot(item.slot):count += 1
	return count
