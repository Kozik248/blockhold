class_name HomeCrystal
extends Node3D
var faction_id: int = Faction.Id.PLAYER

const Catalog = preload("res://scripts/block_catalog.gd")
## Cel oblężenia. cell wskazuje solidny blok POD kryształem.

signal health_changed(current: int, maximum: int)
signal destroyed
signal crystal_destroyed # Publiczny sygnał dla przepływu gry.
signal worker_spawned(worker: WorkerAI)
signal status_changed(message: String)

@export var cell := Vector3i(8, 0, 8)
@export_range(1, 10000) var max_health := 100
@export var worker_scene: PackedScene
@export_range(0.1, 300.0, 0.1) var emergency_seconds := 15.0
const INVALID := Vector3i(-1, -1, -1)
const ORE: Catalog.BlockType = Catalog.BlockType.ORE
const SUMMON_SECONDS := 3.0
var health := 100
var lifecycle_id := 0 # Unieważnia zadania sprzed resetu lub zniszczenia.
var _world: Node3D
var _active := false
var _pick_area: Area3D
var _emergency_elapsed := 0.0
var _retry_time := 0.0
var _spawning := false
var _completing := false


func serialize() -> Dictionary:
	return {
		"cell": cell, "position": global_position, "transform": global_transform,
		"health": health, "max_health": max_health, "active": _active,
		"emergency_seconds": emergency_seconds,
		# Przy zablokowanym sąsiedztwie licznik może przekroczyć termin.
		# W zapisie zachowujemy „ratunek już gotowy”, bez nieograniczonego czasu.
		"emergency_elapsed": minf(_emergency_elapsed, emergency_seconds), "retry_time": _retry_time,
	}


## Nie emitujemy crystal_destroyed podczas częściowego odczytu sceny.
## GameFlowManager sprawdza przegraną dopiero po ukończeniu całego restore.
func deserialize(data: Dictionary) -> void:
	lifecycle_id += 1
	cell = data.get("cell", cell)
	max_health = maxi(1, int(data.get("max_health", max_health)))
	health = clampi(int(data.get("health", max_health)), 0, max_health)
	_active = bool(data.get("active", true))
	emergency_seconds = maxf(0.1, float(data.get("emergency_seconds", emergency_seconds)))
	_emergency_elapsed = clampf(float(data.get("emergency_elapsed", 0.0)), 0.0, emergency_seconds)
	_retry_time = maxf(0.0, float(data.get("retry_time", 0.0)))
	_spawning = false
	_completing = false
	var saved_transform: Transform3D = data.get("transform", global_transform)
	global_transform = saved_transform
	global_position = data.get("position", saved_transform.origin)
	visible = _active and health > 0
	_refresh_pick_area()
	health_changed.emit(health, max_health)

var emergency_remaining: float:
	get:
		return maxf(0.0, emergency_seconds - _emergency_elapsed)


func _ready() -> void:
	# Runtime load avoids a preload cycle: scene -> WorkerAI -> HomeCrystal.
	if worker_scene == null:
		worker_scene = load("res://scenes/worker.tscn") as PackedScene
	_pick_area = Area3D.new()
	_pick_area.name = "PickArea"
	_pick_area.collision_layer = 0
	_pick_area.collision_mask = 0
	_pick_area.monitoring = false
	_pick_area.monitorable = false
	var pick_shape := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.48
	shape.height = 1.6
	pick_shape.shape = shape
	pick_shape.position.y = 0.8
	_pick_area.add_child(pick_shape)
	add_child(_pick_area)
	# Model dekoracyjny nie zajmuje grafu i nie blokuje dojścia do celu.
	if get_node_or_null("CrystalTop") == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.16, 0.7, 1.0)
		material.metallic = 0.45
		material.roughness = 0.25
		material.emission_enabled = true
		material.emission = Color(0.05, 0.25, 0.5)
		for upper in [true, false]:
			var part := MeshInstance3D.new()
			part.name = "CrystalTop" if upper else "CrystalBottom"
			var mesh := CylinderMesh.new()
			mesh.radial_segments = 6
			mesh.rings = 1
			mesh.height = 0.8
			mesh.top_radius = 0.0 if upper else 0.45
			mesh.bottom_radius = 0.45 if upper else 0.0
			mesh.material = material
			part.mesh = mesh
			part.position.y = 1.2 if upper else 0.4
			add_child(part)
		var base := MeshInstance3D.new()
		base.name = "GoldBase"
		var base_mesh := CylinderMesh.new()
		base_mesh.top_radius = 0.55
		base_mesh.bottom_radius = 0.6
		base_mesh.height = 0.12
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.95, 0.65, 0.12)
		gold.metallic = 0.6
		base_mesh.material = gold
		base.mesh = base_mesh
		base.position.y = 0.06
		add_child(base)


func configure(world: Node3D) -> void:
	_world = world
	if world.has_method("get_entity_id"):
		world.get_entity_id(self)
	global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))


func reset_crystal(active: bool = true) -> void:
	lifecycle_id += 1
	_emergency_elapsed = 0.0
	_retry_time = 0.0
	_active = active
	health = max_health
	visible = active
	if is_instance_valid(_world):
		global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))
	_refresh_pick_area()
	health_changed.emit(health, max_health)


func is_alive() -> bool:
	return _active and health > 0 and not is_queued_for_deletion()


func take_damage(amount: int) -> void:
	if amount <= 0 or not is_alive():
		return
	if is_instance_valid(_world) and _world.game_session.active and _world.game_session.status == 2:
		return # Rozstrzygnięte zwycięstwo nie przyjmuje spóźnionego ciosu.
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	if health == 0:
		lifecycle_id += 1
		_emergency_elapsed = 0.0
		_retry_time = 0.0
		visible = false
		_refresh_pick_area()
		destroyed.emit()
		crystal_destroyed.emit() # Po sprzątaniu dotychczasowych systemów świata.


func notify_world_changed() -> void:
	# Bez podpory nie utrzymujemy celu zawieszonego w powietrzu.
	if is_alive() and is_instance_valid(_world) and _world.get_voxel_material(cell) == Catalog.BlockType.AIR:
		take_damage(health)


func _refresh_pick_area() -> void:
	if is_instance_valid(_pick_area):
		_pick_area.collision_layer = 8 if is_alive() else 0


func _usable() -> bool:
	return is_alive() and is_inside_tree() and is_instance_valid(_world) \
		and _world.is_inside_tree() and not _world.is_queued_for_deletion() \
		and not _world.get("_resetting_environment") and _world.get_home_crystal() == self


## Każdy rytuał wykonuje się przy sąsiednim kafelku, nigdy przez ścianę.
func can_access_from(stand: Vector3i) -> bool:
	if not _usable():
		return false
	var nav: VoxelPathfinder = _world.get_node("VoxelPathfinder")
	var offset := stand - cell
	if not nav.is_walkable(stand) or absi(offset.x) + absi(offset.z) != 1 or absi(offset.y) > 1:
		return false
	var hand := nav.surface_position(stand) + Vector3.UP * 0.85
	var target := Vector3(cell) + Vector3(0.5, 1.8, 0.5)
	if hand.distance_to(target) > 2.0:
		return false
	var steps := maxi(1, ceili(hand.distance_to(target) / 0.1))
	for i in range(1, steps + 1):
		if _world.is_solid_at(hand.lerp(target, float(i) / steps)):
			return false
	return true


func _adjacent_cells() -> Array[Vector3i]:
	var candidates: Array[Vector3i] = []
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		for dy in [0, -1, 1]:
			candidates.append(cell + direction + Vector3i.UP * dy)
	return candidates


func get_access_cell(from_cell: Vector3i, worker: WorkerAI = null) -> Vector3i:
	if not _usable():
		return INVALID
	var nav: VoxelPathfinder = _world.get_node("VoxelPathfinder")
	var best := INVALID
	var distance := INF
	for stand in _adjacent_cells():
		if not can_access_from(stand):
			continue
		if worker != null and not _world.worker_traffic.stand_available(worker, stand): continue
		var route := nav.find_path_from_occupied_start(from_cell, stand)
		if not route.is_empty() and route.size() < distance:
			best = stand
			distance = route.size()
	return best


func _spawn_cell() -> Vector3i:
	var nav: VoxelPathfinder = _world.get_node("VoxelPathfinder")
	for stand in _adjacent_cells():
		if not can_access_from(stand) or nav.find_path(cell, stand).is_empty():
			continue
		if _spawn_space_clear(stand):
			return stand
	return INVALID


func _spawn_space_clear(stand: Vector3i) -> bool:
	var nav: VoxelPathfinder = _world.get_node("VoxelPathfinder")
	var feet := nav.surface_position(stand)
	var bounds := AABB(feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
	for y in range(floori(bounds.position.y), ceili(bounds.end.y)):
		var occupied := Vector3i(stand.x, y, stand.z)
		if _world.has_blueprint(occupied):
			return false
		for solid: AABB in _world.get_cell_collision_boxes(occupied, true):
			if bounds.intersects(solid):
				return false
	for group in ["voxel_workers", "voxel_enemies"]:
		for actor in get_tree().get_nodes_in_group(group):
			if actor.get("_world") != _world or not actor.is_alive() or not actor.visible:
				continue
			var actor_feet: Vector3 = _world.to_local(actor.global_position)
			var occupied := AABB(actor_feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
			if bounds.intersects(occupied.grow(0.02)):
				return false
	var inventory: WarehouseInventory = _world.get_node("WarehouseMarker")
	# Both loose pooled DebrisBlock and lightweight StoredResource occupy space.
	for body: Node3D in _world.get_node("Debris").get_children():
		if body.picked_up or body.is_queued_for_deletion():
			continue
		var half := inventory._body_half_extents(body)
		var occupied := AABB(_world.to_local(body.global_position) - half, half * 2.0)
		if bounds.intersects(occupied.grow(0.02)):
			return false
	return true


## Publiczny darmowy spawn służy także inicjalizacji i ratowaniu gospodarki.
func spawn_worker() -> WorkerAI:
	return _create_worker(true)


## Start nowej wyspy: istniejąca kapsułka pozostaje pierwszym cywilem.
## Każdy następny spawn ponownie sprawdza zajętość kafelków, więc jednostki
## nie nakładają się. Ta sama inicjalizacja służy rytuałom i ratowaniu bazy.
func spawn_initial_workers(total: int = 4) -> int:
	if not _usable():
		return civilian_count()
	while civilian_count() < total:
		if spawn_worker() == null:
			break # Brak miejsca nie pozwala teleportować kapsułki przez przeszkodę.
	return civilian_count()


func _create_worker(notify: bool) -> WorkerAI:
	if _spawning or not _usable() or worker_scene == null or not worker_scene.can_instantiate():
		return null
	_spawning = true
	var generation := lifecycle_id
	var stand := _spawn_cell()
	if stand == INVALID:
		_spawning = false
		return null
	var instance := worker_scene.instantiate()
	var worker := instance as WorkerAI
	if worker == null:
		instance.free()
		_spawning = false
		return null
	var initialized: bool = _world.initialize_worker(worker, stand)
	if not initialized or not is_instance_valid(worker) or not _usable() or lifecycle_id != generation:
		if is_instance_valid(worker):
			worker.free()
		if is_instance_valid(_world) and _world.is_inside_tree():
			_world._on_population_changed()
		_spawning = false
		return null
	_spawning = false
	if notify:
		worker_spawned.emit(worker)
	return worker if is_instance_valid(worker) else null


## Zużycie rudy następuje dopiero po znalezieniu miejsca i inicjalizacji kapsułki.
## Sygnały konfiguracji mogą anulować zadanie; wówczas wycofujemy nową jednostkę.
func complete_summon(worker: WorkerAI) -> bool:
	if _completing or not _valid_ritual(worker):
		return false
	_completing = true
	var generation := lifecycle_id
	var manager: TaskManager = _world.get_node("TaskManager")
	var task_id: int = worker.current_task.id
	var newborn := _create_worker(false)
	if newborn == null:
		_completing = false
		return false
	if lifecycle_id != generation or not _valid_ritual(worker) \
			or not manager.consume_resources(task_id, worker.get_instance_id(), ORE):
		newborn.free()
		# reset_to() emituje role_changed podczas konfiguracji. Wycofanie
		# kapsułki musi więc również wycofać pokazaną w HUD liczbę cywilów.
		_world._on_population_changed()
		_completing = false
		return false
	worker.carried_material = Catalog.BlockType.AIR
	manager.complete_task(task_id, worker.get_instance_id())
	if is_instance_valid(newborn):
		worker_spawned.emit(newborn)
		status_changed.emit("Przyzwano nowego cywila · zużyto 1 rudę.")
	_completing = false
	return true


func _valid_ritual(worker: WorkerAI) -> bool:
	if not _usable() or not is_instance_valid(worker) or worker.get("_world") != _world \
			or not worker.is_alive() or worker.role != WorkerAI.Role.CIVILIAN \
			or worker.state != WorkerAI.State.WORKING or worker.is_moving or not worker._at_anchor \
			or worker._work_time < SUMMON_SECONDS or worker.carried_material != ORE \
			or not can_access_from(worker.current_cell):
		return false
	var manager: TaskManager = _world.get_node("TaskManager")
	var task := worker.current_task
	var task_id: int = task.get("id", -1)
	return task.get("type", -1) == TaskManager.TaskType.SUMMON_WORKER \
		and manager.get_summon_crystal(task) == self \
		and manager.owns_task(task_id, worker.get_instance_id()) \
		and manager.resources_ready(task_id, worker.get_instance_id(), ORE)


func civilian_count() -> int:
	if not is_instance_valid(_world) or not is_inside_tree():
		return 0
	var count := 0
	for worker in get_tree().get_nodes_in_group("voxel_workers"):
		if worker.get("_world") == _world and worker.is_alive() and not worker.is_queued_for_deletion() \
				and worker.role == WorkerAI.Role.CIVILIAN:
			count += 1
	return count


func _physics_process(delta: float) -> void:
	if not _usable() or civilian_count() > 0:
		_emergency_elapsed = 0.0
		_retry_time = 0.0
		return
	_emergency_elapsed += maxf(delta, 0.0)
	_retry_time = maxf(0.0, _retry_time - delta)
	if _emergency_elapsed < emergency_seconds or _retry_time > 0.0:
		return
	_retry_time = 0.5 # Zablokowane sąsiedztwo: czekamy na miejsce, bez teleportacji.
	var worker := spawn_worker()
	if worker != null:
		_emergency_elapsed = 0.0
		_retry_time = 0.0
		status_changed.emit("Awaryjne przyzwanie cywila!")
