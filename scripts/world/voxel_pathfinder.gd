class_name VoxelPathfinder
extends Node
## Graf powierzchni: punkt oznacza SOLIDNY blok pod stopami pracownika.
## Współrzędne i pozycje są lokalne względem VoxelWorldManager.

signal graph_changed
signal updates_completed

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const CARDINAL := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]
const FORWARD_EDGES := [Vector3i.RIGHT, Vector3i.BACK]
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
# Liczba synchronizacji cache: pierwsza pełna budowa i kolejne lokalne aktualizacje.
var siege_rebuild_count: int = 0
var siege_full_rebuild_count: int = 0
var last_siege_update_cell_count: int = 0
const UNREACHABLE_PATH_LIMIT := 256
var ordinary_path_search_count: int = 0
var unreachable_path_hit_count: int = 0
var _unreachable_paths: Dictionary = {}
var _unreachable_revision: int = -1
const ROUTE_SIZE_LIMIT := 4096
var _route_sizes: Dictionary = {}
var _route_sizes_revision: int = -1
@export var allow_gap_jumps: bool = false
var graph_revision: int = 0
var occupancy_revision: int = 0
var last_update_cell_count: int = 0
var _voxels := PackedByteArray()
var _stair_rotations: Dictionary = {}
var _stockpile_occupancy: Dictionary = {}
var _tree_occupancy: Dictionary = {} # Komórki powietrza pnia, nie voxelowe dane.
var _siege_revision: int = -1
var _siege_needs_rebuild := true
var _siege_dirty: Dictionary = {}

# Małe kliknięcia pozostają natychmiastowe. Zawalenie dużej konstrukcji nie
# mutuje tysięcy punktów A* w pojedynczym ticku fizyki. Cały A* nadal należy
# do głównego wątku; worker thread nie może współdzielić instancji AStar3D.
@export_range(1, 4096, 1) var synchronous_update_limit: int = 96
@export_range(1, 4096, 1) var navigation_operations_per_frame: int = 128
@export_range(100, 10000, 50) var navigation_time_budget_usec: int = 1500
var last_slice_operation_count: int = 0
var last_slice_usec: int = 0
var navigation_slice_count: int = 0
var _solid_point_ids: Dictionary = {}
var _ordinary_pending: bool = false
var _contact_component_revision := -1
var _contact_component_cache: Dictionary = {}
var _raw_change_batches: Array = []
var _raw_change_cursor: int = 0
var _raw_change_seen: Dictionary = {}
var _pending_dirty: Dictionary = {}
var _refresh_cells: Array[Vector3i] = []
var _refresh_phase: int = 0
var _refresh_cursor: int = 0
var _siege_job_active: bool = false
var _siege_job_full: bool = false
var _siege_job_ids: Array[int] = []
var _siege_job_phase: int = 0
var _siege_job_cursor: int = 0
var _loading_point_ids := PackedInt32Array()
var _loading_cursor := 0
var _loading_phase := 0
var _generated_rebuild_active := false


func _process(_delta: float) -> void:
	_process_updates(navigation_operations_per_frame, navigation_time_budget_usec)


func is_update_pending() -> bool:
	return _ordinary_pending or _siege_job_active


func flush_updates(build_siege: bool = false) -> void:
	# Wyłącznie bariera podczas ładowania / testów. Nie wołać z AI ani podczas
	# aktywnej rozgrywki, bo celowo ignoruje budżet czasu.
	while _ordinary_pending:
		_process_updates(2147483647, 0)
	if build_siege:
		_ensure_siege_graph(true)
	while _siege_job_active:
		_process_updates(2147483647, 0)


func _clear_update_jobs() -> void:
	_unreachable_paths.clear()
	_unreachable_revision = -1
	_route_sizes.clear()
	_route_sizes_revision = -1
	_generated_rebuild_active = false
	_loading_point_ids = PackedInt32Array()
	_loading_cursor = 0
	_loading_phase = 0
	_ordinary_pending = false
	_pending_dirty.clear()
	_raw_change_batches.clear()
	_raw_change_cursor = 0
	_raw_change_seen.clear()
	_refresh_cells.clear()
	_refresh_phase = 0
	_refresh_cursor = 0
	_siege_job_active = false
	_siege_job_ids.clear()
	_siege_job_phase = 0
	_siege_job_cursor = 0
	last_slice_operation_count = 0
	last_slice_usec = 0


func rebuild(data: PackedByteArray) -> void:
	assert(data.size() == Integrity.VOLUME)
	_clear_update_jobs() # Nowy świat unieważnia również niedokończoną pracę.
	# Własna kopia chroni graf przed zmianami świata przed końcem transakcji.
	_voxels = data.duplicate()
	_stair_rotations.clear()
	_siege_needs_rebuild = true
	_siege_dirty.clear()
	_siege_revision = -1
	siege_astar.clear() # Koszt zwolnienia starego cache należy do ładowania świata.
	_solid_point_ids.clear()
	var solid_ids := Integrity.occupied_ids(_voxels)
	for point_id in solid_ids:
		_solid_point_ids[point_id] = true
		if _voxels[point_id] == Catalog.BlockType.STAIRS:
			_refresh_stair_rotation(_cell_from_id(point_id))
	astar.clear()
	# Powierzchnia ma zwykle kilka tysięcy punktów, a nie VOLUME punktów.
	astar.reserve_space(Integrity.SIZE_X * Integrity.SIZE_Z * 2)
	last_update_cell_count = Integrity.VOLUME
	for point_id in solid_ids:
		# Pełne pole nad głową wyklucza każdy rodzaj podłogi. Dzięki temu wnętrze
		# góry nie przechodzi droższych testów kształtu i prześwitu.
		var above := point_id + Integrity.LAYER
		if above < Integrity.VOLUME and _voxels[above] != Catalog.BlockType.AIR \
				and _voxels[above] != Catalog.BlockType.GATE_OPEN:
			continue
		var block_type: Catalog.BlockType = _voxels[point_id] as Catalog.BlockType
		if Catalog.navigation_obstacle(block_type):
			continue
		var cell := _cell_from_id(point_id)
		if not _is_cube_type(block_type):
			if is_walkable(cell):
				astar.add_point(point_id, surface_position(cell))
		elif _cube_clearance_free(cell, point_id):
			# Zwykła kostka ma zawsze dwa pola nad głową. Unikamy tutaj
			# tworzenia Array i wielokrotnych odwołań do tej samej komórki.
			astar.add_point(point_id, Vector3(cell) + Vector3(0.5, 1.0, 0.5))
	# Wszystkie punkty muszą istnieć, zanim zaczniemy dodawać połączenia.
	for point_id in astar.get_point_ids():
		_connect_neighbors(_cell_from_id(point_id), true)
	graph_revision += 1
	graph_changed.emit()


func begin_generated_rebuild(data: PackedByteArray, solid_ids: Dictionary,
		walkable_ids: PackedInt32Array, tree_occupancy: Dictionary) -> void:
	# The worker supplies only integer IDs/masks. AStar3D stays on main thread.
	_clear_update_jobs()
	_voxels = data.duplicate()
	_stair_rotations.clear()
	_stockpile_occupancy.clear()
	_tree_occupancy = tree_occupancy
	_solid_point_ids = solid_ids
	_siege_needs_rebuild = true
	_siege_dirty.clear()
	_siege_revision = -1
	siege_astar.clear()
	astar.clear()
	astar.reserve_space(Integrity.SIZE_X * Integrity.SIZE_Z * 2)
	_loading_point_ids = walkable_ids
	_loading_cursor = 0
	_loading_phase = 0
	_ordinary_pending = true
	_generated_rebuild_active = true
	last_update_cell_count = Integrity.VOLUME
	graph_changed.emit()


func advance_generated_rebuild(time_budget_usec: int) -> void:
	if not _generated_rebuild_active:
		return
	var started := Time.get_ticks_usec()
	while Time.get_ticks_usec() - started < time_budget_usec:
		if _loading_cursor >= _loading_point_ids.size():
			_loading_cursor = 0
			_loading_phase += 1
			if _loading_phase >= 2:
				_loading_point_ids = PackedInt32Array()
				_ordinary_pending = false
				_generated_rebuild_active = false
				graph_revision += 1
				graph_changed.emit()
				updates_completed.emit()
				return
			continue
		var id := _loading_point_ids[_loading_cursor]
		var cell := Integrity.cell_of(id)
		if _loading_phase == 0:
			astar.add_point(id, surface_position(cell))
		else:
			_connect_neighbors(cell, true)
		_loading_cursor += 1


func update_cells(data: PackedByteArray, changed_cells: Array[Vector3i]) -> void:
	assert(data.size() == Integrity.VOLUME)
	assert(_voxels.size() == Integrity.VOLUME, "Najpierw wywołaj rebuild().")
	if is_inside_tree() and changed_cells.size() > synchronous_update_limit:
		# Stały rozmiar bufora (1 MiB) kopiuje się taniej niż synchroniczne
		# rozwijanie tysięcy zmian w 4x większy słownik podpór. Przy dużej fali
		# również deduplikację, metadane i indeks solid IDs wykonujemy w slices.
		_voxels = data.duplicate()
		_raw_change_batches.append(changed_cells.duplicate())
		if not _ordinary_pending:
			last_update_cell_count = 0
			_ordinary_pending = true
			graph_changed.emit()
		return
	var dirty: Dictionary = {}
	var jump_refresh: Dictionary = {}
	# Kopiujemy wyłącznie zmienione bajty, przed analizą którejkolwiek komórki.
	for changed in changed_cells:
		if not Integrity.contains(changed):
			continue
		_voxels[Integrity.index_of(changed)] = data[Integrity.index_of(changed)]
		var changed_id := Integrity.index_of(changed)
		if _voxels[changed_id] != Catalog.BlockType.AIR:
			_solid_point_ids[changed_id] = true
		else:
			_solid_point_ids.erase(changed_id)
		_refresh_stair_rotation(changed)
		# Blok może zmienić podporę, dwa pola nad głową albo prześwit schodka.
		for below in range(4):
			var candidate := changed - Vector3i.UP * below
			if Integrity.contains(candidate):
				dirty[candidate] = true
		_collect_gap_refresh(changed, jump_refresh)
	_refresh_points(dirty, jump_refresh)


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
			if _voxels[Integrity.index_of(cell)] == Catalog.BlockType.STOCKPILE:
				dirty[cell] = true
				# Wnętrze grafu oblężenia może mieć podporę również pod płytą.
				# Zajęty magazyn blokuje wtedy głowę i prześwit tego punktu.
				for below in range(4):
					var support := cell - Vector3i.UP * below
					if Integrity.contains(support):
						_siege_dirty[support] = true
	_refresh_points(dirty)


func is_stockpile_blocked(cell: Vector3i) -> bool:
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.BlockType.STOCKPILE \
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
	var jump_refresh: Dictionary = {}
	if _voxels.size() == Integrity.VOLUME:
		for cell: Vector3i in changed:
			_collect_gap_refresh(cell, jump_refresh)
			for below in range(4):
				var support := cell - Vector3i.UP * below
				if Integrity.contains(support):
					dirty[support] = true
	_refresh_points(dirty, jump_refresh) # W tym samym ticku unieważnia również graf oblężenia.


func _collect_gap_refresh(changed: Vector3i, endpoints: Dictionary) -> void:
	if not allow_gap_jumps:
		return
	# A midpoint obstacle can occupy the gap, either ledge's headroom or the
	# higher arc. Refresh existing endpoints one column from that midpoint.
	for direction: Vector3i in CARDINAL:
		for below in range(-1, 4):
			var endpoint := changed + direction - Vector3i.UP * below
			if Integrity.contains(endpoint) and astar.has_point(Integrity.index_of(endpoint)):
				endpoints[endpoint] = true


func _refresh_points(dirty: Dictionary, jump_refresh: Dictionary = {}) -> void:
	last_update_cell_count = dirty.size()
	if dirty.is_empty():
		return
	# Cache oblężenia od razu dostaje tę samą maskę zmian. Nie może służyć do
	# zapytań, dopóki zwykły graf nie skończy swojej atomowej transakcji.
	for cell: Vector3i in dirty:
		_siege_dirty[cell] = true
	if _ordinary_pending or (is_inside_tree() and dirty.size() > synchronous_update_limit):
		for cell: Vector3i in dirty:
			_pending_dirty[cell] = true
		for cell: Vector3i in jump_refresh:
			_pending_dirty[cell] = true
		if not _ordinary_pending:
			_ordinary_pending = true
			# Sygnał zatrzymuje bieżące trasy przed pierwszą mutacją grafu.
			graph_changed.emit()
		return
	_refresh_points_immediately(dirty, jump_refresh)


func _refresh_points_immediately(dirty: Dictionary, jump_refresh: Dictionary = {}) -> void:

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
	for cell: Vector3i in jump_refresh:
		var point_id := Integrity.index_of(cell)
		if astar.has_point(point_id):
			for neighbor_id in astar.get_point_connections(point_id):
				var neighbor_cell := _cell_from_id(neighbor_id)
				if is_gap_jump(cell, neighbor_cell):
					astar.disconnect_points(point_id, neighbor_id, true)

	# Faza 3: odbudowa tylko krawędzi incydentnych, także do niezmienionych pól.
	for cell: Vector3i in dirty:
		if astar.has_point(Integrity.index_of(cell)):
			_connect_neighbors(cell)
	for cell: Vector3i in jump_refresh:
		if astar.has_point(Integrity.index_of(cell)):
			_connect_neighbors(cell)
	# Oba grafy widzą ten sam snapshot. Oblężenie synchronizujemy dopiero przy
	# następnym zapytaniu, lecz zachowujemy mały zakres zamiast skanować wyspę.
	for cell: Vector3i in dirty:
		_siege_dirty[cell] = true
	# Agent nigdy nie widzi częściowo przebudowanego grafu.
	graph_revision += 1
	graph_changed.emit()


func _process_updates(operation_limit: int, time_limit_usec: int) -> void:
	if _generated_rebuild_active:
		advance_generated_rebuild(time_limit_usec if time_limit_usec > 0 else 2147483647)
		return
	var started := Time.get_ticks_usec()
	var operations := 0
	while operations < maxi(1, operation_limit):
		if time_limit_usec > 0 and operations > 0 \
				and Time.get_ticks_usec() - started >= time_limit_usec:
			break
		if _ordinary_pending:
			_advance_ordinary_update()
		elif _siege_job_active:
			_advance_siege_update()
		else:
			break
		operations += 1
	last_slice_operation_count = operations
	last_slice_usec = Time.get_ticks_usec() - started
	if operations > 0:
		navigation_slice_count += 1


func _advance_ordinary_update() -> void:
	if not _raw_change_batches.is_empty():
		var batch: Array = _raw_change_batches[0]
		if _raw_change_cursor >= batch.size():
			_raw_change_batches.pop_front()
			_raw_change_cursor = 0
			# Nowy snapshot może zawierać ponowną zmianę tego samego bajtu.
			_raw_change_seen.clear()
			return
		var changed: Vector3i = batch[_raw_change_cursor]
		_raw_change_cursor += 1
		if not Integrity.contains(changed) or _raw_change_seen.has(changed):
			return
		_raw_change_seen[changed] = true
		var changed_id := Integrity.index_of(changed)
		if _voxels[changed_id] != Catalog.BlockType.AIR:
			_solid_point_ids[changed_id] = true
		else:
			_solid_point_ids.erase(changed_id)
		_refresh_stair_rotation(changed)
		for below in range(4):
			var support := changed - Vector3i.UP * below
			if Integrity.contains(support):
				var support_id := Integrity.index_of(support)
				# AIR with no existing ordinary point cannot gain a walkable
				# surface. Keep removed points until their edges are retired;
				# retain the full siege dirty set independently.
				if _voxels[support_id] != Catalog.BlockType.AIR or astar.has_point(support_id):
					_pending_dirty[support] = true
				_siege_dirty[support] = true
		_collect_gap_refresh(changed, _pending_dirty)
		last_update_cell_count = _pending_dirty.size()
		return
	if _refresh_cells.is_empty():
		if _pending_dirty.is_empty():
			_finish_ordinary_update()
			return
		_refresh_cells.assign(_pending_dirty.keys())
		_pending_dirty.clear()
		_refresh_cursor = 0
		_refresh_phase = 0
	if _refresh_cursor >= _refresh_cells.size():
		_refresh_cursor = 0
		_refresh_phase += 1
		if _refresh_phase >= 3:
			_refresh_cells.clear()
			if _pending_dirty.is_empty():
				_finish_ordinary_update()
			return
	var cell := _refresh_cells[_refresh_cursor]
	var point_id := Integrity.index_of(cell)
	match _refresh_phase:
		0:
			_refresh_point(astar, cell, _is_walkable_snapshot(cell))
		1:
			_disconnect_point(astar, point_id)
		2:
			if astar.has_point(point_id):
				_connect_neighbors(cell)
	_refresh_cursor += 1


func _finish_ordinary_update() -> void:
	_ordinary_pending = false
	graph_revision += 1
	graph_changed.emit() # Dopiero stabilny graf przyjmuje nowe ścieżki.
	if not _siege_job_active:
		updates_completed.emit()


func _refresh_point(graph: AStar3D, cell: Vector3i, available: bool) -> void:
	var point_id := Integrity.index_of(cell)
	if available:
		if graph.has_point(point_id):
			graph.set_point_position(point_id, surface_position(cell))
		else:
			graph.add_point(point_id, surface_position(cell))
	elif graph.has_point(point_id):
		graph.remove_point(point_id)


func _disconnect_point(graph: AStar3D, point_id: int) -> void:
	if graph.has_point(point_id):
		for neighbor_id in graph.get_point_connections(point_id):
			graph.disconnect_points(point_id, neighbor_id, true)


func is_walkable(cell: Vector3i) -> bool:
	if _ordinary_pending:
		return false # Konserwatywna blokada aż metadane i wszystkie krawędzie są spójne.
	return _is_walkable_snapshot(cell)


func _is_walkable_snapshot(cell: Vector3i) -> bool:
	return _is_walkable_support(cell) and not is_stockpile_blocked(cell)


func _is_walkable_support(cell: Vector3i) -> bool:
	if not _solid(cell):
		return false
	if Catalog.navigation_obstacle(_voxels[Integrity.index_of(cell)] as Catalog.BlockType):
		return false # Scene metadata reserves workstation surfaces for work.
	if _open_gate_bottom(cell): return false # A reserved doorway void is not a floor.
	for overhead in _clearance_cells(cell, surface_position(cell).y):
		if _headroom_blocked(overhead, cell, surface_position(cell).y) or _tree_occupancy.has(overhead):
			return false
	return true

func _open_gate_bottom(cell: Vector3i) -> bool:
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.BlockType.GATE_OPEN \
		and _solid(cell + Vector3i.UP) and _voxels[Integrity.index_of(cell + Vector3i.UP)] == Catalog.BlockType.GATE_OPEN

func _headroom_blocked(overhead: Vector3i, stand: Vector3i, feet: float) -> bool:
	if not _solid(overhead): return false
	if _voxels[Integrity.index_of(overhead)] != Catalog.BlockType.GATE_OPEN: return true
	var body := AABB(Vector3(stand.x + 0.22, feet + 0.001, stand.z + 0.22), Vector3(0.56, ACTOR_HEIGHT - 0.002, 0.56))
	var world := get_parent()
	for box: AABB in world.get_cell_collision_boxes(overhead):
		if body.intersects(box): return true
	return false

func _gate_connection_allowed(a: Vector3i, b: Vector3i) -> bool:
	for stand: Vector3i in [a, b]:
		var gate := stand + Vector3i.UP
		if not _solid(gate) or _voxels[Integrity.index_of(gate)] != Catalog.BlockType.GATE_OPEN: continue
		var state: Dictionary = get_parent().get_block_state(gate)
		var direction := b - a
		if (int(state.rotation) % 2 == 0 and direction.x != 0) or (int(state.rotation) % 2 == 1 and direction.z != 0): return false
	return true


func surface_position(cell: Vector3i) -> Vector3:
	# Początek CharacterBody3D to stopy, a nie środek kapsułki.
	if is_stair(cell):
		return _stair_transform(cell) * STAIR_HIGH_TREAD
	if _solid(cell):
		return Vector3(cell) + Vector3(0.5, Catalog.walk_surface_height(_voxels[Integrity.index_of(cell)] as Catalog.BlockType), 0.5)
	return Vector3(cell) + Vector3(0.5, 1.0, 0.5)


func is_stair(cell: Vector3i) -> bool:
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.BlockType.STAIRS


func transition_waypoints(a: Vector3i, b: Vector3i, ignore_occupied_start: bool = false) -> Array[Vector3]:
	# Local world positions, excluding the starting anchor and including the end.
	# Each riser is climbed vertically before advancing across its solid face.
	var result: Array[Vector3] = []
	if not can_step(a, b, ignore_occupied_start):
		return result
	if is_gap_jump(a, b):
		var from_pos := surface_position(a)
		var to_pos := surface_position(b)
		var mid_pos := (from_pos + to_pos) * 0.5
		mid_pos.y = maxf(from_pos.y, to_pos.y) + 0.25
		result.append(mid_pos)
		result.append(to_pos)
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
	if _ordinary_pending:
		return false
	return _can_step_snapshot(a, b, ignore_occupied_start)


func is_gap_jump(a: Vector3i, b: Vector3i) -> bool:
	if not allow_gap_jumps:
		return false
	var diff := b - a
	var is_cardinal_2 := (absi(diff.x) == 2 and diff.z == 0) or (absi(diff.z) == 2 and diff.x == 0)
	return is_cardinal_2 and absi(diff.y) <= 1


func _can_jump_gap_snapshot(a: Vector3i, b: Vector3i) -> bool:
	if is_stair(a) or is_stair(b):
		return false
	if not _gate_connection_allowed(a, b):
		return false
	var a_height := surface_position(a).y
	var b_height := surface_position(b).y
	if absf(a_height - b_height) > 1.05:
		return false
	var gap_x := (a.x + b.x) / 2
	var gap_z := (a.z + b.z) / 2
	var min_y := mini(a.y, b.y)
	var max_y := maxi(a.y, b.y)
	for y in range(min_y, max_y + 1):
		var gap_cell := Vector3i(gap_x, y, gap_z)
		if _solid(gap_cell) or _tree_occupancy.has(gap_cell) or is_stockpile_blocked(gap_cell):
			return false
	for overhead_y in range(max_y + 1, max_y + 3):
		var overhead := Vector3i(gap_x, overhead_y, gap_z)
		if _solid(overhead) or _tree_occupancy.has(overhead) or is_stockpile_blocked(overhead):
			return false
		if _open_gate_bottom(overhead):
			return false
	if a.y < b.y:
		var head_a := a + Vector3i.UP * 3
		if _solid(head_a) or _tree_occupancy.has(head_a) or is_stockpile_blocked(head_a):
			return false
	elif b.y < a.y:
		var head_b := b + Vector3i.UP * 3
		if _solid(head_b) or _tree_occupancy.has(head_b) or is_stockpile_blocked(head_b):
			return false
	return true


func _can_step_snapshot(a: Vector3i, b: Vector3i, ignore_occupied_start: bool = false) -> bool:
	var valid_start := _is_walkable_support(a) if ignore_occupied_start else _is_walkable_snapshot(a)
	if not valid_start or not _is_walkable_snapshot(b):
		return false
	if is_gap_jump(a, b):
		return _can_jump_gap_snapshot(a, b)
	var difference := b - a
	if absi(difference.x) + absi(difference.z) != 1 or absi(difference.y) > 1:
		return false
	if not _stair_connection_allowed(a, b):
		return false
	if not _gate_connection_allowed(a, b): return false
	var a_height := surface_position(a).y
	var b_height := surface_position(b).y
	if not is_equal_approx(a_height, b_height):
		# Real surface heights matter: a 15 cm plate is not a full-cube step.
		var lower := a if a_height < b_height else b
		for overhead in _clearance_cells(lower, maxf(a_height, b_height)):
			if _headroom_blocked(overhead, lower, maxf(a_height, b_height)) or _tree_occupancy.has(overhead):
				return false
	return true


func _clearance_cells(cell: Vector3i, feet_height: float) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var top_y := ceili(feet_height + ACTOR_HEIGHT) - 1
	for y in range(cell.y + 1, top_y + 1):
		result.append(Vector3i(cell.x, y, cell.z))
	return result


func find_path_avoiding_cells(from_cell: Vector3i, to_cell: Vector3i, blocked: Array[Vector3i],
		blocked_first: Vector3i = Vector3i(-1, -1, -1)) -> Array[Vector3i]:
	var route: Array[Vector3i] = []
	for point_id: int in _path_ids_avoiding_cells(from_cell, to_cell, blocked, blocked_first):
		route.append(_cell_from_id(point_id))
	return route


func has_contact_path(from_cell: Vector3i, contact: Vector3i, blocked: Array[Vector3i]) -> bool:
	if is_stockpile_blocked(from_cell):
		return not find_path_from_occupied_start(from_cell, contact, blocked).is_empty()
	# A complete small component can prove disconnection before A*. Larger
	# searches use the usual direction without decoding a path into cells.
	return not _path_ids_avoiding_cells(from_cell, contact, blocked, Vector3i(-1, -1, -1), true).is_empty()


func _path_ids_avoiding_cells(from_cell: Vector3i, to_cell: Vector3i, blocked: Array[Vector3i],
		blocked_first: Vector3i, check_small_components: bool = false) -> PackedInt64Array:
	var route := PackedInt64Array()
	if _ordinary_pending or not Integrity.contains(from_cell) or not Integrity.contains(to_cell): return route
	var start := Integrity.index_of(from_cell)
	var goal := Integrity.index_of(to_cell)
	if not astar.has_point(start) or not astar.has_point(goal): return route
	if check_small_components and _contact_components_differ(start, goal): return route
	var disabled: Dictionary = {}
	for cell: Vector3i in blocked:
		if cell == from_cell or not Integrity.contains(cell): continue
		var id := Integrity.index_of(cell)
		if not astar.has_point(id) or disabled.has(id): continue
		disabled[id] = astar.is_point_disabled(id)
		astar.set_point_disabled(id, true)
	var first := Integrity.index_of(blocked_first) if Integrity.contains(blocked_first) else -1
	var cut := first >= 0 and astar.has_point(first) and astar.are_points_connected(start, first, false)
	if cut: astar.disconnect_points(start, first, false)
	# Main-thread query with no yield or user callbacks. Restore before returning.
	ordinary_path_search_count += 1
	route = astar.get_id_path(start, goal, false)
	if cut: astar.connect_points(start, first, false)
	for id: int in disabled: astar.set_point_disabled(id, disabled[id])
	return route


# Cache only proofs about the ordinary terrain graph, before temporary
# hostile-cell exclusions. Those exclusions may still disconnect a route
# inside a component, so equal or unknown components always fall back to A*.
func _contact_components_differ(start: int, goal: int) -> bool:
	if _contact_component_revision != graph_revision:
		_contact_component_cache.clear()
		_contact_component_revision = graph_revision
	if _contact_component_cache.size() >= 4096:
		_contact_component_cache.clear()
	return _contact_component(start) != _contact_component(goal)


func _contact_component(start: int) -> int:
	const LARGE_COMPONENT := -1
	const MAX_VISITED := 16
	if _contact_component_cache.has(start):
		return _contact_component_cache[start]
	var seen := {start: true}
	var pending: Array[int] = [start]
	var index := 0
	while index < pending.size():
		var point := pending[index]
		index += 1
		for neighbor: int in astar.get_point_connections(point):
			if seen.has(neighbor):
				continue
			if pending.size() >= MAX_VISITED or _contact_component_cache.get(neighbor) == LARGE_COMPONENT:
				for visited: int in pending:
					_contact_component_cache[visited] = LARGE_COMPONENT
				return LARGE_COMPONENT
			seen[neighbor] = true
			pending.append(neighbor)
	var component: int = pending.min()
	for visited: int in pending:
		_contact_component_cache[visited] = component
	return component


func find_path(from_cell: Vector3i, to_cell: Vector3i) -> Array[Vector3i]:
	var path: Array[Vector3i] = []
	for point_id: int in _ordinary_path_ids(from_cell, to_cell):
		path.append(_cell_from_id(point_id))
	return path


func route_size(from_cell: Vector3i, to_cell: Vector3i) -> int:
	# Dokładnie find_path(from_cell, to_cell).size(), czyli 0 bez drogi. Graf bez
	# zmian daje zawsze tę samą trasę, a wybór palety pyta o nią wiele razy.
	if _ordinary_pending or not Integrity.contains(from_cell) or not Integrity.contains(to_cell):
		return 0
	if _route_sizes_revision != graph_revision or _route_sizes.size() >= ROUTE_SIZE_LIMIT:
		_route_sizes.clear()
		_route_sizes_revision = graph_revision
	var pair := Vector2i(Integrity.index_of(from_cell), Integrity.index_of(to_cell))
	var known: Variant = _route_sizes.get(pair)
	if known == null:
		known = _ordinary_path_ids(from_cell, to_cell).size()
		_route_sizes[pair] = known
	return known


func find_path_point_count_from_occupied_start(from_cell: Vector3i, to_cell: Vector3i) -> int:
	# Formation preflight needs only the exact chosen route length, not its cells.
	# Occupied starts keep the existing cost-based escape selection unchanged.
	if is_stockpile_blocked(from_cell):
		return find_path_from_occupied_start(from_cell, to_cell).size()
	return _ordinary_path_ids(from_cell, to_cell).size()


func _ordinary_path_ids(from_cell: Vector3i, to_cell: Vector3i) -> PackedInt64Array:
	var path := PackedInt64Array()
	if _ordinary_pending:
		return path # Partial graphs never publish or cache a route result.
	if not Integrity.contains(from_cell) or not Integrity.contains(to_cell):
		return path
	var start_id := Integrity.index_of(from_cell)
	var end_id := Integrity.index_of(to_cell)
	if not astar.has_point(start_id) or not astar.has_point(end_id):
		return path
	if _unreachable_revision != graph_revision:
		_unreachable_paths.clear()
		_unreachable_revision = graph_revision
	var pair := Vector2i(start_id,end_id)
	if _unreachable_paths.has(pair):
		unreachable_path_hit_count += 1
		return path
	ordinary_path_search_count += 1
	var route := astar.get_id_path(start_id,end_id,false)
	if route.is_empty():
		# Bound memory under many actors/goals. FIFO eviction only recomputes a
		# later miss; graph revisions invalidate all misses before reuse.
		if _unreachable_paths.size() >= UNREACHABLE_PATH_LIMIT:
			_unreachable_paths.erase(_unreachable_paths.keys()[0])
		_unreachable_paths[pair] = true
	return route


func find_path_from_occupied_start(from_cell: Vector3i, to_cell: Vector3i, avoid_cells: Array[Vector3i] = []) -> Array[Vector3i]:
	if _ordinary_pending:
		return []
	# Escape only; never add the occupied node back or allow routes through it.
	if not is_stockpile_blocked(from_cell):
		return find_path(from_cell, to_cell) if avoid_cells.is_empty() else find_path_avoiding_cells(from_cell, to_cell, avoid_cells)
	var best: Array[Vector3i] = []
	if not _is_walkable_support(from_cell) or not is_walkable(to_cell):
		return best
	var best_cost := INF
	for direction: Vector3i in CARDINAL:
		for step_y in range(-1, 2):
			var neighbor := from_cell + direction + Vector3i.UP * step_y
			if neighbor in avoid_cells or not can_step(from_cell, neighbor, true):
				continue
			var route := find_path(neighbor, to_cell) if avoid_cells.is_empty() else find_path_avoiding_cells(neighbor, to_cell, avoid_cells)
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
	if _ordinary_pending or path.is_empty() or from_index < 0 or from_index >= path.size():
		return false
	for i in range(from_index, path.size()):
		var cell := path[i]
		if not is_walkable(cell) or not astar.has_point(Integrity.index_of(cell)):
			return false
		if i > from_index:
			var previous := path[i - 1]
			if not can_step(previous, cell) \
					or not astar.are_points_connected(Integrity.index_of(previous), Integrity.index_of(cell)):
				return false
	return true


func find_siege_path(from_cell: Vector3i, target_cell: Vector3i) -> Array[Vector3i]:
	var path: Array[Vector3i] = []
	if _ordinary_pending:
		return path
	if not _siege_support_available(from_cell) or not _siege_support_available(target_cell):
		return path
	if not _ensure_siege_graph():
		return path # Pierwsza duża budowa cache też jest rozłożona na klatki.
	if not siege_astar.has_point(Integrity.index_of(from_cell)) \
			or not siege_astar.has_point(Integrity.index_of(target_cell)):
		return path
	for point_id in siege_astar.get_id_path(
			Integrity.index_of(from_cell), Integrity.index_of(target_cell), false):
		path.append(_cell_from_id(point_id))
	return path


func find_enemy_path(from_cell: Vector3i, target_cell: Vector3i) -> Array[Vector3i]:
	# Zwykła droga może być już optymalną drogą oblężenia. Każda trasa
	# wymagająca kopania kosztuje przynajmniej odległość w linii prostej + 20.
	# Jeżeli nasza legalna droga mieści się w tej granicy, pełny graf wnętrza
	# góry nie może dać tańszego wyniku. Długi objazd nadal uruchamia weighted A*.
	var ordinary := find_path(from_cell, target_cell)
	if not ordinary.is_empty():
		var walking_cost := 0.0
		for index in range(1, ordinary.size()):
			walking_cost += surface_position(ordinary[index - 1]).distance_to(surface_position(ordinary[index]))
		var digging_lower_bound := surface_position(from_cell).distance_to(surface_position(target_cell)) + SIEGE_DIG_COST
		if walking_cost <= digging_lower_bound + 0.00001:
			return ordinary
	return find_siege_path(from_cell, target_cell)


func can_siege_step(a: Vector3i, b: Vector3i) -> bool:
	if _ordinary_pending:
		return false
	# Wróg może zaplanować rozbicie przeszkody, ale nie wybuduje mostu nad dziurą.
	# Sama podpora pod stopami NIGDY nie jest blokiem do rozbicia.
	if not _siege_support_available(a) or not _siege_support_available(b):
		return false
	if is_gap_jump(a, b):
		return _can_jump_gap_snapshot(a, b)
	var difference := b - a
	if absi(difference.x) + absi(difference.z) != 1 or absi(difference.y) > 1 \
			or not _stair_connection_allowed(a, b):
		return false
	if not _gate_connection_allowed(a, b): return false
	var a_height := surface_position(a).y
	var b_height := surface_position(b).y
	var lower := a if a_height < b_height else b
	for overhead in _clearance_cells(lower, maxf(a_height, b_height)):
		if _solid(overhead) and _voxels[Integrity.index_of(overhead)] == Catalog.BlockType.GATE_OPEN and _headroom_blocked(overhead, lower, maxf(a_height, b_height)): return false
		if is_stockpile_blocked(overhead) or _tree_occupancy.has(overhead):
			return false
	return true


func _siege_support_available(cell: Vector3i) -> bool:
	if _open_gate_bottom(cell): return false
	if not _solid(cell) or is_stockpile_blocked(cell):
		return false
	if Catalog.navigation_obstacle(_voxels[Integrity.index_of(cell)] as Catalog.BlockType):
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
	var tolerance := 0.00001 + maxf(_flat_step_tolerance(a),_flat_step_tolerance(b))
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
	return _solid(cell) and _voxels[Integrity.index_of(cell)] == Catalog.BlockType.STOCKPILE


func _stair_low_direction(cell: Vector3i) -> Vector3i:
	return Vector3i(_stair_transform(cell).basis * Vector3.BACK)


func _stair_transform(cell: Vector3i) -> Transform3D:
	return Catalog.placement_transform(Catalog.BlockType.STAIRS, int(_stair_rotations.get(cell, 0)), cell)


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
		if _solid(cell) and _voxels[Integrity.index_of(cell)] != Catalog.BlockType.GATE_OPEN and not result.has(cell):
			result.append(cell)
	return result


func _siege_edge_cost(from_id: int, to_id: int) -> float:
	var a := _cell_from_id(from_id)
	var b := _cell_from_id(to_id)
	var movement_cost := siege_astar.get_point_position(from_id).distance_to(siege_astar.get_point_position(to_id))
	if is_gap_jump(a, b):
		return movement_cost
	var blockers := 0
	if _is_cube_type(_voxels[from_id]) \
			and _is_cube_type(_voxels[to_id]):
		# Callback A* otrzymuje istniejącą krawędź. Jej podpory, maski i limit
		# kroku zostały sprawdzone przy budowie grafu. Dwie odrębne kolumny
		# mają po dwa pola głowy, a schodek jedno dodatkowe pole niższej kolumny.
		# Liczymy te bajty bez ponownego tworzenia tablicy siege_blockers().
		blockers = _cube_headroom_block_count(a, from_id) + _cube_headroom_block_count(b, to_id)
		if a.y != b.y:
			var lower := a if a.y < b.y else b
			if lower.y + 3 < Integrity.SIZE_Y:
				var lower_id := from_id if a.y < b.y else to_id
				blockers += int(_voxels[lower_id + 3 * Integrity.SIZE_X * Integrity.SIZE_Z] != Catalog.BlockType.AIR)
	else:
		blockers = siege_blockers(a, b).size()
	return movement_cost + SIEGE_DIG_COST * blockers


func _cube_headroom_block_count(cell: Vector3i, point_id: int) -> int:
	var layer := Integrity.SIZE_X * Integrity.SIZE_Z
	var count := 0
	if cell.y + 1 < Integrity.SIZE_Y:
		count += int(_voxels[point_id + layer] not in [Catalog.BlockType.AIR, Catalog.BlockType.GATE_OPEN])
	if cell.y + 2 < Integrity.SIZE_Y:
		count += int(_voxels[point_id + 2 * layer] not in [Catalog.BlockType.AIR, Catalog.BlockType.GATE_OPEN])
	return count


func _ensure_siege_graph(force_immediate: bool = false) -> bool:
	if _ordinary_pending:
		return false
	if _siege_job_active:
		if force_immediate:
			while _siege_job_active:
				_process_updates(2147483647, 0)
		return not _siege_job_active
	if _siege_revision == graph_revision and not _siege_needs_rebuild \
			and _siege_dirty.is_empty():
		return true
	var candidate_count := _solid_point_ids.size() if _siege_needs_rebuild else _siege_dirty.size()
	if is_inside_tree() and not force_immediate and candidate_count > synchronous_update_limit:
		_begin_siege_update(_siege_needs_rebuild)
		return false
	if _siege_needs_rebuild:
		siege_astar.clear()
		siege_astar.edge_cost = _siege_edge_cost
		# ID podpór były zebrane przy ładowaniu i są podtrzymywane lokalnie.
		# Zapytanie AI nie skanuje ponownie miliona bajtów świata.
		for point_id: int in _solid_point_ids:
			var block_type: Catalog.BlockType = _voxels[point_id] as Catalog.BlockType
			if block_type == Catalog.BlockType.AIR or Catalog.navigation_obstacle(block_type):
				continue
			var cell := _cell_from_id(point_id)
			if not _is_cube_type(block_type):
				if _siege_support_available(cell):
					siege_astar.add_point(point_id, surface_position(cell))
			elif _cube_siege_clearance_available(cell):
				siege_astar.add_point(point_id, Vector3(cell) + Vector3(0.5, 1.0, 0.5))
		for point_id in siege_astar.get_point_ids():
			# Każda krawędź jest dwukierunkowa. Pełna budowa odwiedza ją
			# tylko od strony +X/+Z; aktualizacja lokalna nadal używa 4 stron.
			_connect_siege_neighbors(_cell_from_id(point_id), true)
		last_siege_update_cell_count = Integrity.VOLUME
		_siege_needs_rebuild = false
		siege_full_rebuild_count += 1
	else:
		_refresh_siege_points()
	_siege_dirty.clear()
	_siege_revision = graph_revision
	siege_rebuild_count += 1
	return true


func _begin_siege_update(full_build: bool) -> void:
	_siege_job_active = true
	_siege_job_full = full_build
	_siege_job_phase = 0
	_siege_job_cursor = 0
	_siege_job_ids.clear()
	if full_build:
		siege_astar.clear()
		siege_astar.edge_cost = _siege_edge_cost
		_siege_job_ids.assign(_solid_point_ids.keys())
		last_siege_update_cell_count = Integrity.VOLUME
	else:
		for cell: Vector3i in _siege_dirty:
			_siege_job_ids.append(Integrity.index_of(cell))
		last_siege_update_cell_count = _siege_job_ids.size()
	_siege_dirty.clear()


func _advance_siege_update() -> void:
	if _siege_job_cursor >= _siege_job_ids.size():
		_siege_job_cursor = 0
		_siege_job_phase += 1
		var phase_count := 2 if _siege_job_full else 3
		if _siege_job_phase >= phase_count:
			if _siege_job_full:
				_siege_needs_rebuild = false
				siege_full_rebuild_count += 1
			_siege_job_ids.clear()
			if not _siege_dirty.is_empty():
				# Zmiana świata podczas pierwszej budowy: dokończ lokalne zmiany
				# zanim opublikujesz cache. Żaden wróg nie zobaczy starej ściany.
				_begin_siege_update(false)
			else:
				_siege_job_active = false
				_siege_revision = graph_revision
				siege_rebuild_count += 1
				updates_completed.emit()
			return
	var point_id := _siege_job_ids[_siege_job_cursor]
	var cell := _cell_from_id(point_id)
	match _siege_job_phase:
		0:
			_refresh_point(siege_astar, cell, _siege_support_available(cell))
		1:
			if _siege_job_full:
				if siege_astar.has_point(point_id):
					_connect_siege_neighbors(cell, true)
			else:
				_disconnect_point(siege_astar, point_id)
		2:
			if siege_astar.has_point(point_id):
				_connect_siege_neighbors(cell)
	_siege_job_cursor += 1


func _refresh_siege_points() -> void:
	last_siege_update_cell_count = _siege_dirty.size()
	# Te same trzy fazy co zwykły A*: punkty, usunięcie krawędzi, połączenia.
	for cell: Vector3i in _siege_dirty:
		var point_id := Integrity.index_of(cell)
		if _siege_support_available(cell):
			if siege_astar.has_point(point_id):
				siege_astar.set_point_position(point_id, surface_position(cell))
			else:
				siege_astar.add_point(point_id, surface_position(cell))
		elif siege_astar.has_point(point_id):
			siege_astar.remove_point(point_id)
	for cell: Vector3i in _siege_dirty:
		var point_id := Integrity.index_of(cell)
		if siege_astar.has_point(point_id):
			for neighbor_id in siege_astar.get_point_connections(point_id):
				siege_astar.disconnect_points(point_id, neighbor_id, true)
	for cell: Vector3i in _siege_dirty:
		if siege_astar.has_point(Integrity.index_of(cell)):
			_connect_siege_neighbors(cell)


func _connect_siege_neighbors(cell: Vector3i, unique_edges: bool = false) -> void:
	var point_id := Integrity.index_of(cell)
	var a_height := siege_astar.get_point_position(point_id).y
	var a_is_cube := _is_cube_type(_voxels[point_id])
	for direction: Vector3i in FORWARD_EDGES if unique_edges else CARDINAL:
		for step_y in range(-1, 2):
			var neighbor := cell + direction + Vector3i.UP * step_y
			if not Integrity.contains(neighbor):
				continue
			var neighbor_id := Integrity.index_of(neighbor)
			if not siege_astar.has_point(neighbor_id) \
					or (not unique_edges and siege_astar.are_points_connected(point_id, neighbor_id)):
				continue
			if a_is_cube and _is_cube_type(_voxels[neighbor_id]):
				# Równe kostki już mają legalne podpory i prześwit stojącego
				# agenta. Schodek potrzebuje jeszcze jednego pola ponad niższą
				# kolumną; solidny sufit wolno zaplanować do rozbicia.
				var extra_head := (cell if step_y > 0 else neighbor) + Vector3i.UP * 3
				if step_y == 0 or (not _tree_occupancy.has(extra_head) \
						and not is_stockpile_blocked(extra_head)):
					siege_astar.connect_points(point_id, neighbor_id, true)
				continue
			# Istnienie punktów potwierdza podparcie i prześwit; nie sprawdzamy
			# ponownie całych kolumn dla każdej z 12 krawędzi wnętrza góry.
			var b_height := siege_astar.get_point_position(neighbor_id).y
			if absf(a_height - b_height) > MAX_STEP_HEIGHT + 0.00001:
				continue
			if (is_stair(cell) or is_stair(neighbor)) \
					and not _stair_connection_allowed(cell, neighbor):
				continue
			var sweep_clear := true
			if not is_equal_approx(a_height, b_height):
				var lower := cell if a_height < b_height else neighbor
				for overhead in _clearance_cells(lower, maxf(a_height, b_height)):
					if is_stockpile_blocked(overhead) or _tree_occupancy.has(overhead):
						sweep_clear = false
						break
			if sweep_clear:
				siege_astar.connect_points(point_id, neighbor_id, true)



func _cube_clearance_free(cell: Vector3i, point_id: int) -> bool:
	if _voxels[point_id] == Catalog.BlockType.GATE_OPEN or cell.y + 1 < Integrity.SIZE_Y and _voxels[point_id + Integrity.SIZE_X * Integrity.SIZE_Z] == Catalog.BlockType.GATE_OPEN:
		return _is_walkable_snapshot(cell)
	var layer := Integrity.SIZE_X * Integrity.SIZE_Z
	if cell.y + 1 < Integrity.SIZE_Y and _voxels[point_id + layer] != Catalog.BlockType.AIR:
		return false
	if cell.y + 2 < Integrity.SIZE_Y and _voxels[point_id + 2 * layer] != Catalog.BlockType.AIR:
		return false
	return not _tree_occupancy.has(cell + Vector3i.UP) \
		and not _tree_occupancy.has(cell + Vector3i.UP * 2)


func _cube_siege_clearance_available(cell: Vector3i) -> bool:
	if _open_gate_bottom(cell): return false
	var body := cell + Vector3i.UP
	var head := cell + Vector3i.UP * 2
	return not _tree_occupancy.has(body) and not _tree_occupancy.has(head) \
		and not is_stockpile_blocked(body) and not is_stockpile_blocked(head)


func _connect_neighbors(cell: Vector3i, unique_edges: bool = false) -> void:
	var point_id := Integrity.index_of(cell)
	var a_is_cube := _is_cube_type(_voxels[point_id])
	for direction: Vector3i in FORWARD_EDGES if unique_edges else CARDINAL:
		for step_y in range(-1, 2):
			var neighbor := cell + direction + Vector3i.UP * step_y
			if not Integrity.contains(neighbor):
				continue
			var neighbor_id := Integrity.index_of(neighbor)
			if not astar.has_point(neighbor_id) \
					or (not unique_edges and astar.are_points_connected(point_id, neighbor_id)):
				continue
			if a_is_cube and _is_cube_type(_voxels[neighbor_id]):
				var extra_head := (cell if step_y > 0 else neighbor) + Vector3i.UP * 3
				if step_y == 0 or (not _solid(extra_head) and not _tree_occupancy.has(extra_head)):
					astar.connect_points(point_id, neighbor_id, true)
			elif _can_step_snapshot(cell, neighbor):
				astar.connect_points(point_id, neighbor_id, true)
		if allow_gap_jumps:
			for step_y in range(-1, 2):
				var jump_neighbor := cell + direction * 2 + Vector3i.UP * step_y
				if not Integrity.contains(jump_neighbor):
					continue
				var neighbor_id := Integrity.index_of(jump_neighbor)
				if not astar.has_point(neighbor_id) \
						or (not unique_edges and astar.are_points_connected(point_id, neighbor_id)):
					continue
				if _can_jump_gap_snapshot(cell, jump_neighbor):
					astar.connect_points(point_id, neighbor_id, true)


func _solid(cell: Vector3i) -> bool:
	# Poza chunkem jest powietrze; samo podparcie nadal musi należeć do chunka.
	return _voxels.size() == Integrity.VOLUME and Integrity.contains(cell) \
		and _voxels[Integrity.index_of(cell)] != Catalog.BlockType.AIR


func _cell_from_id(point_id: int) -> Vector3i:
	return Integrity.cell_of(point_id)

func _is_cube_type(block_type: int) -> bool:
	return block_type != Catalog.BlockType.STAIRS and is_equal_approx(Catalog.walk_surface_height(block_type as Catalog.BlockType),1.0)

func _flat_step_tolerance(cell: Vector3i) -> float:
	if not _solid(cell) or is_stair(cell): return 0.0
	var height := Catalog.walk_surface_height(_voxels[Integrity.index_of(cell)] as Catalog.BlockType)
	return height if height < 1.0 else 0.0
