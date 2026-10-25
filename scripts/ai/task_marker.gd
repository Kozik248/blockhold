class_name TaskMarker3D
extends Area3D
var faction_id: int = Faction.Id.PLAYER
## Trwała flaga kopalni. anchor jest najwyższą komórką przy minimum X/Z.
## Model flagi jest niezależny od kotwicy danych: stoi na środku górnej powierzchni.
## Roszczenie nie oznacza wykopania: dolna warstwa czeka na faktyczne usunięcie górnej.

signal zone_changed(marker: TaskMarker3D, revision: int)
signal allocation_changed(marker: TaskMarker3D)
signal marker_removed(marker: TaskMarker3D)
signal completed(marker: TaskMarker3D)
signal activity_changed(marker: TaskMarker3D)
signal worker_limit_changed(marker: TaskMarker3D)
signal filter_changed(marker: TaskMarker3D)
signal staffing_changed(marker: TaskMarker3D)

enum TaskType { QUARRY, FORESTRY, CLEANUP, TUNNEL }
const TUNNEL_SCAN_BUDGET := 256
const INVALID_CELL := Vector3i(-1, -1, -1)
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")

@export var task_type: TaskType = TaskType.QUARRY
@export var preserve_stairs := true # Mine 1×1 ma false; QUARRY chroni naturalną rampę.
var anchor := Vector3i.ZERO
var volume := Vector3i(3, 3, 3)
var volume_bounds := AABB()
var assigned_workers: Array[Node3D] = []
var revision: int = 1
var work_enabled := true
var worker_limit := 0 # 0 = bez limitu; dotychczasowa ekipa pozostaje po obniżeniu.
var auto_workers := 0 # Jawny cel ekipy; 0 zachowuje wyłącznie ręczny przydział.
var staffing_priority := 0
const FILTER_ALL := 15
var material_filter := FILTER_ALL # Ziemia, kamień, ruda, pozostałe bloki.
var _world: Node3D
var _manager: TaskManager
var _claims: Dictionary = {} # Worker InstanceID -> unikatowa kotwica prefabrykatowej cegły.
var _busy_workers: Dictionary = {} # Dostawa gruzu może czekać na gotowy collider/pulę.
var _removed := false
var _pruning_workers := false # Callback sygnału może ponownie pytać o przydział.
var _relocation_in_progress := false # Pusty teren pod gestem nie kończy zadania.
var _check_time := 0.0
var _tunnel_scan: Dictionary = {} # Wznawialny, przejściowy iterator frontu per pracownik.


func configure(world: Node3D, manager: TaskManager, cell: Vector3i, size: Vector3i, stairs: bool = true, kind: TaskType = TaskType.QUARRY) -> void:
	_world = world
	if _world.has_method("get_entity_id"):
		_world.get_entity_id(self)
	_manager = manager
	task_type = kind
	if kind == TaskType.CLEANUP: material_filter = Catalog.Economy.all_group_mask()
	preserve_stairs = stairs and kind == TaskType.QUARRY
	anchor = normalize_anchor(cell, preserve_stairs)
	if kind == TaskType.TUNNEL: anchor.y = maxi(2, anchor.y)
	volume = _clip_volume(size)
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	monitorable = false
	input_ray_pickable = true
	_update_visual()
	_manager.register_marker(self)


func serialize() -> Dictionary:
	_prune_workers()
	var manual_workers: Array[int] = []
	for worker: Node3D in assigned_workers:
		if worker is WorkerAI and not worker._auto_marker_assignment:
			manual_workers.append(_world.get_entity_id(worker))
	return {"task_type": int(task_type), "anchor": anchor, "volume": volume,
		"preserve_stairs": preserve_stairs, "work_enabled": work_enabled, "worker_limit": worker_limit, "material_filter": material_filter,
		"auto_workers": auto_workers, "staffing_priority": staffing_priority, "manual_workers": manual_workers}

func set_staffing(count: int, priority: int) -> bool:
	if _removed or count < 0 or count > 4096 or priority < -10 or priority > 10: return false
	if auto_workers == count and staffing_priority == priority: return true
	auto_workers = count
	staffing_priority = priority
	staffing_changed.emit(self)
	return true

func set_material_filter(mask: int) -> bool:
	if _removed or task_type == TaskType.FORESTRY or mask < 0 or mask > (Catalog.Economy.all_group_mask() if task_type == TaskType.CLEANUP else FILTER_ALL): return false
	if material_filter == mask: return true
	material_filter = mask
	filter_changed.emit(self)
	return true

func accepts_material(material: int) -> bool:
	if material == Catalog.BlockType.AIR: return false
	if task_type == TaskType.FORESTRY:
		return material == Catalog.BlockType.WOOD_LOG or Catalog.Economy.key_for_material(material) == "plant_fiber"
	if task_type == TaskType.CLEANUP:
		var canonical := Catalog.resource_material(material as Catalog.BlockType)
		var index: int = Catalog.Economy.stack_group_for_material(int(canonical))
		return Catalog.is_resource_material(canonical) and (material_filter & (1 << index)) != 0
	var bit := 8
	match material:
		Catalog.BlockType.DIRT: bit = 1
		Catalog.BlockType.STONE: bit = 2
		Catalog.BlockType.ORE: bit = 4
	return (material_filter & bit) != 0

func set_worker_limit(limit: int) -> bool:
	if _removed or limit < 0 or limit > 4096: return false
	if worker_limit == limit: return true
	worker_limit = limit
	worker_limit_changed.emit(self)
	return true

func can_accept_workers(workers: Array) -> bool:
	_prune_workers()
	if _removed: return false
	if worker_limit == 0: return true
	var additions: Dictionary = {}
	for worker: Node3D in workers:
		if worker is WorkerAI and (worker.role != WorkerAI.Role.CIVILIAN or worker.state == WorkerAI.State.FALLING): continue
		if is_instance_valid(worker) and worker not in assigned_workers:
			additions[worker.get_instance_id()] = true
	return additions.is_empty() or assigned_workers.size() + additions.size() <= worker_limit

func set_work_enabled(enabled: bool) -> void:
	if _removed or work_enabled == enabled: return
	work_enabled = enabled
	activity_changed.emit(self)


func _ready() -> void:
	_update_visual()


func contains_cell(cell: Vector3i) -> bool:
	return cell.x >= anchor.x and cell.x < anchor.x + volume.x \
		and cell.z >= anchor.z and cell.z < anchor.z + volume.z \
		and cell.y <= anchor.y and cell.y > anchor.y - volume.y


func get_anchor() -> Vector3i:
	return anchor


static func normalize_anchor(cell: Vector3i, stairs: bool = true) -> Vector3i:
	var minimum := 3 if stairs else 1
	return Vector3i(clampi(cell.x, 0, Integrity.SIZE_X - minimum),
		clampi(cell.y, 0, Integrity.SIZE_Y - 1), clampi(cell.z, 0, Integrity.SIZE_Z - minimum))


static func max_stair_depth(size: Vector3i) -> int:
	# Jedna pętla: drugi obieg przecinałby kolumny pod poprzednimi stopniami.
	return 2 * (maxi(3, size.x) + maxi(3, size.z)) - 4


static func normalize_volume(cell: Vector3i, size: Vector3i, stairs: bool = true) -> Vector3i:
	var origin := normalize_anchor(cell, stairs)
	var minimum := 3 if stairs else 1
	var result := Vector3i(clampi(size.x, minimum, Integrity.SIZE_X - origin.x),
		1, clampi(size.z, minimum, Integrity.SIZE_Z - origin.z))
	var depth := mini(origin.y + 1, max_stair_depth(result)) if stairs else origin.y + 1
	result.y = clampi(size.y, 1, depth)
	return result


func _clip_volume(size: Vector3i) -> Vector3i:
	var result := normalize_volume(anchor, size, preserve_stairs)
	if task_type in [TaskType.FORESTRY, TaskType.CLEANUP]: result.y = 1
	elif task_type == TaskType.TUNNEL: result.y = clampi(size.y, 2, anchor.y)
	return result

func normalize_size(size: Vector3i) -> Vector3i:
	return _clip_volume(size)

func task_label() -> String:
	match task_type:
		TaskType.QUARRY: return "Kopalnia"
		TaskType.FORESTRY: return "Ścinanie"
		TaskType.CLEANUP: return "Zbieranie"
		TaskType.TUNNEL: return "Tunel"
	return "Zadanie"

func tunnel_floor() -> int:
	return anchor.y - volume.y

func tunnel_contains_block(target: Vector3i) -> bool:
	for cell: Vector3i in _world.get_block_cells(target):
		if not contains_cell(cell): return false
	return true

func tunnel_stands(target: Vector3i) -> Array[Vector3i]:
	var stands: Array[Vector3i] = []
	if not is_instance_valid(_world) or not tunnel_contains_block(target): return stands
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	for occupied: Vector3i in _world.get_block_cells(target):
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			var stand := Vector3i(occupied.x + direction.x, tunnel_floor(), occupied.z + direction.z)
			if stand not in stands and nav.is_walkable(stand): stands.append(stand)
	return stands

static func tunnel_ring_cell(origin: Vector2i, ring: int, index: int) -> Vector2i:
	if ring == 0: return origin
	var side := 2 * ring
	if index < side: return origin + Vector2i(-ring + index, -ring)
	if index < 2 * side: return origin + Vector2i(ring, -ring + index - side)
	if index < 3 * side: return origin + Vector2i(ring - index + 2 * side, ring)
	return origin + Vector2i(-ring, ring - index + 3 * side)

func _advance_tunnel_scan(cursor: Dictionary, column_done: bool = false) -> void:
	cursor.height += 1
	if column_done or cursor.height >= volume.y:
		cursor.height = 0
		cursor.index += 1
		if cursor.index >= maxi(1, 8 * int(cursor.ring)):
			cursor.index = 0
			cursor.ring += 1

func _next_tunnel(worker_id: int, excluded_cells: Array[Vector3i]) -> Vector3i:
	var nav := _world.get_node("VoxelPathfinder") as VoxelPathfinder
	if nav._ordinary_pending: return INVALID_CELL
	var cursor: Dictionary = _tunnel_scan.get(worker_id, {})
	if cursor.is_empty() or cursor.graph != nav.graph_revision:
		var origin := Vector2i(anchor.x, anchor.z)
		for worker: Node3D in assigned_workers:
			if is_instance_valid(worker) and worker.get_instance_id() == worker_id:
				var point: Vector3 = _world.to_local(worker.global_position)
				origin = Vector2i(clampi(floori(point.x), anchor.x, anchor.x + volume.x - 1), clampi(floori(point.z), anchor.z, anchor.z + volume.z - 1))
		cursor = {"origin": origin, "ring": 0, "index": 0, "height": 0, "graph": nav.graph_revision}
		_tunnel_scan[worker_id] = cursor
	var origin: Vector2i = cursor.origin
	var last_ring := maxi(maxi(origin.x - anchor.x, anchor.x + volume.x - 1 - origin.x), maxi(origin.y - anchor.z, anchor.z + volume.z - 1 - origin.y))
	for _step in range(TUNNEL_SCAN_BUDGET):
		if cursor.ring > last_ring:
			_tunnel_scan.erase(worker_id)
			return INVALID_CELL
		var column := tunnel_ring_cell(origin, cursor.ring, cursor.index)
		if column.x < anchor.x or column.x >= anchor.x + volume.x or column.y < anchor.z or column.y >= anchor.z + volume.z:
			_advance_tunnel_scan(cursor, true)
			continue
		var cell := Vector3i(column.x, tunnel_floor() + 1 + int(cursor.height), column.y)
		_advance_tunnel_scan(cursor)
		if _world.get_voxel_material(cell) == Catalog.BlockType.AIR: continue
		var target: Vector3i = _world.get_block_state(cell).anchor
		if target in excluded_cells or target in _claims.values() or _manager.is_mine_cell_claimed(target) \
			or not accepts_material(_world.get_voxel_material(target)) or is_mine_target_protected(target) or tunnel_stands(target).is_empty(): continue
		_claims[worker_id] = target
		return target
	return INVALID_CELL

func zone_trees() -> Array[TreeEntity]:
	var result: Array[TreeEntity] = []
	if not is_instance_valid(_world): return result
	for tree: TreeEntity in _world.get_trees():
		if tree.is_available() and tree.faction_id in [Faction.Id.NEUTRAL, faction_id] \
			and tree.cell.x >= anchor.x and tree.cell.x < anchor.x + volume.x \
			and tree.cell.z >= anchor.z and tree.cell.z < anchor.z + volume.z:
			result.append(tree)
	return result

func zone_resources() -> Array[DebrisBlock]:
	var result: Array[DebrisBlock] = []
	if not is_instance_valid(_world): return result
	for body: DebrisBlock in _world.get_loose_resources():
		var point: Vector3 = _world.to_local(body.global_position)
		if point.x >= anchor.x and point.x < anchor.x + volume.x \
			and point.z >= anchor.z and point.z < anchor.z + volume.z and accepts_material(body.material_id):
			result.append(body)
	return result

func _next_tree(worker_id: int, excluded_cells: Array[Vector3i]) -> Vector3i:
	var trees := zone_trees()
	for owner: int in _claims.keys():
		if _world.tree_at(_claims[owner]) == null: _claims.erase(owner)
	if _claims.has(worker_id): return _claims[worker_id]
	for tree: TreeEntity in trees:
		if tree.cell in excluded_cells or tree.cell in _claims.values() or _manager.is_tree_claimed(tree): continue
		_claims[worker_id] = tree.cell
		return tree.cell
	return INVALID_CELL


func _perimeter_index(x: int, z: int) -> int:
	# Obwód zgodnie z ruchem wskazówek zegara, bez podwójnych narożników.
	var right := volume.x - 1
	var back := volume.z - 1
	if z == 0:
		return x
	if x == right:
		return right + z
	if z == back:
		return 2 * right + back - x
	if x == 0:
		return 2 * right + 2 * back - z
	return -1


func is_stair_block(cell: Vector3i) -> bool:
	if not preserve_stairs or task_type != TaskType.QUARRY or not contains_cell(cell):
		return false
	# AABB.end.y to wyłączna górna granica. Najwyższy woksel = anchor.y.
	var depth := anchor.y - cell.y
	var step := _perimeter_index(cell.x - anchor.x, cell.z - anchor.z)
	# step == depth chroni stopień. step < depth chroni jego całą podporę.
	return step >= 0 and step <= depth


func is_mine_target_protected(cell: Vector3i) -> bool:
	if not is_instance_valid(_world):
		return false
	if _world.has_method("is_marker_mine_protected"):
		return _world.is_marker_mine_protected(cell)
	for occupied: Vector3i in _world.get_block_cells(cell):
		if is_stair_block(occupied):
			return true
	return false


func relocate(cell: Vector3i, requested_volume: Vector3i = Vector3i.ZERO) -> bool:
	if _removed or not is_instance_valid(_world) or not _world.is_inside_tree():
		return false
	if cell.x < 0 or cell.y < 0 or cell.z < 0 \
			or cell.x >= _world.SIZE_X or cell.y >= _world.SIZE_Y or cell.z >= _world.SIZE_Z:
		return false
	var previous_anchor := anchor
	var desired_volume := requested_volume if requested_volume != Vector3i.ZERO else volume
	anchor = normalize_anchor(cell, preserve_stairs)
	if task_type == TaskType.TUNNEL: anchor.y = maxi(2, anchor.y)
	var clipped := _clip_volume(desired_volume)
	if anchor == previous_anchor and clipped == volume:
		return true
	volume = clipped
	_reset_zone()
	return true


func begin_relocation() -> void:
	if not _removed:
		_relocation_in_progress = true


func end_relocation() -> void:
	_relocation_in_progress = false
	# Zakończenie/anulowanie gestu przywraca zwykły polling. Nie kasujemy
	# flagi w callbacku wejścia, gdy kontroler jeszcze przywraca stary obszar.
	_check_time = 0.5


func set_volume(size: Vector3i) -> bool:
	if _removed:
		return false
	var clipped := _clip_volume(size)
	if clipped == volume:
		return true
	volume = clipped
	_reset_zone()
	return true


func _reset_zone() -> void:
	revision += 1
	_claims.clear()
	_tunnel_scan.clear()
	_update_visual()
	# Manager usuwa stare MINE przed reakcją pracowników. Ładunek w ręku
	# nie jest teleportowany ani porzucany przez zmianę obszaru kopalni.
	zone_changed.emit(self, revision)
	_check_time = 0.0


func _prune_workers() -> void:
	if _pruning_workers:
		return
	_pruning_workers = true
	var changed := false
	for i in range(assigned_workers.size() - 1, -1, -1):
		var worker := assigned_workers[i]
		if not is_instance_valid(worker) or worker.is_queued_for_deletion() \
				or not worker.is_inside_tree() or not worker.is_alive() or int(worker.role) != 0 \
				or (worker is WorkerAI and worker.state == WorkerAI.State.FALLING):
			if is_instance_valid(worker):
				_claims.erase(worker.get_instance_id())
				_busy_workers.erase(worker.get_instance_id())
			assigned_workers.remove_at(i)
			changed = true
	# Tablica jest już poprawna, zanim WorkerAI/HUD dostaną powiadomienie.
	# Strażnik pozostaje aktywny także podczas synchronicznych callbacków.
	if changed:
		_update_worker_count()
		allocation_changed.emit(self)
	_pruning_workers = false


func is_assigned(worker: Node3D) -> bool:
	_prune_workers()
	return not _removed and is_instance_valid(worker) and worker in assigned_workers


func get_assigned_worker_count() -> int:
	# Public HUD read shares the marker's existing stale-reference cleanup.
	# Pruning emits allocation_changed only when the actual membership changes.
	_prune_workers()
	return 0 if _removed else assigned_workers.size()


func assign_worker(worker: Node3D) -> bool:
	if is_assigned(worker):
		return true
	if _removed or not is_instance_valid(worker) or not worker.is_inside_tree() \
			or worker.is_queued_for_deletion() or worker.get("_world") != _world \
			or not worker.is_alive() or int(worker.role) != 0 \
			or (worker is WorkerAI and worker.state == WorkerAI.State.FALLING):
		return false
	if not can_accept_workers([worker]): return false
	assigned_workers.append(worker)
	_update_worker_count()
	allocation_changed.emit(self)
	return true


func release_worker(worker: Node3D) -> void:
	if not is_instance_valid(worker):
		return
	assigned_workers.erase(worker)
	_claims.erase(worker.get_instance_id())
	_tunnel_scan.erase(worker.get_instance_id())
	_busy_workers.erase(worker.get_instance_id())
	_update_worker_count()
	allocation_changed.emit(self)


func hold_worker(worker_id: int) -> void:
	_busy_workers[worker_id] = true


func clear_worker_hold(worker_id: int) -> void:
	_busy_workers.erase(worker_id)


func release_claim(worker_id: int) -> void:
	_claims.erase(worker_id)


func get_next_subtask(worker_id: int = 0, excluded_cells: Array[Vector3i] = []) -> Vector3i:
	if _removed or not work_enabled or not is_instance_valid(_world):
		return INVALID_CELL
	if task_type == TaskType.CLEANUP: return INVALID_CELL # Zbieranie rezerwuje ciała, nie komórki terenu.
	if task_type == TaskType.FORESTRY: return _next_tree(worker_id, excluded_cells)
	# Ściana wielopolowa jest jednym zadaniem: używamy kotwicy, nawet jeżeli
	# tylko inny jej woksel leży w obszarze. Nigdy nie przydzielamy jej dwa razy.
	for owner: int in _claims.keys():
		if _world.get_voxel_material(_claims[owner]) == Catalog.BlockType.AIR \
				or is_mine_target_protected(_claims[owner]):
			_claims.erase(owner)
	if _claims.has(worker_id):
		return _claims[worker_id]
	if task_type == TaskType.TUNNEL: return _next_tunnel(worker_id, excluded_cells)
	var protection: Dictionary = {} # Jedno sprawdzenie całego prefabu na skan.
	for y in range(anchor.y, anchor.y - volume.y, -1):
		var layer_has_blocks := false
		var seen: Dictionary = {}
		for z in range(anchor.z, anchor.z + volume.z):
			for x in range(anchor.x, anchor.x + volume.x):
				var cell := Vector3i(x, y, z)
				if _world.get_voxel_material(cell) == Catalog.BlockType.AIR:
					continue
				var target: Vector3i = _world.get_block_state(cell).anchor
				if seen.has(target):
					continue
				seen[target] = true
				if not protection.has(target):
					protection[target] = is_mine_target_protected(target)
				if protection[target]:
					continue # Zachowane stopnie nie blokują przejścia do niższego Y.
				layer_has_blocks = true
				# Odfiltrowana bryła nadal jest podporą i barierą górnej warstwy.
				# Rozpoczęte roszczenia powyżej kończą pracę z dawnymi ustawieniami.
				if not accepts_material(_world.get_voxel_material(target)):
					continue
				if target in excluded_cells or target in _claims.values() \
						or (is_instance_valid(_manager) and _manager.is_mine_cell_claimed(target)):
					continue
				_claims[worker_id] = target
				return target
		# Brak dostępnego celu w górnej warstwie nie upoważnia do kopania niżej.
		if layer_has_blocks or not _claims.is_empty():
			return INVALID_CELL
	return INVALID_CELL


func has_remaining_blocks() -> bool:
	if not is_instance_valid(_world):
		return false
	if task_type == TaskType.FORESTRY: return not zone_trees().is_empty() or not zone_resources().is_empty()
	if task_type == TaskType.CLEANUP: return not zone_resources().is_empty()
	if task_type == TaskType.TUNNEL:
		for y in range(tunnel_floor() + 1, anchor.y + 1):
			for z in range(anchor.z, anchor.z + volume.z):
				for x in range(anchor.x, anchor.x + volume.x):
					if _world.get_voxel_material(Vector3i(x, y, z)) != Catalog.BlockType.AIR: return true
		return false
	var protection: Dictionary = {}
	for y in range(anchor.y, anchor.y - volume.y, -1):
		for z in range(anchor.z, anchor.z + volume.z):
			for x in range(anchor.x, anchor.x + volume.x):
				var cell := Vector3i(x, y, z)
				if _world.get_voxel_material(cell) == Catalog.BlockType.AIR:
					continue
				var target: Vector3i = _world.get_block_state(cell).anchor
				if not protection.has(target):
					protection[target] = is_mine_target_protected(target)
				if not protection[target]:
					return true
	return false


func filter_blocks_upper_layer() -> bool:
	if task_type != TaskType.QUARRY or not is_instance_valid(_world) or material_filter == FILTER_ALL: return false
	for y in range(anchor.y, anchor.y - volume.y, -1):
		var layer_exists := false
		var filtered := false
		for z in range(anchor.z, anchor.z + volume.z):
			for x in range(anchor.x, anchor.x + volume.x):
				var cell := Vector3i(x, y, z)
				var material: int = _world.get_voxel_material(cell)
				if material == Catalog.BlockType.AIR or is_mine_target_protected(cell): continue
				layer_exists = true
				if not accepts_material(material): filtered = true
		if layer_exists: return filtered
	return false


func check_completion() -> bool:
	if _removed:
		return true
	if _relocation_in_progress:
		return false
	# Trwała strefa pozostaje także po ścięciu wszystkich obecnych drzew.
	if task_type in [TaskType.FORESTRY, TaskType.CLEANUP]: return false
	if is_instance_valid(_world):
		for owner: int in _claims.keys():
			if _world.get_voxel_material(_claims[owner]) == Catalog.BlockType.AIR \
					or is_mine_target_protected(_claims[owner]):
				_claims.erase(owner)
	if not _claims.is_empty() or not _busy_workers.is_empty() or has_remaining_blocks():
		return false
	completed.emit(self)
	remove_marker()
	return true


func remove_marker() -> void:
	if _removed:
		return
	_removed = true
	if is_instance_valid(_manager):
		_manager.unregister_marker(self)
	marker_removed.emit(self)
	assigned_workers.clear()
	_update_worker_count()
	_claims.clear()
	_busy_workers.clear()
	queue_free()


func _process(delta: float) -> void:
	_check_time -= delta
	if _check_time <= 0.0:
		_check_time = 0.5
		_prune_workers()
		check_completion()


func _exit_tree() -> void:
	if not _removed and is_instance_valid(_manager):
		_removed = true
		_manager.unregister_marker(self)
		marker_removed.emit(self)


func _update_visual() -> void:
	volume_bounds = AABB(Vector3(anchor - Vector3i(0, volume.y - 1, 0)), Vector3(volume))
	var center := volume_bounds.get_center()
	var flag_origin := Vector3(center.x, volume_bounds.end.y, center.z)
	if task_type == TaskType.TUNNEL and is_instance_valid(_world):
		var best_distance := INF
		var border: Array[Vector3i] = []
		for x in range(anchor.x - 1, anchor.x + volume.x + 1):
			border.append(Vector3i(x, tunnel_floor(), anchor.z - 1))
			border.append(Vector3i(x, tunnel_floor(), anchor.z + volume.z))
		for z in range(anchor.z, anchor.z + volume.z):
			border.append(Vector3i(anchor.x - 1, tunnel_floor(), z))
			border.append(Vector3i(anchor.x + volume.x, tunnel_floor(), z))
		for cell: Vector3i in border:
			if _world.get_voxel_material(cell) == Catalog.BlockType.AIR or _world.get_voxel_material(cell + Vector3i.UP) != Catalog.BlockType.AIR \
				or _world.get_voxel_material(cell + Vector3i.UP * 2) != Catalog.BlockType.AIR or _world.tree_at(cell) != null: continue
			var point := Vector3(cell.x + 0.5, cell.y + 1.0, cell.z + 0.5)
			var distance := Vector2(point.x - center.x, point.z - center.z).length_squared()
			if distance < best_distance:
				best_distance = distance
				flag_origin = point
	elif task_type in [TaskType.FORESTRY, TaskType.CLEANUP] and is_instance_valid(_world):
		# Korony drzew nie powinny zasłaniać nowo utworzonej flagi.
		# Wybierz najbliższe środkowi wolne podłoże; obszar pozostaje bez zmian.
		var best_distance := INF
		var blocked: Dictionary = {}
		for tree: TreeEntity in _world.get_trees():
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					blocked[Vector2i(tree.cell.x + dx, tree.cell.z + dz)] = true
		for z in range(anchor.z, anchor.z + volume.z):
			for x in range(anchor.x, anchor.x + volume.x):
				var cell := Vector3i(x, anchor.y, z)
				if _world.get_voxel_material(cell) == Catalog.BlockType.AIR: continue
				if blocked.has(Vector2i(x, z)): continue
				var point := Vector3(x + 0.5, anchor.y + 1.0, z + 0.5)
				var distance := point.distance_squared_to(Vector3(center.x, anchor.y + 1.0, center.z))
				if distance < best_distance:
					best_distance = distance
					flag_origin = point
	if is_instance_valid(_world) and is_inside_tree():
		global_position = _world.to_global(flag_origin)
	var zone := get_node_or_null("Zone") as MeshInstance3D
	if zone != null:
		var box := BoxMesh.new()
		box.size = Vector3(volume)
		zone.mesh = box
		zone.position = center - flag_origin
	var outline := get_node_or_null("Outline") as MeshInstance3D
	if outline != null:
		var mesh := ImmediateMesh.new()
		var minimum := volume_bounds.position - flag_origin
		var corners: Array[Vector3] = []
		for i in range(8):
			corners.append(minimum + Vector3(volume) * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1))
		mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		for i in range(8):
			for axis in [1, 2, 4]:
				if (i & axis) == 0:
					mesh.surface_add_vertex(corners[i])
					mesh.surface_add_vertex(corners[i | axis])
		mesh.surface_end()
		outline.mesh = mesh
	_update_worker_count()


func _update_worker_count() -> void:
	var label := get_node_or_null("WorkerCount") as Label3D
	if label != null:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.text = ("Zbieracze: %d" if task_type == TaskType.CLEANUP else ("Drwale: %d" if task_type == TaskType.FORESTRY else "Górnicy: %d")) % assigned_workers.size()
