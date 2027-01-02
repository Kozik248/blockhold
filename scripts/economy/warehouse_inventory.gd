class_name WarehouseInventory
extends MeshInstance3D
## Jedna paleta = jeden typ i cztery lekkie rekordy StoredResource.
## Zajęty stos ma jeden kolider statyczny, zamiast czterech RigidBody3D.

signal stock_changed
signal occupancy_changed(changed_cells: Array[Vector3i])

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Filter = preload("res://scripts/economy/stockpile_filter.gd")
var stockpile_filters: Dictionary = {}
const INVALID_CELL := Vector3i(-1, -1, -1)
const MAX_STACK_SIZE := 4
const STACK_GAP := 0.01
const STACK_HEIGHT := MAX_STACK_SIZE * (0.4 + STACK_GAP)
const ITEM_REACH := 1.0 # Żadna bryła surowca nie sięga dalej od swojego środka.
# Kolejność szukania w jednej liczbie: najmniejsza możliwa długość trasy nad
# numerem na liście. Mniejsza liczba wygrywa, także przy równych trasach.
const SEARCH_INDEX_BITS := 32
const SEARCH_INDEX_MASK := (1 << SEARCH_INDEX_BITS) - 1
const SEARCH_NONE := 0x7fffffffffffffff

# cell -> {stored_type: DebrisBlock.ResourceType (-1 pusty),
#          current_count: int, items: Array[Node3D]}.
# Rezerwacja pobrania NIE zwalnia miejsca; dopiero faktyczne take_reserved().
var stacks: Dictionary = {}
var _stack_signatures: Dictionary = {}

var _world: Node3D
var _debris_root: Node3D
var _stockpile_cells: Array[Vector3i] = []
var _stock: Array[Node3D] = []
var _reservations: Dictionary = {} # ID zadania -> WeakRef konkretnego surowca.
var _reservation_materials: Dictionary = {} # Typ obiecany w momencie rezerwacji.
var _next_batch_token := -2 # Ujemne tokeny nie kolidują z dodatnimi ID zadań.
var _poll_time := 0.0
var _last_total := 0
var _last_available := 0
var _refreshing := false
var _occupied: Dictionary = {} # Snapshot of physical stock, independent of reservations.
var _dirty := true
var _stack_colliders: Dictionary = {} # cell -> jeden StaticBody3D całego stosu.


func configure(world: Node3D, debris_root: Node3D, _legacy_cell: Vector3i) -> void:
	_world = world
	_debris_root = debris_root
	clear_reservations()
	mark_dirty()
	_refresh()


func serialize(debris_indices: Dictionary = {}) -> Array[Dictionary]:
	_refresh()
	var result: Array[Dictionary] = []
	for cell: Vector3i in stacks:
		var stack: Dictionary = stacks[cell]
		var indices: Array[int] = []
		for body: Node3D in stack.items:
			indices.append(int(debris_indices.get(body.get_instance_id(), -1)))
		result.append({"cell": cell, "stored_type": stack.stored_type,
			"current_count": stack.current_count, "item_indices": indices})
	return result


func deserialize(records: Array, bodies: Array) -> void:
	# Referencje starego świata są już usunięte. Nie ładujemy rezerwacji.
	_reservations.clear()
	_reservation_materials.clear()
	_stock.clear()
	stacks.clear()
	_stack_signatures.clear()
	_occupied.clear()
	_clear_stack_colliders()
	_stockpile_cells.assign(_world.get_stockpile_cells())
	for record: Dictionary in records:
		if not has_stockpile(record.cell):
			# BFS może właśnie odłączyć paletę. Jej surowce mają wtedy spaść.
			for index: int in record.item_indices:
				bodies[index].release_from_stockpile()
			continue
		var items: Array[Node3D] = []
		for index: int in record.item_indices:
			items.append(bodies[index])
			bodies[index].store_on_stockpile()
		stacks[record.cell] = {"stored_type": record.stored_type, "current_count": items.size(), "items": items}
		_repack(record.cell, items)
	mark_dirty()
	_refresh() # Jednorazowo odtwarza maski count>0 po pełnym wczytaniu stosów.


func set_stockpile_cells(cells: Array[Vector3i]) -> void:
	_stockpile_cells.clear()
	for cell in cells:
		if cell not in _stockpile_cells:
			_stockpile_cells.append(cell)
	mark_dirty()
	_refresh()


func get_stockpile_cells() -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for cell in _stockpile_cells:
		if _is_pallet(cell):
			result.append(cell)
	return result


func _is_pallet(cell: Vector3i) -> bool:
	return is_instance_valid(_world) and _world.get_voxel_material(cell) == Catalog.BlockType.STOCKPILE


func is_active() -> bool:
	for cell in _stockpile_cells:
		if _is_pallet(cell):
			return true
	return false


func has_stockpile(cell: Vector3i) -> bool:
	return _is_pallet(cell) and cell in _stockpile_cells


func get_reserved_resource(task_id: int) -> Node3D:
	_refresh()
	if not _reservations.has(task_id):
		return null
	return _reservations[task_id].get_ref() as Node3D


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
		var material := int(body.get("material_id")) as Catalog.BlockType
		counts[material] = int(counts.get(material, 0)) + 1
	return counts


func material_count(material_id: Catalog.BlockType) -> int:
	return int(count_by_material().get(material_id, 0))


func available_count(from_cell := Vector3i(-1, -1, -1), material_id: Catalog.BlockType = Catalog.BlockType.AIR) -> int:
	_refresh()
	return _count_available(from_cell, material_id)


func reserve(task_id: int, from_cell := Vector3i(-1, -1, -1), material_id: Catalog.BlockType = Catalog.BlockType.AIR) -> bool:
	_refresh()
	if _reservations.has(task_id):
		var existing := _reservations[task_id].get_ref() as Node3D
		return existing != null and (material_id == Catalog.BlockType.AIR or existing.material_id == material_id)
	var free := _free_stock(material_id, _reserved_bodies())
	var best := _nearest(free, _pickup_order(free, from_cell), from_cell, {}, {})
	if best == null:
		return false
	_reservations[task_id] = weakref(best)
	_reservation_materials[task_id] = int(best.material_id)
	mark_dirty()
	_refresh()
	return true


func release(task_id: int) -> void:
	_reservation_materials.erase(task_id)
	if _reservations.erase(task_id):
		mark_dirty()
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
			var existing := _reservations[task_id].get_ref() as Node3D
			if existing != null and existing.material_id == materials[0]:
				result.append(task_id)
			return result
	# Reject incomplete physical batches before doing any A* pickup queries.
	# This is only a necessary quantity check; complete batches still use the
	# same reachability, nearest-body ordering and atomic token transaction.
	var reserved := _reserved_bodies()
	var free: Dictionary = {} # Materiał -> swobodne sztuki w kolejności zapasu.
	var needed: Dictionary = {}
	for material: int in materials:
		if not free.has(material):
			free[material] = _free_stock(material as Catalog.BlockType, reserved)
		needed[material] = int(needed.get(material, 0)) + 1
		if needed[material] > free[material].size(): return result
	var selected: Array[Node3D] = []
	# Selection has no yield or stock mutation. Costs belong to this atomic
	# attempt only; the next call always starts with a fresh body-cost map.
	var taken: Dictionary = {}
	var pickup_costs: Dictionary = {}
	var orders: Dictionary = {}
	for material in materials:
		if not orders.has(material):
			orders[material] = _pickup_order(free[material], from_cell)
		var best := _nearest(free[material], orders[material], from_cell, taken, pickup_costs)
		if best == null:
			return result
		taken[best] = true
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
	mark_dirty()
	return result


func release_batch(tokens: Array[int]) -> void:
	for token in tokens:
		_reservations.erase(token)
		_reservation_materials.erase(token)
	mark_dirty()
	_refresh()


func has_reservation(task_id: int) -> bool:
	_refresh()
	return _reservations.has(task_id)


func take_reserved(task_id: int, expected_material: Catalog.BlockType = Catalog.BlockType.AIR) -> Catalog.BlockType:
	_refresh()
	if not _reservations.has(task_id):
		return Catalog.BlockType.AIR
	var reference: WeakRef = _reservations[task_id]
	var body := reference.get_ref() as Node3D
	# Nie kasujemy surowca ani jego rezerwacji przy pomyłce wywołującego.
	if not is_instance_valid(body) or (expected_material != Catalog.BlockType.AIR and body.material_id != expected_material):
		return Catalog.BlockType.AIR
	# take_stored ustawia picked_up synchronicznie: zasobu nie da się użyć
	# drugi raz, nawet zanim queue_free usunie węzeł pod koniec klatki.
	var material := int(body.take_stored()) as Catalog.BlockType if is_instance_valid(body) else Catalog.BlockType.AIR
	_reservations.erase(task_id)
	_reservation_materials.erase(task_id)
	mark_dirty()
	_refresh()
	return material


func clear_reservations() -> void:
	_reservations.clear()
	_reservation_materials.clear()
	mark_dirty()
	_refresh()


func get_stack(cell: Vector3i) -> Dictionary:
	_refresh()
	return stacks.get(cell, _empty_stack()).duplicate(true)


func can_accept(cell: Vector3i, material_id: Catalog.BlockType) -> bool:
	_refresh()
	return _accepts(cell, material_id)


func _accepts(cell: Vector3i, material_id: Catalog.BlockType) -> bool:
	if not stacks.has(cell):
		return false
	var stack: Dictionary = stacks[cell]
	var limit := MAX_STACK_SIZE
	var filter: Dictionary = stockpile_filters.get(cell, {})
	if not filter.is_empty() and int(_world.block_states.get(cell, {}).get("construction_id", 0)) == filter.target_id:
		limit = int(filter.max_count)
		if material_id != Catalog.BlockType.AIR and not str(filter.material_key).is_empty() \
				and Catalog.Economy.key_for_material(int(material_id)) != filter.material_key:
			return false
	return int(stack.current_count) < limit \
		and (material_id == Catalog.BlockType.AIR or (Catalog.is_resource_material(material_id) \
		and (int(stack.current_count) == 0 or int(stack.stored_type) == _resource_type(material_id))))


func set_stockpile_filter(cell: Vector3i, material_key: String, max_count: int) -> bool:
	var record := Filter.create(cell, _world.get_construction_id(cell), material_key, max_count)
	if not Filter.valid(record) or not has_stockpile(cell): return false
	if material_key.is_empty() and max_count == MAX_STACK_SIZE:
		stockpile_filters.erase(cell)
	else:
		stockpile_filters[cell] = record
	# Existing goods stay frozen even if the new rule excludes them or lowers cap.
	stock_changed.emit()
	return true


func serialize_filters() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for cell: Vector3i in stockpile_filters:
		var record: Dictionary = stockpile_filters[cell]
		if has_stockpile(cell) and _world.get_construction_id(cell) == record.target_id:
			records.append(record.duplicate(true))
	return records


func restore_filters(records: Array) -> void:
	stockpile_filters.clear()
	for record: Dictionary in records:
		stockpile_filters[record.cell] = record.duplicate(true)


func create_stored_resource(material_id: Catalog.BlockType, world_position: Vector3, saved: Dictionary = {}) -> Node3D:
	var record := StoredResource.new()
	record.resource_id = int(saved.get("resource_id", 0))
	record.configure(_world, self, material_id)
	record.top_level = true
	_debris_root.add_child(record)
	record.global_transform = Transform3D(_world.global_basis, world_position)
	if not saved.is_empty():
		record.deserialize(saved)
	mark_dirty()
	return record


func deposit_resource(material_id: Catalog.BlockType, preferred_cell := INVALID_CELL, resource_id: int = 0) -> Node3D:
	var position := next_drop_position(preferred_cell, material_id)
	if not position.is_finite():
		return null
	var record := create_stored_resource(material_id, position, {"resource_id": _world.reserve_resource_id(resource_id)})
	var destination := preferred_cell if preferred_cell != INVALID_CELL else _stockpile_for(record)
	if not register_stored(record, destination):
		# Nie materializujemy drugiej kopii ładunku przy odrzuconej dostawie.
		record.picked_up = true
		record.stored = false
		record.hide()
		record.queue_free()
		mark_dirty()
		_refresh()
		return null
	return record


func register_stored(body: Node3D, cell: Vector3i) -> bool:
	# Jedna transakcja na głównym wątku. Spawn ma już stored=true, więc nie
	# wliczamy go przed sprawdzeniem limitu (czwarta sztuka nadal ma wejść).
	if not is_instance_valid(body) or body.get("picked_up") or body.is_queued_for_deletion():
		return false
	if body in _stock and stacks.has(cell) and body in stacks[cell].items:
		return true
	body.set("stored", false)
	mark_dirty()
	_refresh()
	var material := int(body.get("material_id")) as Catalog.BlockType
	if not _accepts(cell, material):
		body.release_from_stockpile()
		return false
	var drop_position := _drop_position_at(cell, material, body)
	if not drop_position.is_finite():
		body.release_from_stockpile()
		return false
	body.global_transform = Transform3D(_world.global_basis, drop_position)
	if body is DebrisBlock:
		# Stare API dopuszcza dostarczenie żywego gruzu. Zastępujemy ciało
		# rekordem i natychmiast zwracamy RigidBody do puli.
		var logical_id: int = body.resource_id
		body.stored = true
		body.sleeping = true
		body.take_stored()
		var record := create_stored_resource(material, drop_position, {"resource_id": logical_id})
		body = record
	body.store_on_stockpile()
	mark_dirty()
	_refresh() # Przyjęcie i freeze przed sygnałem zmiany zajętości A*.
	return body in _stock and body in stacks[cell].items


func next_drop_position(preferred_cell := Vector3i(-1, -1, -1), material_id: Catalog.BlockType = Catalog.BlockType.AIR) -> Vector3:
	_refresh()
	if not is_instance_valid(_world) or not is_instance_valid(_debris_root):
		return Vector3.INF
	var cells := get_stockpile_cells()
	if preferred_cell.x >= 0:
		if preferred_cell not in cells:
			return Vector3.INF
		cells = [preferred_cell]
	for cell in cells:
		var result := _drop_position_at(cell, material_id)
		if result != Vector3.INF:
			return result
	return Vector3.INF


func _drop_position_at(cell: Vector3i, material_id: Catalog.BlockType = Catalog.BlockType.AIR, ignored_body: Node3D = null) -> Vector3:
	if not _accepts(cell, material_id):
		return Vector3.INF
	var stack: Dictionary = stacks[cell]
	# Wywołanie bez typu zachowujemy dla podglądu/legacy UI. HAUL zawsze
	# przekazuje prawdziwy material_id, także dla pustej palety.
	if material_id == Catalog.BlockType.AIR:
		material_id = stack.items[0].material_id if int(stack.current_count) > 0 else Catalog.BlockType.STONE
	var half := _material_half_extents(material_id)
	var candidate := _surface_center(cell)
	for item: Node3D in stack.items:
		candidate.y += _material_half_extents(int(item.material_id) as Catalog.BlockType).y * 2.0 + STACK_GAP
	candidate.y += half.y
	var pending: Variant = _world.get("pending_voxels")
	if _overlaps_voxels(candidate, pending, half):
		return Vector3.INF
	# Luźny gruz nie jest zapasem magazynu, lecz również zajmuje miejsce.
	# Nie przestawiamy stosu na bok ani nie omijamy zatkanego dolnego slotu.
	var to_world_space := _world.global_transform.affine_inverse()
	var reach := half + Vector3.ONE * ITEM_REACH
	for child in _debris_root.get_children():
		var body := child as Node3D
		if body == null or not body.is_inside_tree():
			continue
		# Prawie wszystkie bryły leżą daleko; odpadają po jednym porównaniu.
		var point := to_world_space * body.global_position
		if absf(point.x - candidate.x) >= reach.x or absf(point.z - candidate.z) >= reach.z \
				or absf(point.y - candidate.y) >= reach.y:
			continue
		if body == ignored_body or body in stack.items or body.is_queued_for_deletion() or body.get("picked_up"):
			continue
		var limit := _body_half_extents(body) + half - Vector3.ONE * 0.001
		if absf(point.x - candidate.x) < limit.x and absf(point.z - candidate.z) < limit.z \
				and absf(point.y - candidate.y) < limit.y:
			return Vector3.INF
	return _world.to_global(candidate)


func _overlaps_voxels(center: Vector3, pending: Variant, half_extents := Vector3.ONE * 0.21) -> bool:
	# Mały epsilon pozwala dotykać powierzchni palety, bez przecięcia brył.
	var bounds := AABB(center - half_extents + Vector3.ONE * 0.001, half_extents * 2.0 - Vector3.ONE * 0.002)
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
						and pending[Integrity.index_of(cell)] > Catalog.BlockType.AIR:
					for box: AABB in _world.get_cell_collision_boxes(cell, true):
						if bounds.intersects(box):
							return true
	return false


func refresh_now() -> void:
	# Jawna operacja dla odczytu/resetu lub edytora zmieniającego rekordy.
	mark_dirty()
	_refresh()


func mark_dirty() -> void:
	_dirty = true


func get_occupied_cells() -> Array[Vector3i]:
	# Pure read: a graph callback must not trigger another inventory transaction.
	var cells: Array[Vector3i] = []
	for cell: Vector3i in _occupied:
		cells.append(cell)
	return cells


func get_access_cell(stockpile: Vector3i, from_cell: Vector3i, resource: Node3D = null,
		material_id: Catalog.BlockType = Catalog.BlockType.AIR, worker: WorkerAI = null) -> Vector3i:
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	if navigation == null or not has_stockpile(stockpile):
		return INVALID_CELL
	# Wspólne dla wszystkich stron palety: konkretna sztuka albo wolne miejsce.
	var target := _hand_target(stockpile, resource, material_id)
	if not target.is_finite():
		return INVALID_CELL
	var best := INVALID_CELL
	var best_cost := INF
	var best_occupied := false
	# Handle the stock from a neighboring column, never from the blocked plate.
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		for dy in range(-2, 2):
			var stand := stockpile + direction + Vector3i.UP * dy
			if not navigation.is_walkable(stand) or not _hand_reaches(navigation, stand, target):
				continue
			if worker != null and not _world.worker_traffic.stand_available(worker, stand): continue
			var route := navigation.route_size(from_cell, stand)
			if route == 0: continue
			# Prefer a free face. Keep a yielding civilian as fallback in tight aisles.
			var occupied := worker != null and _world.worker_traffic.blocker(worker, stand) != null
			if best == INVALID_CELL or (best_occupied and not occupied) or (occupied == best_occupied and route < best_cost):
				best_occupied = occupied
				best_cost = route
				best = stand
	return best


func can_access_from(stockpile: Vector3i, stand: Vector3i, resource: Node3D = null, material_id: Catalog.BlockType = Catalog.BlockType.AIR) -> bool:
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	if navigation == null or not has_stockpile(stockpile) or not navigation.is_walkable(stand):
		return false
	var offset := stand - stockpile
	if absi(offset.x) + absi(offset.z) != 1:
		return false
	var target := _hand_target(stockpile, resource, material_id)
	return target.is_finite() and _hand_reaches(navigation, stand, target)


func _hand_target(stockpile: Vector3i, resource: Node3D, material_id: Catalog.BlockType) -> Vector3:
	# Leżąca tu sztuka albo miejsce na następną; INF, gdy nie ma ani jednego.
	if resource != null:
		if not is_instance_valid(resource) or _stockpile_for(resource) != stockpile:
			return Vector3.INF
		return _world.to_local(resource.global_position)
	var drop := _drop_position_at(stockpile, material_id)
	return _world.to_local(drop) if drop.is_finite() else Vector3.INF


func _hand_reaches(navigation: VoxelPathfinder, stand: Vector3i, target: Vector3) -> bool:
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
	# Kolejne próbki leżą zwykle w tym samym polu, więc jego bryły bierzemy raz.
	var inside := INVALID_CELL
	var boxes: Array[AABB] = []
	for i in range(1, steps + 1):
		var point := start.lerp(finish, float(i) / steps)
		var cell := Vector3i(point.floor())
		if cell != inside:
			inside = cell
			boxes = _world.get_cell_collision_boxes(cell)
		for box in boxes:
			if box.has_point(point):
				return false
	return true


func _physics_process(delta: float) -> void:
	_poll_time -= delta
	if _poll_time <= 0.0:
		_poll_time = 0.25
		_refresh()


func _refresh() -> void:
	if _refreshing or not _dirty:
		return
	_refreshing = true
	_dirty = false
	_stock.clear()
	var next_stacks: Dictionary = {}
	var candidates: Dictionary = {}
	var next_signatures: Dictionary = {}
	var next_occupied: Dictionary = {}
	for cell in get_stockpile_cells():
		next_stacks[cell] = _empty_stack()
		candidates[cell] = []
	if is_instance_valid(_world) and is_instance_valid(_debris_root) and _world.is_inside_tree():
		for child in _debris_root.get_children():
			var body := child as Node3D
			if body == null or not body.has_method("take_stored") or not body.is_inside_tree() or body.is_queued_for_deletion() \
					or not body.get("stored") or body.get("picked_up"):
				continue
			var cell := _stockpile_for(body)
			if cell != INVALID_CELL:
				candidates[cell].append(body)
			else:
				# Zburzenie podłoża lub wypchnięcie poza strefę przywraca HAUL.
				body.release_from_stockpile()
	for cell: Vector3i in next_stacks:
		var bodies: Array = candidates[cell]
		var previous: Array = stacks.get(cell, _empty_stack()).items
		# Zachowujemy kolejność istniejących referencji; dostawy trafiają na górę.
		var ordered: Array[Node3D] = []
		for old in previous:
			if is_instance_valid(old) and old in bodies:
				ordered.append(old)
		for body: Node3D in bodies:
			if body not in ordered:
				ordered.append(body)
		var stack: Dictionary = next_stacks[cell]
		var previous_type: int = stacks.get(cell, _empty_stack()).stored_type
		# Zmieniony/obcy przedmiot nie może wyrzucić pozostałego, poprawnego
		# stosu. Gdy zmienił się jedyny przedmiot, paleta przyjmuje jego typ.
		for body in ordered:
			if Catalog.is_resource_material(int(body.material_id) as Catalog.BlockType) and _resource_type(int(body.material_id) as Catalog.BlockType) == previous_type:
				stack.stored_type = previous_type
				break
		var signature: Array = []
		for body in ordered:
			var material := int(body.material_id) as Catalog.BlockType
			if not Catalog.is_resource_material(material) or int(stack.current_count) >= MAX_STACK_SIZE \
					or (int(stack.stored_type) != -1 and int(stack.stored_type) != _resource_type(material)):
				body.release_from_stockpile()
				continue
			stack.stored_type = _resource_type(material)
			stack.items.append(body)
			stack.current_count = int(stack.current_count) + 1
			_stock.append(body)
			signature.append([body.get_instance_id(), material])
		next_signatures[cell] = signature
		if int(stack.current_count) > 0:
			next_occupied[cell] = true
		if signature != _stack_signatures.get(cell, []):
			_repack(cell, stack.items)
			_update_stack_collider(cell, stack.items)
	for cell: Vector3i in _stack_colliders.keys():
		if not next_stacks.has(cell) or int(next_stacks[cell].current_count) == 0:
			_remove_stack_collider(cell)
	stacks = next_stacks
	for task_id: int in _reservations.keys():
		var reference: WeakRef = _reservations[task_id]
		var body := reference.get_ref() as Node3D
		if not is_instance_valid(body) or not body in _stock or not body.sleeping \
				or int(body.material_id) != int(_reservation_materials.get(task_id, Catalog.BlockType.AIR)):
			_reservations.erase(task_id)
			_reservation_materials.erase(task_id)
	var total := _stock.size()
	var available := _count_available()
	var changed := total != _last_total or available != _last_available or next_signatures != _stack_signatures
	_stack_signatures = next_signatures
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
	# Zmiany wywołane w tej transakcji (repack/store) są już uwzględnione.
	_dirty = false
	# Reservations and the number of items do not decide passability. Only the
	# transition zero <-> nonzero on an individual physical plate changes A*.
	if not dirty.is_empty():
		occupancy_changed.emit(dirty)
	if changed:
		stock_changed.emit()


func _empty_stack() -> Dictionary:
	var items: Array[Node3D] = []
	return {"stored_type": -1, "current_count": 0, "items": items}


func _resource_type(material_id: Catalog.BlockType) -> int:
	return Catalog.Economy.stack_group_for_material(int(material_id))


func _material_half_extents(material_id: Catalog.BlockType) -> Vector3:
	return (Catalog.resource_shape(material_id) as BoxShape3D).size * 0.5


func _repack(cell: Vector3i, items: Array) -> void:
	var center := _surface_center(cell)
	for body: Node3D in items:
		var half := _material_half_extents(int(body.material_id) as Catalog.BlockType)
		center.y += half.y
		body.global_transform = Transform3D(_world.global_basis, _world.to_global(center))
		body.store_on_stockpile()
		center.y += half.y + STACK_GAP


func _stockpile_for(body: Node3D) -> Vector3i:
	# Stos stoi w kolumnie swojej palety i sięga najwyżej STACK_HEIGHT nad nią.
	# Pytamy więc o kilka pól pod bryłą, od góry, zamiast o wszystkie palety.
	var above := Vector3i(_world.to_local(body.global_position).floor()) + Vector3i.UP
	for depth in range(ceili(STACK_HEIGHT) + 3):
		var cell := above - Vector3i.UP * depth
		if _world.get_voxel_material(cell) == Catalog.BlockType.STOCKPILE \
				and cell in _stockpile_cells and _inside_stockpile(body, cell):
			return cell
	return INVALID_CELL


func _inside_stockpile(body: Node3D, cell: Vector3i) -> bool:
	var local := _world.to_local(body.global_position)
	var center := _surface_center(cell)
	var half_height := _body_half_extents(body).y
	# Rekord nie ma fizyki i nie opada. Przy edytorskiej zmianie typu jego
	# poprzedni środek pozostaje ważny do kanonicznego przepakowania stosu.
	# Przykład: deska -> kamień nie może wypaść tylko dlatego, że nowa
	# bryła ma większą wysokość od poprzedniej.
	if body is StoredResource:
		half_height = 0.0
	return local.x >= cell.x and local.x < cell.x + 1.0 \
		and local.z >= cell.z and local.z < cell.z + 1.0 \
		and local.y - half_height >= center.y - 0.1 \
		and local.y <= center.y + STACK_HEIGHT


func _body_half_extents(body: Node3D) -> Vector3:
	if body.has_method("get_half_extents"):
		var half: Vector3 = body.get_half_extents()
		var basis := _world.global_basis.inverse() * body.global_basis
		return basis.x.abs() * half.x + basis.y.abs() * half.y + basis.z.abs() * half.z
	var collision := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is BoxShape3D:
		var shape := collision.shape as BoxShape3D
		var new_basis := _world.global_basis.inverse() * collision.global_basis
		return (new_basis.x.abs() * shape.size.x + new_basis.y.abs() * shape.size.y \
			+ new_basis.z.abs() * shape.size.z) * 0.5
	return Vector3.ONE * 0.2


func _update_stack_collider(cell: Vector3i, items: Array) -> void:
	if items.is_empty():
		_remove_stack_collider(cell)
		return
	var half_width := 0.0
	var height := 0.0
	for item: Node3D in items:
		var half := _material_half_extents(int(item.material_id) as Catalog.BlockType)
		half_width = maxf(half_width, maxf(half.x, half.z))
		height += half.y * 2.0 + STACK_GAP
	height -= STACK_GAP
	var body := _stack_colliders.get(cell) as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "StoredStackCollider_%d_%d_%d" % [cell.x, cell.y, cell.z]
		body.collision_layer = 4
		body.collision_mask = 1 | 2 | 4
		var collision := CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		collision.shape = BoxShape3D.new()
		body.add_child(collision)
		add_child(body)
		_stack_colliders[cell] = body
	var shape := body.get_node("CollisionShape3D").shape as BoxShape3D
	shape.size = Vector3(half_width * 2.0, height, half_width * 2.0)
	var center := _surface_center(cell) + Vector3.UP * height * 0.5
	body.global_transform = Transform3D(_world.global_basis, _world.to_global(center))


func _remove_stack_collider(cell: Vector3i) -> void:
	var body := _stack_colliders.get(cell) as StaticBody3D
	if body != null:
		body.collision_layer = 0
		body.collision_mask = 0
		PhysicsServer3D.body_set_space(body.get_rid(), RID())
		body.queue_free()
	_stack_colliders.erase(cell)


func _clear_stack_colliders() -> void:
	for cell: Vector3i in _stack_colliders.keys():
		_remove_stack_collider(cell)


func _surface_center(cell: Vector3i) -> Vector3:
	return Vector3(cell) + Vector3(0.5, Catalog.STOCKPILE_HEIGHT, 0.5)


func _reserved_bodies() -> Dictionary:
	var bodies: Dictionary = {}
	for reference: WeakRef in _reservations.values():
		var body := reference.get_ref() as Node3D
		if body != null:
			bodies[body] = true
	return bodies


func _free_stock(material_id: Catalog.BlockType, reserved: Dictionary) -> Array[Node3D]:
	var free: Array[Node3D] = []
	for body in _stock:
		if body.sleeping and (material_id == Catalog.BlockType.AIR or body.material_id == material_id) and not reserved.has(body):
			free.append(body)
	return free


func _count_available(from_cell := Vector3i(-1, -1, -1), material_id: Catalog.BlockType = Catalog.BlockType.AIR) -> int:
	var free := _free_stock(material_id, _reserved_bodies())
	if from_cell == INVALID_CELL:
		return free.size()
	return free.reduce(func(count: int, body: Node3D) -> int: return count + int(_pickup_cost(body, from_cell) < INF), 0)


static func search_order(columns: Array[Vector3i], from_cell: Vector3i) -> PackedInt64Array:
	# Przy palecie stajemy na sąsiednim polu, a jeden krok trasy, także skok przez
	# szczelinę, przesuwa najwyżej o dwa pola. Krótsza trasa nie istnieje.
	var order := PackedInt64Array()
	order.resize(columns.size())
	for index in range(columns.size()):
		var offset := columns[index] - from_cell
		var shortest := 1 + maxi(0, absi(offset.x) + absi(offset.z)) / 2
		order[index] = search_code(shortest, index)
	order.sort()
	return order


static func search_code(route: int, index: int) -> int:
	return (route << SEARCH_INDEX_BITS) | index


func _pickup_order(bodies: Array[Node3D], from_cell: Vector3i) -> PackedInt64Array:
	var columns: Array[Vector3i] = []
	if _measures_routes(from_cell):
		for body in bodies:
			columns.append(Vector3i(_world.to_local(body.global_position).floor()))
		return search_order(columns, from_cell)
	return PackedInt64Array(range(bodies.size())) # Wszystkie koszty są równe.


func _nearest(bodies: Array[Node3D], order: PackedInt64Array, from_cell: Vector3i, taken: Dictionary, costs: Dictionary) -> Node3D:
	# Ten sam wybór co przy policzeniu trasy do każdej sztuki: najkrótsza droga,
	# a przy remisie wcześniejsza pozycja zapasu. Pytamy od najbliższej kolumny
	# i kończymy, gdy żadna z pozostałych nie może już wygrać.
	var best := SEARCH_NONE
	for code in order:
		if code >= best:
			break
		var index := code & SEARCH_INDEX_MASK
		var body := bodies[index]
		if taken.has(body):
			continue
		if not costs.has(body):
			costs[body] = _pickup_cost(body, from_cell)
		if costs[body] < INF:
			best = mini(best, search_code(int(costs[body]), index))
	return bodies[best & SEARCH_INDEX_MASK] if best != SEARCH_NONE else null


func _measures_routes(from_cell: Vector3i) -> bool:
	# UI counts do not depend on a particular worker. Legacy callers use a task
	# coordinate, which may not be a standing cell.
	if from_cell == INVALID_CELL:
		return false
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	return navigation == null or navigation.is_walkable(from_cell)


func _pickup_cost(body: Node3D, from_cell: Vector3i) -> float:
	if from_cell == INVALID_CELL:
		return 0.0 # UI counts do not depend on a particular worker.
	var navigation := _world.get_node_or_null("VoxelPathfinder") as VoxelPathfinder
	if navigation == null:
		return INF
	# Legacy callers use a task coordinate, which may not be a standing cell.
	if not navigation.is_walkable(from_cell):
		return 0.0
	# Długość trasy do get_access_cell(): najkrótsza z dostępnych stron palety.
	var depot := _stockpile_for(body)
	if depot == INVALID_CELL:
		return INF
	var target := _world.to_local(body.global_position)
	var best := INF
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		for dy in range(-2, 2):
			var stand := depot + direction + Vector3i.UP * dy
			if not navigation.is_walkable(stand):
				continue
			var route := navigation.route_size(from_cell, stand)
			if route > 0 and route < best and _hand_reaches(navigation, stand, target):
				best = route
	return best
