class_name WorkerAI
extends CharacterBody3D
## PoC ruchu po grafie. Origin = stopy; kapsułka zajmuje < 2 m wysokości.
## Ruch kinematyczny move_toward; bez grawitacji i kolizji z ruchomym gruzem.

signal movement_cancelled(reason: String)
signal destination_reached(cell: Vector3i)
signal status_changed(message: String)
signal health_changed(current: int, maximum: int)
signal role_changed(new_role: int)
signal died

@export_range(0.1, 10.0) var move_speed := 1.5
@export var autonomy_enabled := false
@export var max_health := 100
@export var knight_damage := 25
@export var knight_attack_seconds := 1.5
@export var knight_sense_radius := 8.0

enum Role { CIVILIAN, KNIGHT }
enum State { IDLE, MOVING_TO_TASK, WORKING, HAULING, FETCHING_RESOURCE, FLEEING,
	EQUIPPING, GUARDING, INTERCEPTING, IN_COMBAT, DEAD }
var role: Role = Role.CIVILIAN
var health := 100
var state: State = State.IDLE
var current_task: Dictionary = {}
var carried_material := 0
var _tasks: TaskManager
var _warehouse := Vector3i(2, 0, 2)
var _poll_time := 0.0
var _work_time := 0.0
var _skipped_tasks: Dictionary = {}
var _retry_round_time := 0.0
var _carry_visual: MeshInstance3D
var _committing_build := false
var _home_crystal: Node3D
var _threat_scan_time := 0.0
var _flee_retry_time := 0.0
var _panic_enemies: Dictionary = {} # WeakRef: panika trwa do zniknięcia zagrożenia.
var _equip_rack: WeakRef
var _knight_target: WeakRef
var _knight_scan_time := 0.0
var _intercept_time := 0.0
var _combat_time := 0.0

var current_cell := Vector3i.ZERO
var is_moving := false
var last_interrupt_reason := ""
var _pathfinder: VoxelPathfinder
var _world: Node3D
var _path: Array[Vector3i] = []
var _path_index := 1
var _waypoints: Array[Vector3] = []
var _waypoint_index := 0
var _segment_to := Vector3i.ZERO
var _at_anchor := true


func configure(pathfinder: VoxelPathfinder, world: Node3D) -> void:
	if is_instance_valid(_pathfinder):
		_pathfinder.graph_changed.disconnect(_on_graph_changed)
	if is_instance_valid(_world) and _world.has_signal("blueprints_changed") \
			and _world.is_connected("blueprints_changed", _on_blueprints_changed):
		_world.disconnect("blueprints_changed", _on_blueprints_changed)
	_pathfinder = pathfinder
	_world = world
	_pathfinder.graph_changed.connect(_on_graph_changed)
	if _world.has_signal("blueprints_changed"):
		_world.connect("blueprints_changed", _on_blueprints_changed)
	add_to_group("voxel_workers")
	# Menedżer świata (priorytet 0) aktualizuje graf PRZED ruchem pracownika.
	process_physics_priority = 10
	collision_layer = 0
	collision_mask = 0


func reset_to(cell: Vector3i) -> bool:
	clear_assignment() # Reset mapy usuwa też ładunek; nie tworzy nowego dropu.
	role = Role.CIVILIAN
	health = max_health
	_apply_role_visual()
	role_changed.emit(role)
	health_changed.emit(health, max_health)
	# Jawny spawn/reset to jedyne miejsce, które teleportuje pracownika.
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	_waypoints.clear()
	_at_anchor = true
	last_interrupt_reason = ""
	if _pathfinder == null or not _pathfinder.is_walkable(cell):
		visible = false
		return false
	current_cell = cell
	_segment_to = cell
	global_position = _world.to_global(_pathfinder.surface_position(cell))
	visible = true
	status_changed.emit("Gotowy. PPM na złoty blok wyznacza cel.")
	return true


func move_to(target_cell: Vector3i) -> bool:
	if _pathfinder == null or not is_alive():
		return false
	# Zmiana rozkazu w połowie kroku zachowuje rozpoczęty odcinek.
	# Nie szukamy 'najbliższego' punktu po drugiej stronie ściany/przepaści.
	var start := current_cell
	if not _at_anchor:
		if not _pathfinder.can_step(current_cell, _segment_to):
			status_changed.emit("Brak podparcia rozpoczętego kroku. R: reset.")
			return false
		start = _segment_to
	var route := _pathfinder.find_path(start, target_cell)
	if route.is_empty():
		status_changed.emit("Cel niedostępny. Poprzedni rozkaz pozostaje bez zmian.")
		return false
	if not _at_anchor:
		route.push_front(current_cell)
	_path = route
	_path_index = 1
	last_interrupt_reason = ""
	if _path.size() == 1:
		_finish()
		return true
	is_moving = true
	if _at_anchor:
		_begin_segment(_path[_path_index])
	status_changed.emit("Idę do %s. LPM na schodek przerywa drogę." % target_cell)
	return true


func _begin_segment(next_cell: Vector3i) -> void:
	var a := _pathfinder.surface_position(current_cell)
	var b := _pathfinder.surface_position(next_cell)
	_segment_to = next_cell
	_at_anchor = false
	_waypoints.clear()
	_waypoint_index = 0
	# Nie lerpujemy po przekątnej przez wnętrze sześcianu schodka.
	if next_cell.y > current_cell.y:
		_waypoints.append(_world.to_global(Vector3(a.x, b.y, a.z)))
	elif next_cell.y < current_cell.y:
		_waypoints.append(_world.to_global(Vector3(b.x, a.y, b.z)))
	_waypoints.append(_world.to_global(b))


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	if autonomy_enabled:
		if role == Role.KNIGHT:
			_tick_knight(delta)
		elif is_instance_valid(_tasks):
			_scan_threats(delta)
			_tick_brain(delta)
	if not is_moving or delta <= 0.0:
		return
	var previous := global_position
	var budget := move_speed * delta
	# Stała prędkość niezależna od FPS; reszta kroku przechodzi na kolejny odcinek.
	while is_moving and budget > 0.0:
		var target := _waypoints[_waypoint_index]
		var distance := global_position.distance_to(target)
		if distance > budget:
			global_position = global_position.move_toward(target, budget)
			break
		global_position = target
		budget -= distance
		_waypoint_index += 1
		if _waypoint_index == _waypoints.size():
			current_cell = _segment_to
			_at_anchor = true
			_path_index += 1
			if _path_index == _path.size():
				_finish()
			else:
				_begin_segment(_path[_path_index])
	velocity = (global_position - previous) / delta if is_moving else Vector3.ZERO


func _on_graph_changed() -> void:
	_skipped_tasks.clear()
	# commit_build usuwa projekt i emituje graf synchronicznie. Dopiero po
	# powrocie zatwierdzamy zużycie ładunku; własny sukces nie jest interruptem.
	if _committing_build:
		return
	# Walidujemy również AKTUALNY odcinek i same krawędzie (np. nowy sufit).
	# Zmiana daleko od pozostałej trasy nie przerywa pracy.
	if is_moving and not _pathfinder.is_path_valid(_path, _path_index - 1):
		is_moving = false
		velocity = Vector3.ZERO
		_path.clear()
		last_interrupt_reason = "Droga przerwana — ruch anulowany."
		movement_cancelled.emit(last_interrupt_reason)
		status_changed.emit(last_interrupt_reason)
	elif autonomy_enabled and state == State.WORKING:
		if not _pathfinder.is_walkable(current_cell) or not _can_work_here():
			abort_task("Utrata dostępu do miejsca pracy.")


func _on_blueprints_changed() -> void:
	_skipped_tasks.clear()
	if _committing_build or current_task.is_empty():
		return
	if current_task.type == TaskManager.TaskType.BUILD and not _world.has_blueprint(current_task.target_cell):
		abort_task("Projekt stracił podparcie — przerywam budowę i upuszczam ładunek.")


func _finish() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	destination_reached.emit(current_cell)
	status_changed.emit("FLEEING: przy krysztale. Czekam na zniknięcie zagrożenia." \
		if state == State.FLEEING else "Cel osiągnięty: %s" % current_cell)


func configure_tasks(manager: TaskManager, warehouse: Vector3i) -> void:
	_tasks = manager
	_warehouse = warehouse
	if not movement_cancelled.is_connected(abort_task):
		movement_cancelled.connect(abort_task)
	_carry_visual = get_node_or_null("CarriedResource") as MeshInstance3D
	if _carry_visual == null:
		_carry_visual = MeshInstance3D.new()
		_carry_visual.name = "CarriedResource"
		_carry_visual.position = Vector3(0, 0.95, 0.4)
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.35
		_carry_visual.mesh = box
		add_child(_carry_visual)
	_carry_visual.hide()


func clear_assignment() -> void:
	# Wywoływane PRZED resetem świata, bez tworzenia surowca w usuwanej mapie.
	if is_instance_valid(_tasks) and not current_task.is_empty():
		_tasks.release_task(current_task.id, get_instance_id())
	current_task = {}
	carried_material = 0
	state = State.IDLE
	_poll_time = 0.5
	_work_time = 0.0
	_committing_build = false
	_equip_rack = null
	_knight_target = null
	_knight_scan_time = 0.0
	_intercept_time = 0.0
	_combat_time = 0.0
	_panic_enemies.clear()
	_threat_scan_time = 0.0
	_flee_retry_time = 0.0
	_skipped_tasks.clear()
	if is_instance_valid(_carry_visual):
		_carry_visual.hide()


func abort_task(reason: String) -> void:
	var was_fleeing := state == State.FLEEING
	# Rezerwacja wraca do kolejki. Podniesiony zasób już nie ma starego HAUL;
	# nowy fizyczny drop zgłosi własne zadanie po wylądowaniu.
	if not current_task.is_empty() and is_instance_valid(_tasks):
		_skipped_tasks[current_task.id] = true
		_tasks.release_task(current_task.id, get_instance_id())
	if carried_material > 0:
		_world.spawn_debris(carried_material, global_position + Vector3.UP * 0.4)
		carried_material = 0
		_carry_visual.hide()
	current_task = {}
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	_equip_rack = null
	_knight_target = null
	_knight_scan_time = 0.0
	_combat_time = 0.0
	state = State.GUARDING if role == Role.KNIGHT else (State.FLEEING if was_fleeing else State.IDLE)
	_flee_retry_time = 0.5
	_poll_time = 0.5
	last_interrupt_reason = reason
	status_changed.emit(reason)


func _tick_brain(delta: float) -> void:
	if state == State.EQUIPPING:
		_tick_equipping()
		return
	if state == State.FLEEING:
		_tick_flee(delta)
		return # W panice nie rezerwujemy kolejnych zadań ani materiałów.
	_retry_round_time = maxf(0.0, _retry_round_time - delta)
	if not current_task.is_empty() and not _tasks.owns_task(current_task.id, get_instance_id()):
		abort_task("Cel zniknął albo zadanie zostało anulowane.")
		return
	match state:
		State.IDLE:
			_poll_time -= delta
			if _poll_time <= 0.0 and not is_moving:
				_poll_time = 0.5
				_claim_task()
		State.MOVING_TO_TASK:
			if is_moving:
				return
			if current_task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.BUILD]:
				if not _can_work_here():
					abort_task("Brak dostępu do miejsca pracy.")
					return
				state = State.WORKING
				_work_time = 0.0
				status_changed.emit("WORKING: buduję przez 1 sekundę." if current_task.type == TaskManager.TaskType.BUILD \
					else "WORKING: kopię przez 1 sekundę.")
			else:
				_pick_up_resource()
		State.WORKING:
			if not _can_work_here():
				abort_task("Miejsce pracy stało się niedostępne.")
				return
			_work_time += delta
			if _work_time >= 1.0:
				if current_task.type == TaskManager.TaskType.BUILD:
					_commit_carried_block()
				else:
					_world.request_remove_voxel(current_task.target_cell)
					_tasks.complete_task(current_task.id, get_instance_id())
					_return_idle("Wykopano. Czekam na kolejne zadanie.")
		State.FETCHING_RESOURCE:
			if not is_moving:
				_fetch_build_resource()
		State.HAULING:
			if not is_moving:
				if current_cell != _warehouse or not _pathfinder.is_walkable(_warehouse):
					abort_task("Magazyn jest niedostępny — upuszczam surowiec.")
					return
				if _world.deposit_resource(carried_material) == null:
					abort_task("Magazyn jest pełny lub zabudowany — upuszczam surowiec.")
					return
				carried_material = 0
				_carry_visual.hide()
				_return_idle("Surowiec odłożony w magazynie.")


func _claim_task() -> void:
	var excluded: Array[int] = []
	for id: int in _skipped_tasks:
		excluded.append(id)
	# Limit pracy na jedno odpytanie; nieosiągalny najbliższy cel nie zagłodzi reszty.
	for attempt in range(8):
		var task := _tasks.get_next_task(current_cell, get_instance_id(), excluded)
		if task.is_empty():
			# Najpierw pełna runda kolejki, potem ponowienie odrzuconych celów.
			# Wygaszanie pojedynczych ID mogłoby zagłodzić dalsze zadania,
			# gdy bliższych nieosiągalnych zadań jest więcej niż budżet 8.
			if _retry_round_time <= 0.0:
				_skipped_tasks.clear()
				_retry_round_time = 2.0
			return
		current_task = task
		# BUILD planujemy od magazynu: trasa obecna->magazyn oraz magazyn->cel.
		# Rezerwacja materiału jest już w TaskManager; przy porażce ją zwolnimy.
		var building: bool = task.type == TaskManager.TaskType.BUILD
		var approach := _find_approach(task, _warehouse) if building else _find_approach(task)
		if approach.x >= 0:
			state = State.FETCHING_RESOURCE if building else State.MOVING_TO_TASK
			if move_to(_warehouse if building else approach):
				status_changed.emit("FETCHING_RESOURCE: idę po zarezerwowany surowiec." if building \
					else "MOVING_TO_TASK: %s" % TaskManager.TaskType.keys()[task.type])
				return
		excluded.append(task.id)
		_skipped_tasks[task.id] = true
		_tasks.release_task(task.id, get_instance_id())
		current_task = {}
		state = State.IDLE


func _find_approach(task: Dictionary, from_cell := Vector3i(-1, -1, -1)) -> Vector3i:
	var candidates: Array[Vector3i] = []
	if task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.BUILD]:
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			# Budowa z sąsiedniej kolumny: najwyżej jeden poziom różnicy.
			var min_y := -1 if task.type == TaskManager.TaskType.BUILD else -2
			for offset_y in range(min_y, 1):
				candidates.append(task.target_cell + direction + Vector3i.UP * offset_y)
	else:
		var resource := _tasks.get_resource(task)
		if resource == null or not resource.is_available():
			return Vector3i(-1, -1, -1)
		var cell := Vector3i(_world.to_local(resource.global_position).floor())
		for x in range(-1, 2):
			for z in range(-1, 2):
				for y in range(-2, 2):
					candidates.append(cell + Vector3i(x, y, z))
	var best := Vector3i(-1, -1, -1)
	var best_cost := INF
	var start := current_cell if _at_anchor else _segment_to
	if from_cell.x >= 0:
		start = from_cell
	for cell in candidates:
		if not _pathfinder.is_walkable(cell) or not _in_reach(task, cell):
			continue
		var route := _pathfinder.find_path(start, cell)
		if route.is_empty():
			continue
		if task.type == TaskManager.TaskType.HAUL and _pathfinder.find_path(cell, _warehouse).is_empty():
			continue # Nie podnosimy celowo ładunku bez drogi do magazynu.
		var cost := 0.0
		for i in range(1, route.size()):
			cost += Vector3(route[i]).distance_to(Vector3(route[i - 1]))
		if cost < best_cost:
			best_cost = cost
			best = cell
	return best


func _in_reach(task: Dictionary, stand: Vector3i) -> bool:
	var hand := _pathfinder.surface_position(stand) + Vector3.UP * 0.85
	var target: Vector3
	var allowed_solid := Vector3i(-1, -1, -1)
	if task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.BUILD]:
		allowed_solid = task.target_cell
		target = Vector3(task.target_cell) + Vector3.ONE * 0.5
	else:
		var resource := _tasks.get_resource(task)
		if resource == null:
			return false
		target = _world.to_local(resource.global_position)
	if hand.distance_to(target) > 2.0:
		return false
	# Krótki test widoczności w danych: ręka nie sięga przez inny solidny blok.
	var steps := maxi(1, ceili(hand.distance_to(target) / 0.1))
	for i in range(1, steps + 1):
		var sample := Vector3i(hand.lerp(target, float(i) / steps).floor())
		if sample != allowed_solid and _world.get_voxel_material(sample) > 0:
			return false
	return true


func _can_work_here() -> bool:
	if current_task.is_empty() or not _pathfinder.is_walkable(current_cell) \
			or not _in_reach(current_task, current_cell):
		return false
	if current_task.type == TaskManager.TaskType.BUILD:
		var offset: Vector3i = current_cell - current_task.target_cell
		return carried_material > 0 and _world.is_build_ready(current_task.target_cell) \
			and absi(offset.x) + absi(offset.z) == 1 and offset.y >= -1 and offset.y <= 0
	return _world.get_voxel_material(current_task.target_cell) > 0


func _fetch_build_resource() -> void:
	if current_cell != _warehouse or not _pathfinder.is_walkable(_warehouse):
		abort_task("Magazyn stał się niedostępny.")
		return
	# Sprawdzamy ponownie dojście zanim usuniemy fizyczny surowiec ze sterty.
	var approach := _find_approach(current_task)
	if approach.x < 0:
		abort_task("Brak drogi z magazynu do projektu.")
		return
	carried_material = _tasks.take_build_resource(current_task.id, get_instance_id())
	if carried_material <= 0:
		abort_task("Zarezerwowany surowiec jest już niedostępny.")
		return
	_carry_visual.material_override = _world.material_for(carried_material)
	_carry_visual.show()
	state = State.MOVING_TO_TASK
	if not move_to(approach):
		abort_task("Droga na budowę przerwana — upuszczam surowiec.")
	else:
		status_changed.emit("BUILD: niosę materiał do projektu.")


func _commit_carried_block() -> void:
	_committing_build = true
	var succeeded: bool = _world.commit_build(current_task.target_cell, carried_material)
	_committing_build = false
	if not succeeded:
		abort_task("Nie można postawić bloku: brak podpory lub zajęte miejsce.")
		return
	# World usunął zadanie razem z projektem. Jedna sztuka zmieniła się w voxel.
	carried_material = 0
	_carry_visual.hide()
	_return_idle("BUILD ukończony. Blok jest częścią konstrukcji.")


func _pick_up_resource() -> void:
	var resource := _tasks.get_resource(current_task)
	if resource == null or not _in_reach(current_task, current_cell):
		abort_task("Surowiec przesunął się poza zasięg.")
		return
	carried_material = resource.take() # take() usuwa stary HAUL i ciało ze świata.
	if carried_material == 0:
		abort_task("Surowiec ponownie się porusza.")
		return
	current_task = {}
	_carry_visual.material_override = _world.material_for(carried_material)
	_carry_visual.show()
	state = State.HAULING
	if not move_to(_warehouse):
		abort_task("Brak drogi do magazynu — upuszczam surowiec.")
	else:
		status_changed.emit("HAULING: niosę surowiec do magazynu.")


func _return_idle(message: String) -> void:
	current_task = {}
	state = State.IDLE
	_poll_time = 0.5
	status_changed.emit(message)


func _exit_tree() -> void:
	if is_instance_valid(_tasks) and not current_task.is_empty():
		_tasks.release_task(current_task.id, get_instance_id())


func configure_threats(crystal: Node3D) -> void:
	_home_crystal = crystal
	_panic_enemies.clear()
	_threat_scan_time = 0.0


func _scan_threats(delta: float) -> void:
	if role == Role.KNIGHT:
		return
	_threat_scan_time -= delta
	if _threat_scan_time > 0.0:
		return
	_threat_scan_time = 0.5
	if not is_instance_valid(_home_crystal) or not _home_crystal.is_alive():
		return
	for enemy in get_tree().get_nodes_in_group("voxel_enemies"):
		if enemy.get("_world") != _world or not enemy.is_alive():
			continue
		if global_position.distance_squared_to(enemy.global_position) < 16.0:
			_panic_enemies[enemy.get_instance_id()] = weakref(enemy)
	if not _panic_enemies.is_empty() and state != State.FLEEING:
		abort_task("Zagrożenie! Porzucam pracę i upuszczam ładunek.")
		state = State.FLEEING
		_flee_retry_time = 0.0


func _tick_flee(delta: float) -> void:
	for id: int in _panic_enemies.keys():
		var enemy: Node3D = _panic_enemies[id].get_ref()
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree() \
				or not enemy.is_alive() or enemy.get("_world") != _world:
			_panic_enemies.erase(id)
	if _panic_enemies.is_empty() or not is_instance_valid(_home_crystal) or not _home_crystal.is_alive():
		is_moving = false
		velocity = Vector3.ZERO
		_path.clear()
		_panic_enemies.clear()
		_return_idle("Zagrożenie minęło. Wracam do pracy.")
		return
	if is_moving or (_at_anchor and current_cell == _home_crystal.cell):
		return
	_flee_retry_time -= delta
	if _flee_retry_time <= 0.0:
		_flee_retry_time = 0.5
		if move_to(_home_crystal.cell):
			status_changed.emit("FLEEING: uciekam do kryształu.")
		else:
			status_changed.emit("FLEEING: droga do kryształu odcięta. Czekam na przejście.")


func is_alive() -> bool:
	return health > 0 and visible and is_inside_tree() and not is_queued_for_deletion()


func take_damage(amount: int, _attacker: Node3D = null) -> void:
	if amount <= 0 or not is_alive():
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	if health == 0:
		# Węzeł pozostaje jako uchwyt sceny do resetu R; kapsułka znika.
		# Zwalniamy również ewentualne zadanie i fizyczny ładunek cywila.
		abort_task("Pracownik poległ. R: rozpocznij próbę od nowa.")
		state = State.DEAD
		_panic_enemies.clear()
		hide()
		died.emit()


func request_rearm(rack: Node3D) -> bool:
	if not is_alive() or role != Role.CIVILIAN or not autonomy_enabled \
			or not is_instance_valid(rack) or rack.get("_world") != _world or not rack.is_available():
		return false
	abort_task("Idę do zbrojowni. Zwalniam zadanie i odkładam ładunek.")
	_equip_rack = weakref(rack)
	state = State.EQUIPPING
	if not move_to(rack.cell):
		abort_task("Zbrojownia jest nieosiągalna.")
		return false
	status_changed.emit("EQUIPPING: idę po miecz i tarczę.")
	return true


func _tick_equipping() -> void:
	var rack := _equip_rack.get_ref() as Node3D if _equip_rack != null else null
	if not is_instance_valid(rack) or not rack.is_available():
		abort_task("Zbrojownia utraciła dostęp lub podporę.")
	elif not is_moving and not rack.equip(self):
		abort_task("Nie dotarłem do zbrojowni — pozostaję cywilem.")


func become_knight(rack: Node3D) -> bool:
	# Tylko ukończone dojście, nigdy zdalna zmiana klasy lub leczenie spamem.
	if not is_alive() or role != Role.CIVILIAN or state != State.EQUIPPING \
			or _equip_rack == null or _equip_rack.get_ref() != rack \
			or not is_instance_valid(rack) or not rack.is_available() \
			or not _at_anchor or is_moving or current_cell != rack.cell:
		return false
	_equip_rack = null
	_panic_enemies.clear()
	role = Role.KNIGHT
	state = State.GUARDING
	_knight_scan_time = 0.0
	_combat_time = 0.0
	_apply_role_visual()
	role_changed.emit(role)
	status_changed.emit("GUARDING: rycerz gotowy. Wykrywa wrogów w promieniu 8 m.")
	return true


func _apply_role_visual() -> void:
	var visual := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if visual != null:
		# Materiał konkretnej jednostki, bez zmieniania współdzielonego mesha.
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.28, 0.48, 0.95) if role == Role.KNIGHT else Color(0.12, 0.7, 0.4)
		material.metallic = 0.65 if role == Role.KNIGHT else 0.0
		material.roughness = 0.45
		visual.material_override = material
	for equipment in ["Sword", "Shield"]:
		var item := get_node_or_null(equipment) as MeshInstance3D
		if item == null and role == Role.KNIGHT:
			item = MeshInstance3D.new()
			item.name = equipment
			var box := BoxMesh.new()
			box.size = Vector3(0.09, 0.85, 0.09) if equipment == "Sword" else Vector3(0.12, 0.6, 0.4)
			var metal := StandardMaterial3D.new()
			metal.albedo_color = Color(0.75, 0.84, 0.95)
			metal.metallic = 0.7
			box.material = metal
			item.mesh = box
			item.position = Vector3(0.38, 1.0, 0) if equipment == "Sword" else Vector3(-0.36, 1.0, 0)
			add_child(item)
		if item != null:
			item.visible = role == Role.KNIGHT


func _tick_knight(delta: float) -> void:
	_knight_scan_time -= delta
	_intercept_time -= delta
	var enemy := _knight_target.get_ref() as Node3D if _knight_target != null else null
	if not _valid_enemy(enemy):
		_knight_target = null
		_combat_time = 0.0
		if state != State.GUARDING:
			_stop_combat_route()
			state = State.GUARDING
			_knight_scan_time = 0.0
			status_changed.emit("GUARDING: brak celu. Pilnuję okolicy.")
		if _knight_scan_time > 0.0:
			return
		_knight_scan_time = 0.5
		enemy = _select_enemy()
		if enemy == null:
			return
		_knight_target = weakref(enemy)
		_intercept_time = 0.0
	if CombatRules.can_melee(self, enemy):
		_stop_combat_route()
		if state != State.IN_COMBAT:
			state = State.IN_COMBAT
			_combat_time = 0.0
			status_changed.emit("IN_COMBAT: walczę mieczem.")
		_combat_time += delta
		if _combat_time >= knight_attack_seconds:
			_combat_time = 0.0
			enemy.take_damage(knight_damage, self)
		return
	_combat_time = 0.0 # Wyjście z zasięgu przerywa rozpoczęty zamach.
	if state != State.INTERCEPTING:
		state = State.INTERCEPTING
		_intercept_time = 0.0
	if _intercept_time > 0.0:
		return
	_intercept_time = 0.4
	var approach := _find_intercept_cell(enemy)
	if approach.x < 0 or not move_to(approach):
		_stop_combat_route()
		_knight_target = null
		state = State.GUARDING
		_knight_scan_time = 0.5
		status_changed.emit("GUARDING: wróg za przeszkodą. Szukam dostępnego celu.")
	else:
		status_changed.emit("INTERCEPTING: przechwytuję wroga.")


func _valid_enemy(enemy: Node3D) -> bool:
	return is_instance_valid(enemy) and enemy.is_inside_tree() and not enemy.is_queued_for_deletion() \
		and enemy.get("_world") == _world and enemy.is_alive()


func _select_enemy() -> Node3D:
	var best: Node3D
	var distance := INF
	for candidate in get_tree().get_nodes_in_group("voxel_enemies"):
		if not _valid_enemy(candidate):
			continue
		var squared := global_position.distance_squared_to(candidate.global_position)
		if squared > knight_sense_radius * knight_sense_radius or squared >= distance:
			continue
		# Najbliższy niedostępny wróg nie blokuje przechwycenia innego.
		if CombatRules.can_melee(self, candidate) or _find_intercept_cell(candidate).x >= 0:
			distance = squared
			best = candidate
	return best


func _find_intercept_cell(enemy: Node3D) -> Vector3i:
	var start := current_cell if _at_anchor else _segment_to
	var best := Vector3i(-1, -1, -1)
	var cost := INF
	var centers: Array[Vector3i] = [enemy.current_cell]
	if not enemy.get("_at_anchor"):
		centers.append(enemy.get("_segment_to"))
	for center in centers:
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in range(-1, 2):
				var cell := center + direction + Vector3i.UP * dy
				if not _pathfinder.is_walkable(cell) or not CombatRules.can_melee_from(
					_world, _pathfinder, cell, _world.to_global(_pathfinder.surface_position(cell)), enemy):
					continue
				var route := _pathfinder.find_path(start, cell)
				if route.is_empty():
					continue
				var distance := 0.0
				for i in range(1, route.size()):
					distance += Vector3(route[i]).distance_to(Vector3(route[i - 1]))
				if distance < cost:
					cost = distance
					best = cell
	return best


func _stop_combat_route() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	# Zachowujemy waypoint rozpoczętego kroku: kolejny move_to nie teleportuje.
