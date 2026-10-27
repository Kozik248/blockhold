extends Node3D
## Authoritative optional paid projectile executor. A shot owns the original ammo ID.
const Profile = preload("res://scripts/combat/projectile_profile.gd")
const Contact = preload("res://scripts/combat/projectile_contacts.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const MeshContact = preload("res://scripts/combat/projectile_mesh_contacts.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const MAX_SHOTS := 256
const MAX_SUBSTEP := 1.0/120.0
var _world: Node3D
var _shots: Dictionary = {}
var _visuals: Dictionary = {}
var _context_revision := 0
static var _arrow_mesh: BoxMesh
func configure(world: Node3D) -> void: _world = world
func count() -> int: return _shots.size()
func serialize() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ids := _shots.keys()
	ids.sort()
	for id: int in ids: result.append(_shots[id].duplicate(true))
	return result
func clear() -> void:
	_context_revision += 1
	_shots.clear()
	for value: Variant in _visuals.values():
		if is_instance_valid(value): value.free()
	_visuals.clear()
func restore(records: Array) -> void:
	clear()
	for record: Dictionary in records:
		_shots[int(record.resource_id)] = record.duplicate(true)
		_visual(record)
func launch(worker: Node3D, target: Node3D) -> bool:
	if not Engine.is_in_physics_frame() or not is_instance_valid(_world) or get_tree().paused or _world._world_loading or _world._generation_active or _shots.size() >= MAX_SHOTS: return false
	if not CombatRules.valid_target(worker,target) or not WorkerRole.is_ranged(worker.role) or worker._ranged_remaining > 0.0: return false
	var manifest: Dictionary = worker.get_equipment_loadout()
	if not worker.Loadout.valid_owned(manifest): return false
	var profile := Equipment.projectile_profile(manifest.key)
	if not Profile.valid(profile): return false
	var ammunition: Dictionary = worker.Loadout.next_ammunition(manifest)
	if ammunition.is_empty() or _shots.has(ammunition.resource_id): return false
	var origin: Vector3 = _world.to_local(worker.global_position)+Vector3.UP*0.85
	var aim: Vector3 = _world.to_local(target.global_position)+Vector3.UP*0.85
	var velocity := Profile.aim_velocity(origin,aim,profile)
	if velocity == Vector3.ZERO or not Contact._inside(origin): return false
	var source_id: int = _world.existing_entity_id(worker)
	if source_id <= 0: return false
	var round := {"resource_id":int(ammunition.resource_id),"material_id":Catalog.Economy.material_for_key(ammunition.item),"material_key":String(ammunition.item),"position":origin,"velocity":velocity,"age":0.0,"source_id":source_id,"source_faction":worker.faction_id,"profile":profile.duplicate(true)}
	# No publication until the physical round has exactly one owner.
	var retained: Array = manifest.items.filter(func(item: Dictionary): return item.resource_id != ammunition.resource_id)
	worker._equipment_loadout = worker.Loadout.create(manifest.key,retained)
	worker._ranged_remaining = float(profile.cooldown)
	_shots[round.resource_id] = round
	_visual(round)
	worker._apply_role_visual()
	worker._feedback.confirm_attack_contact()
	return true
func _visual(record: Dictionary) -> void:
	var visual := _visuals.get(record.resource_id) as MeshInstance3D
	if visual == null:
		if _arrow_mesh == null:
			_arrow_mesh = BoxMesh.new()
			_arrow_mesh.size = Vector3(0.025,0.025,0.42)
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(0.68,0.44,0.16)
			_arrow_mesh.material = material
		visual = MeshInstance3D.new()
		visual.mesh = _arrow_mesh
		visual.set_meta("resource_id",record.resource_id)
		add_child(visual)
		_visuals[record.resource_id] = visual
	visual.global_position = _world.to_global(record.position)
	var direction: Vector3 = _world.global_basis*record.velocity
	if direction.length_squared() > 0.000001:
		visual.look_at(visual.global_position+direction,Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.999 else Vector3.UP)
func _finish(id: int, point: Vector3, actor_id: int = 0) -> void:
	if not _shots.has(id): return
	var record: Dictionary = _shots[id]
	var epoch: int = _world._command_epoch
	var revision := _context_revision
	_shots.erase(id)
	var visual := _visuals.get(id) as Node3D
	_visuals.erase(id)
	if is_instance_valid(visual): visual.free()
	# Relinquish the projectile owner before any pool/health signal can save.
	var safe: Vector3 = point-record.velocity.normalized()*0.04+Vector3.UP*0.04
	safe = safe.clamp(Vector3(0.0001,0.0001,0.0001),Contact.UPPER)
	_world.spawn_resource_with_id(record.material_id,_world.to_global(safe),id)
	if epoch != _world._command_epoch or revision != _context_revision: return
	var target := _world.resolve_entity(actor_id) as Node3D
	if is_instance_valid(target) and target.has_method("is_alive") and target.is_alive() and Faction.are_hostile(record.source_faction,target.faction_id):
		var attacker := _world.resolve_entity(record.source_id) as Node3D
		target.take_typed_damage(record.profile.damage,record.profile.damage_kind,attacker)
func advance(delta: float) -> void:
	if not Engine.is_in_physics_frame() or not is_finite(delta) or delta <= 0.0 or delta > 1.0 or get_tree().paused or _world._world_loading or _world._generation_active: return
	if _shots.is_empty(): return
	var context := _contact_context()
	var revision := _context_revision
	var epoch: int = _world._command_epoch
	for id: int in _shots.keys():
		if epoch != _world._command_epoch or revision != _context_revision: return
		if not _shots.has(id): continue
		if context.is_empty(): context = _contact_context()
		var record: Dictionary = _shots[id]
		var remaining := minf(delta,maxf(0.0,float(record.profile.lifetime)-float(record.age)))
		var steps := maxi(1,ceili(remaining/MAX_SUBSTEP))
		var step := remaining/steps
		for iteration in range(steps):
			var start: Vector3 = record.position
			var velocity: Vector3 = record.velocity
			var next := start+velocity*step+Vector3.UP*float(record.profile.gravity_y)*step*step*0.5
			var hit := Contact.trace_prepared(_world,_world.to_global(start),_world.to_global(next),context.actors,record.source_id,record.source_faction,record.profile.allow_ally_pass)
			if hit.valid:
				for visual: MeshInstance3D in context.covers:
					var fraction := MeshContact.entry(_world.to_global(start),_world.to_global(next),visual)
					if fraction >= 0.0 and (not hit.hit or fraction < hit.t or (fraction == hit.t and hit.kind == "actor")):
						hit.hit = true
						hit.t = fraction
						hit.point = _world.to_global(start.lerp(next,fraction))
						hit.entity_id = 0
			if hit.valid:
				# Logical voxels stay authoritative even while their mesh is stale.
				# Other solid bodies (ground, trees, physical cargo) use Jolt; click
				# areas and voxel layer2 are excluded from this supplementary ray.
				var global_start: Vector3 = _world.to_global(start)
				var global_finish: Vector3 = _world.to_global(next)
				var length := global_start.distance_to(global_finish)
				if length > 0.0:
					var query := PhysicsRayQueryParameters3D.create(global_start,global_finish,1 | 4 | 16 | 32)
					query.collide_with_areas = false
					var physical: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(query)
					if not physical.is_empty():
						var fraction := global_start.distance_to(physical.position)/length
						if not hit.hit or fraction < hit.t:
							hit.hit = true
							hit.point = physical.position
							hit.entity_id = 0
			if not hit.valid:
				_finish(id,start)
				context = {}
				break
			if hit.hit:
				_finish(id,_world.to_local(hit.point),hit.entity_id)
				context = {}
				break
			record.position = next
			record.velocity += Vector3.UP*float(record.profile.gravity_y)*step
			record.age += step
		# An impact may synchronously load/restore the same resource IDs.
		if epoch != _world._command_epoch or revision != _context_revision: return
		if _shots.has(id):
			if record.age >= float(record.profile.lifetime)-0.0000001:
				_finish(id,record.position)
				context = {}
			else: _visual(record)

func _contact_context() -> Dictionary:
	var candidates: Array = []
	candidates.append_array(_world.get_workers(false))
	candidates.append_array(_world.get_node("Enemies").get_children())
	var covers: Array[MeshInstance3D] = []
	for tree: Node in _world.get_node("Environment").get_children():
		if tree is TreeEntity and tree.is_available():
			var trunk := tree.get_node_or_null("Trunk") as MeshInstance3D
			if trunk != null: covers.append(trunk)
	var crystal: Node3D = _world.get_home_crystal()
	if is_instance_valid(crystal) and crystal.is_alive():
		for part: Node in crystal.get_children():
			if part is MeshInstance3D: covers.append(part)
	return {"actors":Contact.prepare(_world,candidates),"covers":covers}
