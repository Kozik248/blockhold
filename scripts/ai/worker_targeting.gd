extends RefCounted
## Worker target acquisition and reachable melee approaches, independent of work state.
## Caller owns counters and the chosen approach; no IDs, tasks or resources are allocated here.
const Vision = preload("res://scripts/combat/unit_line_of_sight.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")

static func valid_enemy(worker: Node3D, enemy: Node3D) -> bool:
	return (
		is_instance_valid(enemy) and enemy.is_inside_tree() and not enemy.is_queued_for_deletion()
		and enemy.get("_world") == worker._world and enemy.is_alive()
		and Faction.are_hostile(worker.faction_id, enemy.get("faction_id"))
	)

static func select_enemy(worker: Node3D) -> Node3D:
	# This preference governs new automatic targets. Existing fights and explicit
	# ATTACK / ATTACK_MOVE commands retain their original meaning.
	if not worker.automatic_targeting and worker.unit_order.kind != Orders.Kind.ATTACK_MOVE:
		worker._selected_intercept_cell = Vector3i(-1,-1,-1)
		return null
	worker.polling_metrics.knight_scans += 1
	worker._selected_intercept_cell = Vector3i(-1, -1, -1)
	var best: Node3D
	var distance := INF
	for candidate in worker.get_tree().get_nodes_in_group("voxel_enemies"):
		if not valid_enemy(worker, candidate):
			continue
		if worker.unit_order.kind == Orders.Kind.DEFEND and not worker._inside_defense(candidate):
			continue
		var squared := worker.global_position.distance_squared_to(candidate.global_position)
		if squared > worker.knight_sense_radius * worker.knight_sense_radius or squared >= distance:
			continue
		if not Vision.visible(worker,candidate): continue
		if WorkerRole.is_ranged(worker.role):
			var profile: Dictionary = worker.Equipment.projectile_profile(worker.get_equipment_loadout().key)
			var start: Vector3 = worker._world.to_local(worker.global_position)+Vector3.UP*0.85
			var finish: Vector3 = worker._world.to_local(candidate.global_position)+Vector3.UP*0.85
			if preload("res://scripts/combat/projectile_profile.gd").in_range(start,finish,profile):
				distance = squared
				best = candidate
				continue
		# Najbliższy niedostępny wróg nie blokuje przechwycenia innego.
		if squared <= CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE and CombatRules.can_melee(worker, candidate):
			distance = squared
			best = candidate
			worker._selected_intercept_cell = Vector3i(-1, -1, -1)
		else:
			var approach := intercept_cell(worker, candidate)
			if approach.x >= 0:
				distance = squared
				best = candidate
				worker._selected_intercept_cell = approach
	return best

static func occupied_contact_cells(enemy: Node3D) -> Array[Vector3i]:
	var cells: Array[Vector3i] = [enemy.current_cell]
	if not enemy.get("_at_anchor"):
		cells.append(enemy.get("_segment_to"))
	return cells

static func has_attack_route(worker: Node3D, enemy: Node3D) -> bool:
	# Explicit orders can wait for traffic. Terrain and hostile contact still
	# need to allow a route before accepting the order.
	return intercept_cell(worker, enemy, false).x >= 0


static func intercept_cell(worker: Node3D, enemy: Node3D, require_free_contact: bool = true) -> Vector3i:
	worker.polling_metrics.intercept_plans += 1
	var start: Vector3i = worker.current_cell if worker._at_anchor else worker._segment_to
	var best := Vector3i(-1, -1, -1)
	var cost := INF
	var centers := occupied_contact_cells(enemy)
	for center in centers:
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in range(-1, 2):
				var cell := center + direction + Vector3i.UP * dy
				# Existing step ownership also includes another mover's announced
				# endpoint. Keep group attackers from planning the same contact.
				if (cell in centers and cell != start) or not worker._pathfinder.is_walkable(cell) \
						or (require_free_contact and not worker._world.worker_traffic.stand_available(worker, cell)) \
						or not _planned_melee_contact(worker, cell, enemy):
					continue
				worker.polling_metrics.path_queries += 1
				if not require_free_contact:
					if worker._pathfinder.has_contact_path(start, cell, centers):
						return cell
					continue
				var route: Array[Vector3i] = worker._pathfinder.find_path_from_occupied_start(start, cell, centers)
				if route.is_empty():
					continue
				var distance := 0.0
				for i in range(1, route.size()):
					distance += Vector3(route[i]).distance_to(Vector3(route[i - 1]))
				if distance < cost:
					cost = distance
					best = cell
	return best



## Planning may meet a target at the end of its already committed physical step.
## Actual damage still uses unchanged CombatRules.can_melee and the real pose.
static func _planned_melee_contact(worker: Node3D, cell: Vector3i, enemy: Node3D) -> bool:
	var nav: VoxelPathfinder = worker._pathfinder
	var world: Node3D = worker._world
	var from_global: Vector3 = world.to_global(nav.surface_position(cell))
	if CombatRules.can_melee_from(world, nav, cell, from_global, enemy): return true
	if not valid_enemy(worker, enemy) or enemy.get("_at_anchor") != false or enemy.get("is_moving") != true: return false
	var raw: Variant = enemy.get("_segment_to")
	if not raw is Vector3i: return false
	var destination: Vector3i = raw
	if not nav.is_walkable(enemy.current_cell) or not nav.is_walkable(destination) \
			or not nav.can_step(enemy.current_cell, destination) \
			or (cell != destination and not nav.can_step(cell, destination)): return false
	var future_global: Vector3 = world.to_global(nav.surface_position(destination))
	if from_global.distance_squared_to(future_global) > CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE: return false
	return preload("res://scripts/system/contact_visibility.gd").clear_segment(
		world, world.to_local(from_global) + Vector3.UP * 0.85,
		world.to_local(future_global) + Vector3.UP * 0.85)
