extends RefCounted
const Targeting = preload("res://scripts/ai/worker_targeting.gd")
## Melee pursuit and cooldown execution; actor owns orders, motor and transient clock.
## Work, equipment ownership, damage values and save schema remain with the actor.
static func tick(worker: Node3D, delta: float) -> void:
	worker._knight_scan_time -= delta
	worker._intercept_time -= delta
	var enemy: Node3D = worker._knight_target.get_ref() as Node3D if worker._knight_target != null else null
	var selected_approach := Vector3i(-1, -1, -1)
	if not worker._valid_enemy(enemy):
		worker._knight_target = null
		worker._combat_time = 0.0
		if worker.state != worker.State.GUARDING:
			worker._stop_combat_route()
			worker.state = worker.State.GUARDING
			worker._knight_scan_time = 0.0
			worker.status_changed.emit("GUARDING: brak celu. Pilnuję okolicy.")
		if worker._knight_scan_time > 0.0 or not worker._heavy_poll_ready():
			return
		worker._knight_scan_time = 0.5
		enemy = worker._select_enemy()
		if enemy == null:
			return
		worker._knight_target = weakref(enemy)
		# worker._select_enemy już sprawdził dostępność. Nie powtarzamy tej samej
		# serii zapytań A* w tej samej klatce dla wybranego przeciwnika.
		selected_approach = worker._selected_intercept_cell
		worker._intercept_time = 0.0
	if worker.global_position.distance_squared_to(enemy.global_position) <= CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE \
			and CombatRules.can_melee(worker, enemy):
		worker._stop_combat_route()
		if worker.state != worker.State.IN_COMBAT:
			worker.state = worker.State.IN_COMBAT
			worker._combat_time = 0.0
			worker.status_changed.emit("IN_COMBAT: walczę mieczem." if worker.role == worker.Role.KNIGHT else "IN_COMBAT: walczę wręcz.")
		worker._combat_time += delta
		worker._feedback.set_combat(enemy.global_position,worker._combat_time / maxf(0.001,worker.knight_attack_seconds))
		if worker._combat_time >= worker.knight_attack_seconds:
			worker._combat_time = 0.0
			enemy.take_damage(worker.knight_damage, worker)
			worker._feedback.confirm_attack_contact()
		return
	worker._combat_time = 0.0 # Wyjście z zasięgu przerywa rozpoczęty zamach.
	if worker.state != worker.State.INTERCEPTING:
		worker.state = worker.State.INTERCEPTING
		worker._intercept_time = 0.0
	if worker._intercept_time > 0.0 or not worker._heavy_poll_ready():
		return
	worker._intercept_time = 0.4
	var approach: Vector3i = selected_approach if selected_approach.x >= 0 else worker._find_intercept_cell(enemy)
	if approach.x < 0 or not worker.move_to(approach, Targeting.occupied_contact_cells(enemy)):
		worker._stop_combat_route()
		worker._knight_target = null
		worker.state = worker.State.GUARDING
		worker._knight_scan_time = 0.5
		worker.status_changed.emit("GUARDING: wróg za przeszkodą. Szukam dostępnego celu.")
	else:
		worker.status_changed.emit("INTERCEPTING: przechwytuję wroga.")


static func stop_route(worker: Node3D) -> void:
	worker.is_moving = false
	worker.velocity = Vector3.ZERO
	worker._path.clear()
	# Keep an unfinished physical step; a later order cannot teleport the actor.
