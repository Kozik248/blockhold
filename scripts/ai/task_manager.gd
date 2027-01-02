class_name TaskManager
extends Node
## Globalna kolejka zadań. Wszystkie operacje wykonuje główny wątek.
## Rezerwacja nie zawiera await: drugi pracownik nie pobierze tego samego zadania.

signal tasks_changed
## Lifecycle events let the HUD keep one card per registered marker.
signal marker_created(marker: TaskMarker3D)
signal marker_destroyed(marker: TaskMarker3D)
signal workers_assigned_changed(marker_id: int, count: int)

enum TaskType { MINE, HAUL, BUILD, CHOP_TREE, CRAFT_PLANKS, CRAFT_SWORD, SUPPLY_RACK, SUMMON_WORKER, DECONSTRUCT }
enum TaskState { PENDING, RESERVED }

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Intent = preload("res://scripts/ai/task_intent.gd")
const Policy = preload("res://scripts/economy/production_policy.gd")
const HeatDependency = preload("res://scripts/economy/heat_dependency.gd")
const Heat = preload("res://scripts/economy/heat_process.gd")
var production_policies: Dictionary = {}
var _restoring_intent: Dictionary = {}

var tasks: Array[Dictionary] = []
var _world: Node3D
var _next_id := 1
var _loose_build_reservations: Dictionary = {} # Resource instance ID -> BUILD/CRAFT ID.
var _pruning := false
var _reviewed_tick := -1 # Krok fizyki, w którym still_owns_task() przejrzało całą kolejkę.
var _claiming := false # Sygnały magazynu są synchroniczne, także bez await.
var _staffing_claiming := false
var _editing_intent := false
var _markers: Array[TaskMarker3D] = []
var _marker_worker_counts: Dictionary[int, int] = {} # Last emitted allocation, not a second worker registry.
var _marker_drops: Dictionary = {} # Worker ID -> weak resources with pooled-generation receipts.
var _marker_resource_owners: Dictionary = {} # Resource ID -> {worker_id,generation}.
var active_workstations: Dictionary[Vector3i, Catalog.BlockType] = {} # Ukończone stacje, nigdy blueprinty.
const INVALID_CELL := Vector3i(-1, -1, -1)


func configure(world: Node3D) -> void:
	_world = world
	rebuild_workstations()


func register_marker(marker: TaskMarker3D) -> void:
	if not is_instance_valid(marker) or marker in _markers:
		return
	_markers.append(marker)
	marker.zone_changed.connect(_on_marker_zone_changed)
	marker.allocation_changed.connect(_on_marker_allocation_changed)
	_marker_worker_counts[marker.get_instance_id()] = -1
	_prune_stale_tasks()
	# A listener can remove the marker synchronously. Never publish its count
	# after that removal, and never emit another created event for a duplicate.
	marker_created.emit(marker)
	if is_instance_valid(marker) and marker in _markers:
		_on_marker_allocation_changed(marker)
	tasks_changed.emit()


func unregister_marker(marker: TaskMarker3D) -> void:
	if not is_instance_valid(marker) or marker not in _markers:
		return
	var workers := marker.assigned_workers.duplicate()
	_markers.erase(marker)
	_marker_worker_counts.erase(marker.get_instance_id())
	if marker.zone_changed.is_connected(_on_marker_zone_changed):
		marker.zone_changed.disconnect(_on_marker_zone_changed)
	if marker.allocation_changed.is_connected(_on_marker_allocation_changed):
		marker.allocation_changed.disconnect(_on_marker_allocation_changed)
	_cancel_marker_mines(marker)
	for i in range(tasks.size() - 1, -1, -1):
		var reference := tasks[i].get("marker") as WeakRef
		if reference != null and reference.get_ref() == marker:
			tasks.remove_at(i)
	# Emit while the departing node is still valid, after removing it from
	# get_markers(). Callbacks and an external free can re-enter unregister.
	marker_destroyed.emit(marker)
	for worker in workers:
		if is_instance_valid(worker):
			release_marker_wait(worker as Node3D)
	tasks_changed.emit()


func _on_marker_allocation_changed(marker: TaskMarker3D) -> void:
	if not is_instance_valid(marker) or marker not in _markers:
		return
	var marker_id := marker.get_instance_id()
	var count := marker.get_assigned_worker_count()
	# Pruning can itself emit allocation_changed. The cache suppresses the
	# outer duplicate and release_worker calls which did not change a count.
	if not is_instance_valid(marker) or marker not in _markers \
			or _marker_worker_counts.get(marker_id, -1) == count:
		return
	_marker_worker_counts[marker_id] = count
	workers_assigned_changed.emit(marker_id, count)


func get_markers() -> Array[TaskMarker3D]:
	var result: Array[TaskMarker3D] = []
	for marker in _markers:
		if is_instance_valid(marker) and marker.is_inside_tree() and not marker.is_queued_for_deletion():
			result.append(marker)
	return result


func get_marker_for_worker(worker: Node3D) -> TaskMarker3D:
	for marker in get_markers():
		if marker.is_assigned(worker):
			return marker
	return null


func claim_marker(worker: Node3D) -> TaskMarker3D:
	# Wyłącznie odczyt ręcznego przydziału. IDLE nie zabiera teraz wszystkich
	# cywilów do kopalni o nieograniczonej pojemności: zostają przy HAUL/CRAFT.
	return get_marker_for_worker(worker) if is_instance_valid(worker) else null


func claim_auto_marker(worker: WorkerAI) -> TaskMarker3D:
	# Nie przerywaj intencji jednostki, transportu ani globalnej pracy.
	if _claiming or _staffing_claiming or _editing_intent or not is_instance_valid(worker) or worker._world != _world or not worker.is_alive() \
		or worker.role != WorkerAI.Role.CIVILIAN or not worker.autonomy_enabled \
		or worker.state != WorkerAI.State.IDLE or worker.is_moving or not worker.current_task.is_empty() \
		or worker.carried_material > Catalog.BlockType.AIR or worker.unit_order.kind != 0 \
		or worker.assigned_marker() != null or not is_instance_valid(_world) or not _world.can_issue_orders() \
		or _world.get_node("VoxelPathfinder")._ordinary_pending: return null
	if get_marker_for_worker(worker) != null: return null
	_staffing_claiming = true
	var recruited: TaskMarker3D
	var candidates := get_markers()
	candidates.sort_custom(func(a: TaskMarker3D, b: TaskMarker3D):
		if a.staffing_priority != b.staffing_priority: return a.staffing_priority > b.staffing_priority
		return _world.get_entity_id(a) < _world.get_entity_id(b))
	for marker: TaskMarker3D in candidates:
		if not is_instance_valid(worker) or worker.is_queued_for_deletion(): break
		if not is_instance_valid(marker) or marker.faction_id != worker.faction_id or not marker.work_enabled or marker.auto_workers == 0 \
			or marker._relocation_in_progress or marker.get_assigned_worker_count() >= marker.auto_workers \
			or float(worker._auto_marker_cooldowns.get(_world.get_entity_id(marker), 0.0)) > worker.simulated_seconds: continue
		if not assign_marker(worker, marker): continue
		# Allocation observers may remove an actor/marker or replace its order.
		# Stop this attempt after that mutation; the next poll revalidates state.
		if not is_instance_valid(worker) or worker.is_queued_for_deletion() or worker.unit_order.kind != 0 \
			or not is_instance_valid(marker) or marker not in get_markers() or not marker.is_assigned(worker): break
		worker._attach_marker(marker)
		worker._auto_marker_assignment = true
		recruited = marker
		break
	_staffing_claiming = false
	return recruited


func assign_marker(worker: Node3D, marker: TaskMarker3D) -> bool:
	if not is_instance_valid(worker) or not is_instance_valid(marker) \
			or marker not in get_markers() or marker.get("_world") != _world \
			or worker.get("_world") != _world or not worker.is_inside_tree() \
			or worker.is_queued_for_deletion() or not worker.is_alive() or int(worker.role) != 0 \
			or (worker is WorkerAI and worker.state == WorkerAI.State.FALLING):
		return false
	if get_marker_for_worker(worker) == marker:
		return true
	if not marker.can_accept_workers([worker]): return false
	# Jeden cywil należy do jednej flagi. WorkerAI przed tym wywołaniem
	# przerywa własną pracę i bezpiecznie upuszcza fizyczny ładunek.
	release_marker(worker)
	return marker.assign_worker(worker)


func release_marker(worker: Node3D) -> void:
	if not is_instance_valid(worker):
		return
	var marker := get_marker_for_worker(worker)
	for task: Dictionary in tasks.duplicate():
		if task.has("marker") and task.owner_id == worker.get_instance_id():
			release_task(task.id, worker.get_instance_id())
	release_marker_wait(worker)
	if marker != null:
		marker.release_worker(worker)


func is_mine_cell_claimed(cell: Vector3i) -> bool:
	for task in tasks:
		if task.type == TaskType.MINE and task.target_cell == cell:
			return true
	return false


func get_marker_task(worker: Node3D, excluded_cells: Array[Vector3i] = []) -> Dictionary:
	_prune_stale_tasks()
	var marker := get_marker_for_worker(worker)
	if marker == null or not is_instance_valid(_world):
		return {}
	if marker.task_type == TaskMarker3D.TaskType.CLEANUP: return _get_cleanup_task(worker, marker, excluded_cells)
	var worker_id := worker.get_instance_id()
	for task in tasks:
		if task.owner_id == worker_id and task.type in [TaskType.MINE, TaskType.CHOP_TREE] and get_marker_for_task(task) == marker:
			return {} # Jeden pracownik trzyma najwyżej jeden podrozkaz kopania.
	# Restored pool activations have no old runtime callback. A persistent
	# harvest zone may reclaim only unreserved timber/fiber inside its bounds.
	if marker.task_type == TaskMarker3D.TaskType.FORESTRY:
		var recovered := _get_cleanup_task(worker,marker,excluded_cells)
		if not recovered.is_empty(): return recovered
	var cell := marker.get_next_subtask(worker_id, excluded_cells)
	if cell == INVALID_CELL:
		marker.check_completion()
		return {}
	var task := _make_task(TaskType.CHOP_TREE if marker.task_type == TaskMarker3D.TaskType.FORESTRY else TaskType.MINE, cell)
	if marker.task_type == TaskMarker3D.TaskType.FORESTRY:
		var tree: TreeEntity = _world.tree_at(cell)
		if not _tree_available(tree):
			marker.release_claim(worker_id)
			return {}
		task.tree = weakref(tree)
		task.tree_id = tree.get_instance_id()
	task.state = TaskState.RESERVED
	task.owner_id = worker_id
	task.marker = weakref(marker)
	task.marker_revision = marker.revision
	tasks.append(task)
	tasks_changed.emit()
	return task


func _get_cleanup_task(worker: Node3D, marker: TaskMarker3D, excluded_cells: Array[Vector3i]) -> Dictionary:
	if not marker.work_enabled or _warehouse() == null or not _warehouse().is_active(): return {}
	if has_marker_resources(worker) or worker is WorkerAI and worker.carried_material > Catalog.BlockType.AIR: return {}
	for body: DebrisBlock in marker.zone_resources():
		var cell := Vector3i(_world.to_local(body.global_position).floor())
		if cell in excluded_cells or not body.is_available() or not _resource_available(body): continue
		var capacity := false
		for plate: Vector3i in _warehouse().get_stockpile_cells():
			if _warehouse().can_accept(plate, body.material_id):
				capacity = true
				break
		if capacity and register_marker_drop(worker, marker, body): return get_marker_haul(worker)
	return {}


func get_marker_for_task(task: Dictionary) -> TaskMarker3D:
	var reference := task.get("marker") as WeakRef
	var marker := reference.get_ref() as TaskMarker3D if reference != null else null
	return marker if is_instance_valid(marker) and marker in _markers and not marker.is_queued_for_deletion() else null


func _on_marker_zone_changed(marker: TaskMarker3D, _revision: int) -> void:
	_cancel_marker_mines(marker)
	_prune_stale_tasks() # Nowe schody mogą przecinać obrys zadania innej flagi.
	tasks_changed.emit()


func _cancel_marker_mines(marker: TaskMarker3D) -> void:
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		var reference := task.get("marker") as WeakRef
		if task.type in [TaskType.MINE, TaskType.CHOP_TREE] and reference != null and reference.get_ref() == marker:
			marker.release_claim(task.owner_id)
			tasks.remove_at(i)


func begin_marker_drop_wait(worker: Node3D, marker: TaskMarker3D) -> void:
	if marker != null and marker.is_assigned(worker):
		marker.hold_worker(worker.get_instance_id())
		if not _marker_drops.has(worker.get_instance_id()):
			_marker_drops[worker.get_instance_id()] = []


func register_marker_drop(worker: Node3D, marker: TaskMarker3D, resource: Node3D) -> bool:
	if not is_instance_valid(worker) or marker == null or not marker.is_assigned(worker) \
			or not is_instance_valid(resource) or resource.is_queued_for_deletion():
		return false
	begin_marker_drop_wait(worker, marker)
	var id := resource.get_instance_id()
	var generation := _resource_generation(resource)
	var existing_owner: Dictionary = _marker_resource_owners.get(id, {})
	if not existing_owner.is_empty() and int(existing_owner.generation) == generation \
			and int(existing_owner.worker_id) != worker.get_instance_id():
		return false
	var receipt := {"resource": weakref(resource), "resource_id": id, "resource_generation": generation,
		"marker": weakref(marker), "marker_revision": marker.revision}
	# Spawnowany zasób może już zgłosić zwykły HAUL. Przypisanie do kopalni
	# dokonuje się na main thread przed kolejnym odpytywaniem pracowników.
	for task: Dictionary in tasks.duplicate():
		if task.type == TaskType.HAUL and task.resource_id == id:
			if task.state == TaskState.RESERVED and task.owner_id != worker.get_instance_id():
				return false
			tasks.erase(task)
	var receipts: Array = _marker_drops[worker.get_instance_id()]
	for existing: Dictionary in receipts:
		if existing.resource_id == id and existing.resource_generation == generation:
			return true
	receipts.append(receipt)
	_marker_resource_owners[id] = {"worker_id": worker.get_instance_id(), "generation": generation}
	return true


func has_marker_resources(worker: Node3D) -> bool:
	var receipts: Array = _marker_drops.get(worker.get_instance_id(), [])
	for i in range(receipts.size() - 1, -1, -1):
		var entry: Dictionary = receipts[i]
		var body := (entry.resource as WeakRef).get_ref() as Node3D
		if not _generation_matches(body, entry) or body.get("picked_up") or body.get("stored"):
			_release_marker_resource_receipt(entry, worker.get_instance_id())
			receipts.remove_at(i)
	return not receipts.is_empty()


func get_marker_haul(worker: Node3D) -> Dictionary:
	if not has_marker_resources(worker):
		return {}
	var worker_id := worker.get_instance_id()
	for task in tasks:
		if task.type == TaskType.HAUL and task.owner_id == worker_id and task.has("marker"):
			return task
	for entry: Dictionary in _marker_drops[worker_id]:
		var body := (entry.resource as WeakRef).get_ref() as Node3D
		if not is_instance_valid(body) or not body.is_available() \
				or _warehouse() == null or not _warehouse().is_active():
			continue
		var task := _make_task(TaskType.HAUL, Vector3i(_world.to_local(body.global_position).floor()))
		task.state = TaskState.RESERVED
		task.owner_id = worker_id
		task.resource = entry.resource
		task.resource_id = entry.resource_id
		task.resource_generation = entry.resource_generation
		task.marker = entry.marker
		task.marker_revision = entry.marker_revision
		tasks.append(task)
		tasks_changed.emit()
		return task
	return {}


func claim_marker_haul(worker: Node3D) -> Dictionary:
	return get_marker_haul(worker)


func release_marker_wait(worker: Node3D) -> void:
	if not is_instance_valid(worker):
		return
	var worker_id := worker.get_instance_id()
	var receipts: Array = _marker_drops.get(worker_id, [])
	_marker_drops.erase(worker_id)
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.HAUL and tasks[i].has("marker") and tasks[i].owner_id == worker_id:
			tasks.remove_at(i)
	for entry: Dictionary in receipts:
		_release_marker_resource_receipt(entry, worker_id)
		var body := (entry.resource as WeakRef).get_ref() as Node3D
		if _generation_matches(body, entry) and body.is_available():
			add_haul_task(body)
	for marker in get_markers():
		marker.clear_worker_hold(worker_id)
	tasks_changed.emit()


func _release_marker_resource_receipt(entry: Dictionary, worker_id: int) -> void:
	var owner: Dictionary = _marker_resource_owners.get(entry.resource_id, {})
	# Stara karta własności nie może odblokować ponownie użytego ciała puli.
	if not owner.is_empty() and int(owner.worker_id) == worker_id \
			and int(owner.generation) == int(entry.resource_generation):
		_marker_resource_owners.erase(entry.resource_id)


func finish_marker_drop_wait(worker: Node3D) -> void:
	release_marker_wait(worker)


func serialize() -> Dictionary:
	# NIE zapisujemy kolejki, ID właścicieli ani pokwitowań rezerwacji.
	# Składniki już dostarczone do receptury istnieją jako escrow zadania:
	# snapshot zwraca je jako dane surowców, bez zmiany bieżącej rozgrywki.
	var stations: Array[Dictionary] = []
	var resources: Array[Dictionary] = []
	var intents: Array[Dictionary] = []
	var snapshot_bounds: Array[AABB] = []
	for cell: Vector3i in active_workstations:
		stations.append({"cell": cell, "id": active_workstations[cell]})
	for task in tasks:
		if task.get("consumed", false):
			continue
		if task.has("intent_id") and _intent_target_matches(task):
			intents.append(Intent.snapshot(task))
		var delivered: Array = task.get("delivered", [])
		var positions: Array = task.get("delivered_positions", [])
		var ids: Array = task.get("delivered_resource_ids", [])
		var snapshot_positions: Array[Vector3] = _world.plan_refund_positions(delivered,positions,snapshot_bounds)
		for i in range(mini(delivered.size(), positions.size())):
			if i >= ids.size():
				ids.append(_world.reserve_resource_id())
			resources.append({"resource_id": ids[i], "material_id": int(delivered[i]), "position": snapshot_positions[i] if i < snapshot_positions.size() else positions[i] + Vector3.UP * (0.45 + i * 0.45)})
		task.delivered_resource_ids = ids
	var policies: Array[Dictionary] = []
	for cell: Vector3i in production_policies:
		if _policy_target_matches(production_policies[cell]):
			var policy: Dictionary = production_policies[cell].duplicate(true)
			for task: Dictionary in tasks:
				if task.get("policy_cell", INVALID_CELL) == cell:
					policy.work_seconds = maxf(float(policy.work_seconds), float(task.get("work_seconds", 0.0)))
					if policy.has("work_units"): policy.work_units = maxi(int(policy.work_units),int(task.get("work_units",0)))
					if task.has("heat_state"): policy.heat_state = task.heat_state.duplicate(true)
			policies.append(policy)
	return {"active_workstations": stations, "delivered_resources": resources, "task_intents": intents, "production_policies": policies}


func deserialize(_data: Dictionary = {}) -> void:
	# Rejestr odtwarzamy z GOTOWYCH bloków. Nigdy z nieaktualnego handle'a.
	clear_tasks()
	rebuild_workstations()
	for cell: Vector3i in _world.blueprint_states:
		add_build_task(cell)
	for body: Node3D in _world.get_node("Debris").get_children():
		if body.is_available():
			add_haul_task(body)
	for rack: WeaponRack in _world.get_weapon_racks():
		if rack.needs_supply():
			add_supply_rack_task(rack)
	for record: Dictionary in _data.get("task_intents", []):
		_restoring_intent = record
		match int(record.kind):
			TaskType.MINE: add_mine_task(record.cell)
			TaskType.CHOP_TREE: add_chop_task(_world.resolve_entity(record.target_id))
			TaskType.CRAFT_PLANKS, TaskType.CRAFT_SWORD: add_craft_task(record.cell, str(record.get("recipe_key", "")))
			TaskType.SUMMON_WORKER: add_summon_task(_world.resolve_entity(record.target_id))
			TaskType.DECONSTRUCT: add_deconstruct_task(record.cell)
	_restoring_intent = {}
	for policy: Dictionary in _data.get("production_policies", []):
		production_policies[policy.cell] = policy.duplicate(true)
	if tasks.any(func(row:Dictionary):return row.has("heat_dependency") and row.heat_dependency.kind == HeatDependency.POLICY):
		_resolve_production_policies()
	_link_heat_dependencies()


func _attach_intent(task: Dictionary, target_id: int, material: int = 0) -> void:
	task.intent_id = _world.allocate_intent_id(int(_restoring_intent.get("id", 0)))
	task.intent_target_id = target_id
	task.intent_material = material
	task.intent_active = bool(_restoring_intent.get("active", true))
	task.intent_priority = int(_restoring_intent.get("priority", task.get("intent_priority",0)))
	task.work_seconds = float(_restoring_intent.get("work_seconds", 0.0))
	if task.has("work_units"): task.work_units = int(_restoring_intent.get("work_units",0))
	if task.has("heat_state"):
		task.heat_state = _restoring_intent.get("heat_state",task.heat_state).duplicate(true)
		_apply_heat_requirements(task)
	if _restoring_intent.has("heat_dependency"):
		task.heat_dependency = _restoring_intent.heat_dependency.duplicate(true)
		task.automatic = true


func _intent_slots() -> int:
	var count := 0
	for task: Dictionary in tasks:
		if task.has("intent_id"):
			count += 1
	return maxi(0, Intent.MAX_PENDING - count)


func find_intent(intent_id: int) -> Dictionary:
	for task: Dictionary in tasks:
		if int(task.get("intent_id", 0)) == intent_id and intent_id > 0:
			return task
	return {}


func _intent_descendants(parent: Dictionary) -> Array[Dictionary]:
	var ids: Dictionary = {int(parent.id): true}
	var descendants: Array[Dictionary] = []
	# Dependency depth is bounded by the crafting planner; no callbacks here.
	var changed := true
	while changed:
		changed = false
		for task: Dictionary in tasks:
			if task.get("automatic", false) and ids.has(int(task.get("dependency_of", -1))) and not ids.has(int(task.id)):
				ids[int(task.id)] = true
				descendants.append(task)
				changed = true
	return descendants


func _interrupt_intent_row(task: Dictionary) -> void:
	for worker: WorkerAI in _world.get_workers(false):
		if not worker.current_task.is_empty() and int(worker.current_task.id) == int(task.id):
			worker.abort_task("Produkcja wstrzymana lub anulowana przez gracza — zwracam materiały.")
	if task in tasks and task.state == TaskState.RESERVED:
		release_task(task.id, task.owner_id)
	elif task in tasks:
		_release_stock(task)


func edit_intent(intent_id: int, active: bool, cancel: bool = false) -> bool:
	if _editing_intent or not is_instance_valid(_world):
		return false
	var task := find_intent(intent_id)
	if task.is_empty() or task.get("consumed", false) or task.has("heat_dependency"):
		return false
	if not cancel and bool(task.get("intent_active", true)) == active:
		return true
	_editing_intent = true
	var descendants := _intent_descendants(task)
	# Remove demand and every old promise BEFORE refund/stock callbacks can plan.
	task.intent_active = active and not cancel
	for child: Dictionary in descendants: child.intent_active = false
	if cancel or not active:
		_interrupt_intent_row(task)
		for child: Dictionary in descendants:
			_interrupt_intent_row(child)
			if cancel or not child.has("heat_dependency"):tasks.erase(child)
	if not cancel:
		for child: Dictionary in descendants:
			if child.has("heat_dependency"):child.intent_active = active
	if cancel:
		tasks.erase(task)
	_editing_intent = false
	tasks_changed.emit()
	return true


func _policy_target_matches(policy: Dictionary) -> bool:
	if not is_instance_valid(_world) or not _world.is_crafting_station(policy.cell) \
			or _world.get_construction_id(policy.cell) != policy.target_id: return false
	var station := _world.get_voxel_material(policy.cell) as Catalog.BlockType
	var key := str(policy.get("recipe_key",""))
	if Catalog.craft_inputs(station,key).is_empty(): return false
	var profile := Catalog.craft_heat_profile(station,key)
	return not policy.has("heat_state") if profile.is_empty() else Heat.valid_for_profile(policy.get("heat_state"),profile)


func set_intent_priority(intent_id: int, priority: int) -> bool:
	if _editing_intent or priority < -10 or priority > 10: return false
	var task := find_intent(intent_id)
	if task.is_empty() or task.get("consumed", false): return false
	task.intent_priority = priority
	for child: Dictionary in _intent_descendants(task): child.intent_priority = priority
	tasks_changed.emit()
	return true


func set_production_policy(cell: Vector3i, mode: int, limit: int, active: bool, recipe_key: String = "") -> bool:
	if _editing_intent or mode not in [Policy.Mode.MANUAL, Policy.Mode.CONTINUOUS, Policy.Mode.TARGET] \
			or limit < 1 or limit > Policy.MAX_TARGET or not is_instance_valid(_world):
		return false
	cell = _world.get_block_state(cell).anchor
	if not _world.is_crafting_station(cell): return false
	var previous: Dictionary = production_policies.get(cell, {})
	var station := int(_world.get_voxel_material(cell)) as Catalog.BlockType
	var default_key := str(Catalog.definition(station).get("recipe_key", ""))
	var previous_key := str(previous.get("recipe_key", default_key))
	if recipe_key.is_empty(): recipe_key = previous_key
	if Catalog.craft_inputs(station, recipe_key).is_empty(): return false
	var same_recipe := recipe_key == previous_key
	var progress := float(previous.get("work_seconds", 0.0)) if same_recipe else 0.0
	var progress_units := int(previous.get("work_units",0)) if same_recipe else 0
	var heat_progress: Dictionary = previous.get("heat_state",{}).duplicate(true) if same_recipe else {}
	var affected: Array[Dictionary] = []
	for task: Dictionary in tasks:
		if task.get("policy_cell", INVALID_CELL) == cell:
			affected.append(task)
			if same_recipe: progress = maxf(progress, float(task.get("work_seconds", 0.0)))
			if same_recipe: progress_units = maxi(progress_units,int(task.get("work_units",0)))
			if same_recipe and task.has("heat_state"): heat_progress = task.heat_state.duplicate(true)
			affected.append_array(_intent_descendants(task))
	_editing_intent = true
	# Freeze demand before returning any physical ingredient.
	if production_policies.has(cell): production_policies[cell].active = false
	for task: Dictionary in affected: task.intent_active = false
	for task: Dictionary in affected:
		_interrupt_intent_row(task)
		if not (same_recipe and mode != Policy.Mode.MANUAL and task.has("heat_dependency")):tasks.erase(task)
	production_policies.erase(cell)
	if mode != Policy.Mode.MANUAL:
		var policy := Policy.create(cell, _world.get_construction_id(cell), mode, limit, active, recipe_key)
		policy.work_seconds = progress
		if Catalog.craft_work_units(station,recipe_key) > 0:
			policy.version = 3
			policy.work_units = progress_units
			policy.work_seconds = 0.0
		var heat_profile := Catalog.craft_heat_profile(station,recipe_key)
		if not heat_profile.is_empty():
			policy.version = 4
			policy.heat_state = heat_progress if not heat_progress.is_empty() else Heat.create(heat_profile)
			policy.work_seconds = 0.0
		production_policies[cell] = policy
	_link_heat_dependencies()
	_editing_intent = false
	tasks_changed.emit()
	return true


func _production_total(material: int) -> int:
	var counts := _production_counts(material)
	return counts.x + counts.y


## Physical inventory includes deliveries and pending drops. Orders are future output.
func production_coverage(material: int) -> Dictionary:
	var counts := _production_counts(material)
	return {"stock": counts.x, "ordered": counts.y, "total": counts.x + counts.y}


func _production_counts(material: int) -> Vector2i:
	var total := 0
	var ordered := 0
	for body: Node3D in _world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.get("picked_up") and int(body.get("material_id")) == material:
			total += 1
	for worker: WorkerAI in _world.get_workers():
		if int(worker.carried_material) == material: total += 1
	for task: Dictionary in tasks:
		if not task.get("consumed", false):
			for delivered: int in task.get("delivered", []):
				if delivered == material: total += 1
		if _is_crafting(task) and task.get("intent_active", true) and not task.get("consumed", false) and _work_target_exists(task) \
				and int(Catalog.craft_output_material(task.station_id, str(task.get("recipe_key", "")))) == material:
			ordered += Catalog.craft_output_count(task.station_id, str(task.get("recipe_key", "")))
	total += int(_world.get_debris_pool().pending_material_counts().get(material, 0))
	for record: Dictionary in _world._deferred_mined:
		if int(record.material) == material: total += 1
	for materials: Array in _world._pending_salvage.values():
		for value: int in materials:
			if value == material: total += 1
	return Vector2i(total, ordered)


func _resolve_production_policies() -> bool:
	var changed := false
	for cell: Vector3i in production_policies.keys():
		var policy: Dictionary = production_policies[cell]
		if not _policy_target_matches(policy):
			production_policies.erase(cell)
			changed = true
			continue
		if not policy.active: continue
		var exists := false
		for task: Dictionary in tasks:
			if task.get("policy_cell", INVALID_CELL) == cell:
				exists = true
				break
		if exists: continue # One actual policy batch, including reserved/working.
		var station := int(_world.get_voxel_material(cell)) as Catalog.BlockType
		var recipe_key := str(policy.get("recipe_key", ""))
		if policy.mode == Policy.Mode.TARGET and _production_total(Catalog.craft_output_material(station, recipe_key)) >= int(policy.limit) and not _policy_has_heat_dependency(cell,policy.target_id,recipe_key): continue
		var id := _append_craft_task(cell, true, -1, recipe_key)
		if id < 0: continue
		for task: Dictionary in tasks:
			if task.id == id:
				task.policy_cell = cell
				task.work_seconds = float(policy.work_seconds)
				policy.work_seconds = 0.0
				if policy.has("work_units"):
					task.work_units = int(policy.work_units)
					policy.work_units = 0
				if policy.has("heat_state"):
					task.heat_state = policy.heat_state.duplicate(true)
					_apply_heat_requirements(task)
					policy.heat_state = Heat.create(Catalog.craft_heat_profile(station,recipe_key))
				break
		changed = true
	return changed


func _intent_target_matches(task: Dictionary) -> bool:
	match int(task.type):
		TaskType.MINE:
			return _world.get_voxel_material(task.target_cell) == task.intent_material \
				and _world.get_construction_id(task.target_cell) == task.intent_target_id
		TaskType.CHOP_TREE:
			var tree := get_tree_target(task)
			return tree != null and _world.get_entity_id(tree) == task.intent_target_id
		TaskType.SUMMON_WORKER:
			var crystal := get_summon_crystal(task)
			return crystal != null and _world.get_entity_id(crystal) == task.intent_target_id
		TaskType.CRAFT_PLANKS, TaskType.CRAFT_SWORD:
			return _work_target_exists(task) and _world.get_construction_id(task.target_cell) == task.intent_target_id
		TaskType.DECONSTRUCT:
			return deconstruction_target_matches(task) and _world.get_construction_id(task.target_cell) == task.intent_target_id
	return false


func register_workstation(cell: Vector3i) -> void:
	if is_instance_valid(_world):
		cell = _world.get_block_state(cell).anchor
	if is_instance_valid(_world) and _world.is_crafting_station(cell) \
			and Catalog.is_functional(int(_world.get_voxel_material(cell)) as Catalog.BlockType) \
			and not Catalog.craft_inputs(int(_world.get_voxel_material(cell)) as Catalog.BlockType).is_empty():
		active_workstations[cell] = int(_world.get_voxel_material(cell)) as Catalog.BlockType
	else:
		active_workstations.erase(cell)


func unregister_workstation(cell: Vector3i) -> void:
	active_workstations.erase(cell)


func rebuild_workstations() -> void:
	active_workstations.clear()
	production_policies.clear()
	if not is_instance_valid(_world):
		return
	for cell: Vector3i in _world.block_states:
		register_workstation(cell)


func add_mine_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or _world.get_voxel_material(cell) <= Catalog.BlockType.AIR:
		return -1
	if _world.has_method("is_marker_mine_protected") and _world.is_marker_mine_protected(cell):
		return -1
	cell = _world.get_block_state(cell).anchor
	for task in tasks:
		if task.type == TaskType.MINE and task.target_cell == cell:
			return task.id
	if _intent_slots() == 0:
		return -1
	var task := _make_task(TaskType.MINE, cell)
	_attach_intent(task, _world.get_construction_id(cell), int(_world.get_voxel_material(cell)))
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
	var slots := _intent_slots()
	for cell in cells:
		if count >= slots:
			break
		if _world.get_voxel_material(cell) <= Catalog.BlockType.AIR:
			continue
		if _world.has_method("is_marker_mine_protected") and _world.is_marker_mine_protected(cell):
			continue
		var anchor: Vector3i = _world.get_block_state(cell).anchor
		if existing.has(anchor):
			continue
		existing[anchor] = true
		var task := _make_task(TaskType.MINE, anchor)
		_attach_intent(task, _world.get_construction_id(anchor), int(_world.get_voxel_material(anchor)))
		tasks.append(task)
		count += 1
	if count > 0:
		tasks_changed.emit()
	return count


func add_deconstruct_task(cell: Vector3i) -> int:
	# A footprint cell identifies the whole authored block, not a piece of it.
	# Natural terrain and pending blueprints never become demolition jobs.
	if not is_instance_valid(_world) or not _world.has_method("get_deconstruction_state"):
		return -1
	if _prune_stale_tasks():
		tasks_changed.emit()
	var structure: Dictionary = _world.get_deconstruction_state(cell)
	if structure.is_empty():
		return -1
	var anchor: Vector3i = structure.anchor
	for task in tasks:
		if task.type == TaskType.DECONSTRUCT and task.target_cell == anchor:
			return task.id
	if _intent_slots() == 0:
		return -1
	var task := _make_task(TaskType.DECONSTRUCT, anchor)
	# The generation distinguishes a replacement at the same anchor, even
	# when its material and rotation match the old structure exactly.
	task.deconstruction_token = int(structure.token)
	task.block_id = int(structure.id)
	task.rotation = int(structure.rotation)
	task.refund_materials = structure.get("materials", []).duplicate()
	_attach_intent(task, _world.get_construction_id(anchor))
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func deconstruction_target_matches(task: Dictionary) -> bool:
	if task.get("type", -1) != TaskType.DECONSTRUCT or not is_instance_valid(_world) \
			or not _world.has_method("get_deconstruction_state"):
		return false
	var structure: Dictionary = _world.get_deconstruction_state(task.target_cell)
	return not structure.is_empty() \
		and int(structure.token) == int(task.get("deconstruction_token", -1)) \
		and int(structure.id) == int(task.get("block_id", Catalog.BlockType.AIR)) \
		and int(structure.rotation) == int(task.get("rotation", -1))


func add_build_task(cell: Vector3i) -> int:
	if not is_instance_valid(_world) or not _world.has_blueprint(cell):
		return -1
	for task in tasks:
		if task.type == TaskType.BUILD and task.target_cell == cell:
			return task.id
	var task := _make_task(TaskType.BUILD, cell)
	_init_requirements(task, Catalog.build_materials(int(_world.get_blueprint_state(cell).get("id", Catalog.BlockType.AIR)) as Catalog.BlockType))
	if task.requirements.is_empty():
		return -1
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func add_craft_task(cell: Vector3i, recipe_key: String = "") -> int:
	var id := _append_craft_task(cell, false, -1, recipe_key)
	if id >= 0:
		tasks_changed.emit()
	return id


func craft_batch_rejection(cell: Vector3i, batches: Variant, recipe_key: String = "") -> String:
	if not batches is int or batches < 1 or batches > preload("res://scripts/system/game_command.gd").MAX_CRAFT_BATCHES:
		return "batch_amount"
	if not is_instance_valid(_world) or not _restoring_intent.is_empty():
		return "unavailable"
	if batches > _intent_slots():
		return "queue_capacity"
	if _world._entity_registry.next_id + batches > Intent.MAX_ID:
		return "identity_capacity"
	cell = _world.get_block_state(cell).anchor
	if not _world.is_crafting_station(cell):
		return "station"
	var station_id := int(_world.get_block_state(cell).id) as Catalog.BlockType
	if not Catalog.is_functional(station_id) or Catalog.craft_output_material(station_id, recipe_key) == Catalog.BlockType.AIR \
			or Catalog.craft_output_count(station_id, recipe_key) <= 0 or Catalog.craft_inputs(station_id, recipe_key).is_empty():
		return "recipe" if not recipe_key.is_empty() else "station"
	return ""


func add_craft_batches(cell: Vector3i, batches: Variant, recipe_key: String = "") -> int:
	if not craft_batch_rejection(cell, batches, recipe_key).is_empty():
		return 0
	cell = _world.get_block_state(cell).anchor
	# No callbacks until all rows exist; a capacity failure leaves no partial order.
	for index in range(int(batches)):
		_append_craft_task(cell, false, -1, recipe_key)
	tasks_changed.emit()
	return int(batches)


func _bundle_recipes(bundle_key: String, copies: Variant) -> Array[String]:
	var result: Array[String] = []
	if not copies is int or copies < 1 or copies > preload("res://scripts/system/game_command.gd").MAX_CRAFT_BATCHES: return result
	var bundle := preload("res://scripts/economy/economy_catalog.gd").bundle(bundle_key)
	if bundle.is_empty(): return result
	# Expand only bounded recipe orders. A bundle has no physical output of its own.
	var count := 0
	for item: Dictionary in bundle.recipes: count += int(item.batches)
	if count * int(copies) > preload("res://scripts/system/game_command.gd").MAX_CRAFT_BATCHES: return result
	for copy in range(int(copies)):
		for item: Dictionary in bundle.recipes:
			for batch in range(int(item.batches)): result.append(item.recipe_key)
	return result

func craft_bundle_rejection(cell: Vector3i, copies: Variant, bundle_key: String) -> String:
	var keys := _bundle_recipes(bundle_key,copies)
	if keys.is_empty(): return "bundle"
	# Every recipe, the combined pending capacity and the identity budget must
	# pass before any task or stable ID is allocated.
	for key: String in keys:
		var reason := craft_batch_rejection(cell,keys.size(),key)
		if not reason.is_empty(): return reason
	return ""

func add_craft_bundle(cell: Vector3i, copies: Variant, bundle_key: String) -> int:
	if not craft_bundle_rejection(cell,copies,bundle_key).is_empty(): return 0
	var keys := _bundle_recipes(bundle_key,copies)
	cell = _world.get_block_state(cell).anchor
	for key: String in keys: _append_craft_task(cell,false,-1,key)
	tasks_changed.emit()
	return keys.size()


func _append_craft_task(cell: Vector3i, automatic: bool = false, parent_id: int = -1, recipe_key: String = "") -> int:
	if not is_instance_valid(_world):
		return -1
	if not automatic and _intent_slots() == 0:
		return -1
	cell = _world.get_block_state(cell).anchor
	if not _world.is_crafting_station(cell):
		return -1
	var station_id := int(_world.get_block_state(cell).id) as Catalog.BlockType
	if recipe_key.is_empty():
		recipe_key = str(Catalog.definition(station_id).get("recipe_key", ""))
	var output := Catalog.craft_output_material(station_id, recipe_key)
	if not Catalog.is_functional(station_id) or output == Catalog.BlockType.AIR \
			or Catalog.craft_output_count(station_id, recipe_key) <= 0 or Catalog.craft_inputs(station_id, recipe_key).is_empty():
		return -1
	var heat_dependency: Dictionary = {}
	if automatic and parent_id >= 0 and not Catalog.craft_heat_profile(station_id,recipe_key).is_empty():
		heat_dependency = _heat_root_descriptor(parent_id)
		if heat_dependency.is_empty() or _intent_slots() == 0 or _world._entity_registry.next_id >= Intent.MAX_ID:return -1
	# Task kinds preserve old saves/UI; the recipe itself comes entirely from
	# the prefab definition. Another forge ID can produce equipment unchanged.
	var task := _make_task(TaskType.CRAFT_SWORD if output == Catalog.BlockType.SWORD else TaskType.CRAFT_PLANKS, cell)
	_init_requirements(task, Catalog.craft_inputs(station_id, recipe_key))
	task.recipe_key = recipe_key
	if Catalog.craft_work_units(station_id,recipe_key) > 0: task.work_units = 0
	var heat_profile := Catalog.craft_heat_profile(station_id,recipe_key)
	if not heat_profile.is_empty(): task.heat_state = Heat.create(heat_profile)
	# Metadane bloku są unikatowym obiektem Dictionary dla tej budowy.
	# Usunięcie i odtworzenie stacji w tym samym miejscu nie wznawia zlecenia.
	task.station_state = _world.block_states.get(cell)
	task.station_id = station_id
	task.automatic = automatic
	task.dependency_of = parent_id
	if automatic and parent_id >= 0:
		for parent: Dictionary in tasks:
			if parent.id == parent_id:
				task.intent_priority = int(parent.get("intent_priority", 0))
				break
	if not automatic:
		_attach_intent(task, _world.get_construction_id(cell))
	elif not heat_dependency.is_empty():
		_attach_intent(task,_world.get_construction_id(cell))
		task.heat_dependency = heat_dependency
		var root := _heat_root_task(heat_dependency)
		if not root.is_empty():task.dependency_of = root.id
	tasks.append(task)
	return task.id


func add_summon_task(crystal: Node3D) -> int:
	if not is_instance_valid(_world) or not is_instance_valid(crystal) \
			or crystal.get("_world") != _world or not crystal.is_alive() \
			or crystal != _world.get_home_crystal() or crystal.faction_id != Faction.Id.PLAYER:
		return -1
	if _intent_slots() == 0:
		return -1
	# Jak produkcja: jedno celowe kliknięcie oznacza jedną opłaconą jednostkę.
	var task := _make_task(TaskType.SUMMON_WORKER, crystal.cell)
	_init_requirements(task, [Catalog.BlockType.ORE]) # ORE_CHUNK: material_id, nie indeks enuma Debris.
	task.crystal = weakref(crystal)
	task.crystal_lifecycle = crystal.lifecycle_id
	_attach_intent(task, _world.get_entity_id(crystal))
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func get_summon_crystal(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("crystal") as WeakRef
	var crystal := reference.get_ref() as Node3D if reference != null else null
	if not is_instance_valid(_world) or not is_instance_valid(crystal) \
			or not crystal.is_inside_tree() or crystal.is_queued_for_deletion() \
			or crystal.get("_world") != _world or not crystal.is_alive() \
			or crystal.faction_id != Faction.Id.PLAYER \
			or crystal.lifecycle_id != task.get("crystal_lifecycle", -1) \
			or crystal.cell != task.target_cell:
		return null
	return crystal


func add_supply_rack_task(rack: Node3D) -> int:
	if not _rack_available(rack) or not rack.needs_supply():
		return -1
	var rack_id := rack.get_instance_id()
	for task in tasks:
		if task.type == TaskType.SUPPLY_RACK and task.rack_id == rack_id:
			return task.id
	var task := _make_task(TaskType.SUPPLY_RACK, rack.cell)
	_init_requirements(task, [rack.supply_material()])
	task.rack = weakref(rack)
	task.rack_id = rack_id
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func get_supply_rack(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("rack") as WeakRef
	var rack := reference.get_ref() as Node3D if reference != null else null
	return rack if _rack_available(rack) and rack.needs_supply() else null


func cancel_rack(rack_id: int) -> void:
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.SUPPLY_RACK and tasks[i].rack_id == rack_id:
			var task := tasks[i]
			tasks.remove_at(i)
			_release_stock(task)
			removed = true
	if removed:
		tasks_changed.emit()


func _rack_available(rack: Node3D) -> bool:
	return is_instance_valid(_world) and is_instance_valid(rack) \
		and rack.is_inside_tree() and not rack.is_queued_for_deletion() \
		and rack.get("_world") == _world and rack.has_method("needs_supply") and rack.is_available()


func _init_requirements(task: Dictionary, materials: Array[int]) -> void:
	task.requirements = materials.duplicate()
	task.inputs = []
	task.input_index = 0
	task.delivered = []
	task.delivered_positions = []
	task.delivered_resource_ids = []
	task.resource_withdrawn = false
	task.consumed = false
	task.required_material = materials[0] if not materials.is_empty() else Catalog.BlockType.AIR


func add_chop_task(tree: Node3D) -> int:
	var id := _append_chop_task(tree)
	if id >= 0: tasks_changed.emit()
	return id


func add_chop_batch(trees: Array[TreeEntity]) -> Dictionary:
	var eligible: Array[TreeEntity] = []
	for tree: TreeEntity in trees:
		if not _tree_available(tree) or tree in eligible: continue
		var queued := false
		for task: Dictionary in tasks:
			if task.type == TaskType.CHOP_TREE and task.tree_id == tree.get_instance_id(): queued = true; break
		if not queued: eligible.append(tree)
	if eligible.is_empty(): return {"accepted": 0, "reason": "empty"}
	if eligible.size() > 256: return {"accepted": 0, "reason": "area_limit"}
	if eligible.size() > _intent_slots(): return {"accepted": 0, "reason": "queue_capacity"}
	if _world._entity_registry.next_id + eligible.size() > _world._entity_registry.MAX_ID:
		return {"accepted": 0, "reason": "identity_capacity"}
	for tree: TreeEntity in eligible: _append_chop_task(tree)
	tasks_changed.emit() # Publish the completed batch, never partially appended rows.
	return {"accepted": eligible.size(), "reason": "executed"}


func _append_chop_task(tree: Node3D) -> int:
	# Drzewo jest encją, więc ID zadania wiążemy z instancją, a nie wokselem.
	if not _tree_available(tree):
		return -1
	var tree_id := tree.get_instance_id()
	for task in tasks:
		if task.type == TaskType.CHOP_TREE and task.tree_id == tree_id:
			return task.id
	if _intent_slots() == 0 or _restoring_intent.is_empty() and _world._entity_registry.next_id >= _world._entity_registry.MAX_ID:
		return -1
	var task := _make_task(TaskType.CHOP_TREE, tree.cell)
	task.tree = weakref(tree)
	task.tree_id = tree_id
	_attach_intent(task, _world.get_entity_id(tree))
	tasks.append(task)
	return task.id


func get_tree_target(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("tree") as WeakRef
	var tree := reference.get_ref() as Node3D if reference != null else null
	return tree if _tree_available(tree) else null


func cancel_tree(tree_id: int) -> void:
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.CHOP_TREE and tasks[i].tree_id == tree_id:
			_release_marker_task_claim(tasks[i])
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func _tree_available(tree: Node3D) -> bool:
	return is_instance_valid(_world) and is_instance_valid(tree) \
		and tree.is_inside_tree() and not tree.is_queued_for_deletion() \
		and tree.get("voxel_world") == _world and tree.has_method("is_available") \
		and tree.faction_id in [Faction.Id.NEUTRAL, Faction.Id.PLAYER] and tree.is_available()

func is_tree_claimed(tree: TreeEntity) -> bool:
	for task: Dictionary in tasks:
		if task.type == TaskType.CHOP_TREE and task.tree_id == tree.get_instance_id(): return true
	return false


func add_haul_task(resource: Node3D) -> int:
	if is_instance_valid(resource) and _marker_resource_owners.has(resource.get_instance_id()):
		# Własny wydobyty zasób należy do cyklu kopalni, nie do wolnej kolejki.
		return -1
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
	task.resource_generation = _resource_generation(resource)
	tasks.append(task)
	tasks_changed.emit()
	return task.id


func get_next_task(
	worker_pos: Vector3i,
	worker_id: int = 0,
	excluded_ids: Array[int] = []
) -> Dictionary:
	# Wykluczenia należą do konkretnego pracownika: nie blokują innych agentów.
	# Callback zapasu/HUD nie może zarezerwować zadania, zanim bieżące
	# wywołanie przypisze wszystkie składniki i właściciela.
	if _claiming:
		return {}
	_claiming = true
	var changed := _prune_stale_tasks()
	# Jeden wspólny bilans dla wszystkich cywilów. Dodane tutaj zadania CRAFT
	# biorą udział już w tym odpytaniu, a BUILD nadal czeka na fizyczny produkt.
	changed = _resolve_crafting_dependencies() or changed
	var nearest: Dictionary = {}
	var candidates: Array[Dictionary] = []
	for task in tasks:
		if task.has("marker") or task.state != TaskState.PENDING or task.id in excluded_ids or not task.get("intent_active", true):
			continue
		if _needs_resource(task) and (not _work_target_ready(task) or _station_busy(task)):
			continue
		candidates.append(task)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.get("intent_priority", 0) != b.get("intent_priority", 0):
			return a.get("intent_priority", 0) > b.get("intent_priority", 0)
		var da := Vector3(worker_pos).distance_squared_to(Vector3(a.target_cell))
		var db := Vector3(worker_pos).distance_squared_to(Vector3(b.target_cell))
		return a.id < b.id if is_equal_approx(da, db) else da < db)
	# Preserve other task positions and explicit priorities. Within construction
	# slots, finish the lower stage and its access/corners before upper walls
	# erase the temporary stands needed by the rest of the same design.
	var build_slots: Array[int] = []
	var builds: Array[Dictionary] = []
	for index in range(candidates.size()):
		if candidates[index].type == TaskType.BUILD:
			build_slots.append(index)
			builds.append(candidates[index])
	var ranks: Dictionary = {} # Sortowanie pyta o ten sam projekt wiele razy.
	for build in builds:
		ranks[build.id] = _construction_access_rank(build.target_cell)
	builds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.get("intent_priority", 0) != b.get("intent_priority", 0): return a.get("intent_priority", 0) > b.get("intent_priority", 0)
		if a.target_cell.y != b.target_cell.y: return a.target_cell.y < b.target_cell.y
		if ranks[a.id] != ranks[b.id]: return ranks[a.id] < ranks[b.id]
		var da := Vector3(worker_pos).distance_squared_to(Vector3(a.target_cell))
		var db := Vector3(worker_pos).distance_squared_to(Vector3(b.target_cell))
		return a.id < b.id if is_equal_approx(da, db) else da < db)
	for index in range(build_slots.size()): candidates[build_slots[index]] = builds[index]
	var lacking: Dictionary = {} # Komplety, których w tym odpytaniu nie ma skąd wziąć.
	for candidate in candidates:
		if candidate not in tasks or candidate.state != TaskState.PENDING:
			continue
		# Nie blokujemy dalszych zadań, jeżeli bliższa receptura nie ma
		# kompletu składników. Rezerwacja partii jest operacją atomową.
		if _needs_resource(candidate):
			var wanted := [candidate.type == TaskType.CRAFT_SWORD, candidate.requirements]
			if lacking.has(wanted):
				continue
			if not _reserve_build_resource(candidate, worker_pos, worker_id):
				lacking[wanted] = true
				continue
		# Odświeżenie fizycznego magazynu mogło usunąć cel albo zresetować
		# świat. Nie zwracamy uchwytu do odłączonego rekordu zadania.
		if candidate not in tasks or (_needs_resource(candidate) and not _work_target_ready(candidate)):
			_release_stock(candidate)
			continue
		nearest = candidate
		nearest.state = TaskState.RESERVED
		nearest.owner_id = worker_id
		changed = true
		var warehouse := _warehouse()
		if warehouse != null:
			warehouse._refresh() # Rezerwacje są dirty; MINE nie przebudowuje zapasu.
		break
	if changed:
		tasks_changed.emit()
	_claiming = false
	if nearest.is_empty() or nearest not in tasks \
			or nearest.state != TaskState.RESERVED or nearest.owner_id != worker_id:
		return {}
	return nearest

func _construction_access_rank(cell: Vector3i) -> int:
	if _world.get_blueprint_type(cell) == Catalog.BlockType.STAIRS: return 0
	var sides: Array[bool] = []
	for direction: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		var neighbor := cell + direction
		sides.append(_world.has_blueprint(neighbor) or Catalog.is_buildable(_world.get_voxel_material(neighbor)))
	if (sides[0] or sides[1]) and (sides[2] or sides[3]) and not (sides[0] and sides[1]) and not (sides[2] and sides[3]): return 1
	return 2


func take_build_resource(task_id: int, owner_id: int) -> Catalog.BlockType:
	# owns_task aktualizuje też rezerwacje, np. po wypchnięciu surowca.
	if not owns_task(task_id, owner_id):
		return Catalog.BlockType.AIR
	for task in tasks:
		if task.id != task_id:
			continue
		if not _needs_resource(task) or task.resource_withdrawn or not _work_target_ready(task):
			return Catalog.BlockType.AIR
		if not _has_build_reservation(task):
			return Catalog.BlockType.AIR
		var entry := _current_input(task)
		var resource := get_build_resource(task_id)
		if entry.is_empty() or resource == null:
			return Catalog.BlockType.AIR
		# Przed usunięciem ciała zapisujemy pokwitowanie odbioru. Sygnał
		# magazynu nie może anulować już pobranego składnika.
		task.resource_withdrawn = true
		entry.withdrawn = true
		entry.logical_id = _world.get_resource_id(resource)
		var material: Catalog.BlockType = Catalog.BlockType.AIR
		if entry.loose:
			material = resource.take()
			if _loose_build_reservations.get(entry.resource_id, -1) == task.id:
				_loose_build_reservations.erase(entry.resource_id)
		else:
			material = _warehouse().take_reserved(entry.token, entry.material)
		if material == Catalog.BlockType.AIR:
			task.resource_withdrawn = false
			release_task(task_id, owner_id)
		return material
	return Catalog.BlockType.AIR


func get_build_resource(task_id: int) -> Node3D:
	for task in tasks:
		if task.id != task_id or not _needs_resource(task):
			continue
		return _input_resource(task, _current_input(task))
	return null


func is_build_resource_loose(task_id: int) -> bool:
	for task in tasks:
		if task.id == task_id:
			return task.get("loose_build_resource", false)
	return false


func _reserve_build_resource(task: Dictionary, worker_pos: Vector3i, worker_id: int = 0) -> bool:
	var warehouse := _warehouse()
	var requirements: Array[int] = []
	requirements.assign(task.requirements)
	if warehouse != null and warehouse.is_active():
		var tokens: Array[int] = warehouse.reserve_batch(task.id, requirements, worker_pos)
		if not tokens.is_empty():
			for index in range(tokens.size()):
				task.inputs.append({"material": requirements[index], "token": tokens[index],
					"loose": false, "withdrawn": false})
			_sync_current_input(task)
			return true
		if task.type == TaskType.CRAFT_SWORD:
			return false
	elif task.type == TaskType.CRAFT_SWORD:
		# Miecze produkujemy z zapasu magazynowego, nie z przypadkowych
		# brył rudy pozostających po zawaleniu terenu.
		return false
	var selected: Array[Node3D] = []
	# Gotowe deski można zabrać bezpośrednio z ziemi nawet przy istniejącym
	# magazynie. Trwający HAUL ma pierwszeństwo; dwa zadania nie zabiorą ciała.
	for material in requirements:
		var resource := _find_loose_build_resource(worker_pos, material as Catalog.BlockType, selected, worker_id)
		if resource == null:
			return false
		selected.append(resource)
	for index in range(selected.size()):
		var resource := selected[index]
		var resource_id := resource.get_instance_id()
		task.inputs.append({"material": requirements[index], "resource": weakref(resource),
			"resource_id": resource_id, "resource_generation": _resource_generation(resource),
			"loose": true, "withdrawn": false})
		_loose_build_reservations[resource_id] = task.id
	_sync_current_input(task)
	return true


func _has_build_reservation(task: Dictionary) -> bool:
	if task.get("consumed", false):
		return true
	if task.inputs.size() != task.requirements.size():
		return false
	for entry: Dictionary in task.inputs:
		if not entry.withdrawn and _input_resource(task, entry) == null:
			return false
	return true


func _current_input(task: Dictionary) -> Dictionary:
	var index: int = task.get("input_index", 0)
	var inputs: Array = task.get("inputs", [])
	return inputs[index] if index >= 0 and index < inputs.size() else {}


func _input_resource(task: Dictionary, entry: Dictionary) -> Node3D:
	if entry.is_empty() or entry.withdrawn:
		return null
	if entry.loose:
		var reference: WeakRef = entry.resource as WeakRef
		var body := reference.get_ref() as Node3D if reference != null else null
		return body if _generation_matches(body, entry) and _loose_resource_available(body, task.id, entry.material) else null
	var warehouse := _warehouse()
	var body: Node3D = warehouse.get_reserved_resource(entry.token) if warehouse != null else null
	return body if body != null and int(body.get("material_id")) == entry.material else null


func _sync_current_input(task: Dictionary) -> void:
	var entry := _current_input(task)
	task.required_material = int(entry.get("material", Catalog.BlockType.AIR)) as Catalog.BlockType
	task.loose_build_resource = entry.get("loose", false)
	task.resource_withdrawn = entry.get("withdrawn", false)
	task.erase("build_resource")
	task.erase("build_resource_id")
	if not entry.is_empty() and entry.loose:
		task.build_resource = entry.resource
		task.build_resource_id = entry.resource_id


func get_build_resource_cell(task_id: int) -> Vector3i:
	for task in tasks:
		if task.id != task_id:
			continue
		var entry := _current_input(task)
		if entry.is_empty():
			break
		if entry.loose:
			var body := _input_resource(task, entry)
			return Vector3i(_world.to_local(body.global_position).floor()) if body != null else Vector3i(-1, -1, -1)
		var warehouse := _warehouse()
		return warehouse.get_reservation_cell(entry.token) if warehouse != null else Vector3i(-1, -1, -1)
	return Vector3i(-1, -1, -1)


func deliver_task_resource(task_id: int, owner_id: int, material: Catalog.BlockType, drop_position: Vector3, resource_id: int = 0) -> bool:
	if not drop_position.is_finite() or not owns_task(task_id, owner_id):
		return false
	for task in tasks:
		if task.id != task_id or not _needs_resource(task):
			continue
		var entry := _current_input(task)
		if entry.is_empty() or not task.resource_withdrawn or not entry.withdrawn \
				or entry.material != material or not _work_target_ready(task) or task.consumed:
			return false
		if resource_id != 0 and resource_id != int(entry.get("logical_id", 0)):
			return false
		task.delivered.append(material)
		task.delivered_positions.append(drop_position)
		task.delivered_resource_ids.append(int(entry.logical_id))
		task.input_index += 1
		_sync_current_input(task)
		return true
	return false


func has_more_task_resources(task_id: int) -> bool:
	for task in tasks:
		if task.id == task_id and _needs_resource(task):
			return task.input_index < task.requirements.size()
	return false


func resources_ready(task_id: int, owner_id: int, carried_material: Catalog.BlockType) -> bool:
	if not owns_task(task_id, owner_id):
		return false
	for task in tasks:
		if task.id != task_id or not _needs_resource(task) or task.consumed:
			continue
		if task.requirements.size() == 1 and task.delivered.is_empty():
			return task.resource_withdrawn and carried_material == task.requirements[0] \
				and task.inputs.size() == 1 and task.inputs[0].withdrawn
		return carried_material == Catalog.BlockType.AIR and task.input_index == task.requirements.size() \
			and task.delivered == task.requirements
	return false


func consume_resources(task_id: int, owner_id: int, carried_material: Catalog.BlockType) -> bool:
	if not resources_ready(task_id, owner_id, carried_material):
		return false
	for task in tasks:
		if task.id == task_id:
			# Zatwierdzenie jest jednokrotne. Od tej chwili anulowanie ani
			# sygnał zmiany świata nie zwróci już zużytych składników.
			task.consumed = true
			task.delivered.clear()
			task.delivered_positions.clear()
			task.delivered_resource_ids.clear()
			return true
	return false


func _find_loose_build_resource(worker_pos: Vector3i, material_id: Catalog.BlockType,
		excluded: Array[Node3D] = [], worker_id: int = 0) -> Node3D:
	if not is_instance_valid(_world):
		return null
	var debris := _world.get_node_or_null("Debris")
	if debris == null:
		return null
	var actor: WorkerAI
	if worker_id > 0 and is_instance_id_valid(worker_id):
		actor = instance_from_id(worker_id) as WorkerAI
		if actor != null and actor._world != _world: actor = null
	var candidates: Array[Dictionary] = []
	var ordinal := 0
	var hauled: Dictionary = {}
	for task in tasks:
		if task.type == TaskType.HAUL and task.state == TaskState.RESERVED:
			hauled[task.resource_id] = true
	for child in debris.get_children():
		var resource := child as Node3D
		if resource in excluded or not _loose_resource_available(resource, -1, material_id) \
				or hauled.has(resource.get_instance_id()):
			continue
		var squared: float = Vector3(worker_pos).distance_squared_to(_world.to_local(resource.global_position))
		candidates.append({"resource": resource, "distance": squared, "ordinal": ordinal})
		ordinal += 1
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.ordinal < b.ordinal if a.distance == b.distance else a.distance < b.distance)
	for candidate: Dictionary in candidates:
		var resource := candidate.resource as Node3D
		# An available sleeping item may be sealed behind the new workstation.
		# Inspect the real pickup/LOS/traffic rules before atomically reserving it.
		# Coordinate-only legacy callers keep their existing distance-only policy.
		if actor != null and actor._find_approach(actor._build_pickup_task(-1, resource), Vector3i(-1,-1,-1), false).x < 0:
			continue
		return resource
	return null


func _loose_resource_available(resource: Node3D, task_id: int = -1, material_id: Catalog.BlockType = Catalog.BlockType.AIR) -> bool:
	return is_instance_valid(resource) and not resource.is_queued_for_deletion() \
		and resource.has_method("is_available") and resource.is_available() \
		and (material_id == Catalog.BlockType.AIR or int(resource.get("material_id")) == material_id) \
		and not _marker_resource_owners.has(resource.get_instance_id()) \
		and (not _loose_build_reservations.has(resource.get_instance_id()) \
			or _loose_build_reservations[resource.get_instance_id()] == task_id)


func release_task(task_id: int, owner_id: int = 0) -> bool:
	for task in tasks:
		if task.id != task_id:
			continue
		if task.state != TaskState.RESERVED or task.owner_id != owner_id:
			return false
		if task.has("marker"):
			_release_marker_task_claim(task)
			tasks.erase(task)
			tasks_changed.emit()
			return true
		task.state = TaskState.PENDING
		task.owner_id = 0
		_release_stock(task)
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
		tasks.remove_at(i)
		_release_marker_task_claim(task)
		_release_stock(task)
		tasks_changed.emit()
		return true
	return false


## To samo pytanie, ale zadawane w każdym kroku przez każdego zajętego pracownika.
## Cała kolejka potrzebuje jednego przeglądu na krok fizyki; wpis pytającego jest
## sprawdzany z żywym światem za każdym razem.
func still_owns_task(task_id: int, owner_id: int) -> bool:
	var tick := Engine.get_physics_frames()
	if tick != _reviewed_tick:
		_reviewed_tick = tick
		return owns_task(task_id, owner_id)
	for i in range(tasks.size()):
		if tasks[i].id == task_id and not _pruning:
			_pruning = true
			var changed := _review_task(i)
			_pruning = false
			if changed:
				tasks_changed.emit()
			break
	return _is_task_owner(task_id, owner_id)


func owns_task(task_id: int, owner_id: int) -> bool:
	if _prune_stale_tasks():
		tasks_changed.emit()
	return _is_task_owner(task_id, owner_id)


func _is_task_owner(task_id: int, owner_id: int) -> bool:
	for task in tasks:
		if task.id == task_id:
			return task.state == TaskState.RESERVED and task.owner_id == owner_id and task.get("intent_active", true)
	return false


func invalidate_build_cells(changed_cells: Array[Vector3i]) -> void:
	var cells: Dictionary = {}
	for cell in changed_cells:
		cells[cell] = true
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		if task.type == TaskType.BUILD and cells.has(task.target_cell):
			tasks.remove_at(i)
			_release_stock(task)
			removed = true
	if removed:
		tasks_changed.emit()


func invalidate_craft_cells(changed_cells: Array[Vector3i]) -> void:
	# Wywoływane także dla komórek odłączonych przez integralność struktury.
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		if _is_crafting(task) and task.target_cell in changed_cells:
			tasks.remove_at(i)
			_release_stock(task)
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
			_release_marker_task_claim(tasks[i])
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func invalidate_deconstruct_cells(changed_cells: Array[Vector3i]) -> void:
	# Invoked after removal/BFS has committed its data. By then a replacement
	# at this anchor may exist: retain only jobs with a matching generation.
	var changed: Dictionary = {}
	for cell in changed_cells:
		changed[cell] = true
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		var task := tasks[i]
		if task.type == TaskType.DECONSTRUCT and changed.has(task.target_cell) \
				and not deconstruction_target_matches(task):
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func cancel_resource(resource_id: int) -> void:
	# InstanceID ciała jest stałe w puli. Rezerwacja dawnego użycia nie może
	# blokować surowca, który za chwilę zajmie tę samą instancję.
	_loose_build_reservations.erase(resource_id)
	_marker_resource_owners.erase(resource_id)
	var removed := false
	for i in range(tasks.size() - 1, -1, -1):
		if tasks[i].type == TaskType.HAUL and tasks[i].resource_id == resource_id:
			tasks.remove_at(i)
			removed = true
	if removed:
		tasks_changed.emit()


func clear_tasks() -> void:
	# Reset sceny usuwa stare ciała osobno. Nie odtwarzamy tutaj składników
	# z poprzedniej mapy, a sygnały magazynu widzą już pustą kolejkę.
	tasks.clear()
	_marker_drops.clear()
	_marker_resource_owners.clear()
	# get_markers() deliberately omits nodes queued for deletion. Reset must
	# still unregister those nodes before _markers is cleared, so their later
	# _exit_tree cannot leave a stale HUD card or allocation-cache entry.
	for marker in _markers.duplicate():
		if not is_instance_valid(marker):
			continue
		marker.remove_marker()
		if is_instance_valid(marker) and marker in _markers:
			unregister_marker(marker)
	_markers.clear()
	_marker_worker_counts.clear()
	active_workstations.clear()
	_loose_build_reservations.clear()
	var warehouse := _warehouse()
	if warehouse != null:
		warehouse.clear_reservations()
	# ID nie są ponownie używane: stary uchwyt nigdy nie trafi w nowe zadanie.
	tasks_changed.emit()


func get_resource(task: Dictionary) -> Node3D:
	var reference: WeakRef = task.get("resource") as WeakRef
	if reference == null:
		return null
	var resource := reference.get_ref() as Node3D
	if not _generation_matches(resource, task):
		return null
	if task.get("build_pickup", false):
		return resource if _loose_resource_available(resource, task.build_task_id) else null
	return resource if _resource_available(resource, task.owner_id if task.has("marker") else 0) else null


func _resource_generation(resource: Node3D) -> int:
	return resource.pool_generation if resource is DebrisBlock else 0


func _generation_matches(resource: Node3D, entry: Dictionary) -> bool:
	return is_instance_valid(resource) and int(entry.get("resource_generation", _resource_generation(resource))) == _resource_generation(resource)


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


func _resource_available(resource: Node3D, marker_worker_id: int = 0) -> bool:
	return is_instance_valid(resource) and not resource.is_queued_for_deletion() \
		and not resource.get("stored") and not resource.get("picked_up") \
		and (not _marker_resource_owners.has(resource.get_instance_id()) \
			or int(_marker_resource_owners[resource.get_instance_id()].worker_id) == marker_worker_id) \
		and not _loose_build_reservations.has(resource.get_instance_id())


func _release_marker_task_claim(task: Dictionary) -> void:
	if task.type not in [TaskType.MINE, TaskType.CHOP_TREE] or not task.has("marker"):
		return
	var reference := task.marker as WeakRef
	var marker := reference.get_ref() as TaskMarker3D if reference != null else null
	if is_instance_valid(marker):
		marker.release_claim(task.owner_id)


func _prune_stale_tasks() -> bool:
	if _pruning:
		return false
	_pruning = true
	var changed := false
	for i in range(tasks.size() - 1, -1, -1):
		changed = _review_task(i) or changed
	_pruning = false
	return changed


## Usuwa nieaktualny wpis albo zwalnia rezerwację, której nie da się już wykonać.
## Zwraca true, gdy kolejka się zmieniła.
func _review_task(i: int) -> bool:
	var changed := false
	var task := tasks[i]
	var valid := is_instance_valid(_world)
	if task.type == TaskType.MINE:
		valid = valid and _world.get_voxel_material(task.target_cell) > Catalog.BlockType.AIR
		if valid and _world.has_method("is_marker_mine_protected"):
			valid = not _world.is_marker_mine_protected(task.target_cell)
		if task.has("marker"):
			var marker := get_marker_for_task(task)
			valid = valid and marker != null and marker.revision == task.marker_revision
	elif task.type == TaskType.HAUL:
		var resource := get_resource(task)
		valid = valid and resource != null and _warehouse() != null and _warehouse().is_active()
		if valid:
			# Upuszczony blok może przesunąć się po zgłoszeniu zadania.
			task.target_cell = Vector3i(_world.to_local(resource.global_position).floor())
	elif _needs_resource(task):
		valid = valid and _work_target_exists(task)
		if valid and task.type == TaskType.BUILD:
			valid = task.requirements == Catalog.build_materials(_world.get_blueprint_type(task.target_cell))
		if valid and task.state == TaskState.RESERVED and not task.consumed:
			if not _has_build_reservation(task) \
					or not _work_target_ready(task):
				task.state = TaskState.PENDING
				task.owner_id = 0
				_release_stock(task)
				changed = true
	elif task.type == TaskType.CHOP_TREE:
		valid = valid and get_tree_target(task) != null
		if task.has("marker"):
			var marker := get_marker_for_task(task)
			valid = valid and marker != null and marker.revision == task.marker_revision
	elif task.type == TaskType.DECONSTRUCT:
		valid = valid and deconstruction_target_matches(task)
	if not valid:
		tasks.remove_at(i)
		_release_marker_task_claim(task)
		_release_stock(task)
		changed = true
	return changed


func _warehouse() -> Node:
	if is_instance_valid(_world) and _world.has_method("get_warehouse"):
		return _world.get_warehouse()
	return null


func _release_stock(task: Dictionary) -> void:
	if not _needs_resource(task):
		return
	var tokens: Array[int] = []
	for entry: Dictionary in task.get("inputs", []):
		if entry.loose:
			if _loose_build_reservations.get(entry.resource_id, -1) == task.id:
				_loose_build_reservations.erase(entry.resource_id)
		else:
			tokens.append(entry.token)
	var refund: Array = []
	var positions: Array = []
	var resource_ids: Array = []
	if not task.get("consumed", false):
		refund = task.get("delivered", []).duplicate()
		positions = task.get("delivered_positions", []).duplicate()
		resource_ids = task.get("delivered_resource_ids", []).duplicate()
	# Kasujemy pokwitowanie PRZED jakimkolwiek sygnałem / spawnem.
	task.inputs = []
	task.delivered = []
	task.delivered_positions = []
	task.delivered_resource_ids = []
	task.input_index = 0
	task.resource_withdrawn = false
	task.consumed = false
	task.required_material = task.requirements[0] if not task.requirements.is_empty() else Catalog.BlockType.AIR
	task.loose_build_resource = false
	task.erase("build_resource")
	task.erase("build_resource_id")
	var warehouse := _warehouse()
	if warehouse != null:
		warehouse.release_batch(tokens)
	if is_instance_valid(_world) and _world.is_inside_tree():
		var refund_bounds: Array[AABB] = []
		var planned: Array[Vector3] = _world.plan_refund_positions(refund,positions,refund_bounds)
		for index in range(mini(refund.size(),positions.size())):
			var position: Vector3 = planned[index] if index < planned.size() else positions[index]+Vector3.UP*(0.45+index*0.45)
			_world.spawn_resource_with_id(refund[index],position,int(resource_ids[index]) if index < resource_ids.size() else 0)


func _needs_resource(task: Dictionary) -> bool:
	return task.type in [TaskType.BUILD, TaskType.CRAFT_PLANKS, TaskType.CRAFT_SWORD,
		TaskType.SUPPLY_RACK, TaskType.SUMMON_WORKER]


func _is_crafting(task: Dictionary) -> bool:
	return task.type in [TaskType.CRAFT_PLANKS, TaskType.CRAFT_SWORD]


func _work_target_exists(task: Dictionary) -> bool:
	if task.type == TaskType.BUILD:
		return _world.has_blueprint(task.target_cell)
	if task.type == TaskType.SUPPLY_RACK:
		return get_supply_rack(task) != null
	if task.type == TaskType.SUMMON_WORKER:
		return get_summon_crystal(task) != null
	return _world.is_crafting_station(task.target_cell) \
		and _world.get_voxel_material(task.target_cell) == task.station_id \
		and not Catalog.craft_inputs(task.station_id, str(task.get("recipe_key", ""))).is_empty() \
		and is_same(_world.block_states.get(task.target_cell), task.station_state) \
		and _heat_profile_matches(task) \
		and _heat_dependency_valid(task)


func _work_target_ready(task: Dictionary) -> bool:
	return _world.is_build_ready(task.target_cell) if task.type == TaskType.BUILD else _work_target_exists(task)


func _station_busy(task: Dictionary) -> bool:
	if task.type == TaskType.SUMMON_WORKER:
		for other in tasks:
			if other.id != task.id and other.type == TaskType.SUMMON_WORKER \
					and other.target_cell == task.target_cell and other.state == TaskState.RESERVED:
				return true
		return false
	if not _is_crafting(task):
		return false
	for other in tasks:
		if other.id != task.id and _is_crafting(other) \
				and other.target_cell == task.target_cell and other.state == TaskState.RESERVED:
			return true
	return false


func _resolve_crafting_dependencies() -> bool:
	if not is_instance_valid(_world):
		return false
	var policy_changed := _resolve_production_policies()
	_link_heat_dependencies()
	# Rejestr jest także weryfikowany przy odczycie: stara pozycja nie może
	# zamienić ducha ani odtworzonej stacji w działające stare zlecenie.
	for cell: Vector3i in active_workstations.keys():
		register_workstation(cell)
	if active_workstations.is_empty():
		# Bez ukończonej stacji nic nie wytworzy brakującego składnika. Stan
		# magazynu odświeżamy tak samo, jak zrobiłby to pełny bilans.
		var stock := _warehouse()
		if stock != null and stock.is_active():
			stock._refresh()
		return policy_changed
	var supply := _dependency_supply()
	var snapshot := tasks.duplicate() # Nie iterujemy po dopisywanej kolejce.
	# Najpierw odejmujemy składniki już oczekujących partii. Ich produkty
	# są w supply, ale fizyczne wejścia jeszcze nie mają rezerwacji. Bez tej
	# kolejności niedostępna stacja pozwalałaby obiecać tę samą kłodę ponownie.
	snapshot.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if _is_crafting(a) != _is_crafting(b):
			return _is_crafting(a)
		return a.id < b.id)
	var created := 0
	for task: Dictionary in snapshot:
		if task.state != TaskState.PENDING or not task.get("intent_active", true) or not _needs_resource(task) or not _work_target_ready(task):
			continue
		# Cała receptura planowana atomowo. Brak rudy nie uruchomi produkcji
		# niepotrzebnej deski dla miecza; nie rezerwujemy części składników.
		var trial := supply.duplicate()
		var planned: Array[Dictionary] = []
		var possible := true
		for material: Catalog.BlockType in task.requirements:
			if not _plan_material(material, 1, trial, planned, task.target_cell, []):
				possible = false
				break
		if not possible or created + planned.size() > 32:
			continue # Budżet zleceń na odpytanie, ilości nadal wynikają z popytu.
		supply = trial
		var dependencies: Array = task.get("dependencies", [])
		for batch: Dictionary in planned:
			var id := _append_craft_task(batch.cell, true, task.id, str(batch.get("recipe_key", "")))
			if id >= 0:
				dependencies.append(id)
				created += 1
		task.dependencies = dependencies
	return created > 0 or policy_changed


func _dependency_supply() -> Dictionary:
	var supply: Dictionary = {}
	var products: Dictionary = {Catalog.BlockType.WOOD_PLANK: true, Catalog.BlockType.SWORD: true}
	for station_id: Catalog.BlockType in active_workstations.values():
		for recipe_key: String in _station_recipe_keys(station_id):
			var output := Catalog.craft_output_material(station_id, recipe_key)
			if output > Catalog.BlockType.AIR:
				products[output] = true
	var warehouse := _warehouse()
	if warehouse != null and warehouse.is_active():
		for key: String in Catalog.Economy.resource_keys():
			# Count physical byte IDs separately, including legacy aliases. The
			# resource registry supplies every extension without a fixed ceiling.
			for material_id: int in Catalog.Economy.resource(key).aliases:
				var material := material_id as Catalog.BlockType
				supply[material] = warehouse.available_count(INVALID_CELL, material)
	var debris := _world.get_node_or_null("Debris")
	if debris != null:
		for body: Node3D in debris.get_children():
			if body.is_queued_for_deletion() or body.get("picked_up") \
					or _loose_build_reservations.has(body.get_instance_id()):
				continue
			var material: Catalog.BlockType = body.get("material_id")
			if body.get("stored"):
				# Normalny stos jest zamrożony i został policzony powyżej.
				# Jawnie obudzony produkt nadal istnieje: nie dubluj produkcji.
				if products.has(material) and not body.sleeping \
						and warehouse != null and warehouse._stockpile_for(body) != INVALID_CELL:
					supply[material] = int(supply.get(material, 0)) + 1
				continue
			# Wynik już istnieje, choć Jolt jeszcze go nie uśpił. Nie wolno
			# zamówić następnej partii w czasie jego lotu lub transportu HAUL.
			if body.is_available() or products.has(material):
				supply[material] = int(supply.get(material, 0)) + 1
	# Produkt jest już wykonany, nawet gdy czeka na fizyczny slot puli.
	# Ten kredyt zapobiega dublowaniu auto-craftingu przy dużym zawaleniu.
	var queued_materials: Dictionary = _world.get_debris_pool().pending_material_counts()
	for material: Catalog.BlockType in queued_materials:
		if products.has(material):
			supply[material] = int(supply.get(material, 0)) + int(queued_materials[material])
	for worker: WorkerAI in _world.get_workers():
		# Po podniesieniu HAUL kończy zadanie źródłowe i czyści current_task.
		# Sam stan transportu zachowuje kredyt produktu do chwili odłożenia.
		if worker.carried_material > Catalog.BlockType.AIR and (worker.state == WorkerAI.State.HAULING \
				or worker.current_task.get("type", -1) == TaskType.HAUL):
			var material := worker.carried_material
			supply[material] = int(supply.get(material, 0)) + 1
	for task: Dictionary in tasks:
		if _is_crafting(task) and task.get("intent_active", true) and not task.get("consumed", false) and _work_target_exists(task):
			# Ręczne i automatyczne partie mają taki sam produkt. Rezerwacja
			# lub przerwanie pracy nie usuwa obietnicy wyniku tego samego ID.
			var recipe_key := str(task.get("recipe_key", ""))
			var material := Catalog.craft_output_material(task.station_id, recipe_key)
			supply[material] = int(supply.get(material, 0)) + Catalog.craft_output_count(task.station_id, recipe_key)
	return supply


func _plan_material(
	material: Catalog.BlockType, quantity: int, supply: Dictionary, planned: Array[Dictionary],
	near_cell: Vector3i, ancestors: Array[int]
) -> bool:
	var available := int(supply.get(material, 0))
	if available >= quantity:
		supply[material] = available - quantity
		return true
	# Receptury są jawne, a stos przodków blokuje cykle po dodaniu kolejnych.
	if material in ancestors:
		return false
	# Installed recipes, not a switch over fixed station IDs, resolve demand.
	# Mining and chopping remain deliberate orders unless a prefab explicitly
	# defines a production recipe for that resource.
	if material == Catalog.BlockType.SWORD and (_warehouse() == null or not _warehouse().is_active()):
		return false # Dotychczasowa receptura Kuźni korzysta z zapasu magazynu.
	var shortage := quantity - available
	for candidate: Dictionary in _production_candidates(material, near_cell):
		var station: Vector3i = candidate.cell
		var recipe_key: String = candidate.recipe_key
		var station_id := int(active_workstations[station]) as Catalog.BlockType
		var output := Catalog.craft_output_count(station_id, recipe_key)
		var batches := ceili(float(shortage) / output)
		if batches + planned.size() > 32:
			continue
		var trial := supply.duplicate()
		trial[material] = 0
		var children: Array[Dictionary] = []
		var chain: Array[int] = ancestors.duplicate()
		chain.append(material)
		var possible := true
		for input: int in Catalog.craft_inputs(station_id, recipe_key):
			if not _plan_material(input as Catalog.BlockType, batches, trial, children, station, chain):
				possible = false
				break
		if not possible:
			continue # Another prefab can supply the same output with a different recipe.
		trial[material] = int(trial.get(material, 0)) + batches * output - shortage
		supply.clear()
		supply.merge(trial)
		planned.append_array(children)
		for _batch in range(batches):
			planned.append({"cell": station, "recipe_key": recipe_key})
		return true
	return false


func _nearest_workstation(station_id: Catalog.BlockType, near_cell: Vector3i) -> Vector3i:
	var best := INVALID_CELL
	var distance := INF
	for cell: Vector3i in active_workstations:
		if int(active_workstations[cell]) != station_id:
			continue
		var squared := Vector3(cell).distance_squared_to(Vector3(near_cell))
		if squared < distance:
			best = cell
			distance = squared
	return best


func _nearest_production_station(material: Catalog.BlockType, near_cell: Vector3i) -> Vector3i:
	var stations := _production_stations(material, near_cell)
	return stations[0] if not stations.is_empty() else INVALID_CELL


func _production_stations(material: Catalog.BlockType, near_cell: Vector3i) -> Array[Vector3i]:
	var stations: Array[Vector3i] = []
	for candidate: Dictionary in _production_candidates(material, near_cell):
		if candidate.cell not in stations: stations.append(candidate.cell)
	return stations


func _station_recipe_keys(station_id: Catalog.BlockType) -> Array[String]:
	var keys := Catalog.craft_recipe_keys(station_id)
	if keys.is_empty(): keys.append("") # Legacy prefab-local crafting fields.
	return keys


func _production_candidates(material: Catalog.BlockType, near_cell: Vector3i) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for cell: Vector3i in active_workstations:
		var station_id := int(active_workstations[cell]) as Catalog.BlockType
		if not Catalog.is_functional(station_id): continue
		var keys := _station_recipe_keys(station_id)
		for index in range(keys.size()):
			var key := keys[index]
			if Catalog.craft_output_material(station_id, key) == material and Catalog.craft_output_count(station_id, key) > 0 and not Catalog.craft_inputs(station_id, key).is_empty():
				candidates.append({"cell":cell, "recipe_key":key, "order":index})
	candidates.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var a: Vector3i = first.cell
		var b: Vector3i = second.cell
		var a_distance := Vector3(a).distance_squared_to(Vector3(near_cell))
		var b_distance := Vector3(b).distance_squared_to(Vector3(near_cell))
		if not is_equal_approx(a_distance, b_distance):
			return a_distance < b_distance
		if a.x != b.x:
			return a.x < b.x
		if a.y != b.y:
			return a.y < b.y
		if a.z != b.z: return a.z < b.z
		return first.order < second.order)
	return candidates

func _heat_profile_matches(task: Dictionary) -> bool:
	var profile := Catalog.craft_heat_profile(task.station_id,str(task.get("recipe_key","")))
	return not task.has("heat_state") if profile.is_empty() else Heat.valid_for_profile(task.get("heat_state"),profile)

func _apply_heat_requirements(task: Dictionary) -> bool:
	if not task.has("heat_state"): return true
	if not _heat_profile_matches(task): return false
	var materials := Catalog.craft_inputs(task.station_id,str(task.get("recipe_key","")))
	var fuel := Catalog.craft_heat_fuel(task.station_id,str(task.get("recipe_key","")))
	for id: int in task.heat_state.spent_fuel_ids:
		var index := materials.find(fuel)
		if index < 0: return false
		materials.remove_at(index)
	_init_requirements(task,materials)
	return true

func begin_heat_burn(task_id: int,owner_id: int) -> bool:
	if not owns_task(task_id,owner_id) or not resources_ready(task_id,owner_id,Catalog.BlockType.AIR): return false
	for task: Dictionary in tasks:
		if task.id != task_id: continue
		if not task.has("heat_state") or not _heat_profile_matches(task) or not _work_target_exists(task):return false
		var fuel := Catalog.craft_heat_fuel(task.station_id,str(task.get("recipe_key","")))
		var index: int = task.delivered.find(fuel)
		if index < 0 or index >= task.delivered_resource_ids.size() or index >= task.inputs.size():return false
		var next := Heat.begin_burn(task.heat_state,task.delivered_resource_ids[index])
		if next.is_empty():return false
		# No signals or awaits: remove the exact paid ID from all refundable arrays
		# before committing its persistent spent receipt. No live object is spawned.
		task.requirements.remove_at(index)
		task.inputs.remove_at(index)
		task.delivered.remove_at(index)
		task.delivered_positions.remove_at(index)
		task.delivered_resource_ids.remove_at(index)
		task.input_index -= 1
		task.heat_state = next
		_sync_current_input(task)
		return true
	return false


func _heat_root_descriptor(parent_id:int) -> Dictionary:
	var visited: Dictionary = {}
	while parent_id >= 0 and visited.size() < 32:
		if visited.has(parent_id):return {}
		visited[parent_id] = true
		var parent: Dictionary = {}
		for row: Dictionary in tasks:
			if row.id == parent_id:parent = row;break
		if parent.is_empty():return {}
		if parent.has("heat_dependency"):return parent.heat_dependency.duplicate(true)
		if parent.get("automatic",false) and parent.get("dependency_of",-1) >= 0:
			parent_id = int(parent.dependency_of)
			continue
		if parent.has("policy_cell"):
			return {"kind":HeatDependency.POLICY,"id":_world.get_construction_id(parent.policy_cell),"cell":parent.policy_cell,"key":str(parent.get("recipe_key",""))}
		if parent.has("intent_id"):
			return {"kind":HeatDependency.INTENT,"id":int(parent.intent_id),"cell":Vector3i.ZERO,"key":""}
		if parent.type == TaskType.BUILD:
			return {"kind":HeatDependency.BLUEPRINT,"id":_world.get_construction_id(parent.target_cell,true),"cell":parent.target_cell,"key":""}
		if parent.type == TaskType.SUPPLY_RACK:
			var rack := get_supply_rack(parent)
			if rack != null:return {"kind":HeatDependency.RACK,"id":_world.get_entity_id(rack),"cell":rack.cell,"key":str(rack.loadout_key)}
		return {}
	return {}

func _heat_root_task(dependency:Dictionary) -> Dictionary:
	for row:Dictionary in tasks:
		match dependency.kind:
			HeatDependency.INTENT:
				if not row.has("heat_dependency") and int(row.get("intent_id",0)) == dependency.id:return row
			HeatDependency.POLICY:
				if row.get("policy_cell",INVALID_CELL) == dependency.cell and str(row.get("recipe_key","")) == dependency.key:return row
			HeatDependency.BLUEPRINT:
				if row.type == TaskType.BUILD and row.target_cell == dependency.cell:return row
			HeatDependency.RACK:
				if row.type == TaskType.SUPPLY_RACK:
					var rack := get_supply_rack(row)
					if rack != null and _world.existing_entity_id(rack) == dependency.id:return row
	return {}

func _heat_dependency_valid(task:Dictionary) -> bool:
	if not task.has("heat_dependency"):return true
	var dependency:Dictionary = task.heat_dependency
	if not HeatDependency.valid(dependency):return false
	match dependency.kind:
		HeatDependency.INTENT:
			var root := find_intent(dependency.id)
			return not root.is_empty() and not root.has("heat_dependency") and _intent_target_matches(root)
		HeatDependency.POLICY:
			var policy:Dictionary = production_policies.get(dependency.cell,{})
			if policy.is_empty() or policy.target_id != dependency.id or not _policy_target_matches(policy):return false
			var key := str(policy.get("recipe_key",Catalog.definition(_world.get_voxel_material(dependency.cell)).get("recipe_key","")))
			return key == dependency.key
		HeatDependency.BLUEPRINT:
			return _world.has_blueprint(dependency.cell) and _world.get_construction_id(dependency.cell,true) == dependency.id
		HeatDependency.RACK:
			var rack := _world.resolve_entity(dependency.id) as WeaponRack
			return rack != null and rack.is_available() and rack.needs_supply() and rack.cell == dependency.cell and rack.loadout_key == dependency.key
	return false

func _heat_dependency_enabled(dependency:Dictionary) -> bool:
	if dependency.kind == HeatDependency.INTENT:return bool(find_intent(dependency.id).get("intent_active",false))
	if dependency.kind == HeatDependency.POLICY:return bool(production_policies.get(dependency.cell,{}).get("active",false))
	return true

func _link_heat_dependencies() -> void:
	for task:Dictionary in tasks:
		if not task.has("heat_dependency") or not _heat_dependency_valid(task):continue
		var root := _heat_root_task(task.heat_dependency)
		task.dependency_of = int(root.get("id",-1))
		task.intent_active = _heat_dependency_enabled(task.heat_dependency)


func _policy_has_heat_dependency(cell:Vector3i,target_id:int,recipe_key:String) -> bool:
	for row:Dictionary in tasks:
		var dependency:Dictionary = row.get("heat_dependency",{})
		if dependency.get("kind",-1) == HeatDependency.POLICY and dependency.cell == cell and dependency.id == target_id and dependency.key == recipe_key:return true
	return false
