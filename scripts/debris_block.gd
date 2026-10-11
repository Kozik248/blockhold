class_name DebrisBlock
extends RigidBody3D
## Fizyczny gruz/surowiec. Mesh i Shape są współdzielone.
## Dopiero leżący, uśpiony surowiec zgłasza zadanie transportu.
## Magazyn zastępuje ciało lekkim StoredResource i zwraca je do puli.

enum ResourceType { STONE_CHUNK, ORE_CHUNK, WOOD_LOG, WOOD_PLANK, SWORD }
const Catalog = preload("res://scripts/block_catalog.gd")
const MAX_AWAKE_SECONDS := 3.0

var material_id: Catalog.BlockType = Catalog.BlockType.STONE
var resource_type: ResourceType = ResourceType.STONE_CHUNK
var stored: bool = false
var picked_up: bool = false
var voxel_world: Node3D
var pool_active := true
var pool_generation := 0
var pool_release_pending := false
var _pool: Node
var _visual: MeshInstance3D
var _collision: CollisionShape3D

var _quiet_time := 0.0
var _awake_time := 0.0
var _task_manager: Node
var _registration_time := 0.0
var _full_size_geometry := false


## Typy są liczbami katalogowymi; FileAccess.store_var nie zapisuje Node,
## materiałów ani zasobów fizyki. Geometria zostanie odtworzona z katalogu.
func serialize() -> Dictionary:
	return {
		"position": global_position, "transform": global_transform,
		"rotation": global_rotation, "material_id": material_id,
		"resource_type": int(resource_type), "stored": stored,
		"full_size": _full_size_geometry, "sleeping": sleeping,
		"linear_velocity": linear_velocity, "angular_velocity": angular_velocity,
	}


## Wywołaj po configure/configure_resource. Magazyn następnie przypisuje
## tę konkretną instancję do stosu i przywraca kanoniczną wysokość warstwy.
func deserialize(data: Dictionary) -> void:
	material_id = int(data.get("material_id", material_id)) as Catalog.BlockType
	_sync_resource_type()
	picked_up = false
	_registration_time = 0.0
	_quiet_time = 0.0
	_awake_time = 0.0
	var saved_transform: Transform3D = data.get("transform", global_transform)
	global_transform = saved_transform
	global_position = data.get("position", saved_transform.origin)
	if bool(data.get("stored", false)):
		store_on_stockpile()
	else:
		stored = false
		freeze = false
		linear_velocity = data.get("linear_velocity", Vector3.ZERO)
		angular_velocity = data.get("angular_velocity", Vector3.ZERO)
		sleeping = bool(data.get("sleeping", false))
		continuous_cd = _full_size_geometry or linear_velocity.length_squared() > 9.0
	show()


func configure(block_mesh: Mesh, block_shape: Shape3D) -> void:
	_awake_time = 0.0
	# Full voxel collapse keeps its original silhouette and collider; small
	# collectible resources receive typed visuals in configure_resource().
	_full_size_geometry = block_shape is BoxShape3D and (block_shape as BoxShape3D).size.length() > 1.0
	mass = 2.0
	can_sleep = true
	gravity_scale = 1.0
	custom_integrator = false
	lock_rotation = false
	axis_lock_linear_x = false
	axis_lock_linear_y = false
	axis_lock_linear_z = false
	axis_lock_angular_x = false
	axis_lock_angular_y = false
	axis_lock_angular_z = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_COMBINE
	angular_damp_mode = RigidBody3D.DAMP_MODE_COMBINE
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	physics_material_override = null
	contact_monitor = false
	sleeping = false # Nowy gruz ma najpierw SPAŚĆ.
	continuous_cd = _full_size_geometry # Mały, powolny zasób nie wymaga CCD.
	linear_damp = 0.1
	angular_damp = 0.3
	collision_layer = 4 # Warstwa 3: gruz.
	collision_mask = 1 | 2 | 4 # Podłoże, chunk, pozostały gruz.
	max_contacts_reported = 4
	# Dwa węzły tworzymy raz w prewarm. Kolejne użycia podmieniają jedynie
	# współdzielone mesh/shape, nigdy nie dopisują następnych dzieci.
	if _visual == null:
		_visual = MeshInstance3D.new()
		_visual.name = "MeshInstance3D"
		add_child(_visual)
	if _collision == null:
		_collision = CollisionShape3D.new()
		_collision.name = "CollisionShape3D"
		add_child(_collision)
	_visual.mesh = block_mesh
	_visual.transform = Transform3D.IDENTITY
	_visual.material_override = null
	_visual.show()
	_collision.shape = block_shape
	_collision.transform = Transform3D.IDENTITY


func set_pool(pool: Node) -> void:
	_pool = pool


func activate_from_pool(task_manager: Node, world: Node3D, resource_material: Catalog.BlockType,
		world_position: Vector3, block_mesh: Mesh, block_shape: Shape3D) -> void:
	pool_generation += 1
	pool_active = true
	pool_release_pending = false
	stored = false
	picked_up = false
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	constant_force = Vector3.ZERO
	constant_torque = Vector3.ZERO
	_quiet_time = 0.0
	_awake_time = 0.0
	_registration_time = 0.0
	top_level = true
	global_transform = Transform3D(world.global_basis, world_position)
	configure(block_mesh, block_shape)
	configure_resource(task_manager, world, resource_material)
	PhysicsServer3D.body_set_space(get_rid(), world.get_world_3d().space)
	process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = false
	sleeping = false
	show()


func deactivate_for_pool() -> void:
	_cancel_haul_task()
	pool_generation += 1
	pool_active = false
	pool_release_pending = false
	picked_up = true
	stored = false
	freeze = true
	sleeping = true
	continuous_cd = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	constant_force = Vector3.ZERO
	constant_torque = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_quiet_time = 0.0
	_awake_time = 0.0
	_registration_time = 0.0
	process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	# Sleep/process_mode nie usuwa ciała z broadphase. Pusty space RID tak.
	PhysicsServer3D.body_set_space(get_rid(), RID())
	global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -10000.0, 0.0))
	_task_manager = null
	voxel_world = null


func configure_resource(
	task_manager: Node,
	world: Node3D,
	resource_material: Catalog.BlockType,
	is_stored: bool = false
) -> void:
	# Osobna konfiguracja zachowuje API zwykłego gruzu z wcześniejszego PoC.
	_task_manager = task_manager
	voxel_world = world
	material_id = resource_material
	_sync_resource_type()
	_registration_time = 0.0
	if not _full_size_geometry and Catalog.is_resource_material(material_id):
		_apply_resource_geometry()
	if is_stored:
		store_on_stockpile()
	elif stored:
		release_from_stockpile()


func store_on_stockpile() -> void:
	# WarehouseInventory wyznacza pozycję, kolejność i orientację stosu.
	# Full-size gruz po składowaniu staje się standardowym surowcem: inaczej
	# dawny sześcian 1 m przecinałby sąsiednie, precyzyjnie ułożone warstwy.
	if picked_up or is_queued_for_deletion():
		return
	if Catalog.is_resource_material(material_id):
		_apply_resource_geometry()
	stored = true
	continuous_cd = false
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = true
	_quiet_time = 0.0
	_awake_time = 0.0
	_registration_time = 0.0
	# Freeze zachowuje kolider, więc stos blokuje ruch fizyczny. Samo sleep
	# nie wystarcza: uderzenie następnej kłody mogłoby obudzić całą wieżę.
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	_cancel_haul_task()
	if is_instance_valid(voxel_world) and voxel_world.has_method("get_warehouse"):
		voxel_world.get_warehouse().mark_dirty()


func release_from_stockpile() -> void:
	# Wywoływane po zburzeniu płytki, wyjściu poza strefę albo odrzuceniu
	# nadmiarowego/niewłaściwego typu. Zasób odzyskuje normalną grawitację;
	# nowe HAUL powstaje dopiero po ponownym, rzeczywistym ustabilizowaniu.
	if picked_up or is_queued_for_deletion():
		return
	stored = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	can_sleep = true
	_quiet_time = 0.0
	_awake_time = 0.0
	_registration_time = 0.0
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	if is_instance_valid(voxel_world) and voxel_world.has_method("get_warehouse"):
		voxel_world.get_warehouse().mark_dirty()


func _apply_resource_geometry() -> void:
	# To samo mapowanie przy konfiguracji i ponownym porządkowaniu stosu.
	# Nawet zmiana material_id istniejącego zasobu nie zostawia starego enumu.
	_sync_resource_type()
	var visual := get_node_or_null("MeshInstance3D") as MeshInstance3D
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if visual != null:
		visual.mesh = Catalog.resource_mesh(material_id)
		visual.transform = Transform3D.IDENTITY
	if collision != null:
		collision.shape = Catalog.resource_shape(material_id)
		collision.transform = Transform3D.IDENTITY
	_full_size_geometry = false


func _sync_resource_type() -> void:
	match material_id:
		Catalog.BlockType.ORE, Catalog.BlockType.GOLD: resource_type = ResourceType.ORE_CHUNK
		Catalog.BlockType.WOOD_LOG: resource_type = ResourceType.WOOD_LOG
		Catalog.BlockType.WOOD_PLANK: resource_type = ResourceType.WOOD_PLANK
		Catalog.BlockType.SWORD: resource_type = ResourceType.SWORD
		_: resource_type = ResourceType.STONE_CHUNK


func is_available() -> bool:
	return pool_active and not pool_release_pending and Catalog.is_resource_material(material_id) and sleeping and not picked_up \
		and not stored and not is_queued_for_deletion()


func take() -> Catalog.BlockType:
	# Flaga jest ustawiana synchronicznie: dwóch pracowników nie może
	# podnieść tego samego surowca przed odroczonym usunięciem węzła.
	if not is_available():
		return Catalog.BlockType.AIR
	return _consume()


func take_stored() -> Catalog.BlockType:
	# Pobranie magazynowe jest osobnym API; zwykły HAUL nadal nie może
	# zabrać odłożonego zasobu. Rezerwację sprawdza WarehouseInventory.
	if not Catalog.is_resource_material(material_id) or not stored or not sleeping or picked_up or is_queued_for_deletion():
		return Catalog.BlockType.AIR
	return _consume()


func _consume() -> Catalog.BlockType:
	var consumed_material := material_id
	picked_up = true
	hide()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_cancel_haul_task()
	if is_instance_valid(_pool):
		_pool.release(self, pool_generation)
	else:
		# Standalone fixtures keep the same consumption contract; gameplay
		# creates every body through DebrisPool and never frees a RigidBody.
		deactivate_for_pool()
	return consumed_material


func _physics_process(delta: float) -> void:
	# Jolt nie wywołuje integratora uśpionego ciała. Nowe przebudzenie
	# rozpoczyna własny timeout, również po naturalnym uśpieniu silnika.
	if sleeping:
		_awake_time = 0.0
		_quiet_time = 0.0
	# Nie modyfikujemy kolejki ani drzewa sceny w callbacku solvera.
	# add_haul_task deduplikuje po instance_id, także po przebudzeniu gruzu.
	if not pool_active or not is_instance_valid(_task_manager) or stored or picked_up:
		return
	# Długie upadki małych przedmiotów ponownie włączają ochronę przed tunelowaniem.
	var needs_ccd := _full_size_geometry or linear_velocity.length_squared() > 9.0
	if continuous_cd != needs_ccd:
		continuous_cd = needs_ccd
	_registration_time -= delta
	if _registration_time > 0.0:
		return
	_registration_time = 0.25
	if is_available():
		_task_manager.add_haul_task(self)


func _cancel_haul_task() -> void:
	if is_instance_valid(_task_manager):
		_task_manager.cancel_resource(get_instance_id())


func _exit_tree() -> void:
	# Reset świata i Kill-Z nie pozostawiają wiszących zadań w kolejce.
	_cancel_haul_task()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not pool_active or pool_release_pending:
		return
	_awake_time = 0.0 if state.sleeping else _awake_time + state.step
	# Wczesne uśpienie wymaga stabilnego kontaktu; osobny timeout stanowi
	# górny limit aktywności ciała, gdy naturalny sen Jolt nie następuje.
	var quiet := state.get_contact_count() > 0 \
		and state.linear_velocity.length_squared() < 0.0025 \
		and state.angular_velocity.length_squared() < 0.0025
	_quiet_time = _quiet_time + state.step if quiet else 0.0
	if _quiet_time >= 0.5 or _awake_time > MAX_AWAKE_SECONDS:
		# Timeout przerywa również mikrodrgania, które nigdy nie spełniają
		# progu naturalnego snu. Stan fizyki zmieniamy w callbacku solvera.
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		state.sleeping = true # Nie freeze: uderzenie może obudzić gruz.
		_awake_time = 0.0
		_quiet_time = 0.0
	if state.transform.origin.y < -30.0:
		_request_kill_z.call_deferred(pool_generation) # Poza callbackiem solvera.


func _request_kill_z(generation: int) -> void:
	if generation != pool_generation or not pool_active:
		return
	if is_instance_valid(_pool):
		_pool.request_release(self, generation)
	else:
		deactivate_for_pool()
