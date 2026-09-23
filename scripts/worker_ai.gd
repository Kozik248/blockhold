class_name WorkerAI
extends CharacterBody3D
## PoC ruchu po grafie. Origin = stopy; kapsułka zajmuje < 2 m wysokości.
## Ruch kinematyczny move_toward; bez grawitacji i kolizji z ruchomym gruzem.

signal movement_cancelled(reason: String)
signal destination_reached(cell: Vector3i)
signal status_changed(message: String)

@export_range(0.1, 10.0) var move_speed := 1.5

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
	_pathfinder = pathfinder
	_world = world
	_pathfinder.graph_changed.connect(_on_graph_changed)
	# Menedżer świata (priorytet 0) aktualizuje graf PRZED ruchem pracownika.
	process_physics_priority = 10
	collision_layer = 0
	collision_mask = 0


func reset_to(cell: Vector3i) -> bool:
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
	if _pathfinder == null or not visible:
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
	# Walidujemy również AKTUALNY odcinek i same krawędzie (np. nowy sufit).
	# Zmiana daleko od pozostałej trasy nie przerywa pracy.
	if is_moving and not _pathfinder.is_path_valid(_path, _path_index - 1):
		is_moving = false
		velocity = Vector3.ZERO
		_path.clear()
		last_interrupt_reason = "Droga przerwana — ruch anulowany."
		movement_cancelled.emit(last_interrupt_reason)
		status_changed.emit(last_interrupt_reason)


func _finish() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	destination_reached.emit(current_cell)
	status_changed.emit("Cel osiągnięty: %s" % current_cell)
