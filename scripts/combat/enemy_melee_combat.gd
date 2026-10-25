extends RefCounted
## Execution of enemy melee combat and knight scanning.
## EnemyAI owns locomotion, state machine, siege targeting, damage and serialization.

static func tick_combat(enemy: Node3D, delta: float) -> bool:
	var target: Node3D = null
	# Check whether current target is still valid, within range and can be engaged.
	if is_instance_valid(enemy._combat_target) and is_knight(enemy, enemy._combat_target) \
			and enemy.global_position.distance_squared_to(enemy._combat_target.global_position) <= CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE \
			and CombatRules.can_melee(enemy, enemy._combat_target):
		target = enemy._combat_target
	elif enemy._heavy_poll_ready():
		enemy.polling_metrics.knight_scans += 1
		var nearest := INF
		for node in enemy.get_tree().get_nodes_in_group("voxel_workers"):
			var knight := node as Node3D
			if not is_knight(enemy, knight):
				continue
			var distance := enemy.global_position.distance_squared_to(knight.global_position)
			# Cheap distance filter before edge & voxel visibility checks.
			if distance > CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE \
					or distance >= nearest or not CombatRules.can_melee(enemy, knight):
				continue
			if distance < nearest:
				nearest = distance
				target = knight
	if target == null:
		enemy._combat_target = null
		if enemy.state == enemy.State.IN_COMBAT:
			enemy._set_state(enemy.State.MOVING_TO_CRYSTAL)
			enemy._graph_dirty = true
		return false
	enemy._engage(target)
	enemy._attack_time += delta
	enemy._feedback.set_combat(target.global_position, enemy._attack_time / maxf(0.001, enemy.melee_attack_seconds))
	if enemy._attack_time >= enemy.melee_attack_seconds:
		enemy._attack_time = 0.0
		target.take_damage(enemy.melee_damage, enemy)
		enemy._feedback.confirm_attack_contact()
	return true


static func is_knight(enemy: Node3D, candidate: Node3D) -> bool:
	return (
		is_instance_valid(candidate) and not candidate.is_queued_for_deletion()
		and candidate.is_inside_tree()
		and candidate.has_method("is_alive") and candidate.is_alive()
		and candidate.get("role") is int and WorkerRole.is_military(candidate.get("role")) and candidate.get("_world") == enemy._world
		and Faction.are_hostile(enemy.faction_id, candidate.get("faction_id"))
	)
