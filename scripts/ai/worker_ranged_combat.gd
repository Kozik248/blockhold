extends RefCounted
## Optional paid ranged classes; every round has a physical identity, empty ammunition requires rearming.
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Profile = preload("res://scripts/combat/projectile_profile.gd")
const Vision = preload("res://scripts/combat/unit_line_of_sight.gd")
static func tick(worker: Node3D, delta: float) -> void:
	var profile := Equipment.projectile_profile(worker.get_equipment_loadout().key)
	if not Profile.valid(profile): return
	var enemy: Node3D = worker._knight_target.get_ref() as Node3D if worker._knight_target != null else null
	worker._knight_scan_time -= delta
	if not worker._valid_enemy(enemy):
		worker._knight_target = null
		if worker._knight_scan_time > 0.0 or not worker._heavy_poll_ready(): return
		worker._knight_scan_time = 0.5
		enemy = worker._select_enemy()
		if enemy == null: return
		worker._knight_target = weakref(enemy)
	var origin: Vector3 = worker._world.to_local(worker.global_position)+Vector3.UP*0.85
	var aim: Vector3 = worker._world.to_local(enemy.global_position)+Vector3.UP*0.85
	var loaded: bool = worker.Loadout.ammunition_count(worker._equipment_loadout) > 0
	if not loaded:
		worker._stop_combat_route()
		worker.state = worker.State.GUARDING
		return
	if Profile.in_range(origin,aim,profile) and Vision.visible(worker,enemy):
		worker._stop_combat_route()
		worker.state = worker.State.IN_COMBAT
		worker._feedback.set_combat(enemy.global_position,1.0-worker._ranged_remaining/float(profile.cooldown))
		if worker._world.projectiles.launch(worker,enemy): worker.status_changed.emit("IN_COMBAT: wystrzelono dostarczoną amunicję.")
		return
	# Existing movement/interception remains authoritative; fire as soon as in range.
	worker._intercept_time -= delta
	if worker._intercept_time > 0.0 or not worker._heavy_poll_ready(): return
	worker._intercept_time = 0.4
	var approach: Vector3i = worker._find_intercept_cell(enemy)
	if approach.x >= 0 and worker.move_to(approach): worker.state = worker.State.INTERCEPTING
