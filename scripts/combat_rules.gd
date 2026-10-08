class_name CombatRules
extends RefCounted
## Wspólne reguły kontaktu chronią obie strony przed biciem przez ścianę.
## Komórka jednostki nadal oznacza podporę pod stopami, nie jej tułów.

const MELEE_RANGE := 1.6
const Catalog = preload("res://scripts/block_catalog.gd")


static func valid_target(attacker: Node3D, target: Node3D) -> bool:
	return is_instance_valid(attacker) and is_instance_valid(target) \
		and attacker != target and not attacker.is_queued_for_deletion() \
		and not target.is_queued_for_deletion() \
		and attacker.is_inside_tree() and target.is_inside_tree() \
		and attacker.has_method("is_alive") and attacker.is_alive() \
		and target.has_method("is_alive") and target.is_alive() \
		and is_instance_valid(attacker.get("_world")) \
		and attacker.get("_world") == target.get("_world")


static func can_melee(attacker: Node3D, target: Node3D) -> bool:
	if not valid_target(attacker, target):
		return false
	return can_melee_from(attacker.get("_world"), attacker.get("_pathfinder"),
		attacker.current_cell, attacker.global_position, target)


static func can_melee_from(world: Node3D, nav: Node, from_cell: Vector3i,
		from_global: Vector3, target: Node3D) -> bool:
	# Tę wersję wykorzystuje również rycerz do wyboru pola, z którego zaatakuje.
	if not is_instance_valid(world) or not world.is_inside_tree() or not is_instance_valid(nav) \
			or not is_instance_valid(target) or target.is_queued_for_deletion() \
			or not target.is_inside_tree() \
			or not target.has_method("is_alive") or not target.is_alive() \
			or target.get("_world") != world:
		return false
	var target_cell: Vector3i = target.current_cell
	if not nav.is_walkable(from_cell) or not nav.is_walkable(target_cell):
		return false
	# Przy kinematycznym PoC kapsułki mogą chwilowo dzielić pole.
	if from_cell != target_cell and not nav.can_step(from_cell, target_cell):
		return false
	if from_global.distance_to(target.global_position) > MELEE_RANGE:
		return false
	var start: Vector3 = world.to_local(from_global) + Vector3.UP * 0.85
	var finish: Vector3 = world.to_local(target.global_position) + Vector3.UP * 0.85
	var steps := maxi(1, ceili(start.distance_to(finish) / 0.1))
	for i in range(steps + 1):
		var sample := Vector3i(start.lerp(finish, float(i) / steps).floor())
		if world.get_voxel_material(sample) != Catalog.BlockType.AIR:
			return false
	return true
