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

enum TaskType { QUARRY }
const INVALID_CELL := Vector3i(-1, -1, -1)
const Catalog = preload("res://scripts/block_catalog.gd")
const Integrity = preload("res://scripts/structural_integrity_manager.gd")

@export var task_type: TaskType = TaskType.QUARRY
@export var preserve_stairs := true # Mine 1×1 ma false; QUARRY chroni naturalną rampę.
var anchor := Vector3i.ZERO
var volume := Vector3i(3, 3, 3)
var volume_bounds := AABB()
var assigned_workers: Array[Node3D] = []
var revision: int = 1
var work_enabled := true
var worker_limit := 0 # 0 = bez limitu; dotychczasowa ekipa pozostaje po obniżeniu.
var _world: Node3D
var _manager: TaskManager
var _claims: Dictionary = {} # Worker InstanceID -> unikatowa kotwica prefabrykatowej cegły.
var _busy_workers: Dictionary = {} # Dostawa gruzu może czekać na gotowy collider/pulę.
var _removed := false
var _pruning_workers := false # Callback sygnału może ponownie pytać o przydział.
var _relocation_in_progress := false # Pusty teren pod gestem nie kończy zadania.
var _check_time := 0.0


func configure(world: Node3D, manager: TaskManager, cell: Vector3i, size: Vector3i, stairs: bool = true) -> void:
	_world = world
	if _world.has_method("get_entity_id"):
		_world.get_entity_id(self)
	_manager = manager
	preserve_stairs = stairs
	anchor = normalize_anchor(cell, preserve_stairs)
	volume = _clip_volume(size)
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	monitorable = false
	input_ray_pickable = true
	_update_visual()
	_manager.register_marker(self)


func serialize() -> Dictionary:
	return {"task_type": int(task_type), "anchor": anchor, "volume": volume,
		"preserve_stairs": preserve_stairs, "work_enabled": work_enabled, "worker_limit": worker_limit}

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
	return normalize_volume(anchor, size, preserve_stairs)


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
	# Ściana wielopolowa jest jednym zadaniem: używamy kotwicy, nawet jeżeli
	# tylko inny jej woksel leży w obszarze. Nigdy nie przydzielamy jej dwa razy.
	for owner: int in _claims.keys():
		if _world.get_voxel_material(_claims[owner]) == Catalog.BlockType.AIR \
				or is_mine_target_protected(_claims[owner]):
			_claims.erase(owner)
	if _claims.has(worker_id):
		return _claims[worker_id]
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


func check_completion() -> bool:
	if _removed:
		return true
	if _relocation_in_progress:
		return false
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
		label.text = "Górnicy: %d" % assigned_workers.size()
