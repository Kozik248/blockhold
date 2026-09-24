class_name HomeCrystal
extends Node3D
## Cel oblężenia. cell wskazuje solidny blok POD kryształem.

signal health_changed(current: int, maximum: int)
signal destroyed

@export var cell := Vector3i(8, 0, 8)
@export_range(1, 10000) var max_health := 100
var health := 100
var _world: Node3D
var _active := false


func _ready() -> void:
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
	global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))


func reset_crystal(active: bool = true) -> void:
	_active = active
	health = max_health
	visible = active
	if is_instance_valid(_world):
		global_position = _world.to_global(Vector3(cell) + Vector3(0.5, 1.0, 0.5))
	health_changed.emit(health, max_health)


func is_alive() -> bool:
	return _active and health > 0 and not is_queued_for_deletion()


func take_damage(amount: int) -> void:
	if amount <= 0 or not is_alive():
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	if health == 0:
		visible = false
		destroyed.emit()


func notify_world_changed() -> void:
	# Bez podpory nie utrzymujemy celu zawieszonego w powietrzu.
	if is_alive() and is_instance_valid(_world) and _world.get_voxel_material(cell) == 0:
		take_damage(health)
