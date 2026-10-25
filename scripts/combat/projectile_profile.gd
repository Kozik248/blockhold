extends RefCounted
## Explicit authored profiles; none are enabled by the default equipment catalog.
const Damage = preload("res://scripts/combat/unit_damage_profile.gd")
const KEYS := ["version","speed","gravity_y","min_range","max_range","cooldown","damage","damage_kind","allow_ally_pass","lifetime"]
static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high
static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != KEYS.size(): return false
	for key: String in KEYS:
		if not value.has(key): return false
	return value.version is int and value.version == 1 and _number(value.speed,0.1,500.0) and _number(value.gravity_y,-100.0,0.0) and _number(value.min_range,0.0,127.0) and _number(value.max_range,0.1,127.0) and value.min_range < value.max_range and _number(value.cooldown,0.05,60.0) and _number(value.damage,0.001,10000.0) and value.damage_kind is int and Damage.valid_kind(value.damage_kind) and value.allow_ally_pass is bool and _number(value.lifetime,0.05,60.0)
static func in_range(start: Vector3, finish: Vector3, profile: Dictionary) -> bool:
	if not valid(profile) or not start.is_finite() or not finish.is_finite(): return false
	var horizontal := Vector2(finish.x-start.x,finish.z-start.z).length()
	return horizontal >= profile.min_range and horizontal <= profile.max_range
static func aim_velocity(start: Vector3, finish: Vector3, profile: Dictionary) -> Vector3:
	if not in_range(start,finish,profile): return Vector3.ZERO
	var displacement := finish-start
	var speed := float(profile.speed)
	if displacement.length_squared() == 0.0: return Vector3.ZERO
	if profile.gravity_y == 0.0: return displacement.normalized()*speed
	var horizontal := Vector2(displacement.x,displacement.z).length()
	if horizontal < 0.000001:
		if displacement.y > 0.0 and speed*speed+2.0*float(profile.gravity_y)*displacement.y < 0.0: return Vector3.ZERO
		return Vector3.UP*(speed if displacement.y > 0.0 else -speed)
	var gravity := -float(profile.gravity_y)
	var square := speed*speed
	var discriminant := square*square-gravity*(gravity*horizontal*horizontal+2.0*float(displacement.y)*square)
	if discriminant < 0.0: return Vector3.ZERO
	# Lower ballistic arc; an authored solver, not a claim of reference parity.
	var tangent := (square-sqrt(discriminant))/(gravity*horizontal)
	var planar_speed := speed/sqrt(1.0+tangent*tangent)
	return Vector3(displacement.x/horizontal*planar_speed,planar_speed*tangent,displacement.z/horizontal*planar_speed)
