class_name StoredResource
extends Node3D
## Fizyczny surowiec po odłożeniu: lekki wpis + mesh, bez RigidBody/RID.
## Cały stos ma jeden nieruchomy kolider w WarehouseInventory.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
var material_id: Catalog.BlockType = Catalog.BlockType.STONE:
	set(value):
		if material_id == value:
			return
		material_id = value
		if is_instance_valid(_inventory):
			resource_type = _inventory._resource_type(material_id)
		if _visual != null:
			_visual.mesh = Catalog.resource_mesh(material_id)
		_mark_dirty()
var resource_type: int = DebrisBlock.ResourceType.STONE_CHUNK
var stored := true:
	set(value):
		if stored != value:
			stored = value
			_mark_dirty()
var picked_up := false:
	set(value):
		if picked_up != value:
			picked_up = value
			_mark_dirty()
var sleeping := true:
	set(value):
		if sleeping != value:
			sleeping = value
			_mark_dirty()
var freeze := true
var freeze_mode := RigidBody3D.FREEZE_MODE_STATIC
var continuous_cd := false
var collision_layer := 0
var collision_mask := 0
var linear_velocity := Vector3.ZERO
var angular_velocity := Vector3.ZERO
var voxel_world: Node3D
var resource_id: int = 0
var _inventory: Node
var _visual: MeshInstance3D


func configure(world: Node3D, inventory: Node, resource_material: Catalog.BlockType) -> void:
	voxel_world = world
	if world.has_method("get_resource_id"):
		world.get_resource_id(self)
	_inventory = inventory
	material_id = resource_material
	resource_type = inventory._resource_type(material_id)
	if _visual == null:
		_visual = MeshInstance3D.new()
		_visual.name = "MeshInstance3D"
		add_child(_visual)
	_visual.mesh = Catalog.resource_mesh(material_id)
	process_mode = Node.PROCESS_MODE_DISABLED


func serialize() -> Dictionary:
	return {"resource_id": resource_id, "position": global_position, "transform": global_transform,
		"rotation": global_rotation, "material_id": material_id,
		"resource_type": resource_type, "stored": true, "full_size": false,
		"sleeping": true, "linear_velocity": Vector3.ZERO,
		"angular_velocity": Vector3.ZERO}


func deserialize(data: Dictionary) -> void:
	resource_id = int(data.get("resource_id", resource_id))
	global_transform = data.get("transform", global_transform)
	global_position = data.get("position", global_position)
	store_on_stockpile()


func store_on_stockpile() -> void:
	if picked_up:
		return
	stored = true
	sleeping = true
	freeze = true
	resource_type = _inventory._resource_type(material_id)
	_visual.mesh = Catalog.resource_mesh(material_id)
	show()


func release_from_stockpile() -> void:
	if picked_up:
		return
	var material := material_id
	var point := global_position
	var logical_id := resource_id
	_discard()
	# Pula zachowuje żądanie jako dane nawet gdy wszystkie 300 ciał zajęte.
	if is_instance_valid(voxel_world):
		voxel_world.spawn_resource_with_id(material, point, logical_id)


func take_stored() -> Catalog.BlockType:
	if picked_up or not stored or not sleeping:
		return Catalog.BlockType.AIR
	var material := material_id
	_discard()
	return material


func is_available() -> bool:
	return false # Stored entries belong exclusively to warehouse reservations.


func get_half_extents() -> Vector3:
	return (Catalog.resource_shape(material_id) as BoxShape3D).size * 0.5


func _discard() -> void:
	picked_up = true
	stored = false
	hide()
	_mark_dirty()
	queue_free() # Only the cheap visual record, never a pooled physical body.


func _mark_dirty() -> void:
	if is_instance_valid(_inventory):
		_inventory.mark_dirty()


func _exit_tree() -> void:
	_mark_dirty()
