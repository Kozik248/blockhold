class_name WarehouseInventory
extends MeshInstance3D
## Każdy ukończony blok ID10 udostępnia fizyczną strefę magazynowania.
## Zapas odpowiada istniejącym ciałom stored=true, nie licznikowi dostaw.

signal stock_changed
signal occupancy_changed(changed_cells: Array[Vector3i])

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/block_catalog.gd")
const INVALID_CELL := Vector3i(-1, -1, -1)
const SLOT_SPACING := 0.44
const LAYER_SPACING := 0.42
const STACK_HEIGHT := 16.0

var _world: Node3D
var _debris_root: Node3D
var _stockpile_cells: Array[Vector3i] = []
var _stock: Array[RigidBody3D] = []
var _reservations: Dictionary = {} # ID zadania -> WeakRef konkretnego surowca.
var _reservation_materials: Dictionary = {} # Typ obiecany w momencie rezerwacji.
var _next_batch_token := -2 # Ujemne tokeny nie kolidują z dodatnimi ID zadań.
var _poll_time := 0.0
var _last_total := 0
var _last_available := 0
var _refreshing := false
var _occupied: Dictionary = {} # Snapshot of physical stock, independent of reservations.


func configure(world: Node3D, debris_root: Node3D, _legacy_cell: Vector3i) -> void:
	_world = world
	_debris_root = debris_root
	clear_reservations()
	_refresh()


func set_stockpile_cells(cells: Array[Vector3i]) -> void:
	_stockpile_cells.clear()
	for cell in cells:
		if cell not in _stockpile_cells:
			_stockpile_cells.append(cell)
	_refresh()


func get_stockpile_cells() -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for cell in _stockpile_cells:
		if is_instance_valid(_world) and _world.get_voxel_material(cell) == 10:
			result.append(cell)
	return result


func is_active() -> bool:
	return not get_stockpile_cells().is_empty()


func has_stockpile(cell: Vector3i) -> bool:
	return cell in get_stockpile_cells()


func get_reserved_resource(task_id: int) -> RigidBody3D:
	_refresh()
	if not _reservations.has(task_id):
		return null
	return _reservations[task_id].get_ref() as RigidBody3D


func get_reservation_cell(task_id: int) -> Vector3i:
	var body := get_reserved_resource(task_id)
	return _stockpile_for(body) if body != null else INVALID_CELL


func total_count() -> int:
	_refresh()
	return _stock.size()


func count_by_material() -> Dictionary:
	# Count physical stored bodies, including reservations, without inventing
	# an independent inventory ledger that could diverge after destruction.
	_refresh()
	var counts: Dictionary = {}
	for body in _stock:
		var material: int = body.get("material_id")
		counts[material] = int(counts.get(material, 0)) + 1
	return counts


func material_count(material_id: int) -> int:
	return int(count_by_material().get(material_id, 0))


func available_count(from_cell := Vector3i(-1, -1, -1), material_id: int = 0) -> int:
	_refresh()
	return _count_available(from_cell, material_id)


func reserve(task_id: int, from_cell := Vector3i(-1, -1, -1), material_id: int = 0) -> bool:
	_refresh()
	if _reservations.has(task_id):
		var existing := _reservations[task_id].get_ref() as RigidBody3D
		return existing != null and (material_id == 0 or existing.material_id == material_id)
	var best: RigidBody3D
	var best_cost := INF
	for body in _stock:
		if body.sleeping and not _is_reserved(body) and (material_id == 0 or body.material_id == material_id):
			var cost := _pickup_cost(body, from_cell)
			if cost < best_cost:
				best_cost = cost
				best = body
	if best == null:
		return false
	_reservations[task_id] = weakref(best)
	_reservation_materials[task_id] = int(best.material_id)
	_refresh()
	return true


func release(task_id: int) -> void:
	_reservation_materials.erase(task_id)
	if _reservations.erase(task_id):
		_refresh()


func reserve_batch(task_id: int, materials: Array[int], from_cell := INVALID_CELL) -> Array[int]:
	# Najpierw wybieramy CAŁY komplet ciał. Brak choć jednej sztuki nie
	# blokuje pozostałych materiałów i nie wysyła częściowych zmian zapasu.
	_refresh()
	var result: Array[int] = []
	if materials.is_empty():
		return result
	if materials.size() == 1:
		if _reservations.has(task_id):
			var existing := _reservations[task_id].get_ref() as RigidBody3D
			if existing != null and existing.material_id == materials[0]:
				result.append(task_id)
			return result
	var selected: Array[RigidBody3D] = []
	for material in materials:
		var best: RigidBody3D
		var best_cost := INF
		for body in _stock:
			if not body.sleeping or _is_reserved(body) or body in selected or body.material_id != material:
				continue
			var cost := _pickup_cost(body, from_cell)
			if cost < best_cost:
				best = body
				best_cost = cost
		if best == null:
			return result
		selected.append(best)
	for body in selected:
		var token := task_id if materials.size() == 1 else _next_batch_token
		if materials.size() > 1:
			_next_batch_token -= 1
		_reservations[token] = weakref(body)
		_reservation_materials[token] = int(body.material_id)
		result.append(token)
	# Również pojedyncza sztuka jest cichą transakcją: menedżer przypina
	# zwrócone tokeny do zadania, zanim stock_changed odświeży UI.
	return result


func release_batch(tokens: Array[int]) -> void:
	for token in tokens:
		_reservations.erase(token)
		_reservation_materials.erase(token)
	_refresh()


func has_reservation(task_id: int) -> bool:
	_refresh()
	return _reservations.has(task_id)


func take_reserved(task_id: int, expected_material: int = 0) -> int:
	_refresh()
	if not _reservations.has(task_id):
		return 0
	var reference: WeakRef = _reservations[task_id]
	var body := reference.get_ref() as RigidBody3D
	# Nie kasujemy surowca ani jego rezerwacji przy pomyłce wywołującego.
	if not is_instance_valid(body) or (expected_material != 0 and body.material_id != expected_material):
		return 0
	# take_stored ustawia picked_up synchronicznie: zasobu nie da się użyć
	# drugi raz, nawet zanim queue_free usunie węzeł pod koniec klatki.
	var material: int = body.take_stored() if is_instance_valid(body) else 0
	_reservations.erase(task_id)
	_reservation_materials.erase(task_id)
	_refresh()
	return material


func clear_reservations() -> void:
	_reservations.clear()
	_reservation_materials.clear()
	_refresh()


func next_drop_position(preferred_cell := Vector3i(-1, -1, -1)) -> Vector3:
	_refresh()
	if not is_instance_valid(_world) or not is_instance_valid(_debris_root):
		return Vector3.INF
	var cells := get_stockpile_cells()
	if preferred_cell.x >= 0:
		if preferred_cell not in cells:
			return Vector3.INF
		cells = [preferred_cell]
	for cell in cells:
		var result := _drop_position_at(cell)
		if result != Vector3.INF:
			return result
	return Vector3.INF


func _drop_position_at(cell: Vector3i) -> Vector3:
	var center := _surface_center(cell)
	var pending: Variant = _world.get("pending_voxels")
	var obstacles: Array[Dictionary] = []
	# Luźny gruz nie jest zapasem magazynu, lecz również zajmuje miejsce.
	# Pełnowymiarowe klocki z zawalenia mają większy obrys niż surowce 0,4 m.
	for child in _debris_root.get_children():
		var body := child as RigidBody3D
		if body != null and body.is_inside_tree() and not body.is_queued_for_deletion() and not body.get("picked_up"):
			obstacles.append({"position": _world.to_local(body.global_position),
				"half_extents": _body_half_extents(body)})
	# Za każdym razem szukamy wolnego miejsca w fizycznej stercie.
	# Wyjęty zasób zwalnia slot; brak narastającego numeru dostawy.
	# Cała bryła mieści się w wysokości strefy; magazyn może się zapełnić.
	var layer_count := floori((STACK_HEIGHT - 0.45) / LAYER_SPACING) + 1
	for layer in range(layer_count):
		for slot in range(4):
			@warning_ignore("integer_division")
			var offset := Vector3((slot % 2 - 0.5) * SLOT_SPACING,
				layer * LAYER_SPACING + 0.25, (slot / 2 - 0.5) * SLOT_SPACING)
			var candidate := center + offset
			if _overlaps_voxels(candidate, pending):
				continue
			var occupied := false
			for obstacle in obstacles:
				var point: Vector3 = obstacle.position
				var limit: Vector3 = obstacle.half_extents + Vector3.ONE * 0.22
				if absf(point.x - candidate.x) < limit.x \
						and absf(point.z - candidate.z) < limit.z \
						and absf(point.y - candidate.y) < limit.y:
					occupied = true
					break
			if not occupied:
				return _world.to_global(candidate)
	# Wywołujący zachowuje niesiony materiał i może go bezpiecznie upuścić.
	return Vector3.INF


func _overlaps_voxels(center: Vector3, pending: Variant) -> bool:
	var bounds := AABB(center - Vector3.ONE * 0.21, Vector3.ONE * 0.42)
	var low := Vector3i(bounds.position.floor())
	var high := Vector3i(bounds.end.floor())
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				var cell := Vector3i(x, y, z)
				for box: AABB in _world.get_cell_collision_boxes(cell):
					if bounds.intersects(box):
						return true
				if (pending is PackedByteArray or pending is PackedInt32Array) \
						and pending.size() == Integrity.VOLUME and Integrity.contains(cell) \
						and pending[Integrity.index_of(cell)] > 0:
					for box: AABB in _world.get_cell_collision_boxes(cell, true):
						if bounds.intersects(box):
							return true
	return false


func refresh_now() -> void:
	_refresh()


func get_occupied_cells() -> Array[Vector3i]:
	# Pure read: a graph callback must not trigger another inventory transaction.
	var cells: Array[Vector3i] = []
	for cell: Vector3i in _occupied:
		cells.append(cell)
	return cells


func get_access_cell(stockpile: Vector3i, from_cell: Vector3i, resource: Node3D = null) -> Vector3i:
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	if navigation == null or not has_stockpile(stockpile):
		return INVALID_CELL
	var best := INVALID_CELL
	var best_cost := INF
	# Handle the stock from a neighboring column, never from the blocked plate.
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		for dy in range(-2, 2):
			var stand := stockpile + direction + Vector3i.UP * dy
			if not can_access_from(stockpile, stand, resource):
				continue
			var route := navigation.find_path(from_cell, stand)
			if not route.is_empty() and route.size() < best_cost:
				best_cost = route.size()
				best = stand
	return best


func can_access_from(stockpile: Vector3i, stand: Vector3i, resource: Node3D = null) -> bool:
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	if navigation == null or not has_stockpile(stockpile) or not navigation.is_walkable(stand):
		return false
	var offset := stand - stockpile
	if absi(offset.x) + absi(offset.z) != 1:
		return false
	var target: Vector3
	if resource != null:
		if not is_instance_valid(resource) or _stockpile_for(resource) != stockpile:
			return false
		target = _world.to_local(resource.global_position)
	else:
		var drop := _drop_position_at(stockpile)
		if not drop.is_finite():
			return false
		target = _world.to_local(drop)
	var hand := navigation.surface_position(stand) + Vector3.UP * 0.85
	if hand.distance_to(target) > 2.0:
		return false
	if _clear_reach_segment(hand, target):
		return true
	# Płaska paleta może leżeć niżej od sąsiedniego terenu. Miecz lub
	# deska są wtedy za jego krawędzią: ręka sięga nad nią i opuszcza się
	# na przedmiot. Oba odcinki nadal sprawdzają rzeczywistą geometrię,
	# więc ten ruch nie pozwala sięgać przez ściany ani strop magazynu.
	if target.y >= hand.y:
		return false
	var above_target := Vector3(target.x, hand.y, target.z)
	return _clear_reach_segment(hand, above_target) and _clear_reach_segment(above_target, target)


func _clear_reach_segment(start: Vector3, finish: Vector3) -> bool:
	var steps := maxi(1, ceili(start.distance_to(finish) / 0.05))
	for i in range(1, steps + 1):
		if _world.is_solid_at(start.lerp(finish, float(i) / steps)):
			return false
	return true


func _physics_process(delta: float) -> void:
	_poll_time -= delta
	if _poll_time <= 0.0:
		_poll_time = 0.25
		_refresh()


func _refresh() -> void:
	if _refreshing:
		return
	_refreshing = true
	_stock.clear()
	var next_occupied: Dictionary = {}
	if is_instance_valid(_world) and is_instance_valid(_debris_root) and _world.is_inside_tree():
		for child in _debris_root.get_children():
			var body := child as RigidBody3D
			if body == null or not body.is_inside_tree() or body.is_queued_for_deletion() \
					or not body.get("stored") or body.get("picked_up"):
				continue
			var cell := _stockpile_for(body)
			if cell != INVALID_CELL:
				_stock.append(body)
				next_occupied[cell] = true
			else:
				# Zburzenie podłoża lub wypchnięcie poza strefę przywraca HAUL.
				body.set("stored", false)
	for task_id: int in _reservations.keys():
		var reference: WeakRef = _reservations[task_id]
		var body := reference.get_ref() as RigidBody3D
		if not is_instance_valid(body) or not body in _stock or not body.sleeping \
				or int(body.material_id) != int(_reservation_materials.get(task_id, 0)):
			_reservations.erase(task_id)
			_reservation_materials.erase(task_id)
	var total := _stock.size()
	var available := _count_available()
	var changed := total != _last_total or available != _last_available
	_last_total = total
	_last_available = available
	var dirty: Array[Vector3i] = []
	for cell: Vector3i in _occupied:
		if not next_occupied.has(cell):
			dirty.append(cell)
	for cell: Vector3i in next_occupied:
		if not _occupied.has(cell):
			dirty.append(cell)
	_occupied = next_occupied
	_refreshing = false
	# Reservations and the number of items do not decide passability. Only the
	# transition zero <-> nonzero on an individual physical plate changes A*.
	if not dirty.is_empty():
		occupancy_changed.emit(dirty)
	if changed:
		stock_changed.emit()


func _stockpile_for(body: Node3D) -> Vector3i:
	var best := INVALID_CELL
	for cell in get_stockpile_cells():
		if _inside_stockpile(body, cell) and cell.y > best.y:
			best = cell
	return best


func _inside_stockpile(body: Node3D, cell: Vector3i) -> bool:
	var local := _world.to_local(body.global_position)
	var center := _surface_center(cell)
	var half_height := _body_half_extents(body).y
	return local.x >= cell.x and local.x < cell.x + 1.0 \
		and local.z >= cell.z and local.z < cell.z + 1.0 \
		and local.y - half_height >= center.y - 0.1 \
		and local.y <= center.y + STACK_HEIGHT


func _body_half_extents(body: Node3D) -> Vector3:
	var collision := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is BoxShape3D:
		var shape := collision.shape as BoxShape3D
		var new_basis := _world.global_basis.inverse() * collision.global_basis
		return (new_basis.x.abs() * shape.size.x + new_basis.y.abs() * shape.size.y \
			+ new_basis.z.abs() * shape.size.z) * 0.5
	return Vector3.ONE * 0.2


func _surface_center(cell: Vector3i) -> Vector3:
	return Vector3(cell) + Vector3(0.5, Catalog.STOCKPILE_HEIGHT, 0.5)


func _is_reserved(body: RigidBody3D) -> bool:
	for reference: WeakRef in _reservations.values():
		if reference.get_ref() == body:
			return true
	return false


func _count_available(from_cell := Vector3i(-1, -1, -1), material_id: int = 0) -> int:
	var count := 0
	for body in _stock:
		if body.sleeping and not _is_reserved(body) and (material_id == 0 or body.material_id == material_id) \
				and _pickup_cost(body, from_cell) < INF:
			count += 1
	return count


func _pickup_cost(body: RigidBody3D, from_cell: Vector3i) -> float:
	if from_cell == INVALID_CELL:
		return 0.0 # UI counts do not depend on a particular worker.
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	if navigation == null:
		return INF
	# Legacy callers use a task coordinate, which may not be a standing cell.
	if not navigation.is_walkable(from_cell):
		return 0.0
	var depot := _stockpile_for(body)
	var access := get_access_cell(depot, from_cell, body)
	if access == INVALID_CELL:
		return INF
	return navigation.find_path(from_cell, access).size()
