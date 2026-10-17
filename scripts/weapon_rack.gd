class_name WeaponRack
extends Node3D
var faction_id: int = Faction.Id.PLAYER

const Catalog = preload("res://scripts/block_catalog.gd")
const Equipment = preload("res://scripts/equipment_catalog.gd")
## Jeden dostarczony miecz = jedno przezbrojenie, bez darmowego ekwipunku.

signal equipment_changed
@export var cell := Vector3i(4, 0, 8)
const Loadout = preload("res://scripts/equipment_loadout.gd")
var loadout_key := Equipment.KNIGHT_KEY
var _loadout_items: Array = []
var equipment_resource_id := 0
var charges := 0:
	set(value):
		charges = value
		if charges == 0: equipment_resource_id = 0
var _world: Node3D
var _active := false
var built_block := false
var _pick_area: Area3D
var _equipment_owner: WeakRef
var _supply_poll := 0.0
const INVALID := Vector3i(-1, -1, -1)


func serialize() -> Dictionary:
	var record := {"cell": cell, "built_block": built_block, "charges": charges, "active": _active,
		"equipment_resource_id": get_equipment_resource_id(), "equipment_key": loadout_key if equipment_resource_id > 0 else ""}
	if loadout_key != Equipment.KNIGHT_KEY: record.equipment_loadout = get_equipment_loadout()
	return record


func get_equipment_resource_id() -> int:
	if loadout_key != Equipment.KNIGHT_KEY: return equipment_resource_id
	if charges == 0: return 0
	equipment_resource_id = _world.reserve_resource_id(equipment_resource_id)
	return equipment_resource_id


## Rezerwacja konkretnego rycerza nie przeżywa odczytu. Ładunek miecza
## pozostaje realnym wyposażeniem; zadanie uzupełnienia odtwarza świat.
func deserialize(data: Dictionary) -> void:
	cell = data.get("cell", cell)
	built_block = bool(data.get("built_block", built_block))
	loadout_key = String(data.get("equipment_loadout",{}).get("key",Equipment.KNIGHT_KEY))
	_loadout_items = data.get("equipment_loadout",{}).get("items",[]).duplicate(true)
	charges = clampi(int(data.get("charges", 0)), 0, 1)
	equipment_resource_id = Loadout.weapon_id(data.equipment_loadout) if data.has("equipment_loadout") else (int(data.get("equipment_resource_id", 0)) if charges == 1 else 0)
	if charges == 1: get_equipment_resource_id()
	_active = bool(data.get("active", true))
	_equipment_owner = null
	_supply_poll = 0.0
	_update_transform()
	_refresh_visuals()


func _ready() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.18, 0.09)
	_add_box("Base", Vector3(0.95, 0.08, 0.8), Vector3(0, 0.04, 0), wood)
	_add_box("Frame", Vector3(0.85, 0.12, 0.12), Vector3(0, 0.9, 0.15), wood)
	for side in [-1, 1]:
		_add_box("Post" + str(side), Vector3(0.1, 1.0, 0.12), Vector3(side * 0.37, 0.5, 0.15), wood)
	var sword := MeshInstance3D.new()
	sword.name = "Sword"
	sword.mesh = BlockCatalog.resource_mesh(Equipment.material_for(Equipment.KNIGHT_KEY) as Catalog.BlockType)
	sword.position = Vector3(0, 0.65, -0.04)
	sword.rotation.x = PI * 0.5
	sword.scale = Vector3.ONE * 1.8
	add_child(sword)
	_pick_area = Area3D.new()
	_pick_area.name = "PickArea"
	_pick_area.collision_layer = 0
	_pick_area.collision_mask = 0
	_pick_area.monitoring = false
	_pick_area.monitorable = false
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.95, 1.2, 0.8)
	collision.shape = box
	collision.position.y = 0.6
	_pick_area.add_child(collision)
	add_child(_pick_area)
	_refresh_visuals()


func _add_box(item_name: String, size: Vector3, offset: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	visual.name = item_name
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	visual.mesh = box
	visual.position = offset
	add_child(visual)


func configure(world: Node3D) -> void:
	_world = world
	if world.has_method("get_entity_id"):
		world.get_entity_id(self)
	_update_transform()


func _update_transform() -> void:
	if not is_instance_valid(_world) or not is_inside_tree():
		return
	global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 0.0 if built_block else 1.0, 0.5))
	var quarter: int = _world.get_block_state(cell).rotation if built_block else 0
	global_basis = _world.global_basis * Basis(Vector3.UP, -quarter * PI * 0.5)


func set_active(active: bool) -> void:
	if not active and _active:
		# Destrukcja zwraca ekwipunek; reset świata zeruje go przed tą funkcją.
		var items := get_equipment_loadout().items as Array
		_loadout_items.clear()
		charges = 0
		_equipment_owner = null
		_active = false
		if is_instance_valid(_world):
			_world.get_node("TaskManager").cancel_rack(get_instance_id())
			if not _world.get("_resetting_environment"):
				for index in range(items.size()):
					_world.spawn_resource_with_id(Loadout.material(items[index]) as Catalog.BlockType,global_position+Vector3.UP*(0.7+index*0.44),int(items[index].resource_id))
	_active = active
	_update_transform()
	_refresh_visuals()
	if active:
		_ensure_supply()


func reset_inventory() -> void:
	_loadout_items.clear()
	loadout_key = Equipment.KNIGHT_KEY
	charges = 0
	_equipment_owner = null
	_refresh_visuals()


func _refresh_visuals() -> void:
	visible = _active
	for item in ["Base", "Frame", "Post-1", "Post1"]:
		var part := get_node_or_null(item) as MeshInstance3D
		if part != null:
			part.visible = not built_block
	var sword := get_node_or_null("Sword") as MeshInstance3D
	if sword != null:
		# Wersja budowana ma drewniany panel: miecz wisi przed jego frontem,
		# a nie wewnątrz solidnego modelu. Wersja scenowa ma otwartą ramę.
		sword.position = Vector3(0, 0.53, 0.4) if built_block else Vector3(0, 0.65, -0.04)
		sword.visible = charges > 0
	if is_instance_valid(_pick_area):
		_pick_area.collision_layer = 8 if _active and not built_block else 0
	equipment_changed.emit()


func is_available() -> bool:
	if not _active or not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_world):
		return false
	if built_block:
		return _world.get_voxel_material(cell) == BlockCatalog.BlockType.WEAPON_RACK
	return _world.get_node("VoxelPathfinder").is_walkable(cell)


func has_equipment() -> bool:
	return is_available() and charges == 1 and (loadout_key == Equipment.KNIGHT_KEY or Loadout.valid(get_equipment_loadout(),true))


func needs_supply() -> bool:
	return is_available() and charges == 0


func _physics_process(delta: float) -> void:
	_supply_poll -= delta
	if _supply_poll <= 0.0:
		_supply_poll = 0.5
		_ensure_supply()


func _ensure_supply() -> void:
	if needs_supply():
		_world.get_node("TaskManager").add_supply_rack_task(self)


func can_access_from(stand: Vector3i) -> bool:
	if not is_available():
		return false
	var nav: VoxelPathfinder = _world.get_node("VoxelPathfinder")
	if not nav.is_walkable(stand):
		return false
	if not built_block:
		return stand == cell
	var offset := stand - cell
	if absi(offset.x) + absi(offset.z) != 1 or offset.y < -1 or offset.y > 0:
		return false
	var hand := nav.surface_position(stand) + Vector3.UP * 0.85
	var target := Vector3(cell) + Vector3.ONE * 0.5
	if hand.distance_to(target) > 2.0:
		return false
	var steps := maxi(1, ceili(hand.distance_to(target) / 0.1))
	for i in range(1, steps + 1):
		var point := hand.lerp(target, float(i) / steps)
		if Vector3i(point.floor()) != cell and _world.is_solid_at(point):
			return false
	return true


func get_access_cell(from_cell: Vector3i, worker: WorkerAI = null) -> Vector3i:
	if not is_available():
		return INVALID
	var nav: VoxelPathfinder = _world.get_node("VoxelPathfinder")
	var candidates: Array[Vector3i] = []
	if not built_block:
		candidates.append(cell)
	if built_block:
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in [-1, 0]:
				candidates.append(cell + direction + Vector3i.UP * dy)
	var best := INVALID
	var cost := INF
	for stand in candidates:
		if not can_access_from(stand):
			continue
		if worker != null and not _world.worker_traffic.stand_available(worker, stand): continue
		var route := nav.find_path_from_occupied_start(from_cell, stand)
		if not route.is_empty() and route.size() < cost:
			best = stand
			cost = route.size()
	return best


func accept_delivery(worker: Node3D, task_id: int) -> bool:
	if not needs_supply() or not is_instance_valid(worker) or worker.get("_world") != _world \
			or not worker.is_alive() or worker.role != WorkerAI.Role.CIVILIAN \
			or worker.state != WorkerAI.State.MOVING_TO_TASK or worker.is_moving or not worker._at_anchor \
			or worker.carried_material != supply_material() or not can_access_from(worker.current_cell):
		return false
	var manager: TaskManager = _world.get_node("TaskManager")
	var task: Dictionary = worker.current_task
	if task.get("id", -1) != task_id or task.get("type", -1) != TaskManager.TaskType.SUPPLY_RACK \
			or manager.get_supply_rack(task) != self or not manager.owns_task(task_id, worker.get_instance_id()):
		return false
	var item_id: int = worker.get_carried_resource_id()
	if item_id <= 0 or not manager.consume_resources(task_id, worker.get_instance_id(), worker.carried_material): return false
	# Po odbiorze miecz istnieje wyłącznie jako jeden ładunek stojaka.
	worker.carried_material = Catalog.BlockType.AIR
	if loadout_key != Equipment.KNIGHT_KEY:
		var item := Loadout.next_item(get_equipment_loadout())
		item.resource_id = item_id
		_loadout_items.append(item)
		charges = 1 if Loadout.valid(get_equipment_loadout(),true) else 0
		equipment_resource_id = Loadout.weapon_id(get_equipment_loadout())
	else:
		charges = 1
		equipment_resource_id = item_id
	manager.complete_task(task_id, worker.get_instance_id())
	_refresh_visuals()
	return true


func request_equip(worker: Node3D) -> bool:
	return is_available() and is_instance_valid(worker) and worker.request_rearm(self)


func reserve_equipment(worker: Node3D) -> bool:
	if not has_equipment() or not is_instance_valid(worker) or worker.get("_world") != _world:
		return false
	var owner := _equipment_owner.get_ref() as Node3D if _equipment_owner != null else null
	if is_instance_valid(owner) and owner != worker and owner.is_alive():
		return false
	_equipment_owner = weakref(worker)
	return true


func release_equipment(worker: Node3D) -> void:
	if _equipment_owner != null and _equipment_owner.get_ref() == worker:
		_equipment_owner = null


func consume_equipment(worker: Node3D) -> bool:
	# Nie można ominąć kosztu przez bezpośrednie become_knight/equip.
	if not has_equipment() or not is_instance_valid(worker) or _equipment_owner == null \
			or _equipment_owner.get_ref() != worker or worker.get("_world") != _world \
			or not worker.is_alive() or worker.role != WorkerAI.Role.CIVILIAN \
			or worker.state != WorkerAI.State.EQUIPPING or worker.is_moving or not worker._at_anchor \
			or worker._equip_rack == null or worker._equip_rack.get_ref() != self \
			or not can_access_from(worker.current_cell):
		return false
	# Commit both owners before publishing equipment_changed; save callbacks see one owner.
	var item_id := get_equipment_resource_id()
	var definition := Equipment.definition(Equipment.KNIGHT_KEY)
	if item_id <= 0 or definition.is_empty() or not worker._can_equip_health(get_equipment_loadout()): return false
	worker._equipment_loadout = get_equipment_loadout()
	worker.equipment_resource_id = item_id
	worker.role = int(definition.legacy_role) as WorkerAI.Role
	_loadout_items.clear()
	charges = 0
	_equipment_owner = null
	worker._sync_equipment_health()
	_refresh_visuals()
	_ensure_supply() # Natychmiast zamawiamy następny miecz.
	return true


func equip(worker: Node3D) -> bool:
	return is_available() and is_instance_valid(worker) and worker.become_knight(self)


func occupies(voxel_cell: Vector3i) -> bool:
	return _active and not built_block and (voxel_cell == cell + Vector3i.UP or voxel_cell == cell + Vector3i.UP * 2)

func configure_loadout(key: String) -> bool:
	var owner := _equipment_owner.get_ref() as Node3D if _equipment_owner != null else null
	if Equipment.definition(key).is_empty() or not get_equipment_loadout().items.is_empty() or is_instance_valid(owner): return false
	if is_instance_valid(_world): _world.get_node("TaskManager").cancel_rack(get_instance_id())
	loadout_key = key
	_loadout_items.clear()
	if is_instance_valid(_world): _ensure_supply()
	_refresh_visuals()
	return true

func get_equipment_loadout() -> Dictionary:
	if loadout_key != Equipment.KNIGHT_KEY: return Loadout.create(loadout_key,_loadout_items)
	var id := get_equipment_resource_id()
	return Loadout.create(loadout_key,[{"slot":"weapon","item":"sword","resource_id":id}] if id > 0 else [])

func supply_material() -> int:
	return Loadout.material(Loadout.next_item(get_equipment_loadout()))
