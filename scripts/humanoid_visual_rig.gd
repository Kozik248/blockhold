extends Node3D
## Original low-poly character art. Six independent visual bones; no gameplay state.
const RESTS := [Vector3.ZERO,Vector3(0,0.55,0),Vector3(-0.34,0.20,0),Vector3(0.34,0.20,0),Vector3(-0.14,-0.30,0),Vector3(0.14,-0.30,0)]
const BONE_NAMES := ["Root","Head","LeftArm","RightArm","LeftLeg","RightLeg"]
static var _meshes: Dictionary = {}
static var _body_mesh: BoxMesh
static var _skin: Skin
static var _worker_materials: Dictionary = {}
var skeleton: Skeleton3D
var limbs: MeshInstance3D
var style := ""
var _hostile := false
var _last_pose := Vector3(INF,INF,INF)
var pose_updates := 0
var _last_head := INF

static func worker_material(knight: bool) -> StandardMaterial3D:
	# Shared immutable palette. Hit feedback duplicates it only for the affected unit.
	if not _worker_materials.has(knight):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.28,0.48,0.95) if knight else Color(0.12,0.7,0.4)
		material.metallic = 0.65 if knight else 0.0
		material.roughness = 0.45
		_worker_materials[knight] = material
	return _worker_materials[knight]

func configure(body: MeshInstance3D, hostile: bool) -> void:
	name = "HumanoidRig"
	_hostile = hostile
	body.add_child(self)
	if _body_mesh == null:
		_body_mesh = BoxMesh.new()
		_body_mesh.size = Vector3(0.46,0.62,0.30)
	if body.mesh == null or not (body.mesh is BoxMesh):
		var original_material: Material = body.get_active_material(0) if body.mesh != null else null
		body.mesh = _body_mesh
		if body.material_override == null: body.material_override = original_material
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for index in range(RESTS.size()):
		skeleton.add_bone(BONE_NAMES[index])
		if index > 0: skeleton.set_bone_parent(index,0)
		skeleton.set_bone_rest(index,Transform3D(Basis.IDENTITY,RESTS[index]))
	skeleton.reset_bone_poses()
	if _skin == null:
		_skin = Skin.new()
		for index in range(RESTS.size()): _skin.add_bind(index,Transform3D(Basis.IDENTITY,-RESTS[index]))
	limbs = MeshInstance3D.new()
	limbs.name = "Limbs"
	limbs.extra_cull_margin = 0.5
	limbs.skin = _skin
	limbs.skeleton = NodePath("../Skeleton3D")
	add_child(limbs)
	set_knight(false)

func set_knight(knight: bool) -> void:
	var next := "hostile" if _hostile else ("knight" if knight else "civilian")
	if next == style: return
	style = next
	if not _meshes.has(style): _meshes[style] = _make_mesh(style)
	limbs.mesh = _meshes[style]

static func _make_mesh(palette: String) -> ArrayMesh:
	var cloth := Color(0.88,0.13,0.13) if palette == "hostile" else (Color(0.28,0.48,0.95) if palette == "knight" else Color(0.12,0.7,0.4))
	var skin := Color(0.65,0.28,0.27) if palette == "hostile" else Color(0.95,0.77,0.38)
	var boots := Color(0.16,0.12,0.10)
	var metal := Color(0.62,0.72,0.82)
	var parts: Array[Array] = [
		[1,Vector3.ZERO,Vector3(0.38,0.36,0.34),skin],
		[1,Vector3(0,-0.20,0),Vector3(0.15,0.12,0.17),skin],
		[1,Vector3(-0.085,0.025,0.18),Vector3(0.055,0.065,0.025),Color(0.07,0.09,0.11)],
		[1,Vector3(0.085,0.025,0.18),Vector3(0.055,0.065,0.025),Color(0.07,0.09,0.11)],
		[1,Vector3(0,0.21,0),Vector3(0.42,0.10,0.38),metal if palette == "knight" else cloth],
		[2,Vector3(0,-0.17,0),Vector3(0.16,0.34,0.18),metal if palette == "knight" else cloth],
		[3,Vector3(0,-0.17,0),Vector3(0.16,0.34,0.18),metal if palette == "knight" else cloth],
		[2,Vector3(0,-0.42,0),Vector3(0.16,0.16,0.17),skin],
		[3,Vector3(0,-0.42,0),Vector3(0.16,0.16,0.17),skin],
		[4,Vector3(0,-0.17,0),Vector3(0.17,0.34,0.20),cloth.darkened(0.25)],
		[5,Vector3(0,-0.17,0),Vector3(0.17,0.34,0.20),cloth.darkened(0.25)],
		[4,Vector3(0,-0.42,0.055),Vector3(0.21,0.13,0.32),boots],
		[5,Vector3(0,-0.42,0.055),Vector3(0.21,0.13,0.32),boots]]
	if palette == "hostile":
		parts.append([1,Vector3(-0.20,0.31,0),Vector3(0.10,0.22,0.11),Color(0.24,0.10,0.13)])
		parts.append([1,Vector3(0.20,0.31,0),Vector3(0.10,0.22,0.11),Color(0.24,0.10,0.13)])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for part: Array in parts:
		var box := BoxMesh.new()
		box.size = part[2]
		var arrays := box.get_mesh_arrays()
		var first := vertices.size()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			vertices.append(vertex + RESTS[int(part[0])] + part[1])
			colors.append(part[3])
			bones.append_array(PackedInt32Array([int(part[0]),0,0,0]))
			weights.append_array(PackedFloat32Array([1.0,0,0,0]))
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for index: int in arrays[Mesh.ARRAY_INDEX]: indices.append(first + index)
	var merged: Array = []
	merged.resize(Mesh.ARRAY_MAX)
	merged[Mesh.ARRAY_VERTEX] = vertices
	merged[Mesh.ARRAY_NORMAL] = normals
	merged[Mesh.ARRAY_COLOR] = colors
	merged[Mesh.ARRAY_BONES] = bones
	merged[Mesh.ARRAY_WEIGHTS] = weights
	merged[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,merged)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.8
	result.surface_set_material(0,material)
	return result

func pose(phase: float, working: bool, stroke: float, carrying: bool, knight: bool, attack := -1.0, panic := false, hurt := 0.0, equipping := 0.0) -> void:
	set_knight(knight)
	var swing := sin(phase) * 0.65
	var left := -swing * 0.65
	var right := swing * 0.65
	if carrying:
		left = -0.95
		right = -0.95
	elif working:
		left = -1.5 + clampf(stroke,0.0,1.0)
		right = left
	elif knight:
		left = -0.12 - 0.6 * clampf(equipping,0.0,1.0)
		right = -0.12 - 1.1 * clampf(equipping,0.0,1.0)
	if panic:
		swing *= 1.2
		left = -2.2 + sin(phase) * 0.2
		right = -2.2 - sin(phase) * 0.2
	elif attack >= 0.0:
		var progress := clampf(attack,0.0,1.0)
		left = -0.65 # Shield remains raised during the strike.
		right = lerpf(-0.12,0.65,progress/0.7) if progress < 0.7 else lerpf(0.65,-1.3,smoothstep(0.7,1.0,progress))
	var head := -0.35 * clampf(hurt,0.0,1.0)
	var next_pose := Vector3(swing,left,right)
	if next_pose.is_equal_approx(_last_pose) and is_equal_approx(head,_last_head): return
	_last_head = head
	_last_pose = next_pose
	pose_updates += 1
	skeleton.set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,head))
	skeleton.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,swing))
	skeleton.set_bone_pose_rotation(5,Quaternion(Vector3.RIGHT,-swing))
	skeleton.set_bone_pose_rotation(2,Quaternion(Vector3.RIGHT,left))
	skeleton.set_bone_pose_rotation(3,Quaternion(Vector3.RIGHT,right))

func reset_pose() -> void:
	_last_head = INF
	_last_pose = Vector3(INF,INF,INF)
	if is_instance_valid(skeleton): skeleton.reset_bone_poses()
