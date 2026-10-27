extends RefCounted
## Authored cosmetic slot markers. No inventory/resource identity operations.
const Loadout = preload("res://scripts/economy/equipment_loadout.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const PARTS := {"head":"WornHead","body":"WornBody","back":"WornBack","accessory_1":"WornAccessory1","accessory_2":"WornAccessory2","ammunition":"WornAmmunition"}
const SIZES := {"head":Vector3(0.46,0.17,0.42),"body":Vector3(0.51,0.50,0.34),"back":Vector3(0.34,0.40,0.18),"accessory_1":Vector3(0.16,0.20,0.16),"accessory_2":Vector3(0.16,0.20,0.16),"ammunition":Vector3(0.18,0.42,0.18)}
const POSITIONS := {"head":Vector3(0,1.58,0),"body":Vector3(0,0.90,0),"back":Vector3(0,0.95,-0.26),"accessory_1":Vector3(-0.21,0.57,0.16),"accessory_2":Vector3(0.21,0.57,0.16),"ammunition":Vector3(0.21,1.03,-0.24)}
static var _meshes: Dictionary = {}
static func owned_slots(worker: Node3D) -> Dictionary:
	var result: Dictionary = {}
	if not WorkerRole.is_military(worker.role): return result
	var manifest: Dictionary = worker._equipment_loadout
	if not Loadout.valid_owned(manifest): return result
	for item: Dictionary in manifest.items: result[item.slot] = true
	return result
static func mesh_for(slot: String) -> BoxMesh:
	if not PARTS.has(slot): return null
	if not _meshes.has(slot):
		var mesh := BoxMesh.new()
		mesh.size = SIZES[slot]
		var material := StandardMaterial3D.new()
		var metal := slot in ["head","body"]
		material.albedo_color = Color(0.42,0.52,0.66) if metal else Color(0.38,0.23,0.12)
		material.metallic = 0.75 if metal else 0.0
		material.roughness = 0.45 if metal else 0.9
		mesh.material = material
		_meshes[slot] = mesh
	return _meshes[slot]
static func apply(worker: Node3D) -> void:
	var slots := owned_slots(worker)
	var custom: bool = not worker._equipment_loadout.is_empty() and worker._equipment_loadout.get("key",Equipment.KNIGHT_KEY) != Equipment.KNIGHT_KEY
	var shield := worker.get_node_or_null("Shield") as MeshInstance3D
	if shield != null and custom: shield.visible = slots.has("off_hand")
	for slot: String in PARTS:
		var item := worker.get_node_or_null(NodePath(PARTS[slot])) as MeshInstance3D
		var show: bool = custom and (slots.has(slot) or (slot == "ammunition" and Loadout.ammunition_count(worker._equipment_loadout) > 0))
		if item == null and show:
			item = MeshInstance3D.new()
			item.name = PARTS[slot]
			item.mesh = mesh_for(slot)
			item.position = POSITIONS[slot]
			worker.add_child(item)
		if item != null: item.visible = show

static var _weapon_meshes: Dictionary = {}
static func weapon_mesh(role_id: int) -> Mesh:
	if role_id == WorkerRole.ARCHER: return _bow_mesh()
	if role_id == WorkerRole.ARBALIST: return _crossbow_mesh()
	var polearm := role_id == WorkerRole.HALBERDIER
	if _weapon_meshes.has(polearm): return _weapon_meshes[polearm]
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.75,0.84,0.95)
	metal.metallic = 0.7
	if not polearm:
		var sword := BoxMesh.new()
		sword.size = Vector3(0.09,0.85,0.09)
		sword.material = metal
		_weapon_meshes[polearm] = sword
		return sword
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.30,0.15,0.06)
	wood.roughness = 0.9
	var mesh := ArrayMesh.new()
	var sizes := [Vector3(0.06,1.5,0.06),Vector3(0.32,0.22,0.08),Vector3(0.07,0.20,0.07)]
	var offsets := [Vector3(0,-0.10,0),Vector3(0.12,0.55,0),Vector3(0,0.82,0)]
	for index in range(3):
		var box := BoxMesh.new()
		box.size = sizes[index]
		var arrays := box.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for vertex in range(vertices.size()): vertices[vertex] += offsets[index]
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(index,wood if index == 0 else metal)
	_weapon_meshes[polearm] = mesh
	return mesh


static var _bow: ArrayMesh
static func _bow_mesh() -> ArrayMesh:
	if _bow != null: return _bow
	_bow = ArrayMesh.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.38,0.19,0.07)
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color(0.85,0.80,0.60)
	var points := [Vector3(0,-0.65,0),Vector3(0.16,-0.40,0),Vector3(0.22,0,0),Vector3(0.16,0.40,0),Vector3(0,0.65,0)]
	for index in range(5):
		var box := BoxMesh.new()
		var transform := Transform3D.IDENTITY
		if index == 4:
			box.size = Vector3(0.012,1.3,0.012)
		else:
			var segment: Vector3 = points[index+1]-points[index]
			box.size = Vector3(0.055,segment.length(),0.055)
			transform = Transform3D(Basis(Quaternion(Vector3.UP,segment.normalized())),(points[index]+points[index+1])*0.5)
		var arrays := box.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for vertex in range(vertices.size()):
			vertices[vertex] = transform*vertices[vertex]
			normals[vertex] = transform.basis*normals[vertex]
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		_bow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_bow.surface_set_material(index,cord if index == 4 else wood)
	return _bow

static var _crossbow: ArrayMesh
static func _crossbow_mesh() -> ArrayMesh:
	if _crossbow != null:return _crossbow
	_crossbow=ArrayMesh.new()
	var wood:=StandardMaterial3D.new();wood.albedo_color=Color(0.38,0.19,0.07)
	var cord:=StandardMaterial3D.new();cord.albedo_color=Color(0.85,0.80,0.60)
	var metal:=StandardMaterial3D.new();metal.albedo_color=Color(0.65,0.72,0.78);metal.metallic=0.6
	var sizes:Array[Vector3]=[Vector3(0.10,0.70,0.08),Vector3(0.80,0.06,0.07),Vector3(0.75,0.015,0.015),Vector3(0.03,0.55,0.03)]
	var offsets:Array[Vector3]=[Vector3(0,-0.03,0),Vector3(0,0.20,0.06),Vector3(0,0.10,0.09),Vector3(0,0.04,0.06)]
	for index:int in range(4):
		var box:=BoxMesh.new();box.size=sizes[index]
		var arrays:Array=box.get_mesh_arrays();var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for vertex:int in range(vertices.size()):vertices[vertex]+=offsets[index]
		arrays[Mesh.ARRAY_VERTEX]=vertices;_crossbow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_crossbow.surface_set_material(index,wood if index<2 else cord if index==2 else metal)
	return _crossbow