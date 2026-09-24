class_name WarehouseInventory
extends MeshInstance3D
## Magazyn jest widoczną strefą, nie licznikiem dostaw. Każda sztuka zasobu
## odpowiada istniejącemu ciału fizycznemu oznaczonemu stored = true.

signal stock_changed

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const SLOT_SPACING := 0.44
const LAYER_SPACING := 0.42
const STACK_HEIGHT := 16.0

var _world: Node3D
var _debris_root: Node3D
var _cell := Vector3i(2, 0, 2)
var _stock: Array[RigidBody3D] = []
var _reservations: Dictionary = {} # ID zadania -> WeakRef konkretnego surowca.
var _poll_time := 0.0
var _last_total := 0
var _last_available := 0
var _refreshing := false


func configure(world: Node3D, debris_root: Node3D, cell: Vector3i) -> void:
	_world = world
	_debris_root = debris_root
	_cell = cell
	clear_reservations()
	_refresh()


func total_count() -> int:
	_refresh()
	return _stock.size()


func available_count() -> int:
	_refresh()
	return _count_available()


func reserve(task_id: int) -> bool:
	_refresh()
	if _reservations.has(task_id):
		return true
	for body in _stock:
		if body.sleeping and not _is_reserved(body):
			_reservations[task_id] = weakref(body)
			_refresh()
			return true
	return false


func release(task_id: int) -> void:
	if _reservations.erase(task_id):
		_refresh()


func has_reservation(task_id: int) -> bool:
	_refresh()
	return _reservations.has(task_id)


func take_reserved(task_id: int) -> int:
	_refresh()
	if not _reservations.has(task_id):
		return 0
	var reference: WeakRef = _reservations[task_id]
	var body := reference.get_ref() as RigidBody3D
	# take_stored ustawia picked_up synchronicznie: zasobu nie da się użyć
	# drugi raz, nawet zanim queue_free usunie węzeł pod koniec klatki.
	var material: int = body.take_stored() if is_instance_valid(body) else 0
	_reservations.erase(task_id)
	_refresh()
	return material


func clear_reservations() -> void:
	_reservations.clear()
	_refresh()


func next_drop_position() -> Vector3:
	_refresh()
	if not is_instance_valid(_world) or not is_instance_valid(_debris_root):
		return Vector3.INF
	var center := _surface_center()
	var pending := PackedByteArray()
	var pending_value: Variant = _world.get("pending_voxels")
	if pending_value is PackedByteArray:
		pending = pending_value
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
		for slot in range(9):
			@warning_ignore("integer_division")
			var offset := Vector3((slot % 3 - 1) * SLOT_SPACING,
				layer * LAYER_SPACING + 0.25, (slot / 3 - 1) * SLOT_SPACING)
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


func _overlaps_voxels(center: Vector3, pending: PackedByteArray) -> bool:
	# Zapas 1 cm zapobiega spawnowaniu dokładnie na ścianie kolidera.
	var low := Vector3i((center - Vector3.ONE * 0.21).floor())
	var high := Vector3i((center + Vector3.ONE * 0.21).floor())
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				var cell := Vector3i(x, y, z)
				if _world.get_voxel_material(cell) > 0:
					return true
				# Bloki oczekujące na swoją falę upadku też rezerwują miejsce.
				if pending.size() == Integrity.VOLUME and Integrity.contains(cell) \
						and pending[Integrity.index_of(cell)] > 0:
					return true
	return false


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
	if is_instance_valid(_world) and is_instance_valid(_debris_root) and _world.is_inside_tree():
		for child in _debris_root.get_children():
			var body := child as RigidBody3D
			if body == null or not body.is_inside_tree() or body.is_queued_for_deletion() \
					or not body.get("stored") or body.get("picked_up"):
				continue
			if _inside_warehouse(body):
				_stock.append(body)
			else:
				# Zburzenie podłoża lub wypchnięcie poza strefę przywraca HAUL.
				body.set("stored", false)
	for task_id: int in _reservations.keys():
		var reference: WeakRef = _reservations[task_id]
		var body := reference.get_ref() as RigidBody3D
		if not is_instance_valid(body) or not body in _stock or not body.sleeping:
			_reservations.erase(task_id)
	var total := _stock.size()
	var available := _count_available()
	var changed := total != _last_total or available != _last_available
	_last_total = total
	_last_available = available
	_refreshing = false
	if changed:
		stock_changed.emit()


func _inside_warehouse(body: RigidBody3D) -> bool:
	var local := _world.to_local(body.global_position)
	var center := _surface_center()
	var half_height := _body_half_extents(body).y
	return absf(local.x - center.x) <= 1.0 and absf(local.z - center.z) <= 1.0 \
		and local.y - half_height >= center.y - 0.1 \
		and local.y <= center.y + STACK_HEIGHT


func _body_half_extents(body: RigidBody3D) -> Vector3:
	var collision := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is BoxShape3D:
		var shape := collision.shape as BoxShape3D
		var new_basis := _world.global_basis.inverse() * collision.global_basis
		return (new_basis.x.abs() * shape.size.x + new_basis.y.abs() * shape.size.y \
			+ new_basis.z.abs() * shape.size.z) * 0.5
	return Vector3.ONE * 0.2


func _surface_center() -> Vector3:
	return Vector3(_cell) + Vector3(0.5, 1.0, 0.5)


func _is_reserved(body: RigidBody3D) -> bool:
	for reference: WeakRef in _reservations.values():
		if reference.get_ref() == body:
			return true
	return false


func _count_available() -> int:
	var count := 0
	for body in _stock:
		if body.sleeping and not _is_reserved(body):
			count += 1
	return count
