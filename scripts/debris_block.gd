class_name DebrisBlock
extends RigidBody3D
## Fizyczny gruz/surowiec. Mesh i Shape są współdzielone.
## Dopiero leżący, uśpiony surowiec zgłasza zadanie transportu.

enum ResourceType { STONE_CHUNK, ORE_CHUNK, WOOD_LOG, WOOD_PLANK, SWORD }
const Catalog = preload("res://scripts/block_catalog.gd")

var material_id: int = 2
var resource_type: ResourceType = ResourceType.STONE_CHUNK
var stored: bool = false
var picked_up: bool = false
var voxel_world: Node3D

var _quiet_time := 0.0
var _task_manager: Node
var _registration_time := 0.0
var _full_size_geometry := false


func configure(block_mesh: Mesh, block_shape: Shape3D) -> void:
	# Full voxel collapse keeps its original silhouette and collider; small
	# collectible resources receive typed visuals in configure_resource().
	_full_size_geometry = block_shape is BoxShape3D and (block_shape as BoxShape3D).size.length() > 1.0
	mass = 2.0
	can_sleep = true
	sleeping = false # Nowy gruz ma najpierw SPAŚĆ.
	continuous_cd = true
	linear_damp = 0.1
	angular_damp = 0.3
	collision_layer = 4 # Warstwa 3: gruz.
	collision_mask = 1 | 2 | 4 # Podłoże, chunk, pozostały gruz.
	max_contacts_reported = 4
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	visual.mesh = block_mesh
	add_child(visual)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = block_shape
	add_child(collision)


func configure_resource(
	task_manager: Node,
	world: Node3D,
	resource_material: int,
	is_stored: bool = false
) -> void:
	# Osobna konfiguracja zachowuje API zwykłego gruzu z wcześniejszego PoC.
	_task_manager = task_manager
	voxel_world = world
	material_id = resource_material
	resource_type = ResourceType.WOOD_LOG if material_id == Catalog.WOOD_LOG else (
		ResourceType.ORE_CHUNK if material_id in [3, 4] else ResourceType.STONE_CHUNK)
	if material_id == Catalog.WOOD_PLANK:
		resource_type = ResourceType.WOOD_PLANK
	elif material_id == Catalog.SWORD:
		resource_type = ResourceType.SWORD
	stored = is_stored
	_registration_time = 0.0
	if not _full_size_geometry and Catalog.is_resource_material(material_id):
		var visual := get_node_or_null("MeshInstance3D") as MeshInstance3D
		var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
		if visual != null:
			visual.mesh = Catalog.resource_mesh(material_id)
		if collision != null:
			collision.shape = Catalog.resource_shape(material_id)


func is_available() -> bool:
	return Catalog.is_resource_material(material_id) and sleeping and not picked_up \
		and not stored and not is_queued_for_deletion()


func take() -> int:
	# Flaga jest ustawiana synchronicznie: dwóch pracowników nie może
	# podnieść tego samego surowca przed odroczonym usunięciem węzła.
	if not is_available():
		return 0
	return _consume()


func take_stored() -> int:
	# Pobranie magazynowe jest osobnym API; zwykły HAUL nadal nie może
	# zabrać odłożonego zasobu. Rezerwację sprawdza WarehouseInventory.
	if not Catalog.is_resource_material(material_id) or not stored or not sleeping or picked_up or is_queued_for_deletion():
		return 0
	return _consume()


func _consume() -> int:
	picked_up = true
	hide()
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_cancel_haul_task()
	queue_free()
	return material_id


func _physics_process(delta: float) -> void:
	# Nie modyfikujemy kolejki ani drzewa sceny w callbacku solvera.
	# add_haul_task deduplikuje po instance_id, także po przebudzeniu gruzu.
	if not is_instance_valid(_task_manager) or stored or picked_up:
		return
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
	# Jolt również usypia automatycznie. Ten warunek jawnie ustawia sleep,
	# ale dopiero po stabilnym kontakcie, nigdy w apogeum lotu.
	var quiet := state.get_contact_count() > 0 \
		and state.linear_velocity.length_squared() < 0.0025 \
		and state.angular_velocity.length_squared() < 0.0025
	_quiet_time = _quiet_time + state.step if quiet else 0.0
	if _quiet_time >= 0.5:
		state.sleeping = true # Nie freeze: uderzenie może obudzić gruz.
	if state.transform.origin.y < -30.0:
		queue_free.call_deferred() # Kill-Z, poza callbackiem solvera.
