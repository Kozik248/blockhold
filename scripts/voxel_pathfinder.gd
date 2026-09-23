class_name VoxelPathfinder
extends Node
## Graf powierzchni: punkt oznacza SOLIDNY blok pod stopami pracownika.
## Współrzędne i pozycje są lokalne względem VoxelWorldManager.

signal graph_changed

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const CARDINAL := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]

var astar := AStar3D.new()
var last_update_cell_count: int = 0
var _voxels := PackedByteArray()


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
