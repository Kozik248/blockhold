class_name WorkerAI
extends CharacterBody3D
var faction_id: int = Faction.Id.PLAYER

const Catalog = preload("res://scripts/block_catalog.gd")
const Equipment = preload("res://scripts/equipment_catalog.gd")
const Orders = preload("res://scripts/unit_order.gd")
const Tutorial = preload("res://scripts/tutorial_progress.gd")
var unit_order := Orders.create()
var _preserve_move_on_graph := false
var _traffic_retry := 0.0
var _traffic_waited := 0.0
var _traffic_waiting := false
var _traffic_resume_goal := Vector3i(-1,-1,-1)
var _traffic_yield_for := 0
var _traffic_yield_cell := Vector3i(-1,-1,-1)
var _traffic_yield_seen := false
var _order_retry := 0.0
## PoC ruchu po grafie. Origin = stopy; kapsułka zajmuje < 2 m wysokości.
## Ruch przez CharacterBody3D; wspólny motor schodów i swobodnego spadania.

signal movement_cancelled(reason: String)
signal destination_reached(cell: Vector3i)
signal status_changed(message: String)
signal health_changed(current: int, maximum: int)
signal role_changed(new_role: int)
signal died

const VisualFeedback = preload("res://scripts/unit_visual_feedback.gd")
const SpatialAudio = preload("res://scripts/audio_manager.gd")
const PollingSchedule = preload("res://scripts/ai_polling_schedule.gd")
const Locomotion = preload("res://scripts/agent_locomotion.gd")
const MOVEMENT_WATCHDOG_SECONDS := 1.0
const MOVEMENT_WATCHDOG_DISTANCE := 0.1

@export_range(0.1, 10.0) var move_speed := 1.5
@export var autonomy_enabled := false
@export var max_health := 100
@export var knight_damage := 25
@export var knight_attack_seconds := 1.5
@export var knight_sense_radius := 8.0
@export_range(1, 60, 1) var ai_tick_interval := 12
@export var kill_z := -30.0
@export_group("Visual feedback")
@export_range(0.0, 0.2, 0.005) var walk_bob_height := 0.065
@export_range(0.1, 6.0, 0.1) var walk_steps_per_second := 2.4
@export_range(0.0, 30.0, 1.0) var work_tilt_degrees := 12.0
@export_range(0.1, 2.0, 0.05) var work_cycle_seconds := 0.5

enum Role { CIVILIAN, KNIGHT }
enum State { IDLE, MOVING_TO_TASK, WORKING, HAULING, FETCHING_RESOURCE, FLEEING,
	EQUIPPING, GUARDING, INTERCEPTING, IN_COMBAT, DEAD, FALLING, MARKER_WAITING, DIRECT_MOVE }
var equipment_resource_id := 0
var role: Role = Role.CIVILIAN:
	set(value):
		role = value
		if role == Role.CIVILIAN: equipment_resource_id = 0
var health := 100
## Zaznaczenie i bezpośredni rozkaz są lokalnym stanem interfejsu, bez zapisu.
var is_selected := false
var _selection_visual: MeshInstance3D
var state: State = State.IDLE:
	set(value):
		state = value
		_sync_work_animation()
var _feedback: VisualFeedback
var current_task: Dictionary = {}
var carried_resource_id: int = 0
var carried_material: Catalog.BlockType = Catalog.BlockType.AIR:
	set(value):
		carried_material = value
		if value == Catalog.BlockType.AIR:
			carried_resource_id = 0
var _tasks: TaskManager
var _warehouse := Vector3i(-1, -1, -1)
var _build_pickup := Vector3i(-1, -1, -1)
var _poll_time := 0.0
var _work_time := 0.0
var _skipped_tasks: Dictionary = {}
var _retry_round_time := 0.0
var _carry_visual: MeshInstance3D
var _committing_build := false
var _chopping_tree := false
var _home_crystal: Node3D
var _threat_scan_time := 0.0
var _flee_retry_time := 0.0
var _panic_enemies: Dictionary = {} # WeakRef: panika trwa do zniknięcia zagrożenia.
var _equip_rack: WeakRef
var _knight_target: WeakRef
var _knight_scan_time := 0.0
var _intercept_time := 0.0
var _combat_time := 0.0

var current_cell := Vector3i.ZERO
var is_moving := false
var last_interrupt_reason := ""
var _pathfinder: VoxelPathfinder
var _world: Node3D
var _path: Array[Vector3i] = []
var _path_index := 1
var _waypoints: Array[Vector3] = []
var _waypoint_index := 0
var _segment_to := Vector3i.ZERO
var _at_anchor := true
var _returning_to_anchor := false
var _return_support := Vector3i.ZERO # Original live destination of a retraced step.
var _occupancy_revision := 0
var _restored_cargo_pending := false
var _restored_step_pending := false
var _ai_poll_slot := PollingSchedule.claim_slot()
var _selected_intercept_cell := Vector3i(-1, -1, -1)
var _contact_initialized := false
var _movement_watchdog_time := 0.0
var _movement_watchdog_position := Vector3.ZERO
## Przydział do flagi jest oddzielny od pojedynczego MINE/HAUL i ręczny.
## Nie zapisujemy rezerwacji: po odczycie ekipa czeka na nowy rozkaz PPM.
var _assigned_marker: WeakRef
var _auto_marker_assignment := false
var _auto_marker_cooldowns: Dictionary = {}
var _marker_revision := -1
var _marker_mine_task_id := -1
var _marker_spawn_pending := false
var _marker_navigation_waiting := false
var _marker_navigation_state: State = State.IDLE
var _marker_retry_time := 0.0
var _build_exit_cache: Dictionary = {}
var _build_access_failure: Dictionary = {} # Transient evidence from actual planning, never saved.
var _marker_excluded_cells: Array[Vector3i] = []
## Liczniki diagnostyczne; nie są częścią zapisu stanu gry.
var polling_metrics := {"task_polls": 0, "threat_scans": 0, "knight_scans": 0,
	"path_queries": 0, "intercept_plans": 0}


## Zapis zawiera fizyczny ładunek, ale nie zawiera zadania ani rezerwacji.
## Checkpoint obejmuje tylko rozpoczęty krok, aby odczyt nie teleportował
## jednostki ze środka schodka do środka poprzedniego kafelka.
func serialize() -> Dictionary:
	var record := {
		"position": global_position, "transform": global_transform,
		"cell": current_cell, "role": int(role), "health": health,
		"max_health": max_health, "carried_material": carried_material,
		"autonomy_enabled": autonomy_enabled,
		"falling": state == State.FALLING, "velocity": velocity,
		"segment": {
			"at_anchor": _at_anchor, "target": _segment_to,
			"waypoints": _waypoints.duplicate(), "waypoint_index": _waypoint_index,
			"returning": _returning_to_anchor, "return_support": _return_support,
		},
	}
	if carried_material > Catalog.BlockType.AIR:
		record.carried_resource_id = get_carried_resource_id()
	record.equipment_resource_id = get_equipment_resource_id()
	record.equipment_key = Equipment.key_for_role(role) if role == Role.KNIGHT and health > 0 else ""
	var order := unit_order.duplicate(true)
	if _traffic_resume_goal.x >= 0 and state == State.IDLE and order.kind == Orders.Kind.AUTO:
		order = Orders.create(Orders.Kind.MOVE,_traffic_resume_goal)
	if order.kind == Orders.Kind.ATTACK and not _valid_enemy(_world.resolve_entity(order.target_id)):
		order = Orders.create()
	record.unit_order = order
	return record


func get_equipment_resource_id() -> int:
	if role != Role.KNIGHT or health <= 0: return 0
	equipment_resource_id = _world.reserve_resource_id(equipment_resource_id)
	return equipment_resource_id


func get_carried_resource_id() -> int:
	if carried_material == Catalog.BlockType.AIR:
		return 0
	carried_resource_id = _world.reserve_resource_id(carried_resource_id)
	return carried_resource_id


## Wywołaj po configure/configure_tasks/configure_threats, przy zatrzymanej
## symulacji. Materiał pozostaje przypięty do kapsułki; po odczycie wróci
## do zwykłej logistyki, zamiast próbować wznowić nieistniejące zadanie.
func deserialize(data: Dictionary) -> void:
	clear_assignment()
	unit_order = data.get("unit_order", Orders.create()).duplicate(true)
	_order_retry = 0.0
	current_cell = data.get("cell", current_cell)
	_segment_to = current_cell
	max_health = maxi(1, int(data.get("max_health", max_health)))
	health = clampi(int(data.get("health", max_health)), 0, max_health)
	role = Role.KNIGHT if int(data.get("role", 0)) == Role.KNIGHT else Role.CIVILIAN
	equipment_resource_id = int(data.get("equipment_resource_id", 0)) if role == Role.KNIGHT and health > 0 else 0
	if role == Role.KNIGHT and health > 0: get_equipment_resource_id()
	autonomy_enabled = bool(data.get("autonomy_enabled", autonomy_enabled))
	var saved_transform: Transform3D = data.get("transform", global_transform)
	global_transform = saved_transform
	global_position = data.get("position", saved_transform.origin)
	velocity = Vector3.ZERO
	is_moving = false
	_path.clear()
	_waypoints.clear()
	_at_anchor = true
	_returning_to_anchor = false
	_occupancy_revision = _pathfinder.occupancy_revision
	carried_material = int(data.get("carried_material", Catalog.BlockType.AIR)) as Catalog.BlockType
	if not BlockCatalog.is_resource_material(carried_material):
		carried_material = Catalog.BlockType.AIR
	carried_resource_id = int(data.get("carried_resource_id", 0)) if carried_material > Catalog.BlockType.AIR else 0
	if carried_material > Catalog.BlockType.AIR:
		get_carried_resource_id()
	_restored_cargo_pending = carried_material > Catalog.BlockType.AIR
	if carried_material > Catalog.BlockType.AIR and is_instance_valid(_carry_visual):
		_show_carried_resource()
	_apply_role_visual()
	visible = health > 0
	state = State.GUARDING if role == Role.KNIGHT else State.IDLE
	if health == 0:
		state = State.DEAD
	_restore_step(data.get("segment", {}))
	_contact_initialized = false
	if bool(data.get("falling", false)) and health > 0:
		state = State.FALLING
		velocity.y = minf(0.0, Vector3(data.get("velocity", Vector3.ZERO)).y)
		is_moving = false
		_path.clear()
		_waypoints.clear()
		_at_anchor = true
		_restored_step_pending = false
	_poll_time = 0.0
	role_changed.emit(role)
	health_changed.emit(health, max_health)


func _restore_step(segment: Dictionary) -> void:
	_restored_step_pending = false
	if health == 0 or bool(segment.get("at_anchor", true)):
		return
	var points: Array = segment.get("waypoints", [])
	var index := int(segment.get("waypoint_index", 0))
	var target: Vector3i = segment.get("target", current_cell)
	if points.is_empty() or index < 0 or index >= points.size():
		return
	_at_anchor = false
	_segment_to = target
	_returning_to_anchor = bool(segment.get("returning", false))
	_return_support = segment.get("return_support", target)
	_waypoints.assign(points)
	_waypoint_index = index
	if not _returning_to_anchor and not _pathfinder.can_step(current_cell, target, true):
		# Zapis może utrwalić anulowany krok. Cofamy tylko faktycznie przebyty
		# fragment, tą samą drogą co przy zajęciu palety podczas marszu.
		if not _pathfinder._is_walkable_support(current_cell):
			return
		var reverse: Array[Vector3] = []
		for i in range(index - 1, -1, -1):
			reverse.append(_waypoints[i])
		reverse.append(_world.to_global(_pathfinder.surface_position(current_cell)))
		_waypoints = reverse
		_waypoint_index = 0
		_return_support = target
		_segment_to = current_cell
		_returning_to_anchor = true
	_path.assign([current_cell] if _returning_to_anchor else [current_cell, _segment_to])
	_path_index = 0 if _returning_to_anchor else 1
	is_moving = true
	_restored_step_pending = true


func _recover_restored_cargo() -> void:
	if _pathfinder._ordinary_pending: return # Zachowaj ładunek, gdy przejścia jeszcze nie przyjmują A*.
	_restored_cargo_pending = false
	if carried_material <= Catalog.BlockType.AIR:
		return
	if role == Role.KNIGHT:
		abort_task("Odzyskany ładunek odkładam przed powrotem do obrony.")
		return
	_warehouse = _select_warehouse(_planning_start(), carried_material)
	if _warehouse.x < 0:
		if assigned_marker() != null:
			state = State.HAULING
			if _wait_for_marker_storage(): return
			if not _world.get_warehouse().is_active():
				# Bootstrap: make the exact old cargo available to global BUILD,
				# retaining the restored crew rather than aborting its intent.
				var material := carried_material
				var logical_id := get_carried_resource_id()
				carried_material = Catalog.BlockType.AIR
				carried_resource_id = 0
				_world.spawn_resource_with_id(material, global_position + Vector3.UP * 0.4, logical_id)
				_carry_visual.hide()
				state = State.MARKER_WAITING
				_poll_time = 0.5
				return
		abort_task("Odczyt: brak wolnego magazynu — odkładam zachowany ładunek.")
		return
	state = State.HAULING
	if not move_to(_warehouse_access()):
		abort_task("Odczyt: droga do magazynu niedostępna — odkładam ładunek.")


func _ready() -> void:
	_feedback = VisualFeedback.new()
	_feedback.name = "VisualFeedback"
	add_child(_feedback)
	_feedback.configure(self)
	_feedback.work_stroke.connect(_on_work_stroke)
	_create_selection_indicator()
	_sync_work_animation()


func _create_selection_indicator() -> void:
	# Osobny rodzic chroni pierścień przed bobbingiem i pochyleniem modeli
	# w UnitVisualFeedback. Nie dodajemy ani kolidera, ani maski nawigacji.
	var holder := Node3D.new()
	holder.name = "SelectionIndicator"
	add_child(holder)
	_selection_visual = MeshInstance3D.new()
	_selection_visual.name = "Ring"
	holder.add_child(_selection_visual)
	_selection_visual.position.y = 0.025
	_selection_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vertices := PackedVector3Array()
	const SEGMENTS := 48
	for i in range(SEGMENTS):
		var a := Vector3(cos(TAU * i / SEGMENTS), 0, sin(TAU * i / SEGMENTS))
		var b := Vector3(cos(TAU * (i + 1) / SEGMENTS), 0, sin(TAU * (i + 1) / SEGMENTS))
		vertices.append_array(PackedVector3Array([a * 0.37, a * 0.44, b * 0.44,
			a * 0.37, b * 0.44, b * 0.37]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 0.86, 0.12)
	mesh.surface_set_material(0, material)
	_selection_visual.mesh = mesh
	_selection_visual.visible = is_selected


func set_selected(value: bool) -> void:
	is_selected = value and is_alive()
	if is_instance_valid(_selection_visual):
		_selection_visual.visible = is_selected


## Rozkaz RTS zastępuje zadanie, flagę, przezbrajanie, panikę i walkę.
## move_to zachowuje już rozpoczęty fizyczny krok, więc nowy rozkaz nie
## teleportuje jednostki ani nie omija schodów/ścian. False = brak drogi
## lub jednostka martwa/spadająca; anulowane zadanie nie zostaje wznowione.
func command_direct_move(target_cell: Vector3i) -> bool:
	if not is_alive() or state == State.FALLING or not is_instance_valid(_world) \
			or not is_instance_valid(_pathfinder):
		return false
	# Także pracownik sterowany ręcznie, bez configure_tasks, musi zwolnić
	# DIRECT_MOVE przy zmianie grafu lub utracie podłoża.
	if not movement_cancelled.is_connected(abort_task):
		movement_cancelled.connect(abort_task)
	abort_task("Rozkaz gracza — przerywam pracę i odkładam ładunek.")
	_panic_enemies.clear()
	_threat_scan_time = 0.0
	_flee_retry_time = 0.0
	_intercept_time = 0.0
	_selected_intercept_cell = Vector3i(-1, -1, -1)
	_work_time = 0.0
	_warehouse = Vector3i(-1, -1, -1)
	_build_pickup = Vector3i(-1, -1, -1)
	state = State.DIRECT_MOVE
	unit_order = Orders.create(Orders.Kind.MOVE, target_cell)
	if not move_to(target_cell):
		unit_order = Orders.create()
		state = State.IDLE
		_poll_time = 0.5
		status_changed.emit("Rozkaz ruchu: cel niedostępny.")
		return false
	if state == State.DIRECT_MOVE:
		status_changed.emit("DIRECT_MOVE: idę do %s." % target_cell)
	return true


## PPM na flagę przełącza cywila z logistyki/ruchu do jej podzadań.
## Walidacja PRZED abort_task chroni stary rozkaz przed kliknięciem martwej,
## obcej lub usuwanej flagi. Rozpoczęty krok nadal kończy motor move_to.
func command_assign_marker(marker: TaskMarker3D) -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_alive() \
			or role != Role.CIVILIAN or state == State.FALLING \
			or not is_instance_valid(_world) or not is_instance_valid(_pathfinder) \
			or not is_instance_valid(_tasks) or not is_instance_valid(marker) \
			or not marker.is_inside_tree() or marker.is_queued_for_deletion() \
			or marker._world != _world or marker._manager != _tasks \
			or marker not in _tasks.get_markers():
		return false
	if assigned_marker() == marker:
		_auto_marker_assignment = false # Ręczny PPM przejmuje już przypisanego cywila.
		return true
	if not marker.can_accept_workers([self]): return false
	abort_task("Rozkaz flagi — przerywam pracę i odkładam ładunek.")
	unit_order = Orders.create()
	_panic_enemies.clear()
	_threat_scan_time = 0.0
	_flee_retry_time = 0.0
	_intercept_time = 0.0
	_selected_intercept_cell = Vector3i(-1, -1, -1)
	_work_time = 0.0
	_warehouse = Vector3i(-1, -1, -1)
	_build_pickup = Vector3i(-1, -1, -1)
	state = State.IDLE
	_poll_time = 0.0
	if not _tasks.assign_marker(self, marker):
		return false
	_attach_marker(marker)
	# Ręczny rozkaz włącza pełny cykl MINE -> własny HAUL także dla jednostki,
	# której autonomia była wyłączona przed zaznaczeniem przez gracza.
	autonomy_enabled = true
	_claim_marker_work()
	return assigned_marker() == marker


func command_stop() -> bool:
	if not is_alive() or state == State.FALLING:
		return false
	var anchor := _planning_start()
	command_direct_move(anchor) # Kończymy rozpoczęty krok, zamiast teleportować.
	unit_order = Orders.create(Orders.Kind.STOP, anchor)
	status_changed.emit("STOP: czekam na nowy rozkaz.")
	return true


func command_defend(anchor: Vector3i) -> bool:
	if role != Role.KNIGHT or not command_direct_move(anchor):
		return false
	unit_order = Orders.create(Orders.Kind.DEFEND, anchor)
	_world.record_tutorial_goal(self, Tutorial.Goal.DEFENSE)
	status_changed.emit("Obrona: pilnuję punktu %s." % anchor)
	return true


func command_attack(enemy: Node3D) -> bool:
	if not is_alive() or state == State.FALLING or role != Role.KNIGHT or not _valid_enemy(enemy):
		return false
	if _find_intercept_cell(enemy).x < 0 and not CombatRules.can_melee(self, enemy):
		status_changed.emit("Cel ataku jest niedostępny.")
		return false
	command_stop()
	unit_order = Orders.create(Orders.Kind.ATTACK, Vector3i.ZERO, _world.get_entity_id(enemy))
	return true


func command_attack_move(target: Vector3i) -> bool:
	if role != Role.KNIGHT or not command_direct_move(target):
		return false
	unit_order = Orders.create(Orders.Kind.ATTACK_MOVE, target)
	return true


func command_return_work() -> bool:
	if not is_alive() or state == State.FALLING:
		return false
	var returning_sword := role == Role.KNIGHT
	var item_id := get_equipment_resource_id() if returning_sword else 0
	var item_material := Equipment.material_for(Equipment.key_for_role(role)) as Catalog.BlockType
	var sword_position := Vector3.ZERO
	if returning_sword:
		var positions: Array[Vector3] = _world._craft_output_positions(_planning_start(), 1, item_material)
		if positions.is_empty():
			status_changed.emit("Brak wolnego miejsca na odłożenie miecza. Zmień pozycję i spróbuj ponownie.")
			return false
		sword_position = positions[0]
	role = Role.CIVILIAN # Wyposażenie opuszcza klasę PRZED publikacją zasobu.
	unit_order = Orders.create()
	if returning_sword:
		_world.spawn_resource_with_id(item_material, sword_position, item_id)
	command_stop()
	unit_order = Orders.create()
	autonomy_enabled = true
	_apply_role_visual()
	if returning_sword:
		role_changed.emit(role)
	status_changed.emit("Wracam do pracy; odłożony miecz można ponownie dostarczyć do stojaka.")
	return true


func _inside_defense(enemy: Node3D) -> bool:
	var point := _world.to_global(_pathfinder.surface_position(unit_order.cell))
	return _valid_enemy(enemy) and point.distance_squared_to(enemy.global_position) <= Orders.DEFEND_RADIUS * Orders.DEFEND_RADIUS


func _tick_unit_order(delta: float) -> bool:
	_order_retry = maxf(0.0, _order_retry - delta)
	match int(unit_order.kind):
		Orders.Kind.AUTO:
			return false
		Orders.Kind.STOP:
			return true
		Orders.Kind.MOVE:
			if _pathfinder._ordinary_pending: return true
			if is_moving:
				return true
			if current_cell == unit_order.cell:
				unit_order = Orders.create()
				return false
			if _order_retry <= 0.0:
				_order_retry = 0.5
				state = State.DIRECT_MOVE
				move_to(unit_order.cell)
			return true
		Orders.Kind.ATTACK:
			var enemy := _world.resolve_entity(unit_order.target_id) as Node3D
			if not _valid_enemy(enemy):
				unit_order = Orders.create()
				_knight_target = null
				return false
			if state == State.DIRECT_MOVE and is_moving:
				return true # Najpierw kończymy bezpieczny krok po STOP.
			_knight_target = weakref(enemy)
			_tick_knight(delta)
			return true
		Orders.Kind.DEFEND:
			if state == State.DIRECT_MOVE and is_moving:
				return true
			var enemy := _knight_target.get_ref() as Node3D if _knight_target != null else null
			if not _inside_defense(enemy):
				_knight_target = null
				if state in [State.INTERCEPTING, State.IN_COMBAT]:
					_stop_combat_route()
					state = State.GUARDING
				if current_cell != unit_order.cell:
					if _order_retry <= 0.0:
						_order_retry = 0.5
						state = State.DIRECT_MOVE
						move_to(unit_order.cell)
					return true
			_tick_knight(delta)
			return true
		Orders.Kind.ATTACK_MOVE:
			var enemy := _knight_target.get_ref() as Node3D if _knight_target != null else null
			if not _valid_enemy(enemy):
				_knight_target = null
				_knight_scan_time -= delta
				if _knight_scan_time <= 0.0 and _heavy_poll_ready():
					_knight_scan_time = 0.5
					enemy = _select_enemy()
			if _valid_enemy(enemy):
				_knight_target = weakref(enemy)
				_tick_knight(delta)
				return true
			if state in [State.INTERCEPTING, State.IN_COMBAT]:
				_stop_combat_route()
				state = State.GUARDING
			if is_moving:
				return true
			if current_cell == unit_order.cell:
				unit_order = Orders.create(Orders.Kind.DEFEND, unit_order.cell)
				return true
			if _order_retry <= 0.0:
				_order_retry = 0.5
				state = State.DIRECT_MOVE
				move_to(unit_order.cell)
			return true
	return false


func _on_work_stroke() -> void:
	if state != State.WORKING or is_moving or not is_alive() or current_task.is_empty() \
			or not is_instance_valid(_world) or not _world.has_method("play_world_sound"):
		return
	var kind := ""
	match current_task.get("type", -1):
		TaskManager.TaskType.MINE, TaskManager.TaskType.DECONSTRUCT: kind = SpatialAudio.MINE_STONE
		TaskManager.TaskType.CHOP_TREE: kind = SpatialAudio.CHOP_WOOD
		_: return # Budowa brzmi dopiero po commit, nie przy samym planowaniu.
	var target: Vector3i = current_task.get("target_cell", current_cell)
	_world.play_world_sound(kind, _world.to_global(Vector3(target) + Vector3.ONE * 0.5))


func _sync_work_animation() -> void:
	if is_instance_valid(_feedback):
		_feedback.bob_height = walk_bob_height
		_feedback.steps_per_second = walk_steps_per_second
		_feedback.work_angle_degrees = work_tilt_degrees
		_feedback.work_cycle_seconds = work_cycle_seconds
		var working := state == State.WORKING and not is_moving and is_alive()
		if working and is_instance_valid(_tasks):
			var marker := _tasks.get_marker_for_task(current_task)
			if marker != null and (not marker.work_enabled or _pathfinder._ordinary_pending): working = false
		_feedback.set_working(working)


func _update_visual_feedback(delta: float, advanced: bool) -> void:
	_sync_work_animation()
	_feedback.update_motion(is_moving and advanced, delta)


func configure(pathfinder: VoxelPathfinder, world: Node3D) -> void:
	if is_instance_valid(_pathfinder):
		_pathfinder.graph_changed.disconnect(_on_graph_changed)
	if is_instance_valid(_world) and _world.has_signal("blueprints_changed") \
			and _world.is_connected("blueprints_changed", _on_blueprints_changed):
		_world.disconnect("blueprints_changed", _on_blueprints_changed)
	_pathfinder = pathfinder
	_world = world
	if _world.has_method("get_entity_id"):
		_world.get_entity_id(self)
	_occupancy_revision = _pathfinder.occupancy_revision
	_pathfinder.graph_changed.connect(_on_graph_changed)
	if _world.has_signal("blueprints_changed"):
		_world.connect("blueprints_changed", _on_blueprints_changed)
	add_to_group("voxel_workers")
	# Menedżer świata (priorytet 0) aktualizuje graf PRZED ruchem pracownika.
	process_physics_priority = 10
	Locomotion.configure(self)
	_contact_initialized = false


func reset_to(cell: Vector3i) -> bool:
	unit_order = Orders.create()
	clear_assignment() # Reset mapy usuwa też ładunek; nie tworzy nowego dropu.
	role = Role.CIVILIAN
	health = max_health
	_apply_role_visual()
	role_changed.emit(role)
	health_changed.emit(health, max_health)
	# Jawny spawn/reset to jedyne miejsce, które teleportuje pracownika.
	is_moving = false
	velocity = Vector3.ZERO
	_contact_initialized = false
	_path.clear()
	_waypoints.clear()
	_at_anchor = true
	_returning_to_anchor = false
	last_interrupt_reason = ""
	if _pathfinder == null or not _pathfinder.is_walkable(cell):
		visible = false
		return false
	current_cell = cell
	_segment_to = cell
	global_position = _world.to_global(_pathfinder.surface_position(cell))
	visible = true
	status_changed.emit("Gotowy. PPM na złoty blok wyznacza cel.")
	return true


func move_to(target_cell: Vector3i) -> bool:
	if _pathfinder == null or not is_alive() or state == State.FALLING:
		return false
	# Zmiana rozkazu w połowie kroku zachowuje rozpoczęty odcinek.
	# Nie szukamy 'najbliższego' punktu po drugiej stronie ściany/przepaści.
	var start := current_cell
	if not _at_anchor and not _returning_to_anchor:
		if not _pathfinder.can_step(current_cell, _segment_to, true):
			status_changed.emit("Brak podparcia rozpoczętego kroku. Home: reset.")
			return false
		start = _segment_to
	polling_metrics.path_queries += 1
	var route := _pathfinder.find_path_from_occupied_start(start, target_cell)
	if route.is_empty():
		status_changed.emit("Cel niedostępny. Poprzedni rozkaz pozostaje bez zmian.")
		return false
	if not _at_anchor and not _returning_to_anchor:
		route.push_front(current_cell)
	_path = route
	_path_index = 0 if _returning_to_anchor else 1
	_reset_movement_watchdog()
	last_interrupt_reason = ""
	if _path.size() == 1 and not _returning_to_anchor:
		_finish()
		return true
	is_moving = true
	if _at_anchor:
		_begin_segment(_path[_path_index])
	status_changed.emit("Idę do %s. LPM na schodek przerywa drogę." % target_cell)
	return true


func traffic_yield_to(route: Array[Vector3i], requester: WorkerAI, lease_cell := Vector3i(-1,-1,-1)) -> bool:
	if not _at_anchor or route.size() < 2 or route[0] != current_cell or _traffic_resume_goal.x >= 0: return false
	if _path.is_empty() and (state != State.IDLE or is_moving): return false
	_traffic_resume_goal = _path.back() if not _path.is_empty() else current_cell
	_traffic_yield_for = _world.get_entity_id(requester)
	_traffic_yield_cell = lease_cell if lease_cell.x >= 0 else current_cell
	_traffic_yield_seen = false
	_traffic_retry = 0.0
	_traffic_waited = 0.0
	_traffic_waiting = false
	return _follow_traffic_route(route)

func _follow_traffic_route(route: Array[Vector3i]) -> bool:
	if route.is_empty() or route[0] != current_cell: return false
	_path = route.duplicate()
	_path_index = 1
	_reset_movement_watchdog()
	if route.size() == 1:
		_finish()
	else:
		is_moving = true
		_begin_segment(_path[1])
	return true

func _clear_traffic_yield() -> void:
	_traffic_resume_goal = Vector3i(-1,-1,-1)
	_traffic_yield_for = 0
	_traffic_yield_cell = Vector3i(-1,-1,-1)
	_traffic_yield_seen = false

func _traffic_yield_released() -> bool:
	var requester := _world.resolve_entity(_traffic_yield_for) as WorkerAI
	if requester == null or not requester.is_alive(): return true
	if requester.current_cell == _traffic_yield_cell or not requester._at_anchor and requester._segment_to == _traffic_yield_cell:
		_traffic_yield_seen = true
		if not requester.is_moving and requester.unit_order.kind != Orders.Kind.STOP:
			return not _pathfinder.find_path_avoiding_cells(current_cell,_traffic_resume_goal,[requester.current_cell]).is_empty()
		return false
	if _traffic_yield_seen or not requester.is_moving: return true
	var index := requester._path.find(_traffic_yield_cell)
	return index < 0 or index < requester._path_index

func _begin_segment(next_cell: Vector3i) -> bool:
	if _marker_navigation_waiting:
		_hold_marker_navigation()
		return false
	var points := _pathfinder.transition_waypoints(current_cell, next_cell, true)
	if points.is_empty():
		# A sliced graph rebuild can pause new steps; it cannot complete one.
		_waypoints.clear()
		_waypoint_index = 0
		return false
	if _traffic_retry > 0.0: return false
	if not _world.worker_traffic.request_step(self, next_cell):
		if _traffic_resume_goal.x >= 0 and not _at_anchor: return true
		_traffic_waiting = true
		_traffic_retry = 0.2
		if _traffic_waited >= 0.5 and not _path.is_empty():
			var detour: Array[Vector3i] = _world.worker_traffic.detour(self, _path.back(), next_cell)
			_traffic_waited = 0.0
			if detour.size() > 1:
				_path = detour
				_path_index = 1
				_traffic_retry = 0.0
				return _begin_segment(_path[1])
			_world.worker_traffic.request_step(self, next_cell, true)
			if _traffic_resume_goal.x >= 0 and not _at_anchor: return true
		return false
	_traffic_waiting = false
	_traffic_waited = 0.0
	_traffic_retry = 0.0
	_segment_to = next_cell
	_at_anchor = false
	_waypoints.clear()
	_waypoint_index = 0
	# Pathfinder odpowiada za rzeczywistą geometrię stopni i zwykłych bloków.
	for waypoint in points:
		_waypoints.append(_world.to_global(waypoint))
	return true


func _physics_process(delta: float) -> void:
	_traffic_retry = maxf(0.0, _traffic_retry - delta)
	if _traffic_waiting: _traffic_waited += delta
	if not is_alive() or delta <= 0.0 or not is_instance_valid(_world) or not is_instance_valid(_pathfinder):
		if is_instance_valid(_feedback):
			_feedback.reset_pose()
		return
	if global_position.y < kill_z:
		_die("Pracownik wpadł w przepaść.")
		return
	var previous := global_position
	var support := Locomotion.support_cell(self, _world)
	var controlled_step := is_moving and Locomotion.allows_air_transition(
		self, _world, _pathfinder, current_cell, _segment_to, _at_anchor)
	if state != State.FALLING and not controlled_step \
			and (support == Locomotion.INVALID or (_contact_initialized and not is_on_floor())):
		_enter_falling()
	if state == State.FALLING:
		# Ładunek odczytany z zapisu w powietrzu też musi wrócić do fizyki.
		if carried_material > Catalog.BlockType.AIR:
			var saved_y := velocity.y
			abort_task("Spadam — upuszczam ładunek.")
			state = State.FALLING
			velocity.y = saved_y
		Locomotion.tick_falling(self, delta)
		_contact_initialized = true
		if global_position.y < kill_z:
			_die("Pracownik wpadł w przepaść.")
		elif is_on_floor():
			var landing := Locomotion.support_cell(self, _world)
			if landing != Locomotion.INVALID:
				_recover_landing(landing)
		_update_visual_feedback(delta, false)
		return
	if _tick_movement_watchdog(delta):
		Locomotion.tick_idle(self, delta)
		_update_visual_feedback(delta, false)
		return
	if _traffic_resume_goal.x >= 0 and not is_moving:
		if autonomy_enabled and role == Role.CIVILIAN and unit_order.kind == Orders.Kind.AUTO:
			_scan_threats(delta)
		if _traffic_resume_goal.x >= 0:
			if _traffic_retry <= 0.0 and not current_task.is_empty() and not _tasks.owns_task(current_task.id,get_instance_id()):
				abort_task("Zlecenie anulowano podczas ustępowania — odkładam ładunek.")
				return
			if _traffic_retry <= 0.0 and _traffic_yield_released():
				var goal := _traffic_resume_goal
				var recipient := _world.resolve_entity(_traffic_yield_for) as WorkerAI
				var route: Array[Vector3i] = []
				if recipient != null:
					var terminal: Vector3i = recipient._path.back() if not recipient._path.is_empty() else recipient.current_cell
					route = _pathfinder.find_path_avoiding_cells(current_cell,goal,[terminal])
				_clear_traffic_yield()
				_traffic_waiting = false
				_traffic_waited = 0.0
				_traffic_retry = 0.0
				var resumed := _follow_traffic_route(route) if not route.is_empty() else move_to(goal)
				if not resumed:
					_traffic_resume_goal = goal
					_traffic_waiting = true
					_traffic_retry = 0.2
			if not is_moving:
				Locomotion.tick_idle(self,delta)
				_update_visual_feedback(delta,false)
				return
	var manual_order := false
	if _traffic_resume_goal.x < 0 and not _restored_step_pending and (not controlled_step or is_on_floor()):
		manual_order = _tick_unit_order(delta)
	if autonomy_enabled and not manual_order and not _restored_step_pending and state != State.DIRECT_MOVE:
		if _restored_cargo_pending and not is_moving:
			_recover_restored_cargo()
		if role == Role.KNIGHT:
			# Don't cancel a riser halfway through to attack in midair.
			if not controlled_step or is_on_floor():
				_tick_knight(delta)
		elif is_instance_valid(_tasks):
			_scan_threats(delta)
			if _traffic_resume_goal.x < 0: _tick_brain(delta)
	if not is_moving:
		Locomotion.tick_idle(self, delta)
		_contact_initialized = true
		_update_visual_feedback(delta, false)
		return
	if _at_anchor and not _begin_segment(_path[_path_index]):
		Locomotion.tick_idle(self, delta)
		_contact_initialized = true
		_update_visual_feedback(delta, false)
		return
	var motion := Locomotion.advance_waypoints(self, _world, _pathfinder, current_cell,
		_segment_to, _waypoints, _waypoint_index, move_speed, delta)
	_contact_initialized = true
	_waypoint_index = motion.index
	if motion.falling:
		_enter_falling()
	elif _waypoint_index >= _waypoints.size():
		current_cell = _segment_to
		_at_anchor = true
		_returning_to_anchor = false
		_path_index += 1
		if _path_index >= _path.size():
			_finish()
		else:
			_begin_segment(_path[_path_index])
	_update_visual_feedback(delta, not global_position.is_equal_approx(previous))
	if global_position.y < kill_z:
		_die("Pracownik wpadł w przepaść.")


func _reset_movement_watchdog() -> void:
	_movement_watchdog_time = 0.0
	_movement_watchdog_position = global_position


func _tick_movement_watchdog(delta: float) -> bool:
	# Transport i dojście po składnik mogą utknąć tak samo jak marsz na budowę.
	if not is_moving or _traffic_waiting or state not in [State.MOVING_TO_TASK, State.FETCHING_RESOURCE, State.HAULING]:
		_reset_movement_watchdog()
		return false
	# Tolerancja jest taka sama jak w motorze ruchu. Zablokowanie tuż PRZED
	# końcem trasy nadal musi być wykrywane, dopóki motor nie osiągnie celu.
	if not _path.is_empty() and global_position.distance_to(
			_world.to_global(_pathfinder.surface_position(_path.back()))) <= Locomotion.ARRIVAL_EPSILON:
		_reset_movement_watchdog()
		return false
	_movement_watchdog_time += delta
	if _movement_watchdog_time < MOVEMENT_WATCHDOG_SECONDS:
		return false
	var distance := global_position.distance_to(_movement_watchdog_position)
	# Zachowaj możliwość legalnego marszu również przy minimalnym move_speed.
	var minimum_progress := minf(MOVEMENT_WATCHDOG_DISTANCE, move_speed * 0.5)
	_reset_movement_watchdog()
	if distance >= minimum_progress:
		return false
	_cancel_blocked_movement("Zaciąłem się!")
	return true


func _cancel_blocked_movement(reason: String) -> void:
	# configure_tasks łączy sygnał z abort_task: zwolnienie zadania, materiałów
	# i flagi oraz jeden fizyczny drop. Standalone agent też musi się zatrzymać.
	if movement_cancelled.is_connected(abort_task):
		movement_cancelled.emit(reason)
	else:
		abort_task(reason)
		movement_cancelled.emit(reason)
	_waypoints.clear()
	_waypoint_index = 0
	_path_index = 1
	_returning_to_anchor = false
	_at_anchor = true
	# Porzucony półkrok nie może zostać początkiem nowej ścieżki. Odczytujemy
	# rzeczywistą podporę bez teleportowania kapsułki do poprzedniej kotwicy.
	var support := Locomotion.support_cell(self, _world)
	if support != Locomotion.INVALID:
		current_cell = support
		_segment_to = support
	else:
		state = State.FALLING


func _enter_falling() -> void:
	if state == State.FALLING or not is_alive():
		return
	var falling_y := minf(velocity.y, 0.0)
	var reason := "Utrata podłoża — spadam i porzucam zadanie."
	if movement_cancelled.is_connected(abort_task):
		movement_cancelled.emit(reason)
	else:
		abort_task(reason)
		movement_cancelled.emit(reason)
	_waypoints.clear()
	_waypoint_index = 0
	_at_anchor = true
	_returning_to_anchor = false
	state = State.FALLING
	velocity = Vector3(0, falling_y, 0)


func _recover_landing(cell: Vector3i) -> void:
	current_cell = cell
	_segment_to = cell
	_at_anchor = true
	_returning_to_anchor = false
	_path.clear()
	_waypoints.clear()
	_waypoint_index = 0
	_path_index = 1
	velocity = Vector3.ZERO
	_skipped_tasks.clear()
	_poll_time = 0.0
	state = State.GUARDING if role == Role.KNIGHT else State.IDLE
	status_changed.emit("Wylądowałem na %s. Wracam do działania." % cell)


func _heavy_poll_ready() -> bool:
	return PollingSchedule.should_poll(self, _ai_poll_slot, ai_tick_interval)


func _on_graph_changed() -> void:
	if not is_inside_tree():
		return
	var occupancy_change := _occupancy_revision != _pathfinder.occupancy_revision
	_occupancy_revision = _pathfinder.occupancy_revision
	_skipped_tasks.clear()
	if state == State.FALLING:
		return # Nigdy nie zerujemy narastającej prędkości spadania.
	# commit_build usuwa projekt i emituje graf synchronicznie. Dopiero po
	# powrocie zatwierdzamy zużycie ładunku; własny sukces nie jest interruptem.
	if _committing_build or _chopping_tree:
		return
	if _pathfinder._ordinary_pending and assigned_marker() != null:
		if is_moving: _hold_marker_navigation()
		_sync_work_animation()
		return
	# Walidujemy również AKTUALNY odcinek i same krawędzie (np. nowy sufit).
	# Zmiana daleko od pozostałej trasy nie przerywa pracy.
	if is_moving and not _pathfinder.is_path_valid(_path, maxi(0, _path_index - 1)):
		if occupancy_change and _reroute_around_stockpile():
			return
		var support := Locomotion.support_cell(self, _world)
		if support == Locomotion.INVALID:
			_enter_falling()
			return
		is_moving = false
		velocity = Vector3.ZERO
		_feedback.update_motion(false, 0.0)
		_path.clear()
		var pending_move: bool = _pathfinder._ordinary_pending and unit_order.kind == Orders.Kind.MOVE
		last_interrupt_reason = "Nawigacja jest przebudowywana — czekam na wznowienie ruchu." if pending_move else "Droga przerwana — ruch anulowany."
		_preserve_move_on_graph = pending_move
		movement_cancelled.emit(last_interrupt_reason)
		_preserve_move_on_graph = false
		status_changed.emit(last_interrupt_reason)
		# A deleted destination must not leave a cancelled half-step as the
		# planning origin forever. Keep the actual position on the live floor.
		if is_on_floor() or not _contact_initialized:
			current_cell = support
			_segment_to = support
			_at_anchor = true
			_returning_to_anchor = false
			_waypoints.clear()
			_waypoint_index = 0
	elif autonomy_enabled and state == State.WORKING:
		if not _pathfinder.is_walkable(current_cell) or not _can_work_here():
			abort_task("Utrata dostępu do miejsca pracy.")


func _reroute_around_stockpile() -> bool:
	if _path.is_empty():
		return false
	var destination: Vector3i = _path.back()
	if state == State.HAULING:
		# Inny cywil mógł zająć ostatni slot albo zablokować pustą paletę
		# innym typem. Ładunek pozostaje przy nas podczas zmiany celu.
		if not _world.get_warehouse().can_accept(_warehouse, carried_material):
			_warehouse = _select_warehouse(_planning_start(), carried_material)
			if _warehouse.x < 0 and _wait_for_marker_storage(): return true
			destination = _warehouse_access()
	if not _pathfinder.is_walkable(destination):
		if state == State.HAULING:
			destination = _warehouse_access()
		elif state == State.FETCHING_RESOURCE:
			_build_pickup = _find_build_pickup(current_task)
			destination = _build_pickup
	if destination.x < 0:
		return false
	if _at_anchor or _returning_to_anchor or _pathfinder.can_step(current_cell, _segment_to, true):
		return move_to(destination)
	# A deposit blocked the step being entered. Retrace only the already
	# traversed part of that step, then follow the new route from its source.
	polling_metrics.path_queries += 1
	var route := _pathfinder.find_path_from_occupied_start(current_cell, destination)
	if route.is_empty():
		return false
	var reverse: Array[Vector3] = []
	for i in range(_waypoint_index - 1, -1, -1):
		reverse.append(_waypoints[i])
	reverse.append(_world.to_global(_pathfinder.surface_position(current_cell)))
	_waypoints = reverse
	_waypoint_index = 0
	_return_support = _segment_to
	_segment_to = current_cell
	_returning_to_anchor = true
	_path = route
	_path_index = 0
	status_changed.emit("Magazyn zajęty — obchodzę przeszkodę.")
	return true


func _on_blueprints_changed() -> void:
	_skipped_tasks.clear()
	if _committing_build or current_task.is_empty():
		return
	if current_task.type == TaskManager.TaskType.BUILD and not _world.has_blueprint(current_task.target_cell):
		abort_task("Projekt stracił podparcie — przerywam budowę i upuszczam ładunek.")


func _finish() -> void:
	_reset_movement_watchdog()
	_restored_step_pending = false
	is_moving = false
	velocity = Vector3.ZERO
	_feedback.update_motion(false, 0.0)
	_path.clear()
	if _traffic_resume_goal.x >= 0:
		_traffic_waiting = true
		_traffic_retry = 0.2
		return # A siding is never the completion of the original work/order.
	if state == State.DIRECT_MOVE:
		# Na końcu ramki obie role są IDLE. AI może wrócić do kolejki lub
		# patrolowania dopiero przy kolejnym ticku, nigdy w trakcie rozkazu.
		state = State.IDLE
		_poll_time = 0.5
		_knight_scan_time = 0.0
	if unit_order.kind == Orders.Kind.MOVE and current_cell == unit_order.cell:
		unit_order = Orders.create()
	destination_reached.emit(current_cell)
	status_changed.emit("FLEEING: przy krysztale. Czekam na zniknięcie zagrożenia." \
		if state == State.FLEEING else "Cel osiągnięty: %s" % current_cell)


func configure_tasks(manager: TaskManager, _legacy_warehouse: Vector3i) -> void:
	_tasks = manager
	_warehouse = Vector3i(-1, -1, -1)
	if not movement_cancelled.is_connected(abort_task):
		movement_cancelled.connect(abort_task)
	_carry_visual = get_node_or_null("CarriedResource") as MeshInstance3D
	if _carry_visual == null:
		_carry_visual = MeshInstance3D.new()
		_carry_visual.name = "CarriedResource"
		_carry_visual.position = Vector3(0, 0.95, 0.4)
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.35
		_carry_visual.mesh = box
		add_child(_carry_visual)
	_carry_visual.hide()


func clear_assignment() -> void:
	_clear_traffic_yield()
	set_selected(false)
	_reset_movement_watchdog()
	_restored_cargo_pending = false
	_restored_step_pending = false
	# Wywoływane PRZED resetem świata, bez tworzenia surowca w usuwanej mapie.
	if is_instance_valid(_feedback):
		_feedback.reset_pose()
	_release_equipment_reservation()
	if is_instance_valid(_tasks) and not current_task.is_empty():
		_tasks.release_task(current_task.id, get_instance_id())
	_release_marker_assignment()
	current_task = {}
	carried_material = Catalog.BlockType.AIR
	_warehouse = Vector3i(-1, -1, -1)
	_build_pickup = Vector3i(-1, -1, -1)
	state = State.IDLE
	_poll_time = 0.5
	_work_time = 0.0
	_committing_build = false
	_chopping_tree = false
	_equip_rack = null
	_knight_target = null
	_knight_scan_time = 0.0
	_intercept_time = 0.0
	_combat_time = 0.0
	_panic_enemies.clear()
	_threat_scan_time = 0.0
	_flee_retry_time = 0.0
	_skipped_tasks.clear()
	if is_instance_valid(_carry_visual):
		_carry_visual.hide()


func abort_task(reason: String) -> void:
	_clear_traffic_yield()
	_traffic_retry = 0.0
	_traffic_waited = 0.0
	_traffic_waiting = false
	if unit_order.kind == Orders.Kind.MOVE and not _preserve_move_on_graph:
		unit_order = Orders.create() # Utrata trasy anuluje zwykły ruch, jak przed zapisem rozkazów.
	_reset_movement_watchdog()
	var was_falling := state == State.FALLING
	var falling_y := velocity.y
	_restored_cargo_pending = false
	_restored_step_pending = false
	var was_fleeing := state == State.FLEEING
	_release_equipment_reservation()
	# Rezerwacja wraca do kolejki. Podniesiony zasób już nie ma starego HAUL;
	# nowy fizyczny drop zgłosi własne zadanie po wylądowaniu.
	if not current_task.is_empty() and is_instance_valid(_tasks):
		_skipped_tasks[current_task.id] = true
		_tasks.release_task(current_task.id, get_instance_id())
	_release_marker_assignment()
	if carried_material > Catalog.BlockType.AIR:
		var material := carried_material
		var logical_id := get_carried_resource_id()
		carried_material = Catalog.BlockType.AIR
		_world.spawn_resource_with_id(material, global_position + Vector3.UP * 0.4, logical_id)
		_carry_visual.hide()
	current_task = {}
	is_moving = false
	velocity = Vector3.ZERO
	_feedback.update_motion(false, 0.0)
	_path.clear()
	_equip_rack = null
	_knight_target = null
	_knight_scan_time = 0.0
	_combat_time = 0.0
	state = State.GUARDING if role == Role.KNIGHT else (State.FLEEING if was_fleeing else State.IDLE)
	_flee_retry_time = 0.5
	_poll_time = 0.5
	last_interrupt_reason = reason
	status_changed.emit(reason)
	if was_falling:
		state = State.FALLING
		velocity.y = falling_y


func _tick_brain(delta: float) -> void:
	if _restored_cargo_pending: return # Najpierw rozstrzygnij zachowany ładunek, potem nowe zlecenie.
	if state == State.EQUIPPING:
		_tick_equipping()
		return
	if state == State.FLEEING:
		_tick_flee(delta)
		return # W panice nie rezerwujemy kolejnych zadań ani materiałów.
	_retry_round_time = maxf(0.0, _retry_round_time - delta)
	_marker_retry_time = maxf(0.0, _marker_retry_time - delta)
	# Usunięcie flagi albo zwolnienie przydziału nie może zostawić cywila
	# przypisanego do nieistniejącego zadania. Ładunek nadal trafia do magazynu.
	var marker := assigned_marker()
	if marker != null and not marker.is_assigned(self):
		_on_marker_allocation_changed(marker)
	if not current_task.is_empty() and not _tasks.owns_task(current_task.id, get_instance_id()):
		abort_task("Cel zniknął albo zadanie zostało anulowane.")
		return
	if marker != null and _pathfinder._ordinary_pending: return
	if marker != null and _marker_navigation_waiting and not is_moving:
		_poll_time -= delta
		if _poll_time <= 0.0 and _heavy_poll_ready():
			_poll_time = 0.5
			_resume_marker_navigation()
		return
	if state == State.HAULING and not _world.get_warehouse().can_accept(_warehouse, carried_material):
		_warehouse = _select_warehouse(_planning_start(), carried_material)
		if _warehouse.x < 0 and _wait_for_marker_storage(): return
		if _warehouse.x < 0 or not move_to(_warehouse_access()):
			abort_task("Brak wolnego magazynu na ten surowiec — upuszczam ładunek.")
			return
	match state:
		State.IDLE:
			_poll_time -= delta
			if _poll_time <= 0.0 and not is_moving and _heavy_poll_ready():
				_poll_time = 0.5
				_claim_task()
		State.MARKER_WAITING:
			_poll_time -= delta
			if _poll_time <= 0.0 and not is_moving and _heavy_poll_ready():
				_poll_time = 0.5
				_claim_marker_work()
		State.MOVING_TO_TASK:
			if is_moving:
				return
			if current_task.type == TaskManager.TaskType.SUPPLY_RACK:
				_deliver_sword()
				return
			if current_task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.BUILD,
					TaskManager.TaskType.CHOP_TREE, TaskManager.TaskType.CRAFT_PLANKS,
					TaskManager.TaskType.CRAFT_SWORD, TaskManager.TaskType.SUMMON_WORKER,
					TaskManager.TaskType.DECONSTRUCT]:
				if _has_multiple_inputs() and not _deliver_and_continue():
					return
				if not _can_work_here():
					abort_task("Brak dostępu do miejsca pracy.")
					return
				state = State.WORKING
				_work_time = float(current_task.get("work_seconds", 0.0))
				if _is_craft_task():
					var station_id := int(current_task.get("station_id", Catalog.BlockType.AIR)) as Catalog.BlockType
					status_changed.emit("WORKING: %s (%.2f s)." % [BlockCatalog.craft_text(station_id), BlockCatalog.craft_seconds(station_id)])
				elif current_task.type == TaskManager.TaskType.SUMMON_WORKER:
					status_changed.emit("WORKING: przekazuję energię rudy Kryształowi przez 3 sekundy.")
				elif current_task.type == TaskManager.TaskType.DECONSTRUCT:
					status_changed.emit("WORKING: rozbieram konstrukcję przez 2 sekundy.")
				else:
					var action := "buduję" if current_task.type == TaskManager.TaskType.BUILD \
						else ("rąbię drzewo" if current_task.type == TaskManager.TaskType.CHOP_TREE else "kopię")
					status_changed.emit("WORKING: %s przez 1 sekundę." % action)
			else:
				_pick_up_resource()
		State.WORKING:
			var work_marker := _tasks.get_marker_for_task(current_task)
			if work_marker != null and not work_marker.work_enabled:
				return # Zachowaj roszczenie i czas; nie kop w pauzie flagi.
			if not _can_work_here():
				abort_task("Miejsce pracy stało się niedostępne.")
				return
			_work_time += delta
			var duration := BlockCatalog.craft_seconds(int(current_task.get("station_id", Catalog.BlockType.AIR)) as Catalog.BlockType) if _is_craft_task() else 1.0
			if current_task.type == TaskManager.TaskType.SUMMON_WORKER:
				duration = 3.0
			elif current_task.type == TaskManager.TaskType.DECONSTRUCT:
				duration = 2.0
			if current_task.has("intent_id") or current_task.has("policy_cell"):
				current_task.work_seconds = minf(_work_time, duration)
			if _work_time >= duration:
				if current_task.type == TaskManager.TaskType.BUILD:
					_commit_carried_block()
				elif current_task.type == TaskManager.TaskType.CHOP_TREE:
					_chop_tree()
				elif _is_craft_task():
					_finish_craft()
				elif current_task.type == TaskManager.TaskType.SUMMON_WORKER:
					_finish_summon()
				elif current_task.type == TaskManager.TaskType.DECONSTRUCT:
					_finish_deconstruction()
				else:
					if _tasks.get_marker_for_task(current_task) != null:
						_finish_marker_mine()
					else:
						_world.request_remove_voxel(current_task.target_cell)
						_tasks.complete_task(current_task.id, get_instance_id())
						_return_idle("Wykopano. Czekam na kolejne zadanie.")
		State.FETCHING_RESOURCE:
			if not is_moving:
				_fetch_build_resource()
		State.HAULING:
			if not is_moving:
				if not _world.get_warehouse().can_access_from(_warehouse, current_cell, null, carried_material):
					if not _retarget_warehouse():
						abort_task("Magazyn jest niedostępny — upuszczam surowiec.")
					return
				# Wait while another actor is physically crossing the empty plate.
				if not _world.is_stockpile_clear(_warehouse):
					return
				if not _deposit_carried_resource():
					if not _retarget_warehouse():
						abort_task("Magazyny są pełne lub zabudowane — upuszczam surowiec.")
					return
				carried_material = Catalog.BlockType.AIR
				_carry_visual.hide()
				if assigned_marker() != null:
					state = State.MARKER_WAITING
					_poll_time = 0.0
					status_changed.emit("Surowiec odłożony. Wracam do zadania flagi.")
				else:
					_return_idle("Surowiec odłożony w magazynie.")


func _deposit_carried_resource() -> bool:
	var material := carried_material
	var logical_id := get_carried_resource_id()
	carried_material = Catalog.BlockType.AIR
	if _world.deposit_resource(material, _warehouse, logical_id) != null:
		_world.record_tutorial_goal(self, Tutorial.Goal.DELIVERY)
		return true
	carried_material = material
	carried_resource_id = logical_id
	return false


func _claim_task() -> void:
	polling_metrics.task_polls += 1
	# Flaga rezerwuje PRACOWNIKA, nie tylko pojedynczy klocek. Cywil z takim
	# przydziałem wykonuje wyłącznie kolejne podzadania i własny transport.
	# Domyślne flagi są ręczne. Jawne Auto rekrutuje dopiero po przejrzeniu
	# HAUL/CRAFT/BUILD i pozostałych zleceń globalnej kolejki.
	if assigned_marker() != null:
		_claim_marker_work()
		return
	var excluded: Array[int] = []
	for id: int in _skipped_tasks:
		excluded.append(id)
	# Limit pracy na jedno odpytanie; nieosiągalny najbliższy cel nie zagłodzi reszty.
	for attempt in range(8):
		var task := _tasks.get_next_task(current_cell, get_instance_id(), excluded)
		if task.is_empty():
			# Najpierw pełna runda kolejki, potem ponowienie odrzuconych celów.
			# Wygaszanie pojedynczych ID mogłoby zagłodzić dalsze zadania,
			# gdy bliższych nieosiągalnych zadań jest więcej niż budżet 8.
			if _retry_round_time <= 0.0:
				_skipped_tasks.clear()
				_retry_round_time = 2.0
			if _tasks.claim_auto_marker(self) != null: _claim_marker_work()
			return
		current_task = task
		# BUILD planujemy od konkretnego surowca; pierwszy magazyn powstaje z gruzu.
		# Rezerwacja materiału jest już w TaskManager; przy porażce ją zwolnimy.
		var building: bool = task.type in [TaskManager.TaskType.BUILD, TaskManager.TaskType.CRAFT_PLANKS,
			TaskManager.TaskType.CRAFT_SWORD, TaskManager.TaskType.SUPPLY_RACK, TaskManager.TaskType.SUMMON_WORKER]
		_build_pickup = _find_build_pickup(task) if building else Vector3i(-1, -1, -1)
		var approach := _find_approach(task, _build_pickup) if building and _build_pickup.x >= 0 \
			else (Vector3i(-1, -1, -1) if building else _find_approach(task))
		if approach.x >= 0:
			state = State.FETCHING_RESOURCE if building else State.MOVING_TO_TASK
			if move_to(_build_pickup if building else approach):
				status_changed.emit("FETCHING_RESOURCE: idę po zarezerwowany surowiec." if building \
					else "MOVING_TO_TASK: %s" % TaskManager.TaskType.keys()[task.type])
				return
		excluded.append(task.id)
		_skipped_tasks[task.id] = true
		_tasks.release_task(task.id, get_instance_id())
		current_task = {}
		state = State.IDLE


func assigned_marker() -> TaskMarker3D:
	var marker := _assigned_marker.get_ref() as TaskMarker3D if _assigned_marker != null else null
	return marker if is_instance_valid(marker) and marker.is_inside_tree() \
		and not marker.is_queued_for_deletion() else null


func _attach_marker(marker: TaskMarker3D) -> void:
	if assigned_marker() == marker:
		return
	_assigned_marker = weakref(marker)
	_marker_revision = marker.revision
	_marker_excluded_cells.clear()
	_marker_retry_time = 0.0
	marker.zone_changed.connect(_on_marker_zone_changed)
	marker.marker_removed.connect(_on_marker_removed)
	marker.completed.connect(_on_marker_removed)
	marker.allocation_changed.connect(_on_marker_allocation_changed)
	status_changed.emit("Przydzielono do tunelu. Drążę od dostępnego frontu." if marker.task_type == TaskMarker3D.TaskType.TUNNEL else ("Przydzielono do strefy zbierania. Odnoszę luźne towary do magazynu." if marker.task_type == TaskMarker3D.TaskType.CLEANUP else ("Przydzielono do strefy ścinania. Ścinam drzewa i odnoszę kłody." if marker.task_type == TaskMarker3D.TaskType.FORESTRY else "Przydzielono do flagi kopalni. Kopię warstwami od góry.")))


func _release_marker_assignment() -> void:
	var marker := assigned_marker()
	_assigned_marker = null # Callback zwolnienia przydziału nie może wejść ponownie.
	_auto_marker_assignment = false
	_marker_navigation_waiting = false
	_marker_spawn_pending = false
	_marker_mine_task_id = -1
	_marker_revision = -1
	_marker_excluded_cells.clear()
	_marker_retry_time = 0.0
	if marker != null:
		if marker.zone_changed.is_connected(_on_marker_zone_changed):
			marker.zone_changed.disconnect(_on_marker_zone_changed)
		if marker.marker_removed.is_connected(_on_marker_removed):
			marker.marker_removed.disconnect(_on_marker_removed)
		if marker.completed.is_connected(_on_marker_removed):
			marker.completed.disconnect(_on_marker_removed)
		if marker.allocation_changed.is_connected(_on_marker_allocation_changed):
			marker.allocation_changed.disconnect(_on_marker_allocation_changed)
	if is_instance_valid(_tasks):
		_tasks.release_marker(self)


func _cancel_marker_step() -> void:
	# Lokalna zmiana rozkazu flagi zachowuje przydział i nie tworzy surowców.
	# Fizyczny ładunek jest wyjątkiem: jego dostawa kończy się przed nowym MINE.
	var held_cargo := _marker_navigation_waiting and _marker_navigation_state == State.HAULING and carried_material > Catalog.BlockType.AIR
	_marker_spawn_pending = false
	_marker_navigation_waiting = false
	_marker_mine_task_id = -1
	if not current_task.is_empty() and is_instance_valid(_tasks):
		_tasks.release_task(current_task.id, get_instance_id())
	current_task = {}
	if is_instance_valid(_tasks):
		_tasks.release_marker_wait(self)
	if held_cargo:
		# Usunięcie lub przeniesienie flagi nie osieroca fizycznego ładunku.
		# Ten sam mechanizm odzyskiwania po odczycie wznowi jego dostawę.
		state = State.IDLE
		_restored_cargo_pending = true
		return
	if state == State.HAULING and carried_material > Catalog.BlockType.AIR:
		return
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	# Ruch nie teleportuje do kotwicy. move_to zachowuje rozpoczęty odcinek,
	# a nowy plan rozpoczyna od jego końca lub retrasy istniejącego kroku.
	state = State.IDLE
	_work_time = 0.0
	_poll_time = 0.0
	if is_instance_valid(_feedback):
		_feedback.update_motion(false, 0.0)


func _on_marker_zone_changed(marker: TaskMarker3D, revision: int) -> void:
	if marker != assigned_marker():
		return
	_marker_revision = revision
	_marker_excluded_cells.clear()
	_marker_retry_time = 0.0
	_cancel_marker_step()
	status_changed.emit("Flaga przesunięta lub strefa zmieniona. Pobieram nowy cel.")
	# Przerwanie jest synchroniczne. Nowy A* wykona najbliższy rozłożony
	# tick AI; szybki drag nie uruchamia dziesiątek wyszukiwań w jednej klatce.


func _on_marker_allocation_changed(marker: TaskMarker3D) -> void:
	if marker != assigned_marker() or marker.is_assigned(self):
		return
	_cancel_marker_step()
	_release_marker_assignment()
	status_changed.emit("Zwolniono przydział do flagi. Wracam do ogólnej kolejki.")


func _on_marker_removed(marker: TaskMarker3D) -> void:
	if marker != assigned_marker():
		return
	_cancel_marker_step()
	_release_marker_assignment()
	status_changed.emit("Zadanie flagi zakończone lub usunięte. Wracam do IDLE.")


func _wait_for_marker_storage() -> bool:
	if assigned_marker() == null or carried_material <= Catalog.BlockType.AIR \
		or not _world.get_warehouse().is_active() or _has_warehouse_capacity(carried_material): return false
	_hold_marker_navigation()
	return true


func _hold_marker_navigation() -> void:
	if not _marker_navigation_waiting: _marker_navigation_state = state
	_marker_navigation_waiting = true
	var support := Locomotion.support_cell(self, _world)
	if support == Locomotion.INVALID:
		# Dokończ już rozpoczęty, fizycznie podparty ruch po schodku.
		# Następny odcinek będzie zatrzymany w _begin_segment.
		if is_moving and Locomotion.allows_air_transition(self, _world, _pathfinder, current_cell, _segment_to, _at_anchor): return
		_enter_falling()
		return
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	_waypoints.clear()
	_waypoint_index = 0
	_path_index = 1
	current_cell = support
	_segment_to = support
	_at_anchor = true
	_returning_to_anchor = false
	_contact_initialized = false
	_traffic_waiting = false
	_traffic_waited = 0.0
	_reset_movement_watchdog()
	state = State.MARKER_WAITING
	_poll_time = 0.0
	if _pathfinder._ordinary_pending:
		status_changed.emit("Przejścia są przeliczane — zachowuję przydział, cel i towar.")
	elif carried_material > Catalog.BlockType.AIR and not _has_warehouse_capacity(carried_material):
		status_changed.emit("Magazyny są pełne — zachowuję towar i przydział, czekam na miejsce.")
	else:
		status_changed.emit("Przeliczam dojście do zachowanego celu flagi.")


func _resume_marker_navigation() -> void:
	var target := Vector3i(-1, -1, -1)
	if _marker_navigation_state == State.HAULING and carried_material > Catalog.BlockType.AIR:
		if _world.get_warehouse().is_active() and not _has_warehouse_capacity(carried_material):
			return # Zachowaj rzeczywisty ładunek, gdy podczas przebudowy zapełniono stosy.
		_warehouse = _select_warehouse(_planning_start(), carried_material)
		if _warehouse.x >= 0: target = _warehouse_access()
	elif not current_task.is_empty():
		target = _find_approach(current_task)
	var resume_state := _marker_navigation_state
	_marker_navigation_waiting = false
	state = resume_state
	if target.x < 0 or not move_to(target):
		abort_task("Po przeliczeniu przejść cel flagi jest niedostępny.")


func _claim_marker_work() -> void:
	var marker := assigned_marker()
	if marker == null:
		if state == State.MARKER_WAITING:
			_return_idle("Flaga niedostępna. Wracam do ogólnej kolejki.")
		return
	if not marker.is_assigned(self) or role != Role.CIVILIAN or not is_alive():
		_on_marker_allocation_changed(marker)
		return
	if _pathfinder._ordinary_pending:
		state = State.MARKER_WAITING
		return
	if _marker_spawn_pending:
		state = State.MARKER_WAITING
		return # Drop czeka na kolider chunka i aktywację wolnego ciała z puli.
	if _tasks.has_marker_resources(self) and not _world.get_warehouse().is_active():
		# Pierwszy magazyn i Pień Cieśli powstają z luźnego kamienia. Kopalnia
		# nie może zablokować materiału potrzebnego do uruchomienia logistyki.
		# Pełny magazyn jest inną sytuacją: wtedy zachowujemy własny urobek.
		_tasks.release_marker_wait(self)
		status_changed.emit("Brak magazynu — wydobyty materiał dostępny do budowy.")
	var hauling := _tasks.get_marker_haul(self)
	if not hauling.is_empty():
		current_task = hauling
		var resource := _tasks.get_resource(hauling)
		if resource != null and not _has_warehouse_capacity(int(resource.material_id) as Catalog.BlockType):
			state = State.MARKER_WAITING
			return # Pełne stosy nie pozwalają wykopać kolejnego bloku strefy.
		var approach := _find_approach(hauling)
		if approach.x >= 0:
			state = State.MOVING_TO_TASK
			if move_to(approach):
				status_changed.emit("Flaga: zbieram własny urobek i odnoszę do magazynu.")
				return
		abort_task("Urobek flagi lub magazyn jest nieosiągalny — zwalniam przydział.")
		return
	if _tasks.has_marker_resources(self):
		state = State.MARKER_WAITING
		return # Surowiec jeszcze spada: nie sięgamy po niego w powietrzu.
	_tasks.release_marker_wait(self)
	# Zwolnienie ostatniej dostawy może synchronicznie zakończyć całą strefę.
	marker = assigned_marker()
	if marker == null:
		_return_idle("Kopalnia wykopana. Urobek odłożony w magazynie.")
		return
	if not marker.work_enabled:
		state = State.MARKER_WAITING
		return
	if _auto_marker_assignment and (marker.auto_workers == 0 or marker.get_assigned_worker_count() > marker.auto_workers):
		_release_marker_assignment()
		_return_idle("Cel automatycznej ekipy zmniejszony. Wracam do ogólnej kolejki.")
		return
	if _marker_retry_time <= 0.0:
		_marker_excluded_cells.clear()
		_marker_retry_time = 2.0
	for attempt in range(4):
		var task := _tasks.get_marker_task(self, _marker_excluded_cells)
		if task.is_empty():
			if assigned_marker() == null:
				_return_idle("Kopalnia wykopana. Wracam do ogólnej kolejki.")
				return
			if _auto_marker_assignment and (marker.task_type != TaskMarker3D.TaskType.TUNNEL or not marker._tunnel_scan.has(get_instance_id())):
				_auto_marker_cooldowns[_world.get_entity_id(marker)] = Time.get_ticks_msec() + 5000
				_release_marker_assignment()
				_return_idle("Strefa czeka na nowe cele. Wracam do ogólnej kolejki.")
				return
			if not _marker_excluded_cells.is_empty():
				if marker.task_type == TaskMarker3D.TaskType.TUNNEL:
					state = State.MARKER_WAITING
					return
				_release_unreachable_marker()
				return
			state = State.MARKER_WAITING
			return # Wyższa warstwa jest zarezerwowana lub czeka na dostęp.
		current_task = task
		var approach := _find_approach(task)
		if approach.x >= 0:
			state = State.MOVING_TO_TASK
			if move_to(approach):
				status_changed.emit(("Tunel: idę drążyć %s." if marker.task_type == TaskMarker3D.TaskType.TUNNEL else ("Flaga: zbieram towar %s." if marker.task_type == TaskMarker3D.TaskType.CLEANUP else ("Flaga: idę ścinać drzewo %s." if marker.task_type == TaskMarker3D.TaskType.FORESTRY else "Flaga: idę kopać %s, od góry strefy."))) % task.target_cell)
				return
		_marker_excluded_cells.append(task.target_cell)
		_tasks.release_task(task.id, get_instance_id())
		current_task = {}
		state = State.MARKER_WAITING
	if marker.task_type == TaskMarker3D.TaskType.TUNNEL:
		state = State.MARKER_WAITING
	else:
		_release_unreachable_marker()


func _release_unreachable_marker() -> void:
	if _auto_marker_assignment and assigned_marker() != null:
		_auto_marker_cooldowns[_world.get_entity_id(assigned_marker())] = Time.get_ticks_msec() + 5000
	_cancel_marker_step()
	_release_marker_assignment()
	_return_idle("Najwyższa warstwa kopalni jest niedostępna. Zwalniam przydział do flagi.")


func _finish_marker_mine() -> void:
	var marker := assigned_marker()
	if marker == null or _tasks.get_marker_for_task(current_task) != marker \
			or int(current_task.get("marker_revision", -1)) != marker.revision:
		abort_task("Flaga zmieniła strefę przed zakończeniem kopania.")
		return
	var cell: Vector3i = current_task.target_cell
	_marker_revision = marker.revision
	_marker_mine_task_id = current_task.id
	_tasks.begin_marker_drop_wait(self, marker)
	_marker_spawn_pending = true
	state = State.MARKER_WAITING
	current_task = {} # Po faktycznym usunięciu MINE znika z kolejki świata.
	if not _world.request_marker_mine(cell, self, marker, _marker_mine_task_id):
		abort_task("Nie można ukończyć kopania flagi — zlecenie zostało anulowane.")
		return
	status_changed.emit("Flaga: wykopano. Czekam na fizyczny urobek.")


func is_waiting_marker_drop(marker: TaskMarker3D, revision: int, task_id: int) -> bool:
	return is_alive() and role == Role.CIVILIAN and autonomy_enabled \
		and state == State.MARKER_WAITING and _marker_spawn_pending \
		and marker == assigned_marker() and marker.is_assigned(self) \
		and marker.revision == revision and _marker_revision == revision \
		and _marker_mine_task_id == task_id


func on_marker_mining_finished(marker: TaskMarker3D, revision: int, task_id: int) -> void:
	if not is_waiting_marker_drop(marker, revision, task_id):
		return # Stary callback puli nie może wznowić nowego rozkazu w tym samym miejscu.
	_marker_spawn_pending = false
	_marker_mine_task_id = -1
	_world.record_tutorial_goal(self, Tutorial.Goal.HARVEST)
	_poll_time = 0.0
	status_changed.emit("Flaga: urobek gotowy. Podejmę transport po ustabilizowaniu.")


func _find_build_pickup(task: Dictionary) -> Vector3i:
	var resource := _tasks.get_build_resource(task.id)
	if resource == null:
		return Vector3i(-1, -1, -1)
	if _tasks.is_build_resource_loose(task.id):
		return _find_approach(_build_pickup_task(task.id, resource))
	var cell: Vector3i = _tasks.get_build_resource_cell(task.id)
	var start := _planning_start()
	return _world.get_warehouse().get_access_cell(cell, start, resource, Catalog.BlockType.AIR, self)


func _build_pickup_task(task_id: int, resource: Node3D) -> Dictionary:
	return {"type": TaskManager.TaskType.HAUL, "resource": weakref(resource),
		"resource_generation": _tasks._resource_generation(resource),
		"build_pickup": true, "build_task_id": task_id}


func _select_warehouse(from_cell: Vector3i, material_id: Catalog.BlockType = Catalog.BlockType.AIR,
		excluded_cell := Vector3i(-1, -1, -1)) -> Vector3i:
	if material_id == Catalog.BlockType.AIR:
		material_id = carried_material # AIR represents no cargo / legacy wildcard in previews.
	var best := Vector3i(-1, -1, -1)
	var distance := INF
	var inventory: WarehouseInventory = _world.get_warehouse()
	for cell: Vector3i in inventory.get_stockpile_cells():
		if cell == excluded_cell or not inventory.can_accept(cell, material_id):
			continue
		var access: Vector3i = inventory.get_access_cell(cell, from_cell, null, material_id, self)
		if access.x < 0:
			continue
		polling_metrics.path_queries += 1
		var route := _pathfinder.find_path(from_cell, access)
		if not route.is_empty() and route.size() < distance:
			distance = route.size()
			best = cell
	return best


func _warehouse_access() -> Vector3i:
	return _world.get_warehouse().get_access_cell(_warehouse, _planning_start(), null, carried_material, self)


func _has_warehouse_capacity(material: Catalog.BlockType) -> bool:
	var inventory: WarehouseInventory = _world.get_warehouse()
	for cell: Vector3i in inventory.get_stockpile_cells():
		if inventory.can_accept(cell, material):
			return true
	return false


func _retarget_warehouse() -> bool:
	# Revalidate on delivery: choosing a destination never promises a slot.
	# Retry another compatible reachable tile without consuming/spawning cargo.
	var previous := _warehouse
	_warehouse = _select_warehouse(_planning_start(), carried_material, previous)
	if _warehouse.x < 0 or not move_to(_warehouse_access()):
		return false
	status_changed.emit("Magazyn zajęty — niosę surowiec do innej palety.")
	return true


func _planning_start() -> Vector3i:
	# A newly occupied service tile cannot be the start of its own detour.
	# Plan from the anchor to which the interrupted step will be retraced.
	if _at_anchor or _returning_to_anchor \
			or not _pathfinder.can_step(current_cell, _segment_to, true):
		return current_cell
	return _segment_to


func _find_approach(task: Dictionary, from_cell := Vector3i(-1, -1, -1)) -> Vector3i:
	var candidates: Array[Vector3i] = []
	if task.type == TaskManager.TaskType.DECONSTRUCT and not _tasks.deconstruction_target_matches(task):
		return Vector3i(-1, -1, -1)
	if task.type == TaskManager.TaskType.SUMMON_WORKER:
		var crystal := _tasks.get_summon_crystal(task)
		return crystal.get_access_cell(from_cell if from_cell.x >= 0 else _planning_start(), self) \
			if crystal != null else Vector3i(-1, -1, -1)
	if task.type == TaskManager.TaskType.SUPPLY_RACK:
		var rack := _tasks.get_supply_rack(task)
		if rack == null:
			return Vector3i(-1, -1, -1)
		return rack.get_access_cell(from_cell if from_cell.x >= 0 else _planning_start(), self)
	elif task.type == TaskManager.TaskType.CHOP_TREE:
		# Pień blokuje własną kolumnę. Drwal pracuje wyłącznie z boku.
		if _tasks.get_tree_target(task) == null:
			return Vector3i(-1, -1, -1)
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in range(-1, 2):
				candidates.append(task.target_cell + direction + Vector3i.UP * dy)
	elif task.type == TaskManager.TaskType.BUILD:
		# Nawis budujemy od fizycznie podpartego końca, nawet jeśli obrócony
		# wielopolowy klocek ma kotwicę na swoim przeciwległym końcu.
		var seen: Dictionary = {}
		for supported: Vector3i in _world.get_blueprint_support_cells(task.target_cell):
			for direction: Vector3i in VoxelPathfinder.CARDINAL:
				for offset_y in range(-3, 1):
					var candidate := supported + direction + Vector3i.UP * offset_y
					if not seen.has(candidate):
						seen[candidate] = true
						candidates.append(candidate)
	elif task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.DECONSTRUCT,
		TaskManager.TaskType.CRAFT_PLANKS, TaskManager.TaskType.CRAFT_SWORD]:
		# Większą stację lub cegłę obsługujemy z całego obwodu obrysu.
		# Kotwica identyfikuje zadanie, lecz nie jest jedynym miejscem pracy.
		var seen: Dictionary = {}
		for occupied: Vector3i in _work_target_cells(task):
			for direction: Vector3i in VoxelPathfinder.CARDINAL:
				var min_y := -2 if task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.DECONSTRUCT] else -1
				for offset_y in range(min_y, 1):
					var candidate := occupied + direction + Vector3i.UP * offset_y
					if not seen.has(candidate):
						seen[candidate] = true
						candidates.append(candidate)
	else:
		var resource := _tasks.get_resource(task)
		if resource == null or not resource.is_available():
			return Vector3i(-1, -1, -1)
		var cell := Vector3i(_world.to_local(resource.global_position).floor())
		for x in range(-1, 2):
			for z in range(-1, 2):
				for y in range(-2, 2):
					candidates.append(cell + Vector3i(x, y, z))
	var best := Vector3i(-1, -1, -1)
	var best_warehouse := Vector3i(-1, -1, -1)
	var best_cost := INF
	var work_stand_found := false
	var free_stand_found := false
	var route_found := false
	var start := _planning_start()
	if from_cell.x >= 0:
		start = from_cell
	for cell in candidates:
		if task.type == TaskManager.TaskType.MINE:
			var marker := _tasks.get_marker_for_task(task)
			if marker != null and marker.task_type == TaskMarker3D.TaskType.TUNNEL and cell.y != marker.tunnel_floor(): continue
		if not _pathfinder.is_walkable(cell) or not _in_reach(task, cell):
			continue
		work_stand_found = true
		if not _world.worker_traffic.stand_available(self, cell): continue
		free_stand_found = true
		polling_metrics.path_queries += 1
		var route := _pathfinder.find_path(start, cell)
		if route.is_empty():
			continue
		route_found = true
		var warehouse := Vector3i(-1, -1, -1)
		if task.type == TaskManager.TaskType.HAUL and not task.get("build_pickup", false):
			var hauling_resource := _tasks.get_resource(task)
			warehouse = _select_warehouse(cell, int(hauling_resource.material_id) as Catalog.BlockType)
			if warehouse.x < 0:
				continue # Nie podnosimy celowo ładunku bez drogi do magazynu.
		var cost := 0.0
		for i in range(1, route.size()):
			cost += Vector3(route[i]).distance_to(Vector3(route[i - 1]))
		if cost < best_cost:
			if task.type == TaskManager.TaskType.BUILD and task.has("id") and not _build_exit_available(task, cell, start): continue
			best_cost = cost
			best = cell
			best_warehouse = warehouse
	if best_warehouse.x >= 0:
		_warehouse = best_warehouse
	if task.type == TaskManager.TaskType.BUILD and task.has("id"):
		if best.x >= 0:
			_build_access_failure.clear()
		else:
			_build_access_failure = {"task": task.id, "target": task.target_cell,
				"construction": _world.get_construction_id(task.target_cell, true),
				"graph": _pathfinder.graph_revision, "occupancy": _pathfinder.occupancy_revision,
				"actor_cell": current_cell, "at": Time.get_ticks_msec(),
				"code": "STAND" if not work_stand_found else ("TRAFFIC" if not free_stand_found else ("ROUTE" if not route_found else "EXIT"))}
	return best

## Read only: HUD reports a recent failed attempt, without running another A*.
func build_access_reason() -> String:
	var evidence := _build_access_failure
	if evidence.is_empty() or _pathfinder._ordinary_pending or evidence.actor_cell != current_cell \
			or evidence.graph != _pathfinder.graph_revision or evidence.occupancy != _pathfinder.occupancy_revision \
			or Time.get_ticks_msec() - int(evidence.at) > 5000 \
			or _world.get_construction_id(evidence.target, true) != int(evidence.construction): return ""
	var pending := false
	for task: Dictionary in _tasks.tasks:
		if task.id == evidence.task and task.state == TaskManager.TaskState.PENDING:
			pending = true
			break
	if not pending: return ""
	var target := str(evidence.target)
	match evidence.code:
		"STAND": return "Brak stanowiska pracy na wysokości projektu %s. Zbuduj schody lub pomost; sprawdź prześwit i zasięg." % target
		"TRAFFIC": return "Stanowiska przy projekcie %s zajmują inne jednostki. Cywil ponowi próbę po zwolnieniu miejsca." % target
		"ROUTE": return "Brak drogi od materiałów do stanowiska przy projekcie %s. Sprawdź schody, bramy i ciągłość pomostu." % target
		"EXIT": return "Budowa projektu %s odcięłaby drogę powrotną. Pozostaw wyjście lub zaplanuj inne dojście przed zamknięciem konstrukcji." % target
	return ""

func _build_exit_available(task: Dictionary, stand: Vector3i, return_cell: Vector3i) -> bool:
	var blueprint: Dictionary = _world.get_blueprint_state(task.target_cell)
	if blueprint.is_empty(): return false
	var peers: Array = []
	for actor: WorkerAI in _world.get_workers():
		if actor != self and actor.state != State.FALLING:
			peers.append({"id": _world.get_entity_id(actor), "start": actor._planning_start()})
	var key := {"task": task.get("id", 0), "construction": blueprint.get("construction_id", 0), "block": blueprint.id, "rotation": blueprint.rotation, "stand": stand, "return_cell": return_cell,
		"graph": _pathfinder.graph_revision, "occupancy": _pathfinder.occupancy_revision, "peers": peers}
	if _build_exit_cache.get("key", {}) == key: return _build_exit_cache.available
	var blocked: Array[Vector3i] = []
	for occupied: Vector3i in _world._footprint(task.target_cell, blueprint.id as Catalog.BlockType, blueprint.rotation):
		for below in range(3):
			var cell := occupied - Vector3i.UP * below
			if cell not in blocked: blocked.append(cell)
	var available := not _pathfinder.find_path_avoiding_cells(stand, return_cell, blocked).is_empty()
	if available:
		for peer: Dictionary in peers:
			var start: Vector3i = peer.start
			# Do not freeze unrelated work because somebody was already stranded.
			# A committed step is represented by its destination, not its source.
			if _pathfinder.find_path(start, return_cell).is_empty(): continue
			if start in blocked or _pathfinder.find_path_avoiding_cells(start, return_cell, blocked).is_empty():
				available = false
				break
	_build_exit_cache = {"key": key, "available": available}
	return available


func _in_reach(task: Dictionary, stand: Vector3i) -> bool:
	if task.type == TaskManager.TaskType.SUMMON_WORKER:
		var crystal := _tasks.get_summon_crystal(task)
		return crystal != null and crystal.can_access_from(stand)
	if task.type == TaskManager.TaskType.SUPPLY_RACK:
		var rack := _tasks.get_supply_rack(task)
		return rack != null and rack.can_access_from(stand)
	if task.type == TaskManager.TaskType.BUILD:
		return _build_work_cell(task, stand).x >= 0
	if task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.DECONSTRUCT,
		TaskManager.TaskType.CRAFT_PLANKS, TaskManager.TaskType.CRAFT_SWORD]:
		return _block_work_cell(task, stand).x >= 0
	var target: Vector3
	var allowed_solid := Vector3i(-1, -1, -1)
	if task.type == TaskManager.TaskType.CHOP_TREE:
		var tree := _tasks.get_tree_target(task)
		if tree == null:
			return false
		target = _world.to_local(tree.global_position) + Vector3.UP * 0.85
	else:
		var resource := _tasks.get_resource(task)
		if resource == null:
			return false
		target = _world.to_local(resource.global_position)
	return _can_reach_position(stand, target, allowed_solid)


func _work_target_cells(task: Dictionary) -> Array[Vector3i]:
	return _world.get_block_cells(task.target_cell)


func _block_work_cell(task: Dictionary, stand: Vector3i) -> Vector3i:
	var min_y := -2 if task.type in [TaskManager.TaskType.MINE, TaskManager.TaskType.DECONSTRUCT] else -1
	var occupied_cells := _work_target_cells(task)
	if task.type == TaskManager.TaskType.DECONSTRUCT:
		if not _tasks.deconstruction_target_matches(task):
			return Vector3i(-1, -1, -1)
		# A stair or stockpile may itself be walkable. Work from outside its
		# complete footprint so removing it does not deliberately drop us.
		if stand in occupied_cells:
			return Vector3i(-1, -1, -1)
		var feet := _pathfinder.surface_position(stand)
		var body := AABB(feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
		for occupied: Vector3i in occupied_cells:
			if body.intersects(AABB(Vector3(occupied), Vector3.ONE)):
				return Vector3i(-1, -1, -1)
	for occupied: Vector3i in occupied_cells:
		var offset := stand - occupied
		if absi(offset.x) + absi(offset.z) != 1 or offset.y < min_y or offset.y > 0:
			continue
		if _can_reach_position(stand, Vector3(occupied) + Vector3.ONE * 0.5, occupied):
			return occupied
	return Vector3i(-1, -1, -1)


func _build_work_cell(task: Dictionary, stand: Vector3i) -> Vector3i:
	# Blueprint pod spodem pozwala planować następne przęsło, lecz praca
	# czeka na rzeczywisty solidny filar i dojście do jego podpartej części.
	var blueprint: Dictionary = _world.get_blueprint_state(task.target_cell)
	if blueprint.is_empty():
		return Vector3i(-1, -1, -1)
	# Robotnik nie może pracować pod drugim końcem własnego przęsła:
	# gotowy blok przeciąłby kapsułkę i commit_build musiałby go odrzucić.
	var feet := _pathfinder.surface_position(stand)
	var body := AABB(feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
	for occupied: Vector3i in BlockCatalog.footprint(int(blueprint.id) as Catalog.BlockType, blueprint.rotation):
		if body.intersects(AABB(Vector3(task.target_cell + occupied), Vector3.ONE)):
			return Vector3i(-1, -1, -1)
	for supported: Vector3i in _world.get_blueprint_support_cells(task.target_cell):
		var offset := stand - supported
		if absi(offset.x) + absi(offset.z) != 1 or offset.y < -3 or offset.y > 0:
			continue
		# Reach the visible surface, not an artificial point inside the ghost.
		# The centre ray can pass through its supporting lower column even
		# when the front/bottom corner is visibly within the existing 2 m reach.
		var hand := feet + Vector3.UP * 0.85
		var face := hand.clamp(Vector3(supported), Vector3(supported) + Vector3.ONE)
		face += (hand - face).normalized() * 0.005
		if _can_reach_position(stand, face, supported):
			return supported
	return Vector3i(-1, -1, -1)


func _can_reach_position(stand: Vector3i, target: Vector3, allowed_solid: Vector3i) -> bool:
	var hand := _pathfinder.surface_position(stand) + Vector3.UP * 0.85
	if hand.distance_to(target) > 2.0:
		return false
	# Krótki test widoczności w danych: ręka nie sięga przez inny solidny blok.
	var steps := maxi(1, ceili(hand.distance_to(target) / 0.1))
	for i in range(1, steps + 1):
		var point := hand.lerp(target, float(i) / steps)
		var sample := Vector3i(point.floor())
		if sample != allowed_solid and _world.is_solid_at(point):
			return false
	return true


func _can_work_here() -> bool:
	if not _at_task_site():
		return false
	if current_task.has("marker"):
		var marker := _tasks.get_marker_for_task(current_task)
		if marker == null or marker != assigned_marker() or not marker.is_assigned(self) \
				or int(current_task.get("marker_revision", -1)) != marker.revision:
			return false
	if current_task.type in [TaskManager.TaskType.BUILD, TaskManager.TaskType.SUMMON_WORKER] or _is_craft_task():
		return _tasks.resources_ready(current_task.id, get_instance_id(), carried_material)
	return true


func _at_task_site() -> bool:
	# Dostarczenie pierwszego składnika wymaga dojścia, lecz nie pełnej receptury.
	if current_task.is_empty() or not _pathfinder.is_walkable(current_cell) \
			or not _in_reach(current_task, current_cell):
		return false
	if current_task.type == TaskManager.TaskType.SUMMON_WORKER:
		return _tasks.get_summon_crystal(current_task) != null
	if current_task.type == TaskManager.TaskType.BUILD:
		return _world.is_build_ready(current_task.target_cell) \
			and _build_work_cell(current_task, current_cell).x >= 0 \
			and _build_exit_available(current_task, current_cell, _build_pickup if _build_pickup.x >= 0 else current_cell)
	if current_task.type == TaskManager.TaskType.DECONSTRUCT:
		return _tasks.deconstruction_target_matches(current_task) \
			and _block_work_cell(current_task, current_cell).x >= 0
	if _is_craft_task():
		return _world.is_crafting_station(current_task.target_cell) \
			and _block_work_cell(current_task, current_cell).x >= 0
	if current_task.type == TaskManager.TaskType.CHOP_TREE:
		var offset: Vector3i = current_cell - current_task.target_cell
		return _tasks.get_tree_target(current_task) != null \
			and absi(offset.x) + absi(offset.z) == 1 and absi(offset.y) <= 1
	return _world.get_voxel_material(current_task.target_cell) > Catalog.BlockType.AIR


func _is_craft_task() -> bool:
	return current_task.get("type", -1) in [TaskManager.TaskType.CRAFT_PLANKS, TaskManager.TaskType.CRAFT_SWORD]


func _has_multiple_inputs() -> bool:
	return current_task.get("requirements", []).size() > 1


func _deliver_and_continue() -> bool:
	if not _at_anchor or not _at_task_site() or carried_material <= Catalog.BlockType.AIR:
		abort_task("Brak dostępu do miejsca dostawy składnika.")
		return false
	# Menedżer przejmuje własność dostawy; przy anulowaniu odda dokładnie te
	# składniki, które już odłożono, a Worker upuści tylko aktualny ładunek.
	if not _tasks.deliver_task_resource(current_task.id, get_instance_id(), carried_material,
			global_position + Vector3.UP * 0.4, get_carried_resource_id()):
		abort_task("Dostawa składnika została anulowana.")
		return false
	carried_material = Catalog.BlockType.AIR
	_carry_visual.hide()
	if not _tasks.has_more_task_resources(current_task.id):
		return true
	_build_pickup = _find_build_pickup(current_task)
	if _build_pickup.x < 0 or _find_approach(current_task, _build_pickup).x < 0:
		abort_task("Droga po kolejny składnik została przerwana.")
		return false
	state = State.FETCHING_RESOURCE
	if not move_to(_build_pickup):
		abort_task("Nie mogę odebrać kolejnego składnika.")
		return false
	status_changed.emit("FETCHING_RESOURCE: składnik dostarczony, idę po następny.")
	return false


func _deliver_sword() -> void:
	var rack := _tasks.get_supply_rack(current_task)
	if rack == null or not rack.accept_delivery(self, current_task.id):
		abort_task("Nie mogę dostarczyć miecza do zbrojowni.")
		return
	_carry_visual.hide()
	_return_idle("Miecz dostarczony. Zbrojownia ma jedno wyposażenie.")


func _chop_tree() -> void:
	var tree := _tasks.get_tree_target(current_task)
	if tree == null:
		abort_task("Drzewo zniknęło przed ukończeniem pracy.")
		return
	# Usunięcie pnia synchronizuje maskę nawigacji oraz kasuje CHOP_TREE.
	# Własny sukces nie może zostać potraktowany jak przerwanie zadania.
	_chopping_tree = true
	var marker := _tasks.get_marker_for_task(current_task)
	var chopped: bool = _world.complete_marker_chop(self, marker, current_task) if marker != null else tree.chop()
	_chopping_tree = false
	if chopped:
		_world.record_tutorial_goal(self, Tutorial.Goal.HARVEST)
		if marker == null: _return_idle("Drzewo ścięte. Trzy kłody czekają na transport.")
		else: status_changed.emit("Strefa ścinania: trzy kłody czekają na własny transport.")
	else:
		abort_task("Nie można ściąć drzewa: brak podpory lub cel zniknął.")


func _fetch_build_resource() -> void:
	if current_cell != _build_pickup or not _pathfinder.is_walkable(_build_pickup):
		abort_task("Miejsce pobrania surowca stało się niedostępne.")
		return
	if _tasks.is_build_resource_loose(current_task.id):
		var resource := _tasks.get_build_resource(current_task.id)
		if resource == null or not _in_reach(_build_pickup_task(current_task.id, resource), current_cell):
			abort_task("Luźny materiał przesunął się poza zasięg.")
			return
	else:
		var inventory: WarehouseInventory = _world.get_warehouse()
		var depot := _tasks.get_build_resource_cell(current_task.id)
		if not inventory.can_access_from(depot, current_cell, _tasks.get_build_resource(current_task.id)):
			abort_task("Brak dostępu do surowca w magazynie.")
			return
	# Sprawdzamy ponownie dojście zanim usuniemy fizyczny surowiec ze sterty.
	var approach := _find_approach(current_task)
	if approach.x < 0:
		abort_task("Brak drogi od materiału do miejsca pracy.")
		return
	var input := _tasks.get_build_resource(current_task.id)
	var logical_id: int = _world.get_resource_id(input)
	carried_material = _tasks.take_build_resource(current_task.id, get_instance_id())
	carried_resource_id = logical_id if carried_material > Catalog.BlockType.AIR else 0
	if carried_material <= Catalog.BlockType.AIR:
		abort_task("Zarezerwowany surowiec jest już niedostępny.")
		return
	_show_carried_resource()
	state = State.MOVING_TO_TASK
	if not move_to(approach):
		abort_task("Droga na budowę przerwana — upuszczam surowiec.")
	else:
		match current_task.type:
			TaskManager.TaskType.CRAFT_PLANKS, TaskManager.TaskType.CRAFT_SWORD:
				status_changed.emit("CRAFT: niosę składnik do %s." % BlockCatalog.display_name(int(current_task.station_id) as Catalog.BlockType))
			TaskManager.TaskType.SUPPLY_RACK:
				status_changed.emit("SUPPLY_RACK: dostarczam miecz do zbrojowni.")
			TaskManager.TaskType.SUMMON_WORKER:
				status_changed.emit("SUMMON_WORKER: niosę rudę do Kryształu.")
			_:
				status_changed.emit("BUILD: niosę materiał do projektu.")


func _finish_deconstruction() -> void:
	# The world owns removal, the material refund and the shared BFS trigger.
	# Keeping the refund there also makes a queued, stale or duplicate order
	# incapable of producing resources twice.
	if not _can_work_here() or not _tasks.owns_task(current_task.id, get_instance_id()):
		abort_task("Rozbiórka przerwana: konstrukcja lub dostęp już nie istnieje.")
		return
	var task_id: int = current_task.id
	var target: Vector3i = current_task.target_cell
	var expected_token: int = current_task.deconstruction_token
	var accepted: bool = _world.request_deconstruct_voxel(target, expected_token)
	if not accepted:
		abort_task("Rozbiórka anulowana: zaznaczony blok został już usunięty lub zastąpiony.")
		return
	# Removal can synchronously invalidate this task through tasks_changed.
	_tasks.complete_task(task_id, get_instance_id())
	_return_idle("Rozbiórka zlecona. Odzyskane materiały czekają na transport.")


func _finish_summon() -> void:
	var crystal := _tasks.get_summon_crystal(current_task)
	if crystal != null and crystal.complete_summon(self):
		_carry_visual.hide()
		_return_idle("Przyzwano pracownika. Nowy cywil podejmuje zadania.")
	else:
		abort_task("Przyzwanie przerwane: Kryształ niedostępny lub brak miejsca na pracownika.")


func _finish_craft() -> void:
	# World atomowo sprawdza recepturę, własność oraz wolne miejsce na wyniki.
	# Do tego momentu kłoda jest nadal ładunkiem i każdy interrupt ją upuszcza.
	var recipe := BlockCatalog.craft_text(int(current_task.get("station_id", Catalog.BlockType.AIR)) as Catalog.BlockType)
	if _world.complete_craft(current_task.target_cell, self, current_task.id):
		_carry_visual.hide()
		_return_idle("Gotowe: %s. Produkty czekają na transport." % recipe)
	else:
		abort_task("Produkcja przerwana: stanowisko niedostępne lub brak miejsca na produkt.")


func _commit_carried_block() -> void:
	if _blueprint_intersects_body(current_task.target_cell):
		_cancel_blocked_movement("Stoję w miejscu budowy — przerywam i szukam nowego dojścia.")
		return
	_committing_build = true
	var paid: Variant = current_task.get("delivered", []).duplicate() if _has_multiple_inputs() else carried_material
	var succeeded: bool = _world.commit_build(current_task.target_cell, paid, self)
	_committing_build = false
	if not succeeded:
		abort_task("Nie można postawić bloku: brak podpory lub zajęte miejsce.")
		return
	# World usunął zadanie razem z projektem. Jedna sztuka zmieniła się w voxel.
	carried_material = Catalog.BlockType.AIR
	_carry_visual.hide()
	_return_idle("BUILD ukończony. Blok jest częścią konstrukcji.")


func _blueprint_intersects_body(anchor: Vector3i) -> bool:
	var blueprint: Dictionary = _world.get_blueprint_state(anchor)
	if blueprint.is_empty():
		return false
	var feet: Vector3 = _world.to_local(global_position)
	var bounds := AABB(feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is CapsuleShape3D:
		var capsule := collision.shape as CapsuleShape3D
		var local_bounds := AABB(Vector3(-capsule.radius, -capsule.height * 0.5, -capsule.radius),
			Vector3(capsule.radius * 2.0, capsule.height, capsule.radius * 2.0)).grow(-0.001)
		# Faktyczna kapsułka, także po przesunięciu/skalowaniu węzła. Mały margines
		# pozwala stać na powierzchni podpory bez uznawania jej za przecięcie.
		bounds = (_world.global_transform.affine_inverse() * collision.global_transform) * local_bounds
	for offset: Vector3i in Catalog.footprint(int(blueprint.id) as Catalog.BlockType, blueprint.rotation):
		if bounds.intersects(AABB(Vector3(anchor + offset), Vector3.ONE)):
			return true
	return false


func _pick_up_resource() -> void:
	var resource := _tasks.get_resource(current_task)
	if resource == null or not _in_reach(current_task, current_cell):
		abort_task("Surowiec przesunął się poza zasięg.")
		return
	_warehouse = _select_warehouse(current_cell, int(resource.material_id) as Catalog.BlockType)
	if _warehouse.x < 0:
		if _tasks.get_marker_for_task(current_task) != null \
				and _world.get_warehouse().is_active() \
				and not _has_warehouse_capacity(int(resource.material_id) as Catalog.BlockType):
			state = State.MARKER_WAITING
			_poll_time = 0.5
			status_changed.emit("Magazyny są pełne — czekam przy urobku flagi.")
			return
		abort_task("Brak dostępnego zbudowanego magazynu.")
		return
	var logical_id: int = _world.get_resource_id(resource)
	carried_material = resource.take() # take() usuwa stary HAUL i ciało ze świata.
	carried_resource_id = logical_id if carried_material > Catalog.BlockType.AIR else 0
	if carried_material == Catalog.BlockType.AIR:
		abort_task("Surowiec ponownie się porusza.")
		return
	current_task = {}
	_show_carried_resource()
	state = State.HAULING
	if not move_to(_warehouse_access()):
		abort_task("Brak drogi do magazynu — upuszczam surowiec.")
	else:
		status_changed.emit("HAULING: niosę surowiec do magazynu.")


func _return_idle(message: String) -> void:
	current_task = {}
	state = State.IDLE
	_poll_time = 0.5
	status_changed.emit(message)


func _show_carried_resource() -> void:
	# Ten sam typ zasobu zachowuje kształt/kolor podczas transportu i dropu.
	_carry_visual.mesh = BlockCatalog.resource_mesh(carried_material)
	_carry_visual.material_override = null
	_carry_visual.scale = Vector3.ONE * 0.875
	_feedback.set_part_scale(_carry_visual, _carry_visual.scale)
	_carry_visual.show()


func _exit_tree() -> void:
	_release_equipment_reservation()
	if is_instance_valid(_tasks) and not current_task.is_empty():
		_tasks.release_task(current_task.id, get_instance_id())
	_release_marker_assignment()


func configure_threats(crystal: Node3D) -> void:
	_home_crystal = crystal
	_panic_enemies.clear()
	_threat_scan_time = 0.0


func _scan_threats(delta: float) -> void:
	if role == Role.KNIGHT:
		return
	_threat_scan_time -= delta
	if _threat_scan_time > 0.0 or not _heavy_poll_ready():
		return
	_threat_scan_time = 0.5
	polling_metrics.threat_scans += 1
	if not is_instance_valid(_home_crystal) or not _home_crystal.is_alive():
		return
	for enemy in get_tree().get_nodes_in_group("voxel_enemies"):
		if enemy.get("_world") != _world or not enemy.is_alive():
			continue
		if global_position.distance_squared_to(enemy.global_position) < 16.0:
			_panic_enemies[enemy.get_instance_id()] = weakref(enemy)
	if not _panic_enemies.is_empty() and state != State.FLEEING:
		abort_task("Zagrożenie! Porzucam pracę i upuszczam ładunek.")
		state = State.FLEEING
		_flee_retry_time = 0.0


func _tick_flee(delta: float) -> void:
	for id: int in _panic_enemies.keys():
		var enemy: Node3D = _panic_enemies[id].get_ref()
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree() \
				or not enemy.is_alive() or enemy.get("_world") != _world:
			_panic_enemies.erase(id)
	if _panic_enemies.is_empty() or not is_instance_valid(_home_crystal) or not _home_crystal.is_alive():
		is_moving = false
		velocity = Vector3.ZERO
		_path.clear()
		_panic_enemies.clear()
		_return_idle("Zagrożenie minęło. Wracam do pracy.")
		return
	if is_moving or (_at_anchor and current_cell == _home_crystal.cell):
		return
	_flee_retry_time -= delta
	if _flee_retry_time <= 0.0 and _heavy_poll_ready():
		_flee_retry_time = 0.5
		if move_to(_home_crystal.cell):
			status_changed.emit("FLEEING: uciekam do kryształu.")
		else:
			status_changed.emit("FLEEING: droga do kryształu odcięta. Czekam na przejście.")


func is_alive() -> bool:
	return health > 0 and visible and is_inside_tree() and not is_queued_for_deletion()


func take_damage(amount: int, _attacker: Node3D = null) -> void:
	if amount <= 0 or not is_alive():
		return
	_feedback.flash_hit()
	_world.spawn_hit_feedback(global_position + Vector3.UP * 0.9)
	health = maxi(0, health - amount)
	if health == 0:
		_die("Pracownik poległ. Home: rozpocznij próbę od nowa.")
	else:
		health_changed.emit(health, max_health)


func _die(reason: String) -> void:
	if state == State.DEAD:
		return
	var item_id := equipment_resource_id
	var item_material := Equipment.material_for(Equipment.key_for_role(role)) as Catalog.BlockType
	equipment_resource_id = 0
	health = 0
	set_selected(false)
	health_changed.emit(health, max_health)
	abort_task(reason)
	state = State.DEAD
	if item_id > 0:
		_world.spawn_resource_with_id(item_material, global_position + Vector3.UP * 0.5, item_id)
	velocity = Vector3.ZERO
	_path.clear()
	_waypoints.clear()
	_panic_enemies.clear()
	hide()
	died.emit() # HomeCrystal.civilian_count() widzi od razu brak żywego cywila.


func request_rearm(rack: Node3D) -> bool:
	if not is_alive() or state == State.FALLING or role != Role.CIVILIAN or not autonomy_enabled \
			or not is_instance_valid(rack) or rack.get("_world") != _world or not rack.is_available():
		return false
	if not rack.has_equipment():
		status_changed.emit("Brak mieczy w zbrojowni!")
		return false
	var access: Vector3i = rack.get_access_cell(_planning_start(), self)
	if access.x < 0:
		status_changed.emit("Zbrojownia jest nieosiągalna.")
		return false
	if not rack.reserve_equipment(self):
		status_changed.emit("Wyposażenie zbrojowni jest już zarezerwowane.")
		return false
	# Zachowujemy nową rezerwację podczas porzucania cywilnego zadania.
	# Ponowne F nie może otworzyć okna, w którym ktoś zabierze ten sam miecz.
	var previous_rack := _equip_rack.get_ref() as Node3D if _equip_rack != null else null
	if is_instance_valid(previous_rack) and previous_rack != rack:
		previous_rack.release_equipment(self)
	_equip_rack = null
	abort_task("Idę do zbrojowni. Zwalniam zadanie i odkładam ładunek.")
	unit_order = Orders.create()
	if not is_alive():
		rack.release_equipment(self)
		return false
	_equip_rack = weakref(rack)
	state = State.EQUIPPING
	if not move_to(access):
		abort_task("Zbrojownia jest nieosiągalna.")
		return false
	status_changed.emit("EQUIPPING: idę po miecz i tarczę.")
	return true


func _tick_equipping() -> void:
	var rack := _equip_rack.get_ref() as Node3D if _equip_rack != null else null
	if not is_instance_valid(rack) or not rack.is_available():
		abort_task("Zbrojownia utraciła dostęp lub podporę.")
	elif not is_moving and not rack.equip(self):
		abort_task("Nie dotarłem do zbrojowni — pozostaję cywilem.")


func become_knight(rack: Node3D) -> bool:
	# Tylko ukończone dojście, nigdy zdalna zmiana klasy lub leczenie spamem.
	if not is_alive() or role != Role.CIVILIAN or state != State.EQUIPPING \
			or _equip_rack == null or _equip_rack.get_ref() != rack \
			or not is_instance_valid(rack) or not rack.is_available() \
			or not _at_anchor or is_moving or not rack.can_access_from(current_cell):
		return false
	if not rack.consume_equipment(self):
		return false
	_release_marker_assignment()
	_equip_rack = null
	_panic_enemies.clear()
	role = Role.KNIGHT
	_world.record_tutorial_goal(self, Tutorial.Goal.EQUIPPED)
	state = State.GUARDING
	_knight_scan_time = 0.0
	_combat_time = 0.0
	_apply_role_visual()
	role_changed.emit(role)
	status_changed.emit("GUARDING: rycerz gotowy. Wykrywa wrogów w promieniu 8 m.")
	return true


func _release_equipment_reservation() -> void:
	var rack := _equip_rack.get_ref() as Node3D if _equip_rack != null else null
	if is_instance_valid(rack):
		rack.release_equipment(self)


func _apply_role_visual() -> void:
	var visual := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if visual != null:
		# Materiał konkretnej jednostki, bez zmieniania współdzielonego mesha.
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.28, 0.48, 0.95) if role == Role.KNIGHT else Color(0.12, 0.7, 0.4)
		material.metallic = 0.65 if role == Role.KNIGHT else 0.0
		material.roughness = 0.45
		visual.material_override = material
	for equipment in ["Sword", "Shield"]:
		var item := get_node_or_null(equipment) as MeshInstance3D
		if item == null and role == Role.KNIGHT:
			item = MeshInstance3D.new()
			item.name = equipment
			var box := BoxMesh.new()
			box.size = Vector3(0.09, 0.85, 0.09) if equipment == "Sword" else Vector3(0.12, 0.6, 0.4)
			var metal := StandardMaterial3D.new()
			metal.albedo_color = Color(0.75, 0.84, 0.95)
			metal.metallic = 0.7
			box.material = metal
			item.mesh = box
			item.position = Vector3(0.38, 1.0, 0) if equipment == "Sword" else Vector3(-0.36, 1.0, 0)
			add_child(item)
		if item != null:
			item.visible = role == Role.KNIGHT


func _tick_knight(delta: float) -> void:
	_knight_scan_time -= delta
	_intercept_time -= delta
	var enemy := _knight_target.get_ref() as Node3D if _knight_target != null else null
	var selected_approach := Vector3i(-1, -1, -1)
	if not _valid_enemy(enemy):
		_knight_target = null
		_combat_time = 0.0
		if state != State.GUARDING:
			_stop_combat_route()
			state = State.GUARDING
			_knight_scan_time = 0.0
			status_changed.emit("GUARDING: brak celu. Pilnuję okolicy.")
		if _knight_scan_time > 0.0 or not _heavy_poll_ready():
			return
		_knight_scan_time = 0.5
		enemy = _select_enemy()
		if enemy == null:
			return
		_knight_target = weakref(enemy)
		# _select_enemy już sprawdził dostępność. Nie powtarzamy tej samej
		# serii zapytań A* w tej samej klatce dla wybranego przeciwnika.
		selected_approach = _selected_intercept_cell
		_intercept_time = 0.0
	if global_position.distance_squared_to(enemy.global_position) <= CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE \
			and CombatRules.can_melee(self, enemy):
		_stop_combat_route()
		if state != State.IN_COMBAT:
			state = State.IN_COMBAT
			_combat_time = 0.0
			status_changed.emit("IN_COMBAT: walczę mieczem.")
		_combat_time += delta
		if _combat_time >= knight_attack_seconds:
			_combat_time = 0.0
			enemy.take_damage(knight_damage, self)
		return
	_combat_time = 0.0 # Wyjście z zasięgu przerywa rozpoczęty zamach.
	if state != State.INTERCEPTING:
		state = State.INTERCEPTING
		_intercept_time = 0.0
	if _intercept_time > 0.0 or not _heavy_poll_ready():
		return
	_intercept_time = 0.4
	var approach := selected_approach if selected_approach.x >= 0 else _find_intercept_cell(enemy)
	if approach.x < 0 or not move_to(approach):
		_stop_combat_route()
		_knight_target = null
		state = State.GUARDING
		_knight_scan_time = 0.5
		status_changed.emit("GUARDING: wróg za przeszkodą. Szukam dostępnego celu.")
	else:
		status_changed.emit("INTERCEPTING: przechwytuję wroga.")


func _valid_enemy(enemy: Node3D) -> bool:
	return is_instance_valid(enemy) and enemy.is_inside_tree() and not enemy.is_queued_for_deletion() \
		and enemy.get("_world") == _world and enemy.is_alive() \
		and faction_id in [Faction.Id.PLAYER, Faction.Id.HOSTILE] \
		and enemy.faction_id in [Faction.Id.PLAYER, Faction.Id.HOSTILE] and enemy.faction_id != faction_id


func _select_enemy() -> Node3D:
	polling_metrics.knight_scans += 1
	_selected_intercept_cell = Vector3i(-1, -1, -1)
	var best: Node3D
	var distance := INF
	for candidate in get_tree().get_nodes_in_group("voxel_enemies"):
		if not _valid_enemy(candidate):
			continue
		if unit_order.kind == Orders.Kind.DEFEND and not _inside_defense(candidate):
			continue
		var squared := global_position.distance_squared_to(candidate.global_position)
		if squared > knight_sense_radius * knight_sense_radius or squared >= distance:
			continue
		# Najbliższy niedostępny wróg nie blokuje przechwycenia innego.
		if squared <= CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE and CombatRules.can_melee(self, candidate):
			distance = squared
			best = candidate
			_selected_intercept_cell = Vector3i(-1, -1, -1)
		else:
			var approach := _find_intercept_cell(candidate)
			if approach.x >= 0:
				distance = squared
				best = candidate
				_selected_intercept_cell = approach
	return best


func _find_intercept_cell(enemy: Node3D) -> Vector3i:
	polling_metrics.intercept_plans += 1
	var start := current_cell if _at_anchor else _segment_to
	var best := Vector3i(-1, -1, -1)
	var cost := INF
	var centers: Array[Vector3i] = [enemy.current_cell]
	if not enemy.get("_at_anchor"):
		centers.append(enemy.get("_segment_to"))
	for center in centers:
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in range(-1, 2):
				var cell := center + direction + Vector3i.UP * dy
				if not _pathfinder.is_walkable(cell) or not CombatRules.can_melee_from(
					_world, _pathfinder, cell, _world.to_global(_pathfinder.surface_position(cell)), enemy):
					continue
				polling_metrics.path_queries += 1
				var route := _pathfinder.find_path(start, cell)
				if route.is_empty():
					continue
				var distance := 0.0
				for i in range(1, route.size()):
					distance += Vector3(route[i]).distance_to(Vector3(route[i - 1]))
				if distance < cost:
					cost = distance
					best = cell
	return best


func _stop_combat_route() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	_path.clear()
	# Zachowujemy waypoint rozpoczętego kroku: kolejny move_to nie teleportuje.
