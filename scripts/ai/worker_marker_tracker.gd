class_name WorkerMarkerTracker
extends RefCounted
## Manages worker assignment to TaskMarker3D, mining drop tracking and zone transitions.
## WorkerAI retains actor state, locomotion, and public delegates.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Locomotion = preload("res://scripts/ai/agent_locomotion.gd")
const Tutorial = preload("res://scripts/system/tutorial_progress.gd")

static func assigned_marker(worker: WorkerAI) -> TaskMarker3D:
	var marker := worker._assigned_marker.get_ref() as TaskMarker3D if worker._assigned_marker != null else null
	return marker if is_instance_valid(marker) and marker.is_inside_tree() \
		and not marker.is_queued_for_deletion() else null


static func remember_landing_marker(worker: WorkerAI, marker: TaskMarker3D) -> void:
	worker._landing_marker = weakref(marker)
	worker._landing_marker_revision = marker.revision


static func landing_marker(worker: WorkerAI) -> TaskMarker3D:
	if worker._landing_marker == null or not worker.is_alive() or worker.role != WorkerAI.Role.CIVILIAN:
		return null
	var marker := worker._landing_marker.get_ref() as TaskMarker3D
	if not is_instance_valid(marker) or marker.is_queued_for_deletion() or not marker.is_inside_tree() \
			or marker.revision != worker._landing_marker_revision or marker._world != worker._world:
		return null
	return marker


static func resume_after_landing(worker: WorkerAI) -> bool:
	var marker := landing_marker(worker)
	worker._landing_marker = null
	# Rejoin through the usual capacity check. Poll for fresh work on the next AI tick.
	if marker == null or not worker.autonomy_enabled or worker.unit_order.kind != WorkerAI.Orders.Kind.AUTO \
			or not is_instance_valid(worker._tasks) or not worker._tasks.assign_marker(worker, marker):
		return false
	attach_marker(worker, marker)
	return true


static func attach_marker(worker: WorkerAI, marker: TaskMarker3D) -> void:
	if assigned_marker(worker) == marker:
		return
	worker._assigned_marker = weakref(marker)
	worker._marker_revision = marker.revision
	worker._marker_excluded_cells.clear()
	worker._marker_retry_time = 0.0
	marker.zone_changed.connect(worker._on_marker_zone_changed)
	marker.marker_removed.connect(worker._on_marker_removed)
	marker.completed.connect(worker._on_marker_removed)
	marker.allocation_changed.connect(worker._on_marker_allocation_changed)
	worker.status_changed.emit("Przydzielono do tunelu. Drążę od dostępnego frontu." if marker.task_type == TaskMarker3D.TaskType.TUNNEL else ("Przydzielono do strefy zbierania. Odnoszę luźne towary do magazynu." if marker.task_type == TaskMarker3D.TaskType.CLEANUP else ("Przydzielono do strefy ścinania. Ścinam drzewa i odnoszę kłody." if marker.task_type == TaskMarker3D.TaskType.FORESTRY else "Przydzielono do flagi kopalni. Kopię warstwami od góry.")))


static func release_marker_assignment(worker: WorkerAI) -> void:
	var marker := assigned_marker(worker)
	worker._assigned_marker = null
	worker._auto_marker_assignment = false
	worker._marker_navigation_waiting = false
	worker._marker_spawn_pending = false
	worker._marker_mine_task_id = -1
	worker._marker_revision = -1
	worker._marker_excluded_cells.clear()
	worker._marker_retry_time = 0.0
	if marker != null:
		if marker.zone_changed.is_connected(worker._on_marker_zone_changed):
			marker.zone_changed.disconnect(worker._on_marker_zone_changed)
		if marker.marker_removed.is_connected(worker._on_marker_removed):
			marker.marker_removed.disconnect(worker._on_marker_removed)
		if marker.completed.is_connected(worker._on_marker_removed):
			marker.completed.disconnect(worker._on_marker_removed)
		if marker.allocation_changed.is_connected(worker._on_marker_allocation_changed):
			marker.allocation_changed.disconnect(worker._on_marker_allocation_changed)
	if is_instance_valid(worker._tasks):
		worker._tasks.release_marker(worker)


static func cancel_marker_step(worker: WorkerAI, description := "") -> void:
	var held_cargo: bool = worker._marker_navigation_waiting and worker._marker_navigation_state == WorkerAI.State.HAULING and worker.carried_material > Catalog.BlockType.AIR
	worker._marker_spawn_pending = false
	worker._marker_navigation_waiting = false
	worker._marker_mine_task_id = -1
	if not worker.current_task.is_empty() and is_instance_valid(worker._tasks):
		worker._tasks.release_task(worker.current_task.id, worker.get_instance_id())
	worker.current_task = {}
	if is_instance_valid(worker._tasks):
		worker._tasks.release_marker_wait(worker)
	if held_cargo:
		worker.state = WorkerAI.State.IDLE
		worker._restored_cargo_pending = true
		return
	if worker.state == WorkerAI.State.HAULING and worker.carried_material > Catalog.BlockType.AIR:
		return
	worker.is_moving = false
	worker.velocity = Vector3.ZERO
	worker._path.clear()
	worker.state = WorkerAI.State.IDLE
	worker._work_time = 0.0
	worker._poll_time = 0.0
	if is_instance_valid(worker._feedback):
		worker._feedback.update_motion(false, 0.0)


static func on_marker_zone_changed(worker: WorkerAI, marker: TaskMarker3D, revision: int) -> void:
	if marker != assigned_marker(worker):
		return
	worker._marker_revision = revision
	worker._marker_excluded_cells.clear()
	worker._marker_retry_time = 0.0
	cancel_marker_step(worker)
	worker.status_changed.emit("Flaga przesunięta lub strefa zmieniona. Pobieram nowy cel.")


static func on_marker_allocation_changed(worker: WorkerAI, marker: TaskMarker3D) -> void:
	if marker != assigned_marker(worker) or marker.is_assigned(worker):
		return
	cancel_marker_step(worker)
	release_marker_assignment(worker)
	worker.status_changed.emit("Zwolniono przydział do flagi. Wracam do ogólnej kolejki.")


static func on_marker_removed(worker: WorkerAI, marker: TaskMarker3D) -> void:
	if marker != assigned_marker(worker):
		return
	cancel_marker_step(worker)
	release_marker_assignment(worker)
	worker.status_changed.emit("Zadanie flagi zakończone lub usunięte. Wracam do IDLE.")


static func wait_for_marker_storage(worker: WorkerAI) -> bool:
	if assigned_marker(worker) == null or worker.carried_material <= Catalog.BlockType.AIR \
		or not worker._world.get_warehouse().is_active() or worker._has_warehouse_capacity(worker.carried_material): return false
	hold_marker_navigation(worker)
	return true


static func hold_marker_navigation(worker: WorkerAI) -> void:
	if not worker._marker_navigation_waiting: worker._marker_navigation_state = worker.state
	worker._marker_navigation_waiting = true
	var support: Vector3i = Locomotion.support_cell(worker, worker._world)
	if support == Locomotion.INVALID:
		if worker.is_moving and Locomotion.allows_air_transition(worker, worker._world, worker._pathfinder, worker.current_cell, worker._segment_to, worker._at_anchor): return
		worker._enter_falling()
		return
	worker.is_moving = false
	worker.velocity = Vector3.ZERO
	worker._path.clear()
	worker._waypoints.clear()
	worker._waypoint_index = 0
	worker._path_index = 1
	worker.current_cell = support
	worker._segment_to = support
	worker._at_anchor = true
	worker._returning_to_anchor = false
	worker._contact_initialized = false
	worker._traffic_waiting = false
	worker._traffic_waited = 0.0
	worker._reset_movement_watchdog()
	worker.state = WorkerAI.State.MARKER_WAITING
	worker._poll_time = 0.0
	if worker._pathfinder._ordinary_pending:
		worker.status_changed.emit("Przejścia są przeliczane — zachowuję przydział, cel i towar.")
	elif worker.carried_material > Catalog.BlockType.AIR and not worker._has_warehouse_capacity(worker.carried_material):
		worker.status_changed.emit("Magazyny są pełne — zachowuję towar i przydział, czekam na miejsce.")
	else:
		worker.status_changed.emit("Przeliczam dojście do zachowanego celu flagi.")


static func resume_marker_navigation(worker: WorkerAI) -> void:
	var target := Vector3i(-1, -1, -1)
	if worker._marker_navigation_state == WorkerAI.State.HAULING and worker.carried_material > Catalog.BlockType.AIR:
		if worker._world.get_warehouse().is_active() and not worker._has_warehouse_capacity(worker.carried_material):
			return
		worker._warehouse = worker._select_warehouse(worker._planning_start(), worker.carried_material)
		if worker._warehouse.x >= 0: target = worker._warehouse_access()
	elif not worker.current_task.is_empty():
		target = worker._find_approach(worker.current_task)
	var resume_state: WorkerAI.State = worker._marker_navigation_state
	worker._marker_navigation_waiting = false
	worker.state = resume_state
	if target.x < 0 or not worker.move_to(target):
		worker.abort_task("Po przeliczeniu przejść cel flagi jest niedostępny.")


static func claim_marker_work(worker: WorkerAI) -> void:
	var marker := assigned_marker(worker)
	if marker == null:
		if worker.state == WorkerAI.State.MARKER_WAITING:
			worker._return_idle("Flaga niedostępna. Wracam do ogólnej kolejki.")
		return
	if not marker.is_assigned(worker) or worker.role != WorkerAI.Role.CIVILIAN or not worker.is_alive():
		on_marker_allocation_changed(worker, marker)
		return
	if worker._pathfinder._ordinary_pending:
		worker.state = WorkerAI.State.MARKER_WAITING
		return
	if worker._marker_spawn_pending:
		worker.state = WorkerAI.State.MARKER_WAITING
		return
	if worker._tasks.has_marker_resources(worker) and not worker._world.get_warehouse().is_active():
		worker._tasks.release_marker_wait(worker)
		worker.status_changed.emit("Brak magazynu — wydobyty materiał dostępny do budowy.")
	var hauling: Dictionary = worker._tasks.get_marker_haul(worker)
	if not hauling.is_empty():
		worker.current_task = hauling
		var resource: Variant = worker._tasks.get_resource(hauling)
		if resource != null and not worker._has_warehouse_capacity(int(resource.material_id) as Catalog.BlockType):
			worker.state = WorkerAI.State.MARKER_WAITING
			return
		var approach: Vector3i = worker._find_approach(hauling)
		if approach.x >= 0:
			worker.state = WorkerAI.State.MOVING_TO_TASK
			if worker.move_to(approach):
				worker.status_changed.emit("Flaga: zbieram własny urobek i odnoszę do magazynu.")
				return
		worker.abort_task("Urobek flagi lub magazyn jest nieosiągalny — zwalniam przydział.")
		return
	if worker._tasks.has_marker_resources(worker):
		worker.state = WorkerAI.State.MARKER_WAITING
		return
	worker._tasks.release_marker_wait(worker)
	marker = assigned_marker(worker)
	if marker == null:
		worker._return_idle("Kopalnia wykopana. Urobek odłożony w magazynie.")
		return
	if not marker.work_enabled:
		worker.state = WorkerAI.State.MARKER_WAITING
		return
	if worker._auto_marker_assignment and (marker.auto_workers == 0 or marker.get_assigned_worker_count() > marker.auto_workers):
		release_marker_assignment(worker)
		worker._return_idle("Cel automatycznej ekipy zmniejszony. Wracam do ogólnej kolejki.")
		return
	if worker._marker_retry_time <= 0.0:
		worker._marker_excluded_cells.clear()
		worker._marker_retry_time = 2.0
	for attempt in range(4):
		var task: Dictionary = worker._tasks.get_marker_task(worker, worker._marker_excluded_cells)
		if task.is_empty():
			if assigned_marker(worker) == null:
				worker._return_idle("Kopalnia wykopana. Wracam do ogólnej kolejki.")
				return
			if worker._auto_marker_assignment and (marker.task_type != TaskMarker3D.TaskType.TUNNEL or not marker._tunnel_scan.has(worker.get_instance_id())):
				worker._auto_marker_cooldowns[worker._world.get_entity_id(marker)] = worker.simulated_seconds + 5.0
				release_marker_assignment(worker)
				worker._return_idle("Strefa czeka na nowe cele. Wracam do ogólnej kolejki.")
				return
			if not worker._marker_excluded_cells.is_empty():
				if marker.task_type == TaskMarker3D.TaskType.TUNNEL:
					worker.state = WorkerAI.State.MARKER_WAITING
					return
				release_unreachable_marker(worker)
				return
			worker.state = WorkerAI.State.MARKER_WAITING
			return
		worker.current_task = task
		var approach: Vector3i = worker._find_approach(task)
		if approach.x >= 0:
			worker.state = WorkerAI.State.MOVING_TO_TASK
			if worker.move_to(approach):
				worker.status_changed.emit(("Tunel: idę drążyć %s." if marker.task_type == TaskMarker3D.TaskType.TUNNEL else ("Flaga: zbieram towar %s." if marker.task_type == TaskMarker3D.TaskType.CLEANUP else ("Flaga: idę ścinać drzewo %s." if marker.task_type == TaskMarker3D.TaskType.FORESTRY else "Flaga: idę kopać %s, od góry strefy."))) % task.target_cell)
				return
		worker._marker_excluded_cells.append(task.target_cell)
		worker._tasks.release_task(task.id, worker.get_instance_id())
		worker.current_task = {}
		worker.state = WorkerAI.State.MARKER_WAITING
	if marker.task_type == TaskMarker3D.TaskType.TUNNEL:
		worker.state = WorkerAI.State.MARKER_WAITING
	else:
		release_unreachable_marker(worker)


static func release_unreachable_marker(worker: WorkerAI) -> void:
	if worker._auto_marker_assignment and assigned_marker(worker) != null:
		worker._auto_marker_cooldowns[worker._world.get_entity_id(assigned_marker(worker))] = worker.simulated_seconds + 5.0
	cancel_marker_step(worker)
	release_marker_assignment(worker)
	worker._return_idle("Najwyższa warstwa kopalni jest niedostępna. Zwalniam przydział do flagi.")


static func finish_marker_mine(worker: WorkerAI) -> void:
	var marker := assigned_marker(worker)
	if marker == null or worker._tasks.get_marker_for_task(worker.current_task) != marker \
			or int(worker.current_task.get("marker_revision", -1)) != marker.revision:
		worker.abort_task("Flaga zmieniła strefę przed zakończeniem kopania.")
		return
	var cell: Vector3i = worker.current_task.target_cell
	worker._marker_revision = marker.revision
	worker._marker_mine_task_id = worker.current_task.id
	worker._tasks.begin_marker_drop_wait(worker, marker)
	worker._marker_spawn_pending = true
	worker.state = WorkerAI.State.MARKER_WAITING
	worker.current_task = {}
	if not worker._world.request_marker_mine(cell, worker, marker, worker._marker_mine_task_id):
		worker.abort_task("Nie można ukończyć kopania flagi — zlecenie zostało anulowane.")
		return
	worker.status_changed.emit("Flaga: wykopano. Czekam na fizyczny urobek.")


static func is_waiting_marker_drop(worker: WorkerAI, marker: TaskMarker3D, revision: int, task_id: int) -> bool:
	return worker.is_alive() and worker.role == WorkerAI.Role.CIVILIAN and worker.autonomy_enabled \
		and worker.state == WorkerAI.State.MARKER_WAITING and worker._marker_spawn_pending \
		and marker == assigned_marker(worker) and marker.is_assigned(worker) \
		and marker.revision == revision and worker._marker_revision == revision \
		and worker._marker_mine_task_id == task_id


static func on_marker_mining_finished(worker: WorkerAI, marker: TaskMarker3D, revision: int, task_id: int) -> void:
	if not is_waiting_marker_drop(worker, marker, revision, task_id):
		return
	worker._marker_spawn_pending = false
	worker._marker_mine_task_id = -1
	worker._world.record_tutorial_goal(worker, Tutorial.Goal.HARVEST)
