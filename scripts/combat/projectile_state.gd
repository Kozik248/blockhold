extends RefCounted
## Pure checkpoint validation before world teardown; IDs share the existing ledger.
const Profile = preload("res://scripts/combat/projectile_profile.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const DIMENSIONS := Vector3(128,64,128)
const MAX_SHOTS := 256
static func whole(value: Variant, low: int, high: int) -> bool: return value is int and value >= low and value <= high
static func vector(value: Variant) -> bool: return value is Vector3 and value.is_finite()
static func valid(data: Dictionary, header: Variant, seen: Dictionary) -> bool:
	if not data.has("projectile_state_version"): return not data.has("projectiles")
	if not whole(data.projectile_state_version,1,1) or not header is Dictionary or not whole(header.get("version"),5,5) or not data.get("projectiles") is Array or data.projectiles.size() > MAX_SHOTS: return false
	for item: Variant in data.projectiles:
		if not item is Dictionary or item.size() != 9 or not whole(item.get("resource_id"),1,header.next_id-1) or seen.has(item.resource_id) or not whole(item.get("source_id"),1,header.next_id-1) or not Faction.is_valid(item.get("source_faction")) or not Profile.valid(item.get("profile")): return false
		if not vector(item.get("position")) or item.position.x < 0.0 or item.position.y < 0.0 or item.position.z < 0.0 or item.position.x >= DIMENSIONS.x or item.position.y >= DIMENSIONS.y or item.position.z >= DIMENSIONS.z or not vector(item.get("velocity")) or item.velocity.length() > 10000.0: return false
		if not Profile._number(item.get("age"),0.0,float(item.profile.lifetime)) or not Catalog.Economy.valid_material_key(item.get("material_id"),item.get("material_key")): return false
		seen[item.resource_id] = true
	return true
