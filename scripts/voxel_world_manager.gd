class_name VoxelWorldManager
extends Node3D
## Jeden chunk 16³. Voxel = bajt danych, nie osobny Node3D.

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Debris = preload("res://scripts/debris_block.gd")
const SIZE := Integrity.SIZE
const VOLUME := Integrity.VOLUME
const COLORS := [Color.TRANSPARENT, Color("806449"), Color("8cabb5"),
	Color("b66f47"), Color("efbd54")]

@export_enum("Tower", "Solid chunk", "Stairs + Worker") var preset := 0
@export var generate_on_ready := true
@export var enable_controls := true
@export_range(1, 64) var debris_per_wave := 24
@export_range(0.05, 1.0) var wave_interval := 0.05

var voxels := PackedByteArray()
var pending_voxels := PackedByteArray()
var _pending: Array[Vector3i] = []
var _pending_head := 0
var _removals: Array[Vector3i] = []
var _clicks: Array[Vector2] = []
var _move_clicks: Array[Vector2] = []
var _wave_time := 0.0
var _reset_requested := false
var _block_meshes: Array[BoxMesh] = []
var _block_shape := BoxShape3D.new()

@onready var _mesh: MeshInstance3D = $Chunk/MeshInstance3D
@onready var _shape: CollisionShape3D = $Chunk/StaticBody3D/CollisionShape3D
@onready var _waiting_mesh: MeshInstance3D = $PendingMesh
@onready var _debris_root: Node3D = $Debris
@onready var _integrity: StructuralIntegrityManager = $StructuralIntegrityManager
@onready var _pathfinder: VoxelPathfinder = $VoxelPathfinder
@onready var _worker: WorkerAI = $WorkerAI


func _ready() -> void:
	# Jednostka = metr. Skalowanie fizycznego świata nie jest obsługiwane.
	assert(global_basis.is_equal_approx(global_basis.orthonormalized()))
	voxels.resize(VOLUME)
	pending_voxels.resize(VOLUME)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	_mesh.material_override = material
	_waiting_mesh.material_override = material
	_block_shape.size = Vector3.ONE
	for color: Color in COLORS:
		var block := BoxMesh.new()
		block.size = Vector3.ONE
		var block_material := StandardMaterial3D.new()
		block_material.albedo_color = color
		block_material.roughness = 0.9
		block.material = block_material
		_block_meshes.append(block)
	_worker.configure(_pathfinder, self)
	_worker.status_changed.connect(_show_worker_status)
	if generate_on_ready:
		_generate_demo()


func _generate_demo() -> void:
	voxels.fill(0)
	pending_voxels.fill(0)
	_pending.clear()
	_pending_head = 0
	_removals.clear()
	_clicks.clear()
	_move_clicks.clear()
	_wave_time = 0.0
	for child in _debris_root.get_children():
		child.free()
	if preset == 1:
		voxels.fill(2) # Pełne 4096 bloków -> tylko 6 greedy quadów.
	elif preset == 2:
		# Wąski trakt: płasko, cztery schodki, następnie wysoki podest.
		# Kolumny sięgają y=0, aby usunięcie stopnia nie burzyło całej mapy.
		for x in range(2, 13):
			var top := clampi(x - 4, 0, 4)
			for y in range(top + 1):
				voxels[Integrity.index_of(Vector3i(x, y, 8))] = 2
		voxels[Integrity.index_of(Vector3i(7, 3, 8))] = 3
		voxels[Integrity.index_of(Vector3i(12, 4, 8))] = 4
	else:
		# Wąska podpora i szeroka korona. Spacja usuwa złotą podstawę.
		for y in range(8):
			voxels[Integrity.index_of(Vector3i(8, y, 8))] = 2
		voxels[Integrity.index_of(Vector3i(8, 0, 8))] = 4
		for y in range(8, 11):
			for z in range(7, 10):
				for x in range(7, 10):
					voxels[Integrity.index_of(Vector3i(x, y, z))] = 2
	_rebuild_static()
	_waiting_mesh.mesh = null
	# Pełny rebuild tylko przy generowaniu/resetowaniu mapy.
	_pathfinder.rebuild(voxels)
	_worker.reset_to(Vector3i(2, 0, 8) if preset == 2 else Vector3i(-1, -1, -1))
	if preset != 2:
		_show_worker_status("3: schody i pracownik | PPM: wyznacz cel")


func request_remove_voxel(cell: Vector3i) -> void:
	# Publiczne API: nie zmieniamy PhysicsServer w callbacku kolizji.
	if Integrity.contains(cell):
		_removals.append(cell)


func _unhandled_input(event: InputEvent) -> void:
	if not enable_controls:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_clicks.append(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_move_clicks.append(event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: request_remove_voxel(Vector3i(8, 0, 8))
			KEY_R: _reset_requested = true
			KEY_1, KEY_2, KEY_3:
				preset = event.keycode - KEY_1
				_reset_requested = true


func _physics_process(delta: float) -> void:
	# Cała transakcja odbywa się na głównym wątku, przed krokiem solvera.
	if _reset_requested:
		_reset_requested = false
		_generate_demo()
	for screen_position in _clicks:
		request_remove_voxel(_pick_voxel(screen_position))
	_clicks.clear()
	var changed_cells: Array[Vector3i] = []
	for cell in _removals:
		var i := Integrity.index_of(cell)
		if voxels[i] != 0:
			voxels[i] = 0 # Wykopany blok znika; loot poza zakresem PoC.
			changed_cells.append(cell)
	_removals.clear()
	if not changed_cells.is_empty():
		_begin_collapse(changed_cells)
		# W jednej transakcji: wykopane ORAZ wszystkie odłączone przez BFS.
		# Sygnał grafu zatrzyma pracownika przed jego następnym krokiem.
		_pathfinder.update_cells(voxels, changed_cells)
	for screen_position in _move_clicks:
		_worker.move_to(_pick_voxel(screen_position))
	_move_clicks.clear()
	_wave_time = maxf(0.0, _wave_time - delta)
	var spawned := false
	if _pending_head < _pending.size() and _wave_time <= 0.0:
		_spawn_wave()
		_wave_time = wave_interval # Bez nadrabiania wielu fal w jednej klatce.
		spawned = true
	if not changed_cells.is_empty() or spawned:
		_waiting_mesh.mesh = _build_mesh(pending_voxels)


func _begin_collapse(changed_cells: Array[Vector3i]) -> void:
	var detached := _integrity.find_detached(voxels)
	# Zachowujemy ID materiałów w osobnym buforze. Te voxele już nie
	# podpierają konstrukcji ani nie należą do statycznego kolidera.
	_pending = _pending.slice(_pending_head)
	_pending_head = 0
	for cell in detached:
		var i := Integrity.index_of(cell)
		pending_voxels[i] = voxels[i]
		voxels[i] = 0
		_pending.append(cell)
		changed_cells.append(cell)
	_pending.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	_rebuild_static() # Raz na transakcję, ZANIM dodamy RigidBody3D.


func _spawn_wave() -> void:
	var end := mini(_pending_head + debris_per_wave, _pending.size())
	while _pending_head < end:
		var cell := _pending[_pending_head]
		_pending_head += 1
		var i := Integrity.index_of(cell)
		var body := Debris.new()
		body.configure(_block_meshes[pending_voxels[i]], _block_shape)
		# Dokładny środek dawnego voxela, także po przesunięciu/obrocie świata.
		body.top_level = true
		body.transform = global_transform * Transform3D(
			Basis.IDENTITY, Vector3(cell) + Vector3.ONE * 0.5)
		_debris_root.add_child(body)
		pending_voxels[i] = 0
	if _pending_head == _pending.size():
		_pending.clear()
		_pending_head = 0


func _pick_voxel(screen_position: Vector2) -> Vector3i:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3i(-1, -1, -1)
	var start := camera.project_ray_origin(screen_position)
	var end := start + camera.project_ray_normal(screen_position) * 200.0
	var query := PhysicsRayQueryParameters3D.create(start, end, 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		# Mały krok w głąb trafionej ściany unika błędu na granicy komórek.
		var local_point := to_local(hit.position - hit.normal * 0.001)
		return Vector3i(local_point.floor())
	return Vector3i(-1, -1, -1)


func _show_worker_status(message: String) -> void:
	var label := get_node_or_null("../HUD/Panel/Text/WorkerStatus") as Label
	if label != null:
		label.text = message


func _rebuild_static() -> void:
	var mesh := _build_mesh(voxels)
	_mesh.mesh = mesh
	# Concave/trimesh TYLKO na StaticBody3D, nigdy na ruchomym gruzie.
	_shape.shape = mesh.create_trimesh_shape() if mesh != null else null


func _sample(data: PackedByteArray, p: Vector3i) -> int:
	return data[Integrity.index_of(p)] if Integrity.contains(p) else 0


func _build_mesh(data: PackedByteArray) -> ArrayMesh:
	# Greedy meshing: skan trzech osi, maska ścian między warstwami.
	# W masce znak = kierunek normalnej, wartość bezwzględna = materiał.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var mask := PackedInt32Array()
	mask.resize(SIZE * SIZE)
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var step := Vector3i.ZERO
		step[axis] = 1
		for plane in range(SIZE + 1):
			for j in range(SIZE):
				for i in range(SIZE):
					var p := Vector3i.ZERO
					p[axis] = plane - 1
					p[u] = i
					p[v] = j
					var a := _sample(data, p)
					var b := _sample(data, p + step)
					var face := 0
					if a != 0 and b == 0:
						face = a
					elif a == 0 and b != 0:
						face = -b
					mask[i + j * SIZE] = face
			# Łączymy prostokąty tylko dla identycznego materiału i normalnej.
			for j in range(SIZE):
				var i := 0
				while i < SIZE:
					var face := mask[i + j * SIZE]
					if face == 0:
						i += 1
						continue
					var width := 1
					while i + width < SIZE and mask[i + width + j * SIZE] == face:
						width += 1
					var height := 1
					var extend := true
					while j + height < SIZE and extend:
						for k in range(width):
							if mask[i + k + (j + height) * SIZE] != face:
								extend = false
								break
						if extend:
							height += 1
					var origin := Vector3.ZERO
					origin[axis] = plane
					origin[u] = i
					origin[v] = j
					var du := Vector3.ZERO
					var dv := Vector3.ZERO
					du[u] = width
					dv[v] = height
					var normal := Vector3.ZERO
					normal[axis] = 1.0 if face > 0 else -1.0
					var base := vertices.size()
					vertices.append_array([origin, origin + du, origin + du + dv, origin + dv])
					for k in range(4):
						normals.append(normal)
						colors.append(COLORS[absi(face)])
					# Godot: clockwise winding patrząc z zewnątrz bryły.
					var order := [0, 2, 1, 0, 3, 2] if face > 0 else [0, 1, 2, 0, 2, 3]
					for k: int in order:
						indices.append(base + k)
					for y in range(height):
						for x in range(width):
							mask[i + x + (j + y) * SIZE] = 0
					i += width
	if vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
