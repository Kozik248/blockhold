class_name WeaponRack
extends Node3D
## PoC zbrojowni. Wyposażenie jest demonstracyjne, bez receptury produkcji broni.

@export var cell := Vector3i(4, 0, 8)
var _world: Node3D
var _active := false
var built_block := false # Geometry/collision lives in the voxel mesh for constructed racks.
var _pick_area: Area3D


func _ready() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.18, 0.09)
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.55, 0.7, 1.0)
	silver.metallic = 0.65
	_add_box("Base", Vector3(0.95, 0.08, 0.8), Vector3(0, 0.04, 0), wood)
	_add_box("Frame", Vector3(0.85, 0.12, 0.12), Vector3(0, 1.0, 0.15), wood)
	for side in [-1, 1]:
		_add_box("Post" + str(side), Vector3(0.1, 1.15, 0.12), Vector3(side * 0.37, 0.6, 0.15), wood)
	_add_box("Sword", Vector3(0.12, 0.85, 0.12), Vector3(-0.15, 0.65, 0), silver)
	_add_box("Shield", Vector3(0.35, 0.55, 0.12), Vector3(0.2, 0.65, 0), silver)
	_pick_area = Area3D.new()
	_pick_area.name = "PickArea"
	_pick_area.collision_layer = 8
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
	set_active(false)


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
	global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))


func set_active(active: bool) -> void:
	_active = active
	visible = active and not built_block
	if is_instance_valid(_pick_area):
		_pick_area.collision_layer = 8 if active and not built_block else 0
	if is_instance_valid(_world) and is_inside_tree():
		global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))


func is_available() -> bool:
	return _active and is_inside_tree() and not is_queued_for_deletion() \
		and is_instance_valid(_world) and (not built_block or _world.get_voxel_material(cell) == 12) \
		and _world.get_node("VoxelPathfinder").is_walkable(cell)


func request_equip(worker: Node3D) -> bool:
	return is_available() and is_instance_valid(worker) and worker.request_rearm(self)


func equip(worker: Node3D) -> bool:
	return is_available() and is_instance_valid(worker) and worker.become_knight(self)


func occupies(voxel_cell: Vector3i) -> bool:
	return _active and not built_block and (voxel_cell == cell + Vector3i.UP or voxel_cell == cell + Vector3i.UP * 2)
