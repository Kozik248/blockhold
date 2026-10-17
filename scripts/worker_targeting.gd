extends RefCounted
## Worker target acquisition and reachable melee approaches, independent of work state.
## Caller owns counters and the chosen approach; no IDs, tasks or resources are allocated here.
const Vision = preload("res://scripts/unit_line_of_sight.gd")
const Orders = preload("res://scripts/unit_order.gd")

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

static func intercept_cell(worker: Node3D, enemy: Node3D) -> Vector3i:
	worker.polling_metrics.intercept_plans += 1
	var start: Vector3i = worker.current_cell if worker._at_anchor else worker._segment_to
	var best := Vector3i(-1, -1, -1)
	var cost := INF
	var centers: Array[Vector3i] = [enemy.current_cell]
	if not enemy.get("_at_anchor"):
		centers.append(enemy.get("_segment_to"))
	for center in centers:
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in range(-1, 2):
				var cell := center + direction + Vector3i.UP * dy
				if not worker._pathfinder.is_walkable(cell) or not CombatRules.can_melee_from(
					worker._world, worker._pathfinder, cell, worker._world.to_global(worker._pathfinder.surface_position(cell)), enemy):
					continue
				worker.polling_metrics.path_queries += 1
				var route: Array[Vector3i] = worker._pathfinder.find_path(start, cell)
				if route.is_empty():
					continue
				var distance := 0.0
				for i in range(1, route.size()):
					distance += Vector3(route[i]).distance_to(Vector3(route[i - 1]))
				if distance < cost:
					cost = distance
					best = cell
	return best

