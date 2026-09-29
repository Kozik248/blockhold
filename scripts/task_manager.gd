class_name TaskManager
extends Node
## Globalna kolejka zadań. Wszystkie operacje wykonuje główny wątek.
## Rezerwacja nie zawiera await: drugi pracownik nie pobierze tego samego zadania.

signal tasks_changed

enum TaskType { MINE, HAUL, BUILD, CHOP_TREE, CRAFT_PLANKS }
enum TaskState { PENDING, RESERVED }

const Catalog = preload("res://scripts/block_catalog.gd")

var tasks: Array[Dictionary] = []
var _world: Node3D
var _next_id := 1
var _loose_build_reservations: Dictionary = {} # Resource instance ID -> BUILD/CRAFT ID.


func configure(world: Node3D) -> void:
	_world = world


func add_mine_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or _world.get_voxel_material(cell) <= 0:
		return -1
	cell = _world.get_block_state(cell).anchor
	for task in tasks:
		if task.type == TaskType.MINE and task.target_cell == cell:
			return task.id
	var task := _make_task(TaskType.MINE, cell)
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func add_mine_tasks(cells: Array[Vector3i]) -> int:
	if not is_instance_valid(_world):
		return 0
	var existing: Dictionary = {}
	for task in tasks:
		if task.type == TaskType.MINE:
			existing[task.target_cell] = true
	var count := 0
	for cell in cells:
		if _world.get_voxel_material(cell) <= 0:
			continue
		var anchor: Vector3i = _world.get_block_state(cell).anchor
		if existing.has(anchor):
			continue
		existing[anchor] = true
		tasks.append(_make_task(TaskType.MINE, anchor))
		count += 1
	if count > 0:
		tasks_changed.emit()
	return count


func add_build_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or not _world.has_blueprint(cell):
		return -1
	for task in tasks:
		if task.type == TaskType.BUILD and task.target_cell == cell:
			return task.id
	var task := _make_task(TaskType.BUILD, cell)
	task.resource_withdrawn = false
	task.required_material = Catalog.build_material(int(_world.get_blueprint_state(cell).get("id", 0)))
	if task.required_material <= 0:
		return -1
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func add_craft_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or not _world.is_crafting_station(cell):
		return -1
	# Każde kliknięcie zamawia osobną partię; jedna partia zużywa jedną kłodę.
	var task := _make_task(TaskType.CRAFT_PLANKS, cell)
	task.resource_withdrawn = false
	task.required_material = Catalog.WOOD_LOG
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func add_chop_task(tree: Node3D) -> int:
	# Drzewo jest encją, więc ID zadania wiążemy z instancją, a nie wokselem.
	if not _tree_available(tree):
		return -1
	var tree_id := tree.get_instance_id()
	for task in tasks:
		if task.type == TaskType.CHOP_TREE and task.tree_id == tree_id:
			return task.id
	var task := _make_task(TaskType.CHOP_TREE, tree.cell)
	task.tree = weakref(tree)
	task.tree_id = tree_id
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func get_tree_target(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("tree") as WeakRef
	var tree := reference.get_ref() as Node3D if reference != null else null
	return tree if _tree_available(tree) else null


func cancel_tree(tree_id: int) -> void:
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.CHOP_TREE and tasks[i].tree_id == tree_id:
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func _tree_available(tree: Node3D) -> bool:
	return is_instance_valid(_world) and is_instance_valid(tree) \
		and tree.is_inside_tree() and not tree.is_queued_for_deletion() \
		and tree.get("voxel_world") == _world and tree.has_method("is_available") \
		and tree.is_available()


func add_haul_task(resource: Node3D) -> int:
	if not is_instance_valid(_world) or not _resource_available(resource) \
			or _warehouse() == null or not _warehouse().is_active():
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
	var available_by_material: Dictionary = {}
	for task in tasks:
		if task.state != TaskState.PENDING or task.id in excluded_ids:
			continue
		if _needs_resource(task):
			# Wyższy projekt czeka na rzeczywistą podporę. Zadania produkcji
			# czekają na wolną stację; każde wymaga własnego typu materiału.
			if not _work_target_ready(task) or _station_busy(task):
				continue
			var material: int = task.required_material
			if not available_by_material.has(material):
				var warehouse := _warehouse()
				# Przy istniejącym magazynie produkcja czeka na HAUL. Luźny
				# materiał jest wyjątkiem wyłącznie dla startu bez magazynu.
				available_by_material[material] = warehouse.available_count(worker_pos, material) > 0 \
					if warehouse != null and warehouse.is_active() \
					else _find_loose_build_resource(worker_pos, material) != null
			if not available_by_material[material]:
				continue
		var distance := Vector3(worker_pos).distance_squared_to(Vector3(task.target_cell))
		if distance < nearest_distance or (is_equal_approx(distance, nearest_distance) \
				and (nearest.is_empty() or task.id < nearest.id)):
			nearest = task
			nearest_distance = distance
	if not nearest.is_empty():
		# Rezerwujemy konkretny surowiec oraz zadanie w tej samej funkcji,
		# bez await. Dwóch budowniczych nie wyda tej samej sztuki materiału.
		if _needs_resource(nearest) and not _reserve_build_resource(nearest, worker_pos):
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
		if not _needs_resource(task) or task.resource_withdrawn or not _work_target_ready(task):
			return 0
		if not _has_build_reservation(task):
			return 0
		# Przed usunięciem ciała przechodzimy w stan "materiał u pracownika".
		# Sygnał zmiany zapasu nie może anulować prawidłowego BUILD/CRAFT.
		task.resource_withdrawn = true
		var material := 0
		if task.get("loose_build_resource", false):
			var resource := get_build_resource(task_id)
			if resource != null:
				material = resource.take()
			_release_loose_stock(task)
		else:
			material = _warehouse().take_reserved(task_id, task.required_material)
		if material == 0:
			task.resource_withdrawn = false
			release_task(task_id, owner_id)
		return material
	return 0


func get_build_resource(task_id: int) -> Node3D:
	for task in tasks:
		if task.id != task_id or not _needs_resource(task):
			continue
		if task.get("loose_build_resource", false):
			var reference: WeakRef = task.get("build_resource") as WeakRef
			var resource := reference.get_ref() as Node3D if reference != null else null
			return resource if _loose_resource_available(resource, task_id, task.required_material) else null
		var warehouse := _warehouse()
		var resource: Node3D = warehouse.get_reserved_resource(task_id) if warehouse != null else null
		return resource if resource != null and int(resource.get("material_id")) == task.required_material else null
	return null


func is_build_resource_loose(task_id: int) -> bool:
	for task in tasks:
		if task.id == task_id:
			return task.get("loose_build_resource", false)
	return false


func _reserve_build_resource(task: Dictionary, worker_pos: Vector3i) -> bool:
	var warehouse := _warehouse()
	if warehouse != null and warehouse.is_active():
		if warehouse.reserve(task.id, worker_pos, task.required_material):
			task.loose_build_resource = false
			return true
		return false
	var resource := _find_loose_build_resource(worker_pos, task.required_material)
	if resource == null:
		return false
	task.loose_build_resource = true
	task.build_resource = weakref(resource)
	task.build_resource_id = resource.get_instance_id()
	_loose_build_reservations[resource.get_instance_id()] = task.id
	return true


func _has_build_reservation(task: Dictionary) -> bool:
	if task.get("loose_build_resource", false):
		return get_build_resource(task.id) != null
	var warehouse := _warehouse()
	return warehouse != null and warehouse.has_reservation(task.id) and get_build_resource(task.id) != null


func _find_loose_build_resource(worker_pos: Vector3i, material_id: int) -> Node3D:
	if not is_instance_valid(_world):
		return null
	var debris := _world.get_node_or_null("Debris")
	if debris == null:
		return null
	var best: Node3D
	var distance := INF
	for child in debris.get_children():
		var resource := child as Node3D
		if not _loose_resource_available(resource, -1, material_id):
			continue
		var hauling := false
		for task in tasks:
			if task.type == TaskType.HAUL and task.state == TaskState.RESERVED \
					and task.resource_id == resource.get_instance_id():
				hauling = true
				break
		if hauling:
			continue
		var squared: float = Vector3(worker_pos).distance_squared_to(_world.to_local(resource.global_position))
		if squared < distance:
			distance = squared
			best = resource
	return best


func _loose_resource_available(resource: Node3D, task_id: int = -1, material_id: int = 0) -> bool:
	return is_instance_valid(resource) and not resource.is_queued_for_deletion() \
		and resource.has_method("is_available") and resource.is_available() \
		and (material_id == 0 or int(resource.get("material_id")) == material_id) \
		and (not _loose_build_reservations.has(resource.get_instance_id()) \
			or _loose_build_reservations[resource.get_instance_id()] == task_id)


func release_task(task_id: int, owner_id: int = 0) -> bool:
	for task in tasks:
		if task.id != task_id:
			continue
		if task.state != TaskState.RESERVED or task.owner_id != owner_id:
			return false
		_release_stock(task)
		task.state = TaskState.PENDING
		task.owner_id = 0
		if _needs_resource(task):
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


func invalidate_craft_cells(changed_cells: Array[Vector3i]) -> void:
	# Wywoływane także dla komórek odłączonych przez integralność struktury.
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		if task.type == TaskType.CRAFT_PLANKS and task.target_cell in changed_cells:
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
	_loose_build_reservations.clear()
	# ID nie są ponownie używane: stary uchwyt nigdy nie trafi w nowe zadanie.
	tasks_changed.emit()


func get_resource(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("resource") as WeakRef
	if reference == null:
		return null
	var resource := reference.get_ref() as Node3D
	if task.get("build_pickup", false):
		return resource if _loose_resource_available(resource, task.build_task_id) else null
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
		and not resource.get("stored") and not resource.get("picked_up") \
		and not _loose_build_reservations.has(resource.get_instance_id())


func _prune_stale_tasks() -> bool:
	var changed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		var valid := is_instance_valid(_world)
		if task.type == TaskType.MINE:
			valid = valid and _world.get_voxel_material(task.target_cell) > 0
		elif task.type == TaskType.HAUL:
			var resource := get_resource(task)
			valid = valid and resource != null and _warehouse() != null and _warehouse().is_active()
			if valid:
				# Upuszczony blok może przesunąć się po zgłoszeniu zadania.
				task.target_cell = Vector3i(_world.to_local(resource.global_position).floor())
		elif _needs_resource(task):
			valid = valid and (_world.has_blueprint(task.target_cell) if task.type == TaskType.BUILD \
				else _world.is_crafting_station(task.target_cell))
			if valid and task.type == TaskType.BUILD:
				# Zmiana projektu nie może zamienić zarezerwowanego kamienia
				# w deskę ani pozwolić na postawienie innego rodzaju struktury.
				valid = task.required_material == Catalog.build_material(int(_world.get_blueprint_state(task.target_cell).get("id", 0)))
			if valid and task.state == TaskState.RESERVED and not task.resource_withdrawn:
				if not _has_build_reservation(task) \
						or not _work_target_ready(task):
					_release_stock(task)
					task.state = TaskState.PENDING
					task.owner_id = 0
					changed = true
		elif task.type == TaskType.CHOP_TREE:
			valid = valid and get_tree_target(task) != null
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
	if not _needs_resource(task):
		return
	var warehouse := _warehouse()
	if warehouse != null:
		warehouse.release(task.id)
	_release_loose_stock(task)


func _release_loose_stock(task: Dictionary) -> void:
	var resource_id: int = task.get("build_resource_id", -1)
	if _loose_build_reservations.get(resource_id, -1) == task.id:
		_loose_build_reservations.erase(resource_id)
	task.erase("build_resource")
	task.erase("build_resource_id")


func _needs_resource(task: Dictionary) -> bool:
	return task.type in [TaskType.BUILD, TaskType.CRAFT_PLANKS]


func _work_target_ready(task: Dictionary) -> bool:
	return _world.is_build_ready(task.target_cell) if task.type == TaskType.BUILD \
		else _world.is_crafting_station(task.target_cell)


func _station_busy(task: Dictionary) -> bool:
	if task.type != TaskType.CRAFT_PLANKS:
		return false
	for other in tasks:
		if other.id != task.id and other.type == TaskType.CRAFT_PLANKS \
				and other.target_cell == task.target_cell and other.state == TaskState.RESERVED:
			return true
	return false
