class_name VoxelPathfinder
extends Node
## Graf powierzchni: punkt oznacza SOLIDNY blok pod stopami pracownika.
## Współrzędne i pozycje są lokalne względem VoxelWorldManager.

signal graph_changed

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/block_catalog.gd")
const CARDINAL := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]
const SIEGE_DIG_COST := 20.0
const STAIR_HIGH_TREAD := Vector3(0.5, 1.0, 0.32)
const STAIR_LOW_TREAD := Vector3(0.5, 0.5, 0.82)
const ACTOR_HEIGHT := 1.7
const MAX_STEP_HEIGHT := 1.0

# Koszt jest przypisany do KRAWĘDZI: schodek może wymagać usunięcia sufitu,
# choć oba końce krawędzi mają wolne miejsce nad głową.
class SiegeGraph extends AStar3D:
	var edge_cost: Callable

	func _compute_cost(from_id: int, to_id: int) -> float:
		return edge_cost.call(from_id, to_id)

	func _estimate_cost(from_id: int, to_id: int) -> float:
		# Pomijamy kopanie w heurystyce, więc nigdy nie zawyżamy kosztu.
		return get_point_position(from_id).distance_to(get_point_position(to_id))

var astar := AStar3D.new()
var siege_astar := SiegeGraph.new()
var siege_rebuild_count: int = 0
var graph_revision: int = 0
var occupancy_revision: int = 0
var last_update_cell_count: int = 0
var _voxels := PackedByteArray()
var _stair_rotations: Dictionary = {}
var _stockpile_occupancy: Dictionary = {}
var _tree_occupancy: Dictionary = {} # Komórki powietrza pnia, nie voxelowe dane.
var _siege_revision: int = -1


func rebuild(data: PackedByteArray) -> void:
	assert(data.size() == Integrity.VOLUME)
	# Własna kopia chroni graf przed zmianami świata przed końcem transakcji.
	_voxels = data.duplicate()
	_stair_rotations.clear()
	for point_id in range(_voxels.size()):
		if _voxels[point_id] == Catalog.STAIRS:
			_refresh_stair_rotation(_cell_from_id(point_id))
	astar.clear()
	astar.reserve_space(Integrity.VOLUME)
	last_update_cell_count = Integrity.VOLUME
	for y in range(Integrity.SIZE):
		for z in range(Integrity.SIZE):
			for x in range(Integrity.SIZE):
				var cell := Vector3i(x, y, z)
				if is_walkable(cell):
					astar.add_point(Integrity.index_of(cell), surface_position(cell))
	# Wszystkie punkty muszą istnieć, zanim zaczniemy dodawać połączenia.
	for point_id in astar.get_point_ids():
		_connect_neighbors(_cell_from_id(point_id))
	graph_revision += 1
	graph_changed.emit()


func update_cells(data: PackedByteArray, changed_cells: Array[Vector3i]) -> void:
	assert(data.size() == Integrity.VOLUME)
	assert(_voxels.size() == Integrity.VOLUME, "Najpierw wywołaj rebuild().")
	var dirty: Dictionary = {}
	# Kopiujemy wyłącznie zmienione bajty, przed analizą którejkolwiek komórki.
	for changed in changed_cells:
		if not Integrity.contains(changed):
			continue
		_voxels[Integrity.index_of(changed)] = data[Integrity.index_of(changed)]
		_refresh_stair_rotation(changed)
		# Blok może zmienić podporę, dwa pola nad głową albo prześwit schodka.
		for below in range(4):
			var candidate := changed - Vector3i.UP * below
			if Integrity.contains(candidate):
				dirty[candidate] = true
	_refresh_points(dirty)


func set_stockpile_occupancy(cells: Array[Vector3i]) -> void:
	# One atomic snapshot: queries and graph callbacks see the same inventory.
	# Keep the mask even before rebuild(), while the world is initializing.
	var next: Dictionary = {}
	for cell in cells:
		if Integrity.contains(cell):
			next[cell] = true
	var changed: Dictionary = {}
	for cell: Vector3i in _stockpile_occupancy:
		if not next.has(cell):
			changed[cell] = true
	for cell: Vector3i in next:
		if not _stockpile_occupancy.has(cell):
			changed[cell] = true
	if changed.is_empty():
		last_update_cell_count = 0
		return
	_stockpile_occupancy = next
	occupancy_revision += 1
	var dirty: Dictionary = {}
	if _voxels.size() == Integrity.VOLUME:
		for cell: Vector3i in changed:
			if _voxels[Integrity.index_of(cell)] == Catalog.STOCKPILE:
				dirty[cell] = true
	_refresh_points(dirty)


func is_stockpile_blocked(cell: Vector3i) -> bool:
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.STOCKPILE \
		and _stockpile_occupancy.has(cell)


func set_tree_occupancy(cells: Array[Vector3i]) -> void:
	var next: Dictionary = {}
	for cell in cells:
		next[cell] = true
	var changed: Dictionary = {}
	for cell: Vector3i in _tree_occupancy:
		if not next.has(cell):
			changed[cell] = true
	for cell: Vector3i in next:
		if not _tree_occupancy.has(cell):
			changed[cell] = true
	_tree_occupancy = next
	var dirty: Dictionary = {}
	if _voxels.size() == Integrity.VOLUME:
		for cell: Vector3i in changed:
			for below in range(4):
				var support := cell - Vector3i.UP * below
				if Integrity.contains(support):
					dirty[support] = true
	_refresh_points(dirty) # W tym samym ticku unieważnia również graf oblężenia.


func _refresh_points(dirty: Dictionary) -> void:
	last_update_cell_count = dirty.size()
	if dirty.is_empty():
		return

	# Faza 1: dodanie/usunięcie punktów. remove_point usuwa także jego krawędzie.
	for cell: Vector3i in dirty:
		var point_id := Integrity.index_of(cell)
		if is_walkable(cell):
			if not astar.has_point(point_id):
				astar.add_point(point_id, surface_position(cell))
			else:
				# An existing point can acquire a stair shape or a new orientation.
				astar.set_point_position(point_id, surface_position(cell))
		elif astar.has_point(point_id):
			astar.remove_point(point_id)

	# Faza 2: skasowanie starych krawędzi wszystkich dotkniętych punktów.
	# Dotyczy również schodka, którego końce istnieją, lecz stracił prześwit.
	for cell: Vector3i in dirty:
		var point_id := Integrity.index_of(cell)
		if astar.has_point(point_id):
			for neighbor_id in astar.get_point_connections(point_id):
				astar.disconnect_points(point_id, neighbor_id, true)

	# Faza 3: odbudowa tylko krawędzi incydentnych, także do niezmienionych pól.
	for cell: Vector3i in dirty:
		if astar.has_point(Integrity.index_of(cell)):
			_connect_neighbors(cell)
	# Agent nigdy nie widzi częściowo przebudowanego grafu.
	graph_revision += 1
	graph_changed.emit()


func is_walkable(cell: Vector3i) -> bool:
	return _is_walkable_support(cell) and not is_stockpile_blocked(cell)


func _is_walkable_support(cell: Vector3i) -> bool:
	if not _solid(cell):
		return false
	if _voxels[Integrity.index_of(cell)] in [Catalog.CHOPPING_BLOCK, Catalog.FORGE]:
		return false # Stół roboczy obsługujemy z boku, nie chodzimy po nim.
	for overhead in _clearance_cells(cell, surface_position(cell).y):
		if _solid(overhead) or _tree_occupancy.has(overhead):
			return false
	return true


func surface_position(cell: Vector3i) -> Vector3:
	# Początek CharacterBody3D to stopy, a nie środek kapsułki.
	if is_stair(cell):
		return _stair_transform(cell) * STAIR_HIGH_TREAD
	if _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.STOCKPILE:
		return Vector3(cell) + Vector3(0.5, Catalog.STOCKPILE_HEIGHT, 0.5)
	return Vector3(cell) + Vector3(0.5, 1.0, 0.5)


func is_stair(cell: Vector3i) -> bool:
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.STAIRS


func transition_waypoints(a: Vector3i, b: Vector3i, ignore_occupied_start: bool = false) -> Array[Vector3]:
	# Local world positions, excluding the starting anchor and including the end.
	# Each riser is climbed vertically before advancing across its solid face.
	var result: Array[Vector3] = []
	if not can_step(a, b, ignore_occupied_start):
		return result
	var previous := surface_position(a)
	var direction := Vector3i(b.x - a.x, 0, b.z - a.z)
	if is_stair(a) and direction == _stair_low_direction(a):
		var low_tread := _stair_transform(a) * STAIR_LOW_TREAD
		_append_step_waypoints(result, previous, low_tread)
		previous = low_tread
	if is_stair(b) and -direction == _stair_low_direction(b):
		var low_tread := _stair_transform(b) * STAIR_LOW_TREAD
		_append_step_waypoints(result, previous, low_tread)
		previous = low_tread
	_append_step_waypoints(result, previous, surface_position(b))
	return result


func _append_step_waypoints(result: Array[Vector3], from: Vector3, to: Vector3) -> void:
	if from.is_equal_approx(to):
		return
	if to.y > from.y:
		result.append(Vector3(from.x, to.y, from.z))
	elif to.y < from.y:
		result.append(Vector3(to.x, from.y, to.z))
	result.append(to)


func can_step(a: Vector3i, b: Vector3i, ignore_occupied_start: bool = false) -> bool:
	var valid_start := _is_walkable_support(a) if ignore_occupied_start else is_walkable(a)
	if not valid_start or not is_walkable(b):
		return false
	var difference := b - a
	if absi(difference.x) + absi(difference.z) != 1 or absi(difference.y) > 1:
		return false
	if not _stair_connection_allowed(a, b):
		return false
	var a_height := surface_position(a).y
	var b_height := surface_position(b).y
	if not is_equal_approx(a_height, b_height):
		# Real surface heights matter: a 15 cm plate is not a full-cube step.
		var lower := a if a_height < b_height else b
		for overhead in _clearance_cells(lower, maxf(a_height, b_height)):
			if _solid(overhead) or _tree_occupancy.has(overhead):
				return false
	return true


func _clearance_cells(cell: Vector3i, feet_height: float) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var top_y := ceili(feet_height + ACTOR_HEIGHT) - 1
	for y in range(cell.y + 1, top_y + 1):
		result.append(Vector3i(cell.x, y, cell.z))
	return result


func find_path(from_cell: Vector3i, to_cell: Vector3i) -> Array[Vector3i]:
	var path: Array[Vector3i] = []
	# Nie wolno liczyć ID spoza chunka: mogłoby wskazać inną, prawidłową komórkę.
	if not Integrity.contains(from_cell) or not Integrity.contains(to_cell):
		return path
	var start_id := Integrity.index_of(from_cell)
	var end_id := Integrity.index_of(to_cell)
	if not astar.has_point(start_id) or not astar.has_point(end_id):
		return path
	# Domyślne koszty i heurystyka AStar3D są euklidesowe. Bez ścieżek częściowych.
	for point_id in astar.get_id_path(start_id, end_id, false):
		path.append(_cell_from_id(point_id))
	return path


func find_path_from_occupied_start(from_cell: Vector3i, to_cell: Vector3i) -> Array[Vector3i]:
	# Escape only; never add the occupied node back or allow routes through it.
	if not is_stockpile_blocked(from_cell):
		return find_path(from_cell, to_cell)
	var best: Array[Vector3i] = []
	if not _is_walkable_support(from_cell) or not is_walkable(to_cell):
		return best
	var best_cost := INF
	for direction: Vector3i in CARDINAL:
		for step_y in range(-1, 2):
			var neighbor := from_cell + direction + Vector3i.UP * step_y
			if not can_step(from_cell, neighbor, true):
				continue
			var route := find_path(neighbor, to_cell)
			if route.is_empty():
				continue
			var cost := surface_position(from_cell).distance_to(surface_position(neighbor))
			for index in range(1, route.size()):
				cost += surface_position(route[index - 1]).distance_to(surface_position(route[index]))
			if cost < best_cost:
				best_cost = cost
				best = route
				best.push_front(from_cell)
	return best


func is_path_valid(path: Array[Vector3i], from_index: int = 0) -> bool:
	if path.is_empty() or from_index < 0 or from_index >= path.size():
		return false
	for i in range(from_index, path.size()):
		var cell := path[i]
		if not Integrity.contains(cell) or not astar.has_point(Integrity.index_of(cell)):
			return false
		if i > from_index:
			var previous := path[i - 1]
			if not astar.are_points_connected(Integrity.index_of(previous), Integrity.index_of(cell)):
				return false
	return true


func find_siege_path(from_cell: Vector3i, target_cell: Vector3i) -> Array[Vector3i]:
	var path: Array[Vector3i] = []
	if not _siege_support_available(from_cell) or not _siege_support_available(target_cell):
		return path
	_ensure_siege_graph()
	for point_id in siege_astar.get_id_path(
			Integrity.index_of(from_cell), Integrity.index_of(target_cell), false):
		path.append(_cell_from_id(point_id))
	return path


func can_siege_step(a: Vector3i, b: Vector3i) -> bool:
	# Wróg może zaplanować rozbicie przeszkody, ale nie wybuduje mostu nad dziurą.
	# Sama podpora pod stopami NIGDY nie jest blokiem do rozbicia.
	if not _siege_support_available(a) or not _siege_support_available(b):
		return false
	var difference := b - a
	if absi(difference.x) + absi(difference.z) != 1 or absi(difference.y) > 1 \
			or not _stair_connection_allowed(a, b):
		return false
	var a_height := surface_position(a).y
	var b_height := surface_position(b).y
	var lower := a if a_height < b_height else b
	for overhead in _clearance_cells(lower, maxf(a_height, b_height)):
		if is_stockpile_blocked(overhead) or _tree_occupancy.has(overhead):
			return false
	return true


func _siege_support_available(cell: Vector3i) -> bool:
	if not _solid(cell) or is_stockpile_blocked(cell):
		return false
	if _voxels[Integrity.index_of(cell)] in [Catalog.CHOPPING_BLOCK, Catalog.FORGE]:
		return false
	# Do not tunnel through the support below an occupied plate by treating
	# its resource pile as a voxel wall that enemies could simply mine away.
	for overhead in _clearance_cells(cell, surface_position(cell).y):
		if is_stockpile_blocked(overhead) or _tree_occupancy.has(overhead):
			return false
	return true


func _stair_connection_allowed(a: Vector3i, b: Vector3i) -> bool:
	if absf(surface_position(a).y - surface_position(b).y) > MAX_STEP_HEIGHT + 0.00001:
		return false
	if not is_stair(a) and not is_stair(b):
		return true # Preserve the existing one-block step behavior of full cubes.
	var direction := Vector3i(b.x - a.x, 0, b.z - a.z)
	var a_level := _connection_level(a, direction)
	var b_level := _connection_level(b, -direction)
	if a_level < 0 or b_level < 0:
		return false
	var tolerance := Catalog.STOCKPILE_HEIGHT + 0.00001 if _is_stockpile(a) or _is_stockpile(b) else 0.00001
	return absf(a_level - b_level) <= tolerance


func _connection_level(cell: Vector3i, outward: Vector3i) -> float:
	if not is_stair(cell):
		return surface_position(cell).y
	var low_direction := _stair_low_direction(cell)
	if outward == low_direction:
		# Floor before the first half-height riser. Two consecutive stairs can
		# therefore connect high-to-low while increasing their support Y by one.
		return cell.y
	if outward == -low_direction:
		return cell.y + 1
	return -1 # Side faces are not entrances, even when a cube permits a step.


func _is_stockpile(cell: Vector3i) -> bool:
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.STOCKPILE


func _stair_low_direction(cell: Vector3i) -> Vector3i:
	return Vector3i(_stair_transform(cell).basis * Vector3.BACK)


func _stair_transform(cell: Vector3i) -> Transform3D:
	return Catalog.placement_transform(Catalog.STAIRS, int(_stair_rotations.get(cell, 0)), cell)


func _refresh_stair_rotation(cell: Vector3i) -> void:
	if not is_stair(cell):
		_stair_rotations.erase(cell)
		return
	var rotation := 0
	var world := get_parent()
	if is_instance_valid(world) and world.has_method("get_block_state"):
		var state: Dictionary = world.call("get_block_state", cell)
		rotation = wrapi(int(state.get("rotation", 0)), 0, 4)
	# Like the voxel bytes, metadata is snapshotted only at graph transactions.
	_stair_rotations[cell] = rotation


func siege_blockers(a: Vector3i, b: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if not can_siege_step(a, b):
		return result
	# Najpierw miejsce zajmowane przez agenta, potem wejście w następny kafelek.
	# Od dołu do góry: po każdym uderzeniu wróg planuje ponownie, ponieważ BFS
	# świata może od razu strącić również wyższe klocki ściany.
	var a_height := surface_position(a).y
	var b_height := surface_position(b).y
	var candidates := _clearance_cells(a, a_height)
	candidates.append_array(_clearance_cells(b, b_height))
	if not is_equal_approx(a_height, b_height):
		var lower := a if a_height < b_height else b
		candidates.append_array(_clearance_cells(lower, maxf(a_height, b_height)))
	for cell in candidates:
		if _solid(cell) and not result.has(cell):
			result.append(cell)
	return result


func _siege_edge_cost(from_id: int, to_id: int) -> float:
	var a := _cell_from_id(from_id)
	var b := _cell_from_id(to_id)
	return surface_position(a).distance_to(surface_position(b)) \
		+ SIEGE_DIG_COST * siege_blockers(a, b).size()


func _ensure_siege_graph() -> void:
	if _siege_revision == graph_revision:
		return
	# Dla PoC 16³ przebudowa jest leniwa: raz na wersję danych, współdzielona
	# przez wszystkich wrogów. Zwykły graf pracowników nadal zmienia się lokalnie.
	siege_astar.clear()
	siege_astar.reserve_space(Integrity.VOLUME)
	siege_astar.edge_cost = _siege_edge_cost
	for point_id in range(_voxels.size()):
		if _siege_support_available(_cell_from_id(point_id)):
			siege_astar.add_point(point_id, surface_position(_cell_from_id(point_id)))
	for point_id in siege_astar.get_point_ids():
		var cell := _cell_from_id(point_id)
		for direction: Vector3i in CARDINAL:
			for step_y in range(-1, 2):
				var neighbor := cell + direction + Vector3i.UP * step_y
				if not can_siege_step(cell, neighbor):
					continue
				var neighbor_id := Integrity.index_of(neighbor)
				if not siege_astar.are_points_connected(point_id, neighbor_id):
					siege_astar.connect_points(point_id, neighbor_id, true)
	_siege_revision = graph_revision
	siege_rebuild_count += 1


func _connect_neighbors(cell: Vector3i) -> void:
	var point_id := Integrity.index_of(cell)
	for direction: Vector3i in CARDINAL:
		for step_y in range(-1, 2):
			var neighbor := cell + direction + Vector3i.UP * step_y
			if not Integrity.contains(neighbor):
				continue
			var neighbor_id := Integrity.index_of(neighbor)
			if astar.has_point(neighbor_id) and can_step(cell, neighbor) \
					and not astar.are_points_connected(point_id, neighbor_id):
				astar.connect_points(point_id, neighbor_id, true)


func _solid(cell: Vector3i) -> bool:
	# Poza chunkem jest powietrze; samo podparcie nadal musi należeć do chunka.
	return _voxels.size() == Integrity.VOLUME and Integrity.contains(cell) \
		and _voxels[Integrity.index_of(cell)] > 0


func _cell_from_id(point_id: int) -> Vector3i:
	@warning_ignore("integer_division")
	var y := point_id / (Integrity.SIZE * Integrity.SIZE)
	@warning_ignore("integer_division")
	var z := (point_id / Integrity.SIZE) % Integrity.SIZE
	return Vector3i(point_id % Integrity.SIZE, y, z)
