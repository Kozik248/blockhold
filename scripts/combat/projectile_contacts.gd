extends RefCounted
## Read-only nearest logical terrain/capsule contact for one finite world segment.
const Terrain = preload("res://scripts/combat/unit_line_of_sight.gd")
const Geometry = preload("res://scripts/world/segment_geometry.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const MAX_CANDIDATES := 4096
const UPPER := Vector3(Integrity.SIZE_X-0.0001,Integrity.SIZE_Y-0.0001,Integrity.SIZE_Z-0.0001)
static func _inside(point: Vector3) -> bool:
	return point.is_finite() and point.x >= 0.0 and point.y >= 0.0 and point.z >= 0.0 and point.x < Integrity.SIZE_X and point.y < Integrity.SIZE_Y and point.z < Integrity.SIZE_Z
static func trace(world: Node3D, start: Vector3, finish: Vector3, candidates: Array, shooter_id: int, source_faction: int, allow_ally_pass: bool) -> Dictionary:
	var result := {"valid":false,"hit":false,"kind":"none","t":-1.0,"point":Vector3.ZERO,"entity_id":0,"anchor":Vector3i.ZERO}
	if not is_instance_valid(world) or not world.is_inside_tree() or not start.is_finite() or not finish.is_finite() or candidates.size() > MAX_CANDIDATES or not Faction.is_valid(source_faction): return result
	var local_start := world.to_local(start)
	var local_finish := world.to_local(finish)
	if not _inside(local_start) or not local_finish.is_finite(): return result
	var exit_fraction := 1.0
	var delta := local_finish-local_start
	for axis in range(3):
		if delta[axis] > 0.0 and local_finish[axis] > UPPER[axis]: exit_fraction = minf(exit_fraction,maxf(0.0,(UPPER[axis]-local_start[axis])/delta[axis]))
		elif delta[axis] < 0.0 and local_finish[axis] < 0.0: exit_fraction = minf(exit_fraction,maxf(0.0,-local_start[axis]/delta[axis]))
	var clipped_local := local_start.lerp(local_finish,exit_fraction).clamp(Vector3.ZERO,UPPER)
	var clipped := world.to_global(clipped_local)
	var terrain := Terrain.first_contact(world,local_start,clipped_local)
	if not terrain.valid: return result
	result.valid = true
	var nearest := 1.0
	if exit_fraction < 1.0:
		result.hit = true
		result.kind = "boundary"
		result.t = exit_fraction
		result.point = clipped
	if terrain.hit:
		nearest = terrain.t
		result.hit = true
		result.kind = "terrain"
		result.t = terrain.t*exit_fraction
		result.point = world.to_global(terrain.point)
		result.anchor = terrain.anchor
	var seen: Dictionary = {}
	for value: Variant in candidates:
		if not is_instance_valid(value) or not value is Node3D: continue
		var actor := value as Node3D
		if seen.has(actor.get_instance_id()): continue
		seen[actor.get_instance_id()] = true
		if actor.is_queued_for_deletion() or not actor.is_inside_tree() or not actor.has_method("is_alive") or not actor.is_alive() or actor.get("_world") != world: continue
		var actor_id: int = world.existing_entity_id(actor)
		if actor_id <= 0 or actor_id == shooter_id: continue
		if allow_ally_pass and source_faction != Faction.Id.NEUTRAL and source_faction == actor.get("faction_id"): continue
		var collider := actor.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collider == null or collider.disabled or not collider.shape is CapsuleShape3D: continue
		var t := Geometry.transformed_capsule_entry(start,clipped,collider.shape as CapsuleShape3D,collider.global_transform)
		if t < 0.0 or t > nearest: continue
		# Terrain wins exact ties; actor ties use an existing stable world ID.
		if t == nearest and (result.kind == "terrain" or (result.kind == "actor" and actor_id >= result.entity_id)): continue
		nearest = t
		result.hit = true
		result.kind = "actor"
		result.t = t*exit_fraction
		result.point = start.lerp(clipped,t)
		result.entity_id = actor_id
		result.anchor = Vector3i.ZERO
	return result

## Value snapshot for one synchronous simulation slice. Rebuild after publication.
static func prepare(world: Node3D, candidates: Array) -> Dictionary:
	var result := {"valid":false,"world_id":0,"entries":[]}
	if not is_instance_valid(world) or not world.is_inside_tree() or candidates.size() > MAX_CANDIDATES: return result
	result.world_id = world.get_instance_id()
	result.valid = true
	var seen: Dictionary = {}
	for value: Variant in candidates:
		if not is_instance_valid(value) or not value is Node3D: continue
		var actor := value as Node3D
		if seen.has(actor.get_instance_id()): continue
		seen[actor.get_instance_id()] = true
		if actor.is_queued_for_deletion() or not actor.is_inside_tree() or not actor.has_method("is_alive") or not actor.is_alive() or actor.get("_world") != world: continue
		var actor_id: int = world.existing_entity_id(actor)
		if actor_id <= 0: continue
		var collider := actor.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collider == null or collider.disabled or not collider.shape is CapsuleShape3D: continue
		var placement := collider.global_transform
		if not placement.is_finite() or placement.basis.determinant() == 0.0: continue
		var inverse := placement.affine_inverse()
		if not inverse.is_finite(): continue
		var capsule := collider.shape as CapsuleShape3D
		var radius := capsule.radius
		var height := capsule.height
		var bounds: AABB = placement*AABB(Vector3(-radius,-height*0.5,-radius),Vector3(radius*2.0,height,radius*2.0))
		# Broad phase only rejects clearly separate closed boxes. Inflate relative to
		# both placement and extent to retain tangencies after float32 transforms.
		var margin := maxf(1.0,maxf(bounds.position.abs().length(),bounds.size.length()))*0.00001
		bounds = bounds.grow(margin)
		result.entries.append({"id":actor_id,"faction":actor.get("faction_id"),"inverse":inverse,"radius":radius,"height":height,"low":bounds.position,"high":bounds.end,"bounded":bounds.position.is_finite() and bounds.end.is_finite()})
	return result

static func trace_prepared(world: Node3D, start: Vector3, finish: Vector3, prepared: Dictionary, shooter_id: int, source_faction: int, allow_ally_pass: bool, metrics: Dictionary = {}) -> Dictionary:
	var result := {"valid":false,"hit":false,"kind":"none","t":-1.0,"point":Vector3.ZERO,"entity_id":0,"anchor":Vector3i.ZERO}
	if not is_instance_valid(world) or not world.is_inside_tree() or not start.is_finite() or not finish.is_finite() or not prepared.get("valid",false) or prepared.get("world_id",0) != world.get_instance_id() or not Faction.is_valid(source_faction): return result
	var local_start := world.to_local(start)
	var local_finish := world.to_local(finish)
	if not _inside(local_start) or not local_finish.is_finite(): return result
	var exit_fraction := 1.0
	var delta := local_finish-local_start
	for axis in range(3):
		if delta[axis] > 0.0 and local_finish[axis] > UPPER[axis]: exit_fraction = minf(exit_fraction,maxf(0.0,(UPPER[axis]-local_start[axis])/delta[axis]))
		elif delta[axis] < 0.0 and local_finish[axis] < 0.0: exit_fraction = minf(exit_fraction,maxf(0.0,-local_start[axis]/delta[axis]))
	var clipped_local := local_start.lerp(local_finish,exit_fraction).clamp(Vector3.ZERO,UPPER)
	var clipped := world.to_global(clipped_local)
	var terrain := Terrain.first_contact(world,local_start,clipped_local)
	if not terrain.valid: return result
	result.valid = true
	var nearest := 1.0
	if exit_fraction < 1.0:
		result.hit = true
		result.kind = "boundary"
		result.t = exit_fraction
		result.point = clipped
	if terrain.hit:
		nearest = terrain.t
		result.hit = true
		result.kind = "terrain"
		result.t = terrain.t*exit_fraction
		result.point = world.to_global(terrain.point)
		result.anchor = terrain.anchor

	var low := start.min(clipped)
	var high := start.max(clipped)
	for entry: Dictionary in prepared.entries:
		if entry.id == shooter_id: continue
		if allow_ally_pass and source_faction != Faction.Id.NEUTRAL and source_faction == entry.faction: continue
		if metrics.has("candidates"): metrics.candidates += 1
		if entry.bounded:
			var actor_low: Vector3 = entry.low
			var actor_high: Vector3 = entry.high
			if high.x < actor_low.x or low.x > actor_high.x or high.y < actor_low.y or low.y > actor_high.y or high.z < actor_low.z or low.z > actor_high.z: continue
		if metrics.has("capsules"): metrics.capsules += 1
		var inverse: Transform3D = entry.inverse
		var t := Geometry.capsule_entry(inverse*start,inverse*clipped,entry.radius,entry.height)
		if t < 0.0 or t > nearest: continue
		if t == nearest and (result.kind == "terrain" or (result.kind == "actor" and entry.id >= result.entity_id)): continue
		nearest = t
		result.hit = true
		result.kind = "actor"
		result.t = t*exit_fraction
		result.point = start.lerp(clipped,t)
		result.entity_id = entry.id
		result.anchor = Vector3i.ZERO
	return result
