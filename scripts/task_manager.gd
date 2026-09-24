class_name TaskManager
extends Node
## Globalna kolejka zadań. Wszystkie operacje wykonuje główny wątek.
## Rezerwacja nie zawiera await: drugi pracownik nie pobierze tego samego zadania.

signal tasks_changed

enum TaskType { MINE, HAUL, BUILD }
enum TaskState { PENDING, RESERVED }

var tasks: Array[Dictionary] = []
var _world: Node3D
var _next_id := 1


func configure(world: Node3D) -> void:
	_world = world


func add_mine_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or _world.get_voxel_material(cell) <= 0:
		return -1
	for task in tasks:
		if task.type == TaskType.MINE and task.target_cell == cell:
			return task.id
	var task := _make_task(TaskType.MINE, cell)
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func add_build_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or not _world.has_blueprint(cell):
		return -1
	for task in tasks:
		if task.type == TaskType.BUILD and task.target_cell == cell:
			return task.id
	var task := _make_task(TaskType.BUILD, cell)
	task.resource_withdrawn = false
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func add_haul_task(resource: Node3D) -> int:
	if not is_instance_valid(_world) or not _resource_available(resource):
		return -1
	var resource_id := resource.get_instance_id()
	for task in tasks:
		if task.type == TaskType.HAUL and task.resource_id == resource_id:
			return task.id
	var cell := Vector3i(_world.to_local(resource.global_position).floor())
	var task := _make_task(TaskType.HAUL, cell)
	task.resource = weakref(resource)
	task.resource_id = resource_id
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func get_next_task(
	worker_pos: Vector3i,
	worker_id: int = 0,
	excluded_ids: Array[int] = []
) -> Dictionary:
	# Wykluczenia należą do konkretnego pracownika: nie blokują innych agentów.
	var changed := _prune_stale_tasks()
	var nearest: Dictionary = {}
	var nearest_distance := INF
	for task in tasks:
		if task.state != TaskState.PENDING or task.id in excluded_ids:
			continue
		if task.type == TaskType.BUILD:
			# Projekt na projekcie pozostaje w kolejce, lecz czeka na budowę
			# dolnego poziomu. Materiał musi istnieć fizycznie w magazynie.
			var warehouse := _warehouse()
			if not _world.is_build_ready(task.target_cell) or warehouse == null \
					or warehouse.available_count() <= 0:
				continue
		var distance := Vector3(worker_pos).distance_squared_to(Vector3(task.target_cell))
		if distance < nearest_distance or (is_equal_approx(distance, nearest_distance) \
				and (nearest.is_empty() or task.id < nearest.id)):
			nearest = task
			nearest_distance = distance
	if not nearest.is_empty():
		# Rezerwujemy konkretny surowiec oraz zadanie w tej samej funkcji,
		# bez await. Dwóch budowniczych nie wyda tej samej sztuki materiału.
		if nearest.type == TaskType.BUILD and not _warehouse().reserve(nearest.id):
			nearest = {}
		else:
			nearest.state = TaskState.RESERVED
			nearest.owner_id = worker_id
			changed = true
	if changed:
		tasks_changed.emit()
	return nearest


func take_build_resource(task_id: int, owner_id: int) -> int:
	# owns_task aktualizuje też rezerwacje, np. po wypchnięciu surowca.
	if not owns_task(task_id, owner_id):
		return 0
	for task in tasks:
		if task.id != task_id:
			continue
		if task.type != TaskType.BUILD or task.resource_withdrawn \
				or not _world.is_build_ready(task.target_cell):
			return 0
		var warehouse := _warehouse()
		if warehouse == null or not warehouse.has_reservation(task_id):
			return 0
		# Przed usunięciem ciała przechodzimy w stan "materiał u pracownika".
		# Sygnał zmiany zapasu nie może anulować prawidłowego BUILD.
		task.resource_withdrawn = true
		var material: int = warehouse.take_reserved(task_id)
		if material == 0:
			task.resource_withdrawn = false
			release_task(task_id, owner_id)
		return material
	return 0


func release_task(task_id: int, owner_id: int = 0) -> bool:
	for task in tasks:
		if task.id != task_id:
			continue
		if task.state != TaskState.RESERVED or task.owner_id != owner_id:
			return false
		_release_stock(task)
		task.state = TaskState.PENDING
		task.owner_id = 0
		if task.type == TaskType.BUILD:
			task.resource_withdrawn = false
		tasks_changed.emit()
		return true
	return false


func complete_task(task_id: int, owner_id: int = 0) -> bool:
	for i in range(tasks.size()):
		var task := tasks[i]
		if task.id != task_id:
			continue
		if task.state == TaskState.RESERVED and task.owner_id != owner_id:
			return false
		if task.state == TaskState.PENDING and owner_id != 0:
			return false
		_release_stock(task)
		tasks.remove_at(i)
		tasks_changed.emit()
		return true
	return false


func owns_task(task_id: int, owner_id: int) -> bool:
	if _prune_stale_tasks():
		tasks_changed.emit()
	for task in tasks:
		if task.id == task_id:
			return task.state == TaskState.RESERVED and task.owner_id == owner_id
	return false


func invalidate_build_cells(changed_cells: Array[Vector3i]) -> void:
	var cells: Dictionary = {}
	for cell in changed_cells:
		cells[cell] = true
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		if task.type == TaskType.BUILD and cells.has(task.target_cell):
			_release_stock(task)
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func invalidate_mine_cells(changed_cells: Array[Vector3i]) -> void:
	# Świat wywołuje to PO zatwierdzeniu usunięcia i odłączenia całej struktury.
	var changed: Dictionary = {}
	for cell in changed_cells:
		changed[cell] = true
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.MINE and changed.has(tasks[i].target_cell):
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func cancel_resource(resource_id: int) -> void:
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.HAUL and tasks[i].resource_id == resource_id:
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func clear_tasks() -> void:
	var warehouse := _warehouse()
	if warehouse != null:
		warehouse.clear_reservations()
	tasks.clear()
	# ID nie są ponownie używane: stary uchwyt nigdy nie trafi w nowe zadanie.
	tasks_changed.emit()


func get_resource(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("resource") as WeakRef
	if reference == null:
		return null
	var resource := reference.get_ref() as Node3D
	return resource if _resource_available(resource) else null


func _make_task(type: TaskType, cell: Vector3i) -> Dictionary:
	var task := {
		"id": _next_id,
		"type": type,
		"target_cell": cell,
		"state": TaskState.PENDING,
		"owner_id": 0,
	}
	_next_id += 1
	return task


func _resource_available(resource: Node3D) -> bool:
	return is_instance_valid(resource) and not resource.is_queued_for_deletion() \
		and not resource.get("stored") and not resource.get("picked_up")


func _prune_stale_tasks() -> bool:
	var changed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		var valid := is_instance_valid(_world)
		if task.type == TaskType.MINE:
			valid = valid and _world.get_voxel_material(task.target_cell) > 0
		elif task.type == TaskType.HAUL:
			var resource := get_resource(task)
			valid = valid and resource != null
			if valid:
				# Upuszczony blok może przesunąć się po zgłoszeniu zadania.
				task.target_cell = Vector3i(_world.to_local(resource.global_position).floor())
		elif task.type == TaskType.BUILD:
			valid = valid and _world.has_blueprint(task.target_cell)
			if valid and task.state == TaskState.RESERVED and not task.resource_withdrawn:
				var warehouse := _warehouse()
				if warehouse == null or not warehouse.has_reservation(task.id) \
						or not _world.is_build_ready(task.target_cell):
					_release_stock(task)
					task.state = TaskState.PENDING
					task.owner_id = 0
					changed = true
		if not valid:
			_release_stock(task)
			tasks.remove_at(i)
			changed = true
	return changed


func _warehouse() -> Node:
	if is_instance_valid(_world) and _world.has_method("get_warehouse"):
		return _world.get_warehouse()
	return null


func _release_stock(task: Dictionary) -> void:
	if task.type != TaskType.BUILD:
		return
	var warehouse := _warehouse()
	if warehouse != null:
		warehouse.release(task.id)
