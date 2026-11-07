class_name WorkerOrdersExecution
extends RefCounted
## Execution of player-commanded unit orders (MOVE, ATTACK, DEFEND, ATTACK_MOVE, HOLD, STOP).
## WorkerAI retains locomotion, actor state, and order data.

const Orders = preload("res://scripts/combat/unit_order.gd")
const WorkerRole = preload("res://scripts/ai/worker_role.gd")

static func inside_defense(worker: WorkerAI, enemy: Node3D) -> bool:
	var point: Vector3 = worker._world.to_global(worker._pathfinder.surface_position(worker.unit_order.cell))
	return worker._valid_enemy(enemy) and point.distance_squared_to(enemy.global_position) <= Orders.DEFEND_RADIUS * Orders.DEFEND_RADIUS


static func try_defend_intercept_at_anchor(worker: WorkerAI, delta: float) -> bool:
	if worker.unit_order.kind != Orders.Kind.DEFEND or worker.state != WorkerAI.State.DIRECT_MOVE \
			or not worker._at_anchor or not worker.is_moving or not WorkerRole.is_military(worker.role) \
			or worker._knight_scan_time > 0.0:
		return false
	# The committed step has physically landed. Inspect without cancelling the
	# remaining commute unless a reachable visible enemy was actually found.
	worker._knight_scan_time = 0.5
	var enemy: Node3D = worker._select_enemy()
	if not worker._valid_enemy(enemy):
		return false
	worker._knight_target = weakref(enemy)
	worker._intercept_time = 0.0
	worker._combat_time = 0.0
	worker._tick_knight(delta)
	return true


static func tick_unit_order(worker: WorkerAI, delta: float) -> bool:
	worker._order_retry = maxf(0.0, worker._order_retry - delta)
	match int(worker.unit_order.kind):
		Orders.Kind.AUTO:
			return false
		Orders.Kind.HOLD:
			preload("res://scripts/ai/worker_hold_combat.gd").tick(worker, delta)
			return true
		Orders.Kind.STOP:
			return true
		Orders.Kind.MOVE:
			if worker._pathfinder._ordinary_pending: return true
			if worker.is_moving:
				return true
			if worker.current_cell == worker.unit_order.cell:
				if worker._world.group_orders.keeps_move_goal(worker._world.get_entity_id(worker), worker.unit_order.cell): return true
				worker.unit_order = Orders.create()
				return false
			if worker._order_retry <= 0.0:
				worker._order_retry = 0.5
				worker.state = WorkerAI.State.DIRECT_MOVE
				worker.move_to(worker.unit_order.cell)
			return true
		Orders.Kind.ATTACK:
			var enemy := worker._world.resolve_entity(worker.unit_order.target_id) as Node3D
			if not worker._valid_enemy(enemy):
				worker.unit_order = Orders.create()
				worker._knight_target = null
				return false
			if worker.state == WorkerAI.State.DIRECT_MOVE and worker.is_moving:
				return true
			worker._knight_target = weakref(enemy)
			worker._tick_knight(delta)
			return true
		Orders.Kind.DEFEND:
			if worker.state == WorkerAI.State.DIRECT_MOVE and worker.is_moving and not worker._at_anchor:
				worker._knight_scan_time = maxf(0.0, worker._knight_scan_time - delta)
				return true
			var enemy := worker._knight_target.get_ref() as Node3D if worker._knight_target != null else null
			if not inside_defense(worker, enemy):
				worker._knight_target = null
				if worker.state in [WorkerAI.State.INTERCEPTING, WorkerAI.State.IN_COMBAT]:
					worker._stop_combat_route()
					worker.state = WorkerAI.State.GUARDING
				if worker.current_cell != worker.unit_order.cell:
					worker._knight_scan_time -= delta
					if worker._knight_scan_time <= 0.0 and worker._heavy_poll_ready():
						worker._knight_scan_time = 0.5
						enemy = worker._select_enemy()
					if inside_defense(worker, enemy):
						worker._knight_target = weakref(enemy)
						worker._intercept_time = 0.0
						worker._combat_time = 0.0
					else:
						if worker._order_retry <= 0.0:
							worker._order_retry = 0.5
							worker.state = WorkerAI.State.DIRECT_MOVE
							worker.move_to(worker.unit_order.cell)
						return true
			worker._tick_knight(delta)
			return true
		Orders.Kind.ATTACK_MOVE:
			var enemy := worker._knight_target.get_ref() as Node3D if worker._knight_target != null else null
			if not worker._valid_enemy(enemy):
				worker._knight_target = null
				worker._knight_scan_time -= delta
				if worker._knight_scan_time <= 0.0 and worker._heavy_poll_ready():
					worker._knight_scan_time = 0.5
					enemy = worker._select_enemy()
			if worker._valid_enemy(enemy):
				worker._knight_target = weakref(enemy)
				worker._tick_knight(delta)
				return true
			if worker.state in [WorkerAI.State.INTERCEPTING, WorkerAI.State.IN_COMBAT]:
				worker._stop_combat_route()
				worker.state = WorkerAI.State.GUARDING
			if worker.is_moving:
				return true
			if worker.current_cell == worker.unit_order.cell:
				worker.unit_order = Orders.create(Orders.Kind.DEFEND, worker.unit_order.cell)
				return true
			if worker._order_retry <= 0.0:
				worker._order_retry = 0.5
				worker.state = WorkerAI.State.DIRECT_MOVE
				worker.move_to(worker.unit_order.cell)
			return true
	return false
