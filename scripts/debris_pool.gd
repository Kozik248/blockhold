class_name DebrisPool
extends Node3D
## Stała pula ciał. Tylko configure() podczas ładowania tworzy RigidBody3D.
## Brak wolnego ciała zachowuje drop jako dane, zamiast gubić surowiec.

const Catalog = preload("res://scripts/block_catalog.gd")
const DEFAULT_CAPACITY := 300
const DEFAULT_ACTIVATIONS_PER_FRAME := 8
const DEFAULT_RELEASES_PER_FRAME := 16

@export var activations_per_frame := DEFAULT_ACTIVATIONS_PER_FRAME
@export var releases_per_frame := DEFAULT_RELEASES_PER_FRAME
var capacity := 0
var _world: Node3D
var _active_root: Node3D
var _tasks: Node
var _parking: Node3D
var _all: Array[DebrisBlock] = []
var _free: Array[DebrisBlock] = []
var _active: Dictionary = {}
var _pending: Array[Dictionary] = []
var _pending_head := 0
var _pending_materials: Dictionary = {}
var _release_queue: Array[Dictionary] = []
var _meshes: Array = []
var _full_shape: Shape3D
var _budget_frame := -1
var _activations := 0
var _releases := 0


func configure(world: Node3D, active_root: Node3D, tasks: Node, count := DEFAULT_CAPACITY,
		voxel_meshes: Array = [], full_shape: Shape3D = null) -> void:
	assert(_all.is_empty(), "DebrisPool prewarms once per world instance")
	_world = world
	_active_root = active_root
	_tasks = tasks
	_meshes = voxel_meshes
	_full_shape = full_shape
	capacity = maxi(1, count)
	_parking = Node3D.new()
	_parking.name = "InactiveBodies"
	add_child(_parking)
	# Wszystkie współdzielone zasoby powstają w fazie ładowania.
	for raw_material in range(Catalog.BlockType.DIRT, Catalog.BlockType.SWORD + 1):
		var material := raw_material as Catalog.BlockType
		Catalog.resource_mesh(material)
		Catalog.resource_shape(material)
	for index in range(capacity):
		var body := DebrisBlock.new()
		body.name = "PooledDebris%d" % index
		body.configure(Catalog.resource_mesh(Catalog.BlockType.STONE), Catalog.resource_shape(Catalog.BlockType.STONE))
		body.set_pool(self)
		_parking.add_child(body)
		body.deactivate_for_pool()
		_all.append(body)
		_free.append(body)
	process_mode = Node.PROCESS_MODE_PAUSABLE


func request_spawn(material_id: Catalog.BlockType, world_position: Vector3, full_size := false,
		saved: Dictionary = {}, activated: Callable = Callable()) -> DebrisBlock:
	# Snapshot nie zawiera Node ani współdzielonych, modyfikowalnych tablic.
	var request := {"material_id": Catalog.resource_material(material_id),
		"position": world_position, "full_size": full_size, "saved": saved.duplicate(true), "activated": activated}
	request.resource_id = _world.reserve_resource_id(int(saved.get("resource_id", 0)))
	_update_budget()
	# FIFO: starsze dropy nie mogą głodować przy ciągłym dopływie nowych.
	if _pending_head < _pending.size() or _free.is_empty() or _activations >= activations_per_frame:
		_pending.append(request)
		_pending_materials[request.material_id] = int(_pending_materials.get(request.material_id, 0)) + 1
		return null
	return _activate(request)


func release(body: DebrisBlock, expected_generation := -1) -> void:
	if not is_instance_valid(body) or not _active.has(body.get_instance_id()):
		return
	if expected_generation >= 0 and body.pool_generation != expected_generation:
		return # Spóźniony Kill-Z nie może usunąć ponownie użytej instancji.
	_active.erase(body.get_instance_id())
	body.deactivate_for_pool()
	body.reparent(_parking, false)
	# Reparent węzła fizycznego może automatycznie przywrócić przestrzeń.
	PhysicsServer3D.body_set_space(body.get_rid(), RID())
	_free.append(body)


func request_release(body: DebrisBlock, expected_generation: int) -> void:
	if not is_instance_valid(body) or body.pool_generation != expected_generation or not body.pool_active:
		return
	if body.pool_release_pending:
		return
	body.pool_release_pending = true
	body.picked_up = true
	body.hide()
	_release_queue.append({"body": weakref(body), "generation": expected_generation})


func _process(_delta: float) -> void:
	_update_budget()
	while not _release_queue.is_empty() and _releases < releases_per_frame:
		var record: Dictionary = _release_queue.pop_front()
		var body := (record.body as WeakRef).get_ref() as DebrisBlock
		if body != null:
			release(body, record.generation)
		_releases += 1
	while _pending_head < _pending.size() and not _free.is_empty() and _activations < activations_per_frame:
		var request: Dictionary = _pending[_pending_head]
		var remaining := int(_pending_materials.get(request.material_id, 0)) - 1
		if remaining > 0:
			_pending_materials[request.material_id] = remaining
		else:
			_pending_materials.erase(request.material_id)
		_pending_head += 1
		_activate(request)
	if _pending_head == _pending.size():
		_pending.clear()
		_pending_head = 0
	elif _pending_head >= 1024 and _pending_head * 2 > _pending.size():
		_pending = _pending.slice(_pending_head)
		_pending_head = 0


func _update_budget() -> void:
	# Wiele klatek renderowania pomiędzy dwoma krokami fizyki nadal ma
	# JEDEN budżet: wyłączony V-Sync nie może ponownie kumulować burstu.
	var frame := Engine.get_physics_frames()
	if frame != _budget_frame:
		_budget_frame = frame
		_activations = 0
		_releases = 0


func _activate(request: Dictionary) -> DebrisBlock:
	var body: DebrisBlock = _free.pop_back()
	var material := int(request.material_id) as Catalog.BlockType
	var use_full: bool = request.full_size and _full_shape != null and material < _meshes.size()
	var block_mesh: Mesh = _meshes[material] if use_full else Catalog.resource_mesh(material)
	var block_shape: Shape3D = _full_shape if use_full else Catalog.resource_shape(material)
	body.activate_from_pool(_tasks, _world, material, request.position, block_mesh, block_shape, request.resource_id)
	if not request.saved.is_empty():
		body.deserialize(request.saved)
	_active[body.get_instance_id()] = body
	_activations += 1
	# child_entered_tree obserwuje już prawidłowy typ/pozycję, także przy
	# ponownym użyciu instancji i odczycie. Rejestrujemy budżet przed
	# callbackami, które mogą zamówić następne dropy.
	body.reparent(_active_root, false)
	PhysicsServer3D.body_set_space(body.get_rid(), _world.get_world_3d().space)
	# Także odroczony drop zostaje przypisany górnikowi przed następnym
	# odpytywaniem AI. Callback nie trafia do trwałego snapshotu.
	var activated: Callable = request.get("activated", Callable())
	if activated.is_valid():
		activated.call(body)
	return body


func serialize_pending() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for index in range(_pending_head, _pending.size()):
		var request: Dictionary = _pending[index]
		var record: Dictionary = {"position": request.position,
				"transform": Transform3D(_world.global_basis, request.position),
				"rotation": _world.global_rotation, "material_id": request.material_id,
				"resource_type": _resource_type(int(request.material_id) as Catalog.BlockType),
				"stored": false, "full_size": request.full_size, "sleeping": false,
				"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO}
		record.merge(request.saved, true)
		record.resource_id = request.resource_id
		records.append(record)
	return records


func reset() -> void:
	# Reset/odczyt jest barierą ładowania: stare opóźnione dropy nie wracają.
	_pending.clear()
	_pending_head = 0
	_pending_materials.clear()
	_release_queue.clear()
	for body: DebrisBlock in _active.values():
		release(body)
	_budget_frame = -1
	_activations = 0
	_releases = 0


func available_count() -> int:
	return _free.size()


func active_count() -> int:
	return _active.size()


func pending_count() -> int:
	return _pending.size() - _pending_head


func pending_material_counts() -> Dictionary:
	# Częste odpytywanie ekonomii kopiuje najwyżej siedem liczników,
	# zamiast głęboko kopiować tysiące snapshotów transformacji/velocities.
	return _pending_materials.duplicate()


func _resource_type(material: Catalog.BlockType) -> int:
	match material:
		Catalog.BlockType.ORE, Catalog.BlockType.GOLD: return DebrisBlock.ResourceType.ORE_CHUNK
		Catalog.BlockType.WOOD_LOG: return DebrisBlock.ResourceType.WOOD_LOG
		Catalog.BlockType.WOOD_PLANK: return DebrisBlock.ResourceType.WOOD_PLANK
		Catalog.BlockType.SWORD: return DebrisBlock.ResourceType.SWORD
	return DebrisBlock.ResourceType.STONE_CHUNK
