class_name EnemyAI
extends CharacterBody3D
const Regeneration = preload("res://scripts/unit_regeneration.gd")
var _regeneration: Dictionary = Regeneration.create()
const HealthValues = preload("res://scripts/unit_health_values.gd")
const DamageProfile = preload("res://scripts/unit_damage_profile.gd")
var _damage_profile: Dictionary = DamageProfile.create()
var faction_id: int = Faction.Id.HOSTILE
## Ruch po podporach jak u pracownika. Kosztowna krawędź oblężenia jest
## tylko planem: przed ruchem wróg musi fizycznie usunąć wszystkie przeszkody.

signal died
signal removed_from_battle(counts_as_defeat: bool)
signal state_changed(new_state: int)

const VisualFeedback = preload("res://scripts/unit_visual_feedback.gd")
const PollingSchedule = preload("res://scripts/ai_polling_schedule.gd")
const Locomotion = preload("res://scripts/agent_locomotion.gd")
const Catalog = preload("res://scripts/block_catalog.gd")
var _feedback: VisualFeedback

enum State { MOVING_TO_CRYSTAL, ATTACKING_WALL, ATTACKING_CRYSTAL, IN_COMBAT, FALLING }
@export_range(0.1, 10.0) var move_speed := 1.2
@export_range(0.01, 30.0) var wall_attack_seconds := 2.0
@export_range(0.01, 30.0) var crystal_attack_seconds := 1.0
@export_range(1, 1000) var crystal_damage := 10
@export_range(1, 1000) var max_health: float = 80.0
@export_range(0.01, 30.0) var melee_attack_seconds := 1.5
@export_range(1, 1000) var melee_damage := 20
@export_range(1, 60, 1) var ai_tick_interval := 12
@export var kill_z := -30.0

var health: float = 80.0
var state: State = State.MOVING_TO_CRYSTAL
var current_cell := Vector3i.ZERO
var is_moving := false
var _world: Node3D
var _pathfinder: VoxelPathfinder
var _crystal: Node3D
var _path: Array[Vector3i] = []
var _path_index := 1
var _graph_dirty := true
var _retry_time := 0.0
var _at_anchor := true
var _segment_to := Vector3i.ZERO
var _waypoints: Array[Vector3] = []
var _waypoint_index := 0
var _attack_time := 0.0
var _wall_cell := Vector3i(-1, -1, -1)
var _awaiting_removal := false
var _configured := false
var _dead := false
var _combat_target: Node3D
var _ai_poll_slot := PollingSchedule.claim_slot()
var _wall_visibility_revision := -1
var _wall_hit_position := Vector3.ZERO
var _wall_route_cell := Vector3i(-1, -1, -1)
var _movement_applied := false
var _controlled_air_step := false
var _contact_initialized := false
var polling_metrics := {"knight_scans": 0, "path_queries": 0, "wall_visibility_checks": 0}


func serialize() -> Dictionary:
	var record := {
		"position": global_position, "transform": global_transform,
		"cell": current_cell, "health": HealthValues.save_number(health), "max_health": HealthValues.save_number(max_health),
		"segment": {"at_anchor": _at_anchor, "target": _segment_to,
			"waypoints": _waypoints.duplicate(), "waypoint_index": _waypoint_index},
		"falling": state == State.FALLING, "velocity": velocity,
	}
	if not _damage_profile.resistances.is_empty(): record.damage_profile = get_damage_profile()
	if _regeneration.rate > 0.0: record.regeneration = _regeneration.duplicate(true)
	return record


## Odtwarzamy geometrię rozpoczętego kroku, ale nie dawny cel walki ani
## licznik uderzenia. Oblężenie ponownie wyliczy cel z odbudowanego świata.
func deserialize(data: Dictionary) -> void:
	_regeneration = data.get("regeneration",Regeneration.create()).duplicate(true)
	_damage_profile = DamageProfile.create()
	if DamageProfile.valid(data.get("damage_profile")): _damage_profile = data.damage_profile.duplicate(true)
	current_cell = data.get("cell", current_cell)
	max_health = maxf(1.0, float(data.get("max_health", max_health)))
	health = clampf(float(data.get("health", max_health)), 0.0, max_health)
	var saved_transform: Transform3D = data.get("transform", global_transform)
	global_transform = saved_transform
	global_position = data.get("position", saved_transform.origin)
	_dead = health <= 0
	visible = not _dead
	_combat_target = null
	_attack_time = 0.0
	_wall_cell = Vector3i(-1, -1, -1)
	_wall_visibility_revision = -1
	_awaiting_removal = false
	_retry_time = 0.0
	_graph_dirty = true
	state = State.FALLING if bool(data.get("falling", false)) else State.MOVING_TO_CRYSTAL
	velocity = data.get("velocity", Vector3.ZERO) if state == State.FALLING else Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0
	_contact_initialized = false
	is_moving = false
	_at_anchor = true
	_segment_to = current_cell
	_path.clear()
	_path_index = 1
	_waypoints.clear()
	_waypoint_index = 0
	var segment: Dictionary = data.get("segment", {})
	var points: Array = segment.get("waypoints", [])
	var index := int(segment.get("waypoint_index", 0))
	if not _dead and state != State.FALLING and not bool(segment.get("at_anchor", true)) \
			and not points.is_empty() and index >= 0 and index < points.size():
		_at_anchor = false
		_segment_to = segment.get("target", current_cell)
		_waypoints.assign(points)
		_waypoint_index = index
		_path.assign([current_cell, _segment_to])
		_path_index = 1
		is_moving = Locomotion.can_transition(_world, _pathfinder, current_cell, _segment_to)
	_feedback.reset_pose()


func _ready() -> void:
	_feedback = VisualFeedback.new()
	_feedback.name = "VisualFeedback"
	add_child(_feedback)
	_feedback.configure(self,true)


func configure(pathfinder: VoxelPathfinder, world: Node3D, crystal: Node3D, start_cell: Vector3i,
		restoring: bool = false) -> bool:
	if not is_instance_valid(crystal) or (not restoring and not crystal.is_alive()):
		return false
	if not restoring and not pathfinder.is_walkable(start_cell):
		return false
	if restoring and not StructuralIntegrityManager.contains(start_cell):
		return false
	if is_instance_valid(_pathfinder) and _pathfinder.graph_changed.is_connected(_on_graph_changed):
		_pathfinder.graph_changed.disconnect(_on_graph_changed)
	_pathfinder = pathfinder
	_world = world
	if _world.has_method("get_entity_id"):
		_world.get_entity_id(self)
	_crystal = crystal
	_pathfinder.graph_changed.connect(_on_graph_changed)
	current_cell = start_cell
	_segment_to = start_cell
	global_position = _world.to_global(_pathfinder.surface_position(start_cell))
	_at_anchor = true
	_graph_dirty = true
	_configured = true
	_dead = false
	_combat_target = null
	state = State.MOVING_TO_CRYSTAL
	_attack_time = 0.0
	_wall_visibility_revision = -1
	health = max_health
	velocity = Vector3.ZERO
	_contact_initialized = false
	is_moving = false
	_path.clear()
	_path_index = 1
	_waypoints.clear()
	_waypoint_index = 0
	_feedback.reset_pose()
	Locomotion.configure(self)
	process_physics_priority = 5
	add_to_group("voxel_enemies")
	return true


func is_alive() -> bool:
	return _configured and not _dead and health > 0 and is_inside_tree() and not is_queued_for_deletion()


func take_damage(amount: float, attacker: Node3D = null) -> void:
	take_typed_damage(amount,DamageProfile.Kind.MELEE,attacker)


func take_typed_damage(amount: float, kind: int, attacker: Node3D = null) -> void:
	amount = DamageProfile.apply(amount,kind,_damage_profile)
	if not HealthValues.valid_amount(amount) or not is_alive():
		return
	_feedback.flash_hit()
	_world.spawn_hit_feedback(global_position + Vector3.UP * 0.9)
	_regeneration.damage_age = 0.0
	health = HealthValues.damage(health,amount)
	_feedback.update_health(health,max_health,true)
	_world.play_world_sound(preload("res://scripts/audio_manager.gd").UNIT_HIT,global_position+Vector3.UP*0.9)
	if health == 0:
		_die(true)
	elif _is_knight(attacker) and CombatRules.can_melee(self, attacker):
		# Trafienie natychmiast przerywa także rozpoczęte bicie muru/kryształu.
		if state != State.FALLING:
			_engage(attacker)



func heal(amount: float) -> float:
	if not is_alive(): return 0.0
	var previous := health
	health = HealthValues.healed(health,max_health,amount)
	if health == previous: return 0.0
	_feedback.update_health(health,max_health)
	return health-previous

func despawn() -> void:
	# Reset i klawisz czyszczenia sceny nie są zwycięstwem: nie generują łupu.
	_die(false, false)


func _die(drop_loot: bool, counts_as_defeat: bool = true) -> void:
	if _dead:
		return
	_dead = true
	health = 0
	is_moving = false
	velocity = Vector3.ZERO
	_combat_target = null
	if drop_loot: _world.spawn_unit_death_feedback(self)
	hide()
	# Flaga śmierci jest ustawiona PRZED sygnałem i spawnem; jeden wróg = jeden łup.
	if drop_loot and is_inside_tree() and is_instance_valid(_world) \
			and _world.is_inside_tree() and not _world.is_queued_for_deletion():
		_world.spawn_debris(Catalog.BlockType.STONE, global_position + Vector3.UP * 0.4)
	removed_from_battle.emit(counts_as_defeat)
	died.emit()
	queue_free()


func _enter_falling() -> void:
	if state == State.FALLING:
		return
	# Upadek ma priorytet nad ciosem i całą trasą oblężenia. Nie pozostawiamy
	# rozpoczętego licznika, który mógłby uderzyć z innego piętra po lądowaniu.
	_combat_target = null
	_attack_time = 0.0
	_wall_cell = Vector3i(-1, -1, -1)
	_wall_visibility_revision = -1
	_wall_route_cell = Vector3i(-1, -1, -1)
	_awaiting_removal = false
	_path.clear()
	_path_index = 1
	_waypoints.clear()
	_waypoint_index = 0
	_at_anchor = true
	_segment_to = current_cell
	_graph_dirty = true
	_retry_time = 0.0
	is_moving = false
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = minf(0.0, velocity.y)
	_set_state(State.FALLING)
	_feedback.reset_pose()


func _recover_after_landing(support_cell: Vector3i) -> void:
	# Komórka oznacza podporę pod STOPAMI, nie komórkę mieszczącą tułów.
	# Nie przenosimy kapsułki do środka: zachowujemy pozycję kontaktu Jolta.
	current_cell = support_cell
	_segment_to = support_cell
	_at_anchor = true
	_path.clear()
	_path_index = 1
	_waypoints.clear()
	_waypoint_index = 0
	velocity = Vector3.ZERO
	is_moving = false
	_graph_dirty = true
	_retry_time = 0.0
	_set_state(State.MOVING_TO_CRYSTAL)


func _physics_process(delta: float) -> void:
	if not is_alive() or delta <= 0.0:
		return
	if global_position.y < kill_z:
		_die(false) # Łup w pustce jest nieosiągalny, więc nie tworzymy go.
		return
	_tick_regeneration(delta)
	_feedback.begin_tick()
	var support := Locomotion.support_cell(self, _world)
	var stepping := state == State.MOVING_TO_CRYSTAL \
		and Locomotion.allows_air_transition(self, _world, _pathfinder,
			current_cell, _segment_to, _at_anchor)
	_controlled_air_step = stepping and not is_on_floor()
	if state != State.FALLING and not stepping \
			and (support.x < 0 or (_contact_initialized and not is_on_floor())):
		_enter_falling()
	if state == State.FALLING:
		Locomotion.tick_falling(self, delta)
		_contact_initialized = true
		if global_position.y < kill_z:
			_die(false)
			return
		support = Locomotion.support_cell(self, _world)
		if is_on_floor() and support.x >= 0:
			_recover_after_landing(support)
		_feedback.update_motion(false,delta)
		return
	# Jeden ruch fizyczny także podczas czekania, bicia muru oraz walki.
	# _tick_grounded_ai() może wcześnie wrócić, ale nie pomija grawitacji.
	_movement_applied = false
	velocity.x = 0.0
	velocity.z = 0.0
	is_moving = false
	var visual_start := global_position
	_tick_grounded_ai(delta)
	if not _movement_applied:
		Locomotion.tick_idle(self, delta)
	_contact_initialized = true
	if global_position.y < kill_z:
		_die(false)
		return
	support = Locomotion.support_cell(self, _world)
	stepping = state == State.MOVING_TO_CRYSTAL \
		and Locomotion.allows_air_transition(self, _world, _pathfinder,
			current_cell, _segment_to, _at_anchor)
	if not stepping and (support.x < 0 or not is_on_floor()):
		_enter_falling()
	var visual_delta := Vector2(global_position.x - visual_start.x,global_position.z - visual_start.z)
	_feedback.update_motion(state != State.FALLING and is_moving and visual_delta.length_squared() > 0.000001,delta)


func _tick_grounded_ai(delta: float) -> void:
	# Koniec rundy zatrzymuje również walkę wręcz, nie tylko marsz do kryształu.
	if not is_instance_valid(_crystal) or not _crystal.is_alive():
		return
	# Walka z sąsiednim rycerzem ma pierwszeństwo przed całą logiką oblężenia.
	if not _controlled_air_step and _tick_combat(delta):
		return
	_retry_time = maxf(0.0, _retry_time - delta)
	if _at_anchor and current_cell == _crystal.cell and _pathfinder.is_walkable(current_cell):
		_set_state(State.ATTACKING_CRYSTAL)
		_attack_time += delta
		_feedback.set_combat(_crystal.global_position,_attack_time / maxf(0.001,crystal_attack_seconds))
		if _attack_time >= crystal_attack_seconds:
			_attack_time = 0.0
			_crystal.take_damage(crystal_damage)
			_feedback.confirm_attack_contact()
		return
	# Graf może zmienić się dla całej fali jednocześnie. Przeliczenia trasy
	# mają osobne fazy, ale aktualny krok nadal jest sprawdzany co tick.
	if _at_anchor and (_graph_dirty or (_path.is_empty() and _retry_time <= 0.0)) \
			and _heavy_poll_ready():
		_replan()
	if _at_anchor and (_path.is_empty() or _path_index >= _path.size()):
		_set_state(State.MOVING_TO_CRYSTAL)
		return
	var next_cell := _path[_path_index] if _at_anchor else _segment_to
	# Brak podporu nie jest ścianą. Nie niszczymy dna ani nie przeskakujemy dziury.
	var open_step := Locomotion.can_transition(_world, _pathfinder, current_cell, next_cell)
	if not open_step and not _pathfinder.can_siege_step(current_cell, next_cell):
		# Cel kroku mógł zniknąć, choć wróg jeszcze stoi nad starą podporą.
		# Przerwanie segmentu umożliwia nowy A* z faktycznego pola bez
		# przesuwania jednostki do środka; brak podłogi przejmie FALLING.
		if not _at_anchor:
			var support := Locomotion.support_cell(self, _world)
			if support.x >= 0:
				_recover_after_landing(support)
		_set_state(State.MOVING_TO_CRYSTAL)
		return
	if not open_step:
		_attack_wall(next_cell, delta)
		return
	_set_state(State.MOVING_TO_CRYSTAL)
	_wall_cell = Vector3i(-1, -1, -1)
	_awaiting_removal = false
	if _at_anchor and not _begin_segment(next_cell):
		return # Graf może chwilowo wstrzymać wydanie nowych waypointów.
	_advance_segment(delta)


func _is_knight(candidate: Node3D) -> bool:
	return (
		is_instance_valid(candidate) and not candidate.is_queued_for_deletion()
		and candidate.is_inside_tree()
		and candidate.has_method("is_alive") and candidate.is_alive()
		and candidate.get("role") == 1 and candidate.get("_world") == _world
		and Faction.are_hostile(faction_id, candidate.get("faction_id"))
	)


func _heavy_poll_ready() -> bool:
	return PollingSchedule.should_poll(self, _ai_poll_slot, ai_tick_interval)


func _engage(knight: Node3D) -> void:
	if _combat_target != knight:
		_combat_target = knight
		_attack_time = 0.0
	_set_state(State.IN_COMBAT)
	is_moving = false
	velocity = Vector3.ZERO
	_wall_cell = Vector3i(-1, -1, -1)
	_awaiting_removal = false
	# Waypointy rozpoczętego kroku zostają: po walce nie ma teleportacji.


func _tick_combat(delta: float) -> bool:
	var target: Node3D = null
	# Sprawdzenie przed typowanym wywołaniem obejmuje także już zwolniony Node.
	if is_instance_valid(_combat_target) and _is_knight(_combat_target) \
			and global_position.distance_squared_to(_combat_target.global_position) <= CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE \
			and CombatRules.can_melee(self, _combat_target):
		target = _combat_target
	elif _heavy_poll_ready():
		polling_metrics.knight_scans += 1
		var nearest := INF
		for node in get_tree().get_nodes_in_group("voxel_workers"):
			var knight := node as Node3D
			if not _is_knight(knight):
				continue
			var distance := global_position.distance_squared_to(knight.global_position)
			# Tani filtr przed sprawdzaniem krawędzi i voxelowej widoczności.
			if distance > CombatRules.MELEE_RANGE * CombatRules.MELEE_RANGE \
					or distance >= nearest or not CombatRules.can_melee(self, knight):
				continue
			if distance < nearest:
				nearest = distance
				target = knight
	if target == null:
		_combat_target = null
		if state == State.IN_COMBAT:
			_set_state(State.MOVING_TO_CRYSTAL)
			_graph_dirty = true
		return false
	_engage(target)
	_attack_time += delta
	_feedback.set_combat(target.global_position,_attack_time / maxf(0.001,melee_attack_seconds))
	if _attack_time >= melee_attack_seconds:
		# Maksymalnie jeden cios na tick; pauza nie kumuluje serii ciosów.
		_attack_time = 0.0
		target.take_damage(melee_damage, self)
		_feedback.confirm_attack_contact()
	return true


func _replan() -> void:
	polling_metrics.path_queries += 1
	_graph_dirty = false
	_retry_time = 1.0
	_path = _pathfinder.find_enemy_path(current_cell, _crystal.cell)
	_path_index = 1


func _begin_segment(next_cell: Vector3i) -> bool:
	var points := _pathfinder.transition_waypoints(current_cell, next_cell)
	if points.is_empty():
		return false
	_segment_to = next_cell
	_at_anchor = false
	_waypoint_index = 0
	_waypoints.clear()
	for waypoint in points:
		_waypoints.append(_world.to_global(waypoint))
	return true

func _advance_segment(delta: float) -> void:
	var result := Locomotion.advance_waypoints(self, _world, _pathfinder,
		current_cell, _segment_to, _waypoints, _waypoint_index, move_speed, delta)
	_movement_applied = true
	_waypoint_index = int(result.index)
	is_moving = bool(result.moving)
	if bool(result.falling):
		_enter_falling()
	elif _waypoint_index >= _waypoints.size():
		current_cell = _segment_to
		_at_anchor = true
		_path_index += 1
		is_moving = false


func _attack_wall(next_cell: Vector3i, delta: float) -> void:
	var chosen := Vector3i(-1, -1, -1)
	# Stojący oblężnik nie musi powtarzać voxelowego raycastu 60 razy/s.
	# Cache wygasa przy każdym update grafu lub zmianie pozycji jednostki.
	if _wall_visibility_revision == _pathfinder.graph_revision \
			and _wall_route_cell == next_cell \
			and global_position.is_equal_approx(_wall_hit_position) \
			and _world.get_voxel_material(_wall_cell) != Catalog.BlockType.AIR:
		chosen = _wall_cell
	else:
		for cell in _pathfinder.siege_blockers(current_cell, next_cell):
			if _can_hit(cell):
				chosen = cell
				_wall_visibility_revision = _pathfinder.graph_revision
				_wall_hit_position = global_position
				_wall_route_cell = next_cell
				break
	if chosen.x < 0:
		_set_state(State.MOVING_TO_CRYSTAL)
		return
	if chosen != _wall_cell:
		_wall_cell = chosen
		_attack_time = 0.0
		_awaiting_removal = false
	_set_state(State.ATTACKING_WALL)
	_attack_time += delta
	if not _awaiting_removal:
		_feedback.set_combat(_world.to_global(Vector3(_wall_cell)+Vector3.ONE*0.5),_attack_time / maxf(0.001,wall_attack_seconds))
	if _awaiting_removal:
		# Kolejka świata przetwarza usunięcie w następnym ticku; nadal stoimy.
		# Ponowienie pomaga również, gdy inny system chwilowo odrzuci żądanie.
		if _attack_time >= 1.0:
			_world.request_remove_voxel(_wall_cell)
			_attack_time = 0.0
	elif _attack_time >= wall_attack_seconds:
		_world.request_remove_voxel(_wall_cell)
		_awaiting_removal = true
		_attack_time = 0.0


func _can_hit(cell: Vector3i) -> bool:
	polling_metrics.wall_visibility_checks += 1
	if _world.get_voxel_material(cell) == Catalog.BlockType.AIR:
		return false
	var hand: Vector3 = _world.to_local(global_position) + Vector3.UP * 0.85
	var target := Vector3(cell) + Vector3.ONE * 0.5
	if hand.distance_to(target) > 2.0:
		return false
	# Nie atakujemy odległej ściany przez bliższą, ani z drugiego końca trasy.
	var steps := maxi(1, ceili(hand.distance_to(target) / 0.1))
	for i in range(1, steps + 1):
		var sample := Vector3i(hand.lerp(target, float(i) / steps).floor())
		if sample != cell and _world.get_voxel_material(sample) != Catalog.BlockType.AIR:
			return false
	return true


func _on_graph_changed() -> void:
	if not is_inside_tree():
		return # Tree removals can emit navigation changes during scene teardown.
	_graph_dirty = true
	_wall_visibility_revision = -1
	# Zmiana grafu nie kasuje pionowej prędkości spadającej jednostki.
	if state == State.FALLING:
		return
	if _configured and is_instance_valid(_world) \
			and Locomotion.support_cell(self, _world).x < 0 \
			and not (state == State.MOVING_TO_CRYSTAL \
				and Locomotion.allows_air_transition(self, _world, _pathfinder,
					current_cell, _segment_to, _at_anchor)):
		_enter_falling()
		return
	# Zostawiamy waypointy rozpoczętego odcinka tylko wtedy, gdy fizyczna
	# podpora istnieje. Zniknięcie podłogi przejmie następny tick fizyki.
	if not _at_anchor and not _pathfinder.can_step(current_cell, _segment_to):
		is_moving = false
		velocity.x = 0.0
		velocity.z = 0.0


func _set_state(value: State) -> void:
	if state == value:
		return
	state = value
	_attack_time = 0.0
	state_changed.emit(state)

func configure_damage_profile(profile: Dictionary) -> bool:
	if not DamageProfile.valid(profile): return false
	_damage_profile = profile.duplicate(true)
	return true

func get_damage_profile() -> Dictionary:
	return _damage_profile.duplicate(true)

func configure_regeneration(profile: Dictionary) -> bool:
	if not Regeneration.valid_profile(profile): return false
	_regeneration = Regeneration.create(float(profile.rate),float(profile.delay))
	return true

func get_regeneration_state() -> Dictionary:
	return _regeneration.duplicate(true)

func _tick_regeneration(delta: float) -> void:
	if not is_alive() or _regeneration.rate <= 0.0: return
	var amount := Regeneration.advance(_regeneration,delta)
	if amount > 0.0: heal(amount)
