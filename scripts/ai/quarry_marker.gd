class_name QuarryMarker
extends Node3D
## Brak kolizji: znacznik nigdy nie blokuje raycastów ani pracowników.

var anchor := Vector3i.ZERO
var volume := Vector3i(3, 3, 3)
var _box: MeshInstance3D
var _flag: Node3D


func _ready() -> void:
	_box = MeshInstance3D.new()
	_box.name = "Volume"
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	_box.mesh = mesh
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.78, 0.12, 0.24)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.render_priority = 2
	_box.material_override = material
	_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_box)
	# Ten sam model co gotowa flaga, ale bez Area3D, iteratora ani rejestracji
	# zadań. Tymczasowy korzeń nigdy nie trafia do SceneTree.
	_flag = Node3D.new()
	_flag.name = "FlagPreview"
	add_child(_flag)
	var template := (load("res://scenes/task_marker.tscn") as PackedScene).instantiate()
	for node_name: String in ["Pole", "Flag", "WorkerCount"]:
		var visual := template.get_node(node_name)
		visual.owner = null
		template.remove_child(visual)
		_flag.add_child(visual)
	template.free()
	hide()


func configure(world: Node3D, cell: Vector3i, size: Vector3i) -> void:
	anchor = cell
	global_transform = world.global_transform
	set_size(size)
	show()


func set_size(size: Vector3i) -> void:
	volume = size
	_box.scale = Vector3(size)
	# BoxMesh jest wyśrodkowany. Górna powierzchnia = anchor.y + 1.
	_box.position = Vector3(anchor) + Vector3(size.x * 0.5, 1.0 - size.y * 0.5, size.z * 0.5)
	_flag.position = Vector3(anchor) + Vector3(size.x * 0.5, 1.0, size.z * 0.5)


func cancel() -> void:
	hide()
