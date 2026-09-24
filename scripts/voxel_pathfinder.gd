class_name VoxelPathfinder
extends Node
## Graf powierzchni: punkt oznacza SOLIDNY blok pod stopami pracownika.
## Współrzędne i pozycje są lokalne względem VoxelWorldManager.

signal graph_changed

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const CARDINAL := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]
const SIEGE_DIG_COST := 20.0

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
var last_update_cell_count: int = 0
var _voxels := PackedByteArray()
var _siege_revision: int = -1


func rebuild(data: PackedByteArray) -> void:
	assert(data.size() == Integrity.VOLUME)
	# Własna kopia chroni graf przed zmianami świata przed końcem transakcji.
	_voxels = data.duplicate()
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
		# Blok może zmienić podporę, dwa pola nad głową albo prześwit schodka.
		for below in range(4):
			var candidate := changed - Vector3i.UP * below
			if Integrity.contains(candidate):
				dirty[candidate] = true
	last_update_cell_count = dirty.size()
	if dirty.is_empty():
		return

	# Faza 1: dodanie/usunięcie punktów. remove_point usuwa także jego krawędzie.
	for cell: Vector3i in dirty:
		var point_id := Integrity.index_of(cell)
		if is_walkable(cell):
			if not astar.has_point(point_id):
				astar.add_point(point_id, surface_position(cell))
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
	return Integrity.contains(cell) and _solid(cell) \
		and not _solid(cell + Vector3i.UP) \
		and not _solid(cell + Vector3i.UP * 2)


func surface_position(cell: Vector3i) -> Vector3:
	# Początek CharacterBody3D to stopy, a nie środek kapsułki.
	return Vector3(cell) + Vector3(0.5, 1.0, 0.5)


func can_step(a: Vector3i, b: Vector3i) -> bool:
	if not is_walkable(a) or not is_walkable(b):
		return false
	var difference := b - a
	if absi(difference.x) + absi(difference.z) != 1 or absi(difference.y) > 1:
		return false
	if difference.y != 0:
		# Wejście: uniesienie o 1 m, potem przejście; zejście w odwrotnej kolejności.
		# Nad niższą podporą potrzeba trzeciego pola, by głowa ominęła sufit.
		var lower := a if a.y < b.y else b
		if _solid(lower + Vector3i.UP * 3):
			return false
	return true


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
	if not _solid(from_cell) or not _solid(target_cell):
		return path
	_ensure_siege_graph()
	for point_id in siege_astar.get_id_path(
			Integrity.index_of(from_cell), Integrity.index_of(target_cell), false):
		path.append(_cell_from_id(point_id))
	return path


func can_siege_step(a: Vector3i, b: Vector3i) -> bool:
	# Wróg może zaplanować rozbicie przeszkody, ale nie wybuduje mostu nad dziurą.
	# Sama podpora pod stopami NIGDY nie jest blokiem do rozbicia.
	if not _solid(a) or not _solid(b):
		return false
	var difference := b - a
	return absi(difference.x) + absi(difference.z) == 1 and absi(difference.y) <= 1


func siege_blockers(a: Vector3i, b: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if not can_siege_step(a, b):
		return result
	# Najpierw miejsce zajmowane przez agenta, potem wejście w następny kafelek.
	# Od dołu do góry: po każdym uderzeniu wróg planuje ponownie, ponieważ BFS
	# świata może od razu strącić również wyższe klocki ściany.
	var candidates: Array[Vector3i] = [
		a + Vector3i.UP, a + Vector3i.UP * 2,
		b + Vector3i.UP, b + Vector3i.UP * 2]
	if a.y != b.y:
		var lower := a if a.y < b.y else b
		candidates.append(lower + Vector3i.UP * 3)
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
		if _voxels[point_id] > 0:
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
