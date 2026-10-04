class_name VoxelWorldManager
extends Node3D
## Jeden chunk 16³. Voxel = bajt danych, nie osobny Node3D.

signal blueprints_changed
signal world_reset

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Debris = preload("res://scripts/debris_block.gd")
const Blocks = preload("res://scripts/block_catalog.gd")
const TreeScene := preload("res://scenes/tree.tscn")
const Dust = preload("res://scripts/voxel_dust.gd")
const DustScene := preload("res://scenes/voxel_dust.tscn")
const SIZE := Integrity.SIZE
const VOLUME := Integrity.VOLUME
const NO_BUILD_HIT := Vector3i(-999, -999, -999)

@export_enum("Tower", "Solid chunk", "Stairs + Worker", "Mine + Haul + Build", "Siege + Crystal", "Knight + Combat", "Builder sandbox", "Floating island") var preset := 0
@export var island_seed: int = 0 # 0 = nowy losowy seed przy każdym resecie.
@export_range(0.0, 1.0) var tree_probability := 0.05
var last_island_seed: int = 0
var island_anchors: Array[Vector3i] = []
var base_cell := Vector3i(-1, -1, -1)
var _trees: Dictionary = {} # Podpora -> TreeEntity (nigdy nie trafia do voxels).
var _resetting_environment := false
@export var generate_on_ready := true
@export var enable_controls := true
@export_range(1, 64) var debris_per_wave := 24
@export_range(0.05, 1.0) var wave_interval := 0.05
@export_group("Visual feedback")
@export var visual_feedback_enabled := true
@export_range(1, 128) var max_feedback_effects := 64
@export_range(1, 64) var feedback_effects_per_tick := 24
var _effects_root: Node3D
var _feedback_budget := 24

var voxels := PackedByteArray()
var pending_voxels := PackedByteArray()
var blueprints_voxels := PackedByteArray() # Nigdy nie są kolizją ani podporą A*.
# Structural records own an entire block; byte grids remain occupancy/ID caches
# for meshing, integrity and navigation. Rotation is never mixed with material ID.
var block_states: Dictionary = {} # Anchor -> {id, rotation, material}.
var blueprint_states: Dictionary = {} # Anchor -> {id, rotation}; koszt określa katalog.
var _block_owners: Dictionary = {} # Occupied cell -> anchor (including large bricks).
var _blueprint_owners: Dictionary = {}
var _pending_rotations: Dictionary = {}
var _pending_salvage: Dictionary = {}
var _ghost_material: StandardMaterial3D
var _additional_racks: Array[WeaponRack] = []
var _picked_rack: WeaponRack
var _special_meshes: Dictionary = {}
var _pending: Array[Vector3i] = []
var _pending_head := 0
var _removals: Array[Vector3i] = []
var _clicks: Array[Vector2] = []
var _move_clicks: Array[Vector2] = []
var _mine_clicks: Array[Vector2] = []
var _build_clicks: Array[Vector2] = []
var _wave_time := 0.0
var _reset_requested := false
var _clear_enemies_requested := false
var _toggle_spawner_requested := false
var _rearm_requested := false
var _threat_hud_time := 0.0
var _block_meshes: Array[BoxMesh] = []
var _block_shape := BoxShape3D.new()
const WAREHOUSE := Vector3i(2, 0, 2)

@onready var _mesh: MeshInstance3D = $Chunk/MeshInstance3D
@onready var _shape: CollisionShape3D = $Chunk/StaticBody3D/CollisionShape3D
@onready var _waiting_mesh: MeshInstance3D = $PendingMesh
@onready var _debris_root: Node3D = $Debris
@onready var _integrity: StructuralIntegrityManager = $StructuralIntegrityManager
@onready var _pathfinder: VoxelPathfinder = $VoxelPathfinder
@onready var _worker: WorkerAI = $WorkerAI
@onready var _tasks: TaskManager = $TaskManager
@onready var _warehouse: WarehouseInventory = $WarehouseMarker
@onready var _blueprint_mesh: MultiMeshInstance3D = $Blueprints
@onready var _crystal: HomeCrystal = $HomeCrystal
@onready var _spawner: EnemySpawner = $EnemySpawner
@onready var _enemies: Node3D = $Enemies
@onready var _rack: WeaponRack = $WeaponRack
@onready var _environment: Node3D = $Environment


func _ready() -> void:
	# Jednostka = metr. Skalowanie fizycznego świata nie jest obsługiwane.
	assert(global_basis.is_equal_approx(global_basis.orthonormalized()))
	_effects_root = Node3D.new()
	_effects_root.name = "Effects"
	add_child(_effects_root)
	_feedback_budget = feedback_effects_per_tick
	voxels.resize(VOLUME)
	pending_voxels.resize(VOLUME)
	blueprints_voxels.resize(VOLUME)
	_configure_blueprint_mesh()
	# Materiały na powierzchniach ArrayMesh: ruda może mieć własną metaliczność.
	_mesh.material_override = null
	_waiting_mesh.material_override = null
	_block_shape.size = Vector3.ONE
	for material_id in range(Blocks.SWORD + 1):
		var block := BoxMesh.new()
		block.size = Vector3.ONE
		var block_material := Blocks.resource_visual_material(material_id)
		block.material = block_material
		_block_meshes.append(block)
	_warehouse.configure(self, _debris_root, WAREHOUSE)
	_tasks.configure(self)
	_tasks.tasks_changed.connect(_show_task_counts)
	_warehouse.stock_changed.connect(_show_task_counts)
	_warehouse.occupancy_changed.connect(_on_stockpile_occupancy_changed)
	_crystal.configure(self)
	_configure_worker(_worker)
	_rack.configure(self)
	_spawner.configure(self, _pathfinder, _crystal, _enemies)
	_crystal.health_changed.connect(_show_threat_status)
	_crystal.destroyed.connect(_on_crystal_destroyed)
	_crystal.status_changed.connect(_show_worker_status)
	_crystal.worker_spawned.connect(_on_worker_spawned)
	if generate_on_ready:
		_generate_demo()


func _generate_demo() -> void:
	_resetting_environment = true
	# Reset nie zostawia dymu ani nakładek poprzedniej mapy.
	for effect in _effects_root.get_children():
		effect.queue_free()
	_feedback_budget = feedback_effects_per_tick
	_crystal.reset_crystal(false)
	_tasks.clear_tasks()
	# Najpierw kasujemy stare pokwitowania, potem jednostki. Reset nie zwraca
	# materiałów z usuwanego świata i nie zostawia przywołanych kapsułek.
	for worker in get_workers(false):
		worker.autonomy_enabled = false
		worker.clear_assignment()
		if worker != _worker:
			worker.free()
	_spawner.reset_spawner(false)
	_rack.reset_inventory()
	_rack.set_active(false)
	for rack in _additional_racks:
		rack.reset_inventory()
		rack.set_active(false)
		rack.queue_free()
	_additional_racks.clear()
	for child in _environment.get_children():
		child.free()
	_trees.clear()
	_pathfinder.set_tree_occupancy([])
	_resetting_environment = false
	island_anchors.clear()
	base_cell = Vector3i(-1, -1, -1)
	_integrity.set_anchors([], true)
	_crystal.cell = Vector3i(8, 0, 8)
	_spawner.spawn_cell = Vector3i(15, 0, 15)
	var ground := get_node_or_null("../Ground") as StaticBody3D
	if ground != null:
		ground.visible = preset != 7
		ground.collision_layer = 0 if preset == 7 else 1
		ground.collision_mask = 0 if preset == 7 else 4
		var ground_shape := ground.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if ground_shape != null:
			ground_shape.disabled = preset == 7
	_worker.autonomy_enabled = preset >= 3
	voxels.fill(0)
	pending_voxels.fill(0)
	blueprints_voxels.fill(0)
	block_states.clear()
	blueprint_states.clear()
	_block_owners.clear()
	_blueprint_owners.clear()
	_pending_rotations.clear()
	_pending_salvage.clear()
	_rebuild_blueprints()
	_pending.clear()
	_pending_head = 0
	_removals.clear()
	_clicks.clear()
	_move_clicks.clear()
	_mine_clicks.clear()
	_build_clicks.clear()
	_clear_enemies_requested = false
	_toggle_spawner_requested = false
	_rearm_requested = false
	_wave_time = 0.0
	for child in _debris_root.get_children():
		child.free()
	if preset == 7:
		generate_island(island_seed)
		_spawn_island_trees()
		base_cell = _find_base_site()
		if base_cell.x < 0:
			base_cell = _make_base_terrace()
		_crystal.cell = base_cell
		_integrity.set_anchors(island_anchors)
	elif preset == 1:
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
	elif preset == 6:
		# Five terrain layers make the default 3-deep quarry useful immediately.
		for x in range(SIZE):
			for z in range(SIZE):
				for y in range(5):
					voxels[Integrity.index_of(Vector3i(x, y, z))] = 3 if y == 2 else 2
	elif preset >= 4:
		# Gotowa zamknięta obrona do natychmiastowego testu oblężenia.
		# Trzy poziomy uniemożliwiają zwykłe wejście jednym schodkiem.
		for x in range(SIZE):
			for z in range(SIZE):
				voxels[Integrity.index_of(Vector3i(x, 0, z))] = 2
		for x in range(6, 11):
			for z in range(6, 11):
				if x in [6, 10] or z in [6, 10]:
					for y in range(1, 4):
						voxels[Integrity.index_of(Vector3i(x, y, z))] = 2
		for x in range(3, 6):
			voxels[Integrity.index_of(Vector3i(x, 1, 4))] = 3
	elif preset == 3:
		# Stały chodnik wokselowy oraz trzy klocki rudy do oznaczenia LPM.
		for x in range(1, 14):
			for z in range(1, 12):
				voxels[Integrity.index_of(Vector3i(x, 0, z))] = 2
		for x in range(9, 12):
			voxels[Integrity.index_of(Vector3i(x, 1, 5))] = 3
	else:
		# Wąska podpora i szeroka korona. Spacja usuwa złotą podstawę.
		for y in range(8):
			voxels[Integrity.index_of(Vector3i(8, y, 8))] = 2
		voxels[Integrity.index_of(Vector3i(8, 0, 8))] = 4
		for y in range(8, 11):
			for z in range(7, 10):
				for x in range(7, 10):
					voxels[Integrity.index_of(Vector3i(x, y, z))] = 2
	if preset in [3, 4, 5]:
		# Historical scenarios start with a completed physical stockpile.
		_register_block(WAREHOUSE, Blocks.STOCKPILE, 0, Blocks.build_material(Blocks.STOCKPILE))
	_rebuild_static()
	_waiting_mesh.mesh = null
	# Pełny rebuild tylko przy generowaniu/resetowaniu mapy.
	_pathfinder.rebuild(voxels)
	var spawn_cell := Vector3i(-1, -1, -1)
	if preset == 2:
		spawn_cell = Vector3i(2, 0, 8)
	elif preset == 3:
		spawn_cell = Vector3i(3, 0, 2)
	elif preset == 4:
		spawn_cell = Vector3i(7, 0, 8)
	elif preset == 5:
		spawn_cell = Vector3i(3, 0, 8)
	elif preset == 6:
		spawn_cell = Vector3i(3, 4, 8)
	elif preset == 7:
		spawn_cell = base_cell + Vector3i.LEFT
	_worker.reset_to(spawn_cell)
	$WarehouseMarker.visible = false # Storage is represented by built ID10 blocks.
	_crystal.reset_crystal(preset in [4, 5, 7])
	_spawner.reset_spawner(preset in [4, 5])
	_rack.set_active(preset == 5)
	if preset == 7:
		# Kamień finansuje pień. Deski na pierwszy magazyn powstaną z drzew.
		for offset in range(3):
			spawn_debris(2, to_global(Vector3(base_cell) + Vector3(1.25 + offset * 0.23, 1.3, 0.5)))
		_spawner.spawn_cell = _island_enemy_spawn()
		_show_worker_status("Wyspa · seed %d · Zbuduj Pień Cieśli z kamienia. Zetnij drzewo i zleć produkcję desek." % last_island_seed)
	if preset == 6:
		for offset in range(3):
			spawn_debris(2, to_global(Vector3(4.5 + offset * 0.45, 5.25, 8.5)))
		# Płaski historyczny sandbox nie ma drzew; startowa kłoda pozwala
		# sprawdzić tę samą recepturę bez dodawania darmowych gotowych desek.
		spawn_debris(Blocks.WOOD_LOG, to_global(Vector3(5.5, 5.3, 9.5)))
		_show_worker_status("Zbuduj Pień Cieśli z kamienia. Magazyn wymaga deski; narzędzie Produkcja zleca przerób kłód.")
	if preset == 5:
		_show_worker_status("PPM na stojak z bronią lub F: przezbrój cywila. Pierwszy wróg za 15 s.")
	elif preset == 4:
		_show_worker_status("Oblężenie: przeciwnik za 15 s. P — pauza spawnera, K — usuń wrogów.")
	elif preset == 3:
		_show_worker_status("Wybierz Kop lub Buduj na dolnym pasku. LPM wykonuje wybrane narzędzie.")
	elif preset not in [2, 6, 7]:
		_show_worker_status("3: schody i pracownik | PPM: wyznacz cel")
	_show_task_counts()
	_show_threat_status()
	var camera_rig := get_node_or_null("../CameraBase") as RTSCameraController
	if camera_rig != null:
		# Reset updates the controller's targets, preserving smooth movement.
		var pivot := to_global(Vector3(8, 1 if preset in [4, 5] else 5, 8))
		if preset == 7:
			pivot = to_global(Vector3(base_cell) + Vector3(0.5, 0.0, 0.5))
		camera_rig.set_view(pivot, 40.0, -35.0 if preset == 7 else (-57.5 if preset >= 4 else -35.0), 29.0 if preset == 7 else 34.0, preset == 7)
	world_reset.emit()


func generate_island(seed_value: int) -> void:
	# Dane terenu są deterministyczne dla podanego seeda. Zero wybiera nowy.
	last_island_seed = seed_value if seed_value != 0 else int(randi() & 0x7fffffff) + 1
	voxels.resize(VOLUME)
	voxels.fill(0)
	var noise := FastNoiseLite.new()
	noise.seed = last_island_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.19
	noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed
	# Znormalizowana kula, rozciągnięta pionowo i zwężona ku dołowi.
	# Szum jest próbkowany w 3D, więc zmienia również ściany i spód bryły.
	for y in range(1, SIZE - 1):
		var radius := lerpf(1.4, 6.6, smoothstep(1.0, 8.0, float(y)))
		for z in range(1, SIZE - 1):
			for x in range(1, SIZE - 1):
				var p := Vector3(x + 0.5 - 8.0, y + 0.5 - 8.0, z + 0.5 - 8.0)
				var normalized := Vector3(p.x / radius, p.y / (3.5 if p.y >= 0.0 else 7.0), p.z / radius)
				var density := 1.0 - normalized.length_squared() + noise.get_noise_3d(x, y, z) * 0.23
				if density > 0.0:
					voxels[Integrity.index_of(Vector3i(x, y, z))] = 2
	# Usuwamy odizolowane piksele szumu jeszcze przed tworzeniem fizyki.
	island_anchors.clear()
	for x in [7, 8]:
		for z in [7, 8]:
			var anchor := Vector3i(x, 6, z)
			if get_voxel_material(anchor) != 0:
				island_anchors.append(anchor)
	var check := StructuralIntegrityManager.new()
	check.set_anchors(island_anchors)
	for cell in check.find_detached(voxels):
		voxels[Integrity.index_of(cell)] = 0
	check.free()
	for z in range(1, SIZE - 1):
		for x in range(1, SIZE - 1):
			var top := _top_cell(x, z)
			if top.y < 1:
				continue
			var depth := rng.randi_range(1, 2)
			for offset in range(depth):
				var cell := top + Vector3i.DOWN * offset
				if get_voxel_material(cell) == 2:
					voxels[Integrity.index_of(cell)] = 1
	# Około 10% wnętrza skały w krótkich, sąsiadujących żyłach. Start żyły
	# jest losowy, wzrost nie przekracza powietrza ani warstwy ziemi.
	var ore_candidates: Array[Vector3i] = []
	for y in range(2, SIZE - 2):
		for z in range(2, SIZE - 2):
			for x in range(2, SIZE - 2):
				var cell := Vector3i(x, y, z)
				if _interior_rock(cell):
					ore_candidates.append(cell)
	for start in ore_candidates:
		if rng.randf() > 0.04:
			continue
		var cell := start
		for step in range(rng.randi_range(2, 5)):
			if _interior_rock(cell):
				voxels[Integrity.index_of(cell)] = 3
			var options: Array[Vector3i] = []
			for direction: Vector3i in Integrity.NEIGHBORS:
				if _interior_rock(cell + direction):
					options.append(cell + direction)
			if options.is_empty():
				break
			cell = options[rng.randi_range(0, options.size() - 1)]
	# Bardzo mały chunk musi zawierać co najmniej jedną użyteczną żyłę.
	if not voxels.has(3) and not ore_candidates.is_empty():
		var first := ore_candidates[rng.randi_range(0, ore_candidates.size() - 1)]
		voxels[Integrity.index_of(first)] = 3
		for direction: Vector3i in Integrity.NEIGHBORS:
			if _interior_rock(first + direction):
				voxels[Integrity.index_of(first + direction)] = 3
				break


func _interior_rock(cell: Vector3i) -> bool:
	if get_voxel_material(cell) != 2:
		return false
	for direction: Vector3i in Integrity.NEIGHBORS:
		if get_voxel_material(cell + direction) == 0:
			return false
	return true


func _top_cell(x: int, z: int) -> Vector3i:
	for y in range(SIZE - 2, 0, -1):
		if get_voxel_material(Vector3i(x, y, z)) > 0:
			return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


func _spawn_island_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed ^ 0x51f03
	_resetting_environment = true # Jedna aktualizacja maski po całym generowaniu.
	for z in range(1, SIZE - 1):
		for x in range(1, SIZE - 1):
			var top := _top_cell(x, z)
			if get_voxel_material(top) == 1 and rng.randf() < tree_probability:
				spawn_tree(top)
	_resetting_environment = false
	_sync_tree_navigation()


func _find_base_site() -> Vector3i:
	var best := Vector3i(-1, -1, -1)
	var score := INF
	# Skan od góry do dołu, najbliższy środkowi płaski obszar 3×3 bez pni.
	for z in range(3, SIZE - 3):
		for x in range(3, SIZE - 3):
			var top := _top_cell(x, z)
			var valid := top.y > 1
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var neighbor := _top_cell(x + dx, z + dz)
					if neighbor.y != top.y or tree_at(neighbor) != null:
						valid = false
			var distance := Vector2(x - 7.5, z - 7.5).length_squared()
			if valid and distance < score:
				best = top
				score = distance
	return best


func _make_base_terrace() -> Vector3i:
	# Awaryjnie, gdy szum/drzewa nie pozostawiły płaskiego 3×3: mały taras.
	# Nie spłaszczamy całej wyspy i nie tworzymy bloków na marginesach.
	var center := _top_cell(8, 8)
	var height := clampi(center.y, 8, SIZE - 4)
	for z in range(7, 10):
		for x in range(7, 10):
			var tree := tree_at(_top_cell(x, z))
			if tree != null:
				tree.support_removed()
			for y in range(height + 1, SIZE - 1):
				voxels[Integrity.index_of(Vector3i(x, y, z))] = 0
			for y in range(7, height + 1):
				voxels[Integrity.index_of(Vector3i(x, y, z))] = 1 if y >= height - 1 else 2
	return Vector3i(8, height, 8)


func _island_enemy_spawn() -> Vector3i:
	var best := base_cell
	var distance := 0.0
	for id in _pathfinder.astar.get_point_ids():
		var cell := Vector3i(id % SIZE, id / (SIZE * SIZE), (id / SIZE) % SIZE)
		var squared := Vector3(cell).distance_squared_to(Vector3(base_cell))
		if squared > distance and not _pathfinder.find_path(cell, base_cell).is_empty():
			best = cell
			distance = squared
	return best


func spawn_tree(cell: Vector3i) -> TreeEntity:
	if tree_at(cell) != null or get_voxel_material(cell) == 0 \
			or get_voxel_material(cell + Vector3i.UP) != 0 or get_voxel_material(cell + Vector3i.UP * 2) != 0:
		return null
	var tree := TreeScene.instantiate() as TreeEntity
	_environment.add_child(tree)
	tree.configure(self, cell)
	_trees[cell] = tree
	if not _resetting_environment:
		_sync_tree_navigation()
	return tree


func tree_at(cell: Vector3i) -> TreeEntity:
	var tree: TreeEntity = _trees.get(cell)
	return tree if is_instance_valid(tree) and not tree.is_queued_for_deletion() else null


func on_tree_removed(tree: TreeEntity) -> void:
	if _trees.get(tree.cell) != tree:
		return
	_trees.erase(tree.cell)
	if not _resetting_environment and is_inside_tree() and not is_queued_for_deletion():
		_sync_tree_navigation()


func _sync_tree_navigation() -> void:
	var cells: Array[Vector3i] = []
	for cell: Vector3i in _trees:
		if tree_at(cell) != null:
			for height in range(1, 4):
				cells.append(cell + Vector3i.UP * height)
	_pathfinder.set_tree_occupancy(cells)


func _prune_trees() -> void:
	_resetting_environment = true
	for cell: Vector3i in _trees.keys():
		var tree := tree_at(cell)
		if tree != null and get_voxel_material(cell) == 0:
			tree.support_removed()
	_resetting_environment = false
	_sync_tree_navigation()


func _tree_occupies(cell: Vector3i) -> bool:
	for height in range(1, 4):
		if tree_at(cell - Vector3i.UP * height) != null:
			return true
	return false


func pick_tree(screen: Vector2) -> TreeEntity:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen) * camera.far, 2 | 16)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider is Area3D:
		var tree := hit.collider.get_parent() as TreeEntity
		if tree != null and tree.voxel_world == self and tree.is_available():
			return tree
	return null


func request_chop(tree: TreeEntity) -> bool:
	return can_issue_orders() and _tasks.add_chop_task(tree) >= 0


func request_remove_voxel(cell: Vector3i) -> void:
	# Publiczne API: nie zmieniamy PhysicsServer w callbacku kolizji.
	if Integrity.contains(cell):
		_removals.append(cell)


func clear_pending_player_input() -> void:
	_clicks.clear()
	_move_clicks.clear()
	_mine_clicks.clear()
	_build_clicks.clear()
	_rearm_requested = false
	_toggle_spawner_requested = false
	_clear_enemies_requested = false
	# _removals i reset są już zaakceptowanymi poleceniami świata, nie
	# niewykonanym raycastem. Nie gubimy np. zakończonego kopania AI.


func _unhandled_input(event: InputEvent) -> void:
	if not enable_controls:
		return
	var has_controller := has_node("../PlayerController")
	if event is InputEventMouseButton and event.pressed:
		if preset in [4, 5, 7] and not _crystal.is_alive():
			return # Po porażce dostępny jest reset i przełączenie demonstratora.
		if event.button_index == MOUSE_BUTTON_LEFT:
			if has_controller and not event.shift_pressed:
				return
			if preset >= 3 and not event.shift_pressed:
				_mine_clicks.append(event.position)
			else:
				_clicks.append(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if _worker.autonomy_enabled:
				_build_clicks.append(event.position)
			else:
				_move_clicks.append(event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: request_remove_voxel(Vector3i(8, 0, 8))
			KEY_HOME: _reset_requested = true
			KEY_R:
				if not has_controller:
					_reset_requested = true
			KEY_P: _toggle_spawner_requested = true
			KEY_K: _clear_enemies_requested = true
			KEY_F: _rearm_requested = true
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				preset = event.keycode - KEY_1
				_reset_requested = true


func _physics_process(delta: float) -> void:
	# Cała transakcja odbywa się na głównym wątku, przed krokiem solvera.
	_feedback_budget = feedback_effects_per_tick
	if _reset_requested:
		_reset_requested = false
		_generate_demo()
	if _clear_enemies_requested:
		_clear_enemies_requested = false
		_spawner.clear_enemies()
	if _toggle_spawner_requested:
		_toggle_spawner_requested = false
		if preset >= 4 and _crystal.is_alive():
			_spawner.spawning_enabled = not _spawner.spawning_enabled
	if _rearm_requested:
		_rearm_requested = false
		_request_rearm()
	for screen_position in _clicks:
		request_remove_voxel(_pick_voxel(screen_position))
	_clicks.clear()
	for screen_position in _mine_clicks:
		var tree := pick_tree(screen_position)
		if tree != null:
			request_chop(tree)
		else:
			_tasks.add_mine_task(_pick_voxel(screen_position))
	_mine_clicks.clear()
	var changed_cells: Array[Vector3i] = []
	var mined: Array[Dictionary] = []
	for cell in _removals:
		_remove_block(cell, changed_cells, mined)
	_removals.clear()
	if not changed_cells.is_empty():
		_begin_collapse(changed_cells)
		_tasks.invalidate_mine_cells(changed_cells)
		_tasks.invalidate_craft_cells(changed_cells)
		_prune_blueprints() # Dopiero po odłączeniu rzeczywistych podpór przez BFS.
		# W jednej transakcji: wykopane ORAZ wszystkie odłączone przez BFS.
		# Sygnał grafu zatrzyma pracownika przed jego następnym krokiem.
		_pathfinder.update_cells(voxels, changed_cells)
		_prune_trees()
		_crystal.notify_world_changed()
		# Dopiero PO usunięciu starego kolidera: jeden surowiec na wykopany blok.
		for item in mined:
			if item.material > 0:
				spawn_debris(item.material, to_global(Vector3(item.cell) + Vector3.ONE * 0.5 + item.get("offset", Vector3.ZERO)))
	for screen_position in _build_clicks:
		if _pick_weapon_rack(screen_position):
			_request_rearm()
			continue # PPM na stojak jest rozkazem klasy, nie blueprintem.
		if has_node("../PlayerController"):
			continue
		var cell := _pick_blueprint_cell(screen_position)
		if place_blueprint(cell):
			_show_worker_status("Projekt %s dodany. Budowa potrzebuje 1 surowca i solidnej podpory." % cell)
		else:
			_show_worker_status("Projekt wymaga wolnej komórki i podpory bezpośrednio pod nią.")
	_build_clicks.clear()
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
	_threat_hud_time -= delta
	if _threat_hud_time <= 0.0:
		_threat_hud_time = 0.25
		_show_threat_status()


func _begin_collapse(changed_cells: Array[Vector3i]) -> void:
	var detached := _integrity.find_detached(voxels)
	# Zachowujemy ID materiałów w osobnym buforze. Te voxele już nie
	# podpierają konstrukcji ani nie należą do statycznego kolidera.
	_pending = _pending.slice(_pending_head)
	_pending_head = 0
	for cell in detached:
		var i := Integrity.index_of(cell)
		var anchor: Vector3i = _block_owners.get(cell, cell)
		var state: Dictionary = block_states.get(anchor, {})
		_pending_rotations[cell] = int(state.get("rotation", 0))
		_pending_salvage[cell] = _salvage_materials(state if not state.is_empty() else {"id": voxels[i]}) if cell == anchor else []
		pending_voxels[i] = voxels[i]
		voxels[i] = 0
		_pending.append(cell)
		changed_cells.append(cell)
	for cell in detached:
		var anchor: Vector3i = _block_owners.get(cell, cell)
		block_states.erase(anchor)
		_block_owners.erase(cell)
	_pending.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	_rebuild_static() # Raz na transakcję, ZANIM dodamy RigidBody3D.


func _spawn_wave() -> void:
	var end := mini(_pending_head + debris_per_wave, _pending.size())
	while _pending_head < end:
		var cell := _pending[_pending_head]
		_pending_head += 1
		var i := Integrity.index_of(cell)
		# Zawalenie zachowuje pełnowymiarowe bryły; każda też może być zabrana.
		var salvage: Array = _pending_salvage.get(cell, _salvage_materials({"id": pending_voxels[i]}))
		for slot in range(salvage.size()):
			var offset := Vector3((slot - (salvage.size() - 1) * 0.5) * 0.44, 0, 0)
			spawn_debris(salvage[slot], to_global(Vector3(cell) + Vector3.ONE * 0.5 + offset), false, salvage.size() == 1)
		# Pył w chwili zamiany oczekującego mesha w spadający gruz,
		# nie wszystkie 4096 efektów w jednym przebiegu BFS.
		spawn_voxel_feedback(cell, pending_voxels[i])
		pending_voxels[i] = 0
		_pending_rotations.erase(cell)
		_pending_salvage.erase(cell)
	if _pending_head == _pending.size():
		_pending.clear()
		_pending_head = 0


func _pick_voxel(screen_position: Vector2) -> Vector3i:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3i(-1, -1, -1)
	var start := camera.project_ray_origin(screen_position)
	var end := start + camera.project_ray_normal(screen_position) * camera.far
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


func _show_task_counts() -> void:
	var label := get_node_or_null("../HUD/Panel/Text/TaskCounts") as Label
	if label == null:
		return
	var pending := 0
	for task in _tasks.tasks:
		if task.state == TaskManager.TaskState.PENDING:
			pending += 1
	label.text = "Oczekujące: %d | Zarezerwowane: %d | Magazyn: %d (wolne: %d)" % [
		pending, _tasks.tasks.size() - pending, _warehouse.total_count(), _warehouse.available_count()]
	var stock := _warehouse.count_by_material()
	label.text += "\nKamień: %d · Ruda: %d\nKłody: %d · Deski: %d" % [stock.get(2, 0), stock.get(3, 0), stock.get(5, 0), stock.get(6, 0)]
	label.text += " · Miecze: %d" % stock.get(Blocks.SWORD, 0)
	var civilians := 0
	var knights := 0
	for worker in get_workers():
		if worker.role == WorkerAI.Role.CIVILIAN:
			civilians += 1
		else:
			knights += 1
	label.text += "\nCywile: %d · Rycerze: %d" % [civilians, knights]


func get_voxel_material(cell: Vector3i) -> int:
	return _sample(voxels, cell) if voxels.size() == VOLUME else 0


func _solid(cell: Vector3i) -> bool:
	return get_voxel_material(cell) > 0


func get_home_crystal() -> HomeCrystal:
	return _crystal


func get_workers(alive_only: bool = true) -> Array[WorkerAI]:
	var workers: Array[WorkerAI] = []
	if not is_inside_tree():
		return workers
	for node in get_tree().get_nodes_in_group("voxel_workers"):
		var worker := node as WorkerAI
		if worker != null and worker.get("_world") == self and worker.is_inside_tree() \
				and not worker.is_queued_for_deletion() and (not alive_only or worker.is_alive()):
			workers.append(worker)
	return workers


func _configure_worker(worker: WorkerAI) -> void:
	worker.configure(_pathfinder, self)
	worker.configure_tasks(_tasks, WAREHOUSE)
	worker.configure_threats(_crystal)
	if not worker.status_changed.is_connected(_show_worker_status):
		worker.status_changed.connect(_show_worker_status)
	if not worker.health_changed.is_connected(_show_threat_status):
		worker.health_changed.connect(_show_threat_status)
	if not worker.role_changed.is_connected(_on_population_changed):
		worker.role_changed.connect(_on_population_changed)
	if not worker.died.is_connected(_on_population_changed):
		worker.died.connect(_on_population_changed)


func initialize_worker(worker: WorkerAI, spawn_cell: Vector3i) -> bool:
	# Jedna ścieżka inicjalizacji dla świeżej sceny: nowe jednostki otrzymują
	# ten sam graf, kolejkę, magazyn i sygnały co pierwszy pracownik.
	if not is_instance_valid(worker) or worker.get_parent() != null \
			or _resetting_environment or not _crystal.is_alive() or not _pathfinder.is_walkable(spawn_cell):
		return false
	var container := get_node_or_null("Workers") as Node3D
	if container == null:
		container = Node3D.new()
		container.name = "Workers"
		add_child(container)
	container.add_child(worker)
	_configure_worker(worker)
	if not worker.reset_to(spawn_cell):
		container.remove_child(worker)
		return false
	worker.autonomy_enabled = true
	return true


func _on_worker_spawned(_new_worker: WorkerAI) -> void:
	_on_population_changed()


func _on_population_changed(_role: int = 0) -> void:
	_show_task_counts()
	_show_threat_status()


func request_summon() -> bool:
	return can_issue_orders() and _crystal.is_alive() and _tasks.add_summon_task(_crystal) > 0


func get_enemy_spawner() -> EnemySpawner:
	return _spawner


func get_weapon_rack() -> WeaponRack:
	return _rack


func _request_rearm() -> void:
	# Bez systemu zaznaczania F obsługuje pierwszego żywego cywila świata.
	# Po śmierci/przezbrojeniu początkowej jednostki obejmuje też przywołanych.
	var civilian: WorkerAI
	for worker in get_workers():
		if worker.role == WorkerAI.Role.CIVILIAN and worker.autonomy_enabled:
			civilian = worker
			break
	var chosen: WeaponRack = _picked_rack if is_instance_valid(_picked_rack) else null
	_picked_rack = null
	if civilian == null:
		_show_worker_status("Przezbrojenie wymaga żywego cywila i dostępnego stojaka na broń.")
		return
	if chosen == null:
		var candidates: Array[WeaponRack] = [_rack]
		candidates.append_array(_additional_racks)
		for rack in candidates:
			if rack.is_available() and rack.get_access_cell(civilian._planning_start()).x >= 0:
				if chosen == null or (rack.has_equipment() and not chosen.has_equipment()):
					chosen = rack
	if chosen == null:
		_show_worker_status("Przezbrojenie wymaga żywego cywila i dostępnego stojaka na broń.")
	else:
		chosen.request_equip(civilian) # Zachowaj dokładny komunikat pustego stojaka.


func get_rack_at(cell: Vector3i) -> WeaponRack:
	if _rack.cell == cell and _rack.is_available():
		return _rack
	for rack in _additional_racks:
		if rack.cell == cell and rack.is_available():
			return rack
	return null


func _pick_weapon_rack(screen_position: Vector2) -> bool:
	_picked_rack = null
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var origin := camera.project_ray_origin(screen_position)
	var end := origin + camera.project_ray_normal(screen_position) * camera.far
	var query := PhysicsRayQueryParameters3D.create(origin, end, 2 | 8)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	if hit.collider.get_parent() == _rack and _rack.is_available():
		_picked_rack = _rack
	else:
		var cell := Vector3i(to_local(hit.position - hit.normal * 0.001).floor())
		for rack in _additional_racks:
			if rack.cell == cell and rack.is_available():
				_picked_rack = rack
				break
	return _picked_rack != null


func _show_threat_status(_health: int = 0, _maximum: int = 0) -> void:
	var label := get_node_or_null("../HUD/Panel/Text/ThreatStatus") as Label
	if label == null:
		return
	label.visible = preset in [4, 5, 7]
	var combat_label := get_node_or_null("../HUD/Panel/Text/CombatStatus") as Label
	if combat_label != null:
		var representative := _worker
		for worker in get_workers():
			if not representative.is_alive() or worker.role == WorkerAI.Role.KNIGHT:
				representative = worker
			if representative.role == WorkerAI.Role.KNIGHT:
				break
		combat_label.visible = preset == 5 or representative.role == WorkerAI.Role.KNIGHT
		combat_label.text = "%s: %d/%d HP" % ["Rycerz" if representative.role == WorkerAI.Role.KNIGHT else "Cywil", representative.health, representative.max_health]
		for enemy in _enemies.get_children():
			if enemy.is_alive():
				combat_label.text += " | Wróg: %d/%d" % [enemy.health, enemy.max_health]
				break
	if not _crystal.is_alive():
		label.text = "Kryształ zniszczony — baza upadła. Spróbuj ponownie."
	else:
		label.text = "Kryształ: %d/%d | Wrogowie: %d\n%s" % [_crystal.health,
			_crystal.max_health, _spawner.alive_count(),
			"Następny wróg: %d s" % ceili(_spawner.seconds_remaining) if _spawner.spawning_enabled else "Spawner wstrzymany (P)"]


func _on_crystal_destroyed() -> void:
	_spawner.spawning_enabled = false
	for worker in get_workers(false):
		if worker.is_alive():
			worker.abort_task("Kryształ zniszczony — koniec próby. Spróbuj ponownie.")
			worker.clear_assignment()
		worker.autonomy_enabled = false
	_tasks.clear_tasks()
	_show_threat_status()


func material_for(material_id: int) -> Material:
	return Blocks.resource_visual_material(Blocks.resource_material(material_id))


func spawn_debris(
	material_id: int, world_position: Vector3, stored: bool = false,
	full_size: bool = false
) -> DebrisBlock:
	material_id = Blocks.resource_material(material_id)
	assert(material_id > 0 and material_id < _block_meshes.size())
	var body := Debris.new()
	body.configure(_block_meshes[material_id] if full_size else Blocks.resource_mesh(material_id),
		_block_shape if full_size else Blocks.resource_shape(material_id))
	body.configure_resource(_tasks, self, material_id, stored)
	body.top_level = true
	body.transform = Transform3D(global_basis, world_position)
	_debris_root.add_child(body)
	return body


func is_stockpile_clear(cell: Vector3i) -> bool:
	# Do not materialize a load underneath an actor traversing an empty plate.
	for group in ["voxel_workers", "voxel_enemies"]:
		for actor in get_tree().get_nodes_in_group(group):
			if actor.get("_world") != self or not actor.is_alive() or not actor.visible:
				continue
			var feet := to_local(actor.global_position)
			if feet.x > cell.x - 0.25 and feet.x < cell.x + 1.25 \
					and feet.z > cell.z - 0.25 and feet.z < cell.z + 1.25 \
					and feet.y < cell.y + Blocks.STOCKPILE_HEIGHT + 1.0 \
					and feet.y + 1.8 > cell.y + Blocks.STOCKPILE_HEIGHT:
				return false
	return true


func deposit_resource(material_id: int, stockpile_cell := Vector3i(-1, -1, -1)) -> DebrisBlock:
	# Wolny slot wyznaczamy z istniejących ciał; wyjęcie surowca zwalnia miejsce.
	var drop_position := _warehouse.next_drop_position(stockpile_cell)
	if not drop_position.is_finite():
		return null # Worker zachowuje materiał, po czym upuszcza go z fizyką.
	var body := spawn_debris(material_id, drop_position, true)
	_warehouse.refresh_now() # Block its A* point before the next worker tick.
	_show_task_counts()
	return body


func _on_stockpile_occupancy_changed(_changed_cells: Array[Vector3i]) -> void:
	_pathfinder.set_stockpile_occupancy(_warehouse.get_occupied_cells())


func get_cell_collision_boxes(cell: Vector3i, pending: bool = false) -> Array[AABB]:
	var result: Array[AABB] = []
	var block_id := _sample(pending_voxels, cell) if pending else get_voxel_material(cell)
	if block_id == 0:
		return result
	if not Blocks.is_buildable(block_id):
		result.append(AABB(Vector3(cell), Vector3.ONE))
		return result
	var state := get_block_state(cell)
	var anchor: Vector3i = cell if pending else state.anchor
	var rotation: int = _pending_rotations.get(cell, 0) if pending else state.rotation
	var placement := Blocks.placement_transform(block_id, rotation, anchor)
	for box in Blocks.geometry_boxes(block_id):
		result.append(placement * box)
	return result


func is_solid_at(local_point: Vector3) -> bool:
	for box in get_cell_collision_boxes(Vector3i(local_point.floor())):
		if box.has_point(local_point):
			return true
	return false


func get_warehouse() -> WarehouseInventory:
	return _warehouse


func has_blueprint(cell: Vector3i) -> bool:
	return blueprints_voxels.size() == VOLUME and _sample(blueprints_voxels, cell) != 0


func get_block_state(cell: Vector3i) -> Dictionary:
	var anchor: Vector3i = _block_owners.get(cell, cell)
	if block_states.has(anchor):
		var result: Dictionary = block_states[anchor].duplicate()
		result.anchor = anchor
		return result
	return {"id": get_voxel_material(cell), "rotation": 0, "anchor": cell}


func get_blueprint_state(cell: Vector3i) -> Dictionary:
	var anchor: Vector3i = _blueprint_owners.get(cell, cell)
	return blueprint_states.get(anchor, {}).duplicate()


func _footprint(anchor: Vector3i, block_id: int, rotation: int) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	# Natural material voxels 1/3/4 still have one-cell footprints.
	if not Blocks.is_buildable(block_id):
		cells.append(anchor)
		return cells
	for offset in Blocks.footprint(block_id, rotation):
		cells.append(anchor + offset)
	return cells


func can_place_blueprint(cell: Vector3i, block_id: int = 2, rotation: int = 0) -> bool:
	if not can_issue_orders() or not Blocks.is_buildable(block_id):
		return false
	for occupied in _footprint(cell, block_id, rotation):
		if not Integrity.contains(occupied) or get_voxel_material(occupied) != 0 \
				or has_blueprint(occupied) or _sample(pending_voxels, occupied) != 0 \
				or _crystal_occupies(occupied) or _rack_occupies(occupied) or _tree_occupies(occupied) or _cell_contains_worker(occupied):
			return false
		if preset == 7 and occupied.y == 0:
			return false # Pod wyspą nie ma niezniszczalnej płaszczyzny.
		if occupied.y > 0 and get_voxel_material(occupied + Vector3i.DOWN) == 0 \
				and not has_blueprint(occupied + Vector3i.DOWN):
			return false
	return true


func place_blueprint(cell: Vector3i, block_id: int = 0, rotation: int = 0) -> bool:
	# Brak typu oznacza mały klocek; również to API przestrzega jego receptury.
	var selected_id := Blocks.SMALL if block_id == 0 else block_id
	rotation = posmod(rotation, 4)
	if not can_place_blueprint(cell, selected_id, rotation):
		return false
	blueprint_states[cell] = {"id": selected_id, "rotation": rotation}
	for occupied in _footprint(cell, selected_id, rotation):
		blueprints_voxels[Integrity.index_of(occupied)] = selected_id
		_blueprint_owners[occupied] = cell
	_rebuild_blueprints()
	_tasks.add_build_task(cell)
	blueprints_changed.emit()
	return true


func is_build_ready(cell: Vector3i) -> bool:
	if not blueprint_states.has(cell):
		return false
	var state: Dictionary = blueprint_states[cell]
	for occupied in _footprint(cell, state.id, state.rotation):
		if (preset == 7 and occupied.y == 0) or get_voxel_material(occupied) != 0 or (occupied.y > 0 \
				and get_voxel_material(occupied + Vector3i.DOWN) == 0):
			return false
	return true


func commit_build(cell: Vector3i, payment: Variant = 2, worker: Node3D = null) -> bool:
	if not is_build_ready(cell):
		return false
	var state: Dictionary = blueprint_states[cell]
	var materials: Array[int] = []
	if payment is int:
		materials.append(payment)
	elif payment is Array:
		for value in payment:
			if not value is int:
				return false
			materials.append(value)
	var required := Blocks.build_materials(state.id)
	var ordered := materials.duplicate()
	ordered.sort()
	required.sort()
	if ordered != required or required.is_empty():
		return false # Drugi punkt kontroli kosztu, niezależnie od rezerwacji AI.
	var changed := _footprint(cell, state.id, state.rotation)
	for occupied in changed:
		if _cell_contains_worker(occupied) or _crystal_occupies(occupied) or _rack_occupies(occupied) or _tree_occupies(occupied):
			return false
	if worker != null:
		# Dostarczone na budowę składniki nie mogą wrócić jako drop podczas
		# invalidate_build_cells(). Wszystkie warunki świata już sprawdzono.
		var task: Dictionary = worker.current_task
		if worker.get("_world") != self or not worker.is_alive() \
				or worker.role != WorkerAI.Role.CIVILIAN or worker.state != WorkerAI.State.WORKING \
				or worker.is_moving or not worker._at_anchor or worker._work_time < 1.0 \
				or task.get("type", -1) != TaskManager.TaskType.BUILD or task.get("target_cell", NO_BUILD_HIT) != cell \
				or not worker._can_work_here() \
				or not _tasks.consume_resources(task.get("id", -1), worker.get_instance_id(), worker.carried_material):
			return false
		worker.carried_material = 0
	_erase_blueprint(cell)
	_register_block(cell, state.id, state.rotation, materials[0], materials)
	_rebuild_blueprints()
	_rebuild_static()
	_tasks.invalidate_build_cells(changed)
	_pathfinder.update_cells(voxels, changed)
	blueprints_changed.emit()
	# Kosmetyka dopiero po udanym zatwierdzeniu kosztu i aktualizacji grafu.
	for occupied in changed:
		spawn_voxel_feedback(occupied, state.id, Dust.Kind.BUILD)
	return true


func _register_block(anchor: Vector3i, block_id: int, rotation: int, material_id: int, paid: Array[int] = []) -> void:
	var materials: Array[int] = paid.duplicate()
	if materials.is_empty():
		if Blocks.build_materials(block_id).size() > 1:
			materials.assign(Blocks.build_materials(block_id))
		else:
			materials.append(material_id)
	block_states[anchor] = {"id": block_id, "rotation": posmod(rotation, 4), "material": material_id, "materials": materials}
	for occupied in _footprint(anchor, block_id, rotation):
		voxels[Integrity.index_of(occupied)] = block_id
		_block_owners[occupied] = anchor


func _erase_blueprint(anchor: Vector3i) -> void:
	if not blueprint_states.has(anchor):
		return
	var state: Dictionary = blueprint_states[anchor]
	for occupied in _footprint(anchor, state.id, state.rotation):
		blueprints_voxels[Integrity.index_of(occupied)] = 0
		_blueprint_owners.erase(occupied)
	blueprint_states.erase(anchor)


func _remove_block(cell: Vector3i, changed: Array[Vector3i], mined: Array[Dictionary]) -> void:
	if get_voxel_material(cell) == 0:
		return
	var anchor: Vector3i = _block_owners.get(cell, cell)
	var state := get_block_state(cell)
	var salvage := _salvage_materials(state)
	for slot in range(salvage.size()):
		mined.append({"cell": anchor, "material": salvage[slot],
			"offset": Vector3((slot - (salvage.size() - 1) * 0.5) * 0.44, 0, 0)})
	for occupied in _footprint(anchor, state.id, state.rotation):
		spawn_voxel_feedback(occupied, state.id)
		voxels[Integrity.index_of(occupied)] = 0
		_block_owners.erase(occupied)
		changed.append(occupied)
	block_states.erase(anchor)


func spawn_voxel_feedback(cell: Vector3i, block_id: int, kind: Dust.Kind = Dust.Kind.BREAK) -> Node3D:
	var color := Blocks.terrain_color(block_id)
	if color.a == 0.0:
		color = Blocks.terrain_color(Blocks.resource_material(block_id))
	if kind == Dust.Kind.BUILD:
		color = Color("ffe3a1")
	var bounds := AABB(Vector3(cell), Vector3.ONE)
	if kind == Dust.Kind.BUILD:
		var first := true
		for box: AABB in get_cell_collision_boxes(cell):
			var clipped := box.intersection(AABB(Vector3(cell), Vector3.ONE))
			if not clipped.has_volume():
				continue
			bounds = clipped if first else bounds.merge(clipped)
			first = false
	return _spawn_feedback(to_global(bounds.get_center()), color, kind, bounds.size)


func spawn_hit_feedback(point: Vector3) -> Node3D:
	return _spawn_feedback(point, Color("ff574c"), Dust.Kind.HIT, Vector3.ONE * 0.3)


func _spawn_feedback(point: Vector3, color: Color, kind: Dust.Kind, size := Vector3.ONE) -> Node3D:
	# Brak kolejki zaległych VFX: przy dużym zawaleniu pomijamy nadmiar
	# kosmetycznych emisji, nigdy zmianę świata ani drop materiałów.
	if not visual_feedback_enabled or _feedback_budget <= 0 or not is_instance_valid(_effects_root) \
			or _effects_root.get_child_count() >= max_feedback_effects:
		return null
	_feedback_budget -= 1
	var effect := DustScene.instantiate()
	effect.configure(color, kind, size)
	effect.position = to_local(point) # Poprawne miejsce jeszcze PRZED rozpoczęciem emisji.
	_effects_root.add_child(effect)
	return effect


func get_stockpile_cells() -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	for anchor: Vector3i in block_states:
		if block_states[anchor].id == Blocks.STOCKPILE and get_voxel_material(anchor) == Blocks.STOCKPILE:
			cells.append(anchor)
	return cells


func _mined_material(block_id: int) -> int:
	return 0 if block_id == 1 else Blocks.resource_material(block_id)


func _salvage_materials(state: Dictionary) -> Array[int]:
	var result: Array[int] = []
	if state.has("materials"):
		result.assign(state.materials)
	elif state.has("material"):
		if int(state.material) > 0:
			result.append(int(state.material))
	elif Blocks.is_buildable(state.id):
		result = Blocks.build_materials(state.id)
	elif _mined_material(state.id) > 0:
		result.append(_mined_material(state.id))
	return result


func pick_mine_cell(screen_position: Vector2) -> Vector3i:
	var cell := _pick_voxel(screen_position)
	return cell if Integrity.contains(cell) else NO_BUILD_HIT


func pick_build_cell(screen_position: Vector2) -> Vector3i:
	var cell := _pick_blueprint_cell(screen_position)
	return cell if Integrity.contains(cell) else NO_BUILD_HIT


func request_mine(cell: Vector3i) -> bool:
	return can_issue_orders() and _tasks.add_mine_task(cell) >= 0


func is_crafting_station(cell: Vector3i) -> bool:
	# Projekt nie jest stacją. Rekord i fizyczna siatka muszą wskazywać gotowy pień.
	var id := get_voxel_material(cell)
	return id in [Blocks.CHOPPING_BLOCK, Blocks.FORGE] \
		and block_states.get(cell, {}).get("id", 0) == id


func request_craft(cell: Vector3i) -> bool:
	return can_issue_orders() and _tasks.add_craft_task(cell) >= 0


func complete_craft(cell: Vector3i, worker: Node3D, task_id: int) -> bool:
	# Jedna transakcja bez await: sprawdzenie, zużycie kłody, zamknięcie zlecenia,
	# a dopiero potem utworzenie dwóch wyników. Ponowne wywołanie nic nie tworzy.
	if not can_issue_orders() or not is_crafting_station(cell) \
			or not is_instance_valid(worker) or worker.get("_world") != self:
		return false
	var task: Dictionary = worker.current_task
	var station_id := get_voxel_material(cell)
	var expected_type := TaskManager.TaskType.CRAFT_SWORD if station_id == Blocks.FORGE else TaskManager.TaskType.CRAFT_PLANKS
	if not worker.is_alive() or worker.role != WorkerAI.Role.CIVILIAN \
			or worker.state != WorkerAI.State.WORKING or worker.is_moving or not worker._at_anchor \
			or worker._work_time < Blocks.craft_seconds(station_id) \
			or task.get("id", -1) != task_id or task.get("type", -1) != expected_type \
			or task.get("target_cell", NO_BUILD_HIT) != cell \
			or not _tasks.resources_ready(task_id, worker.get_instance_id(), worker.carried_material) or not worker._can_work_here():
		return false
	var count := Blocks.craft_output_count(station_id)
	var positions := _craft_output_positions(cell, count)
	if positions.size() != count:
		return false # Brak miejsca nie zużywa żadnego składnika.
	if not _tasks.consume_resources(task_id, worker.get_instance_id(), worker.carried_material):
		return false
	worker.carried_material = 0
	_tasks.complete_task(task_id, worker.get_instance_id())
	for point: Vector3 in positions:
		spawn_debris(Blocks.craft_output_material(station_id), point)
	return true


func _craft_output_positions(cell: Vector3i, count: int = 2) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var bounds: Array[AABB] = []
	# Dwie deski mieszczą się obok siebie na sąsiednim kafelku. Nie pojawiają
	# się w pniu, murze, postaci ani we wcześniej odłożonym fizycznym surowcu.
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		for dy in [-1, 0]:
			var support: Vector3i = cell + direction + Vector3i.UP * dy
			if not _pathfinder.is_walkable(support) or get_voxel_material(support) == Blocks.STOCKPILE:
				continue
			for side in [-0.23, 0.23]:
				var point := _pathfinder.surface_position(support) + Vector3(side, 0.25, 0)
				var box := AABB(point - Vector3(0.2, 0.07, 0.2), Vector3(0.4, 0.14, 0.4))
				if _warehouse._overlaps_voxels(point, pending_voxels) \
						or _cell_contains_worker(Vector3i(point.floor())):
					continue
				var blocked := false
				for previous: AABB in bounds:
					blocked = blocked or box.intersects(previous)
				for body: DebrisBlock in _debris_root.get_children():
					if body.picked_up or body.is_queued_for_deletion():
						continue
					var half := _warehouse._body_half_extents(body)
					var occupied := AABB(to_local(body.global_position) - half, half * 2.0)
					blocked = blocked or box.intersects(occupied.grow(0.02))
				if blocked:
					continue
				positions.append(to_global(point))
				bounds.append(box)
				if positions.size() == count:
					return positions
	return []


func can_issue_orders() -> bool:
	if is_inside_tree() and get_tree().paused:
		return false
	return preset not in [4, 5, 7] or _crystal.is_alive()


func request_blueprint(cell: Vector3i, block_id: int, rotation: int = 0) -> bool:
	return place_blueprint(cell, block_id, rotation)


func request_quarry(anchor: Vector3i, size: Vector3i) -> int:
	# Origin is the top, minimum-XZ voxel; depth INCLUDES its layer.
	if not can_issue_orders() or not Integrity.contains(anchor) or size.x < 1 or size.y < 1 or size.z < 1:
		return 0
	var clipped := Vector3i(mini(size.x, SIZE - anchor.x), mini(size.y, anchor.y + 1), mini(size.z, SIZE - anchor.z))
	var cells: Array[Vector3i] = []
	for y in range(anchor.y, anchor.y - clipped.y, -1):
		for z in range(anchor.z, anchor.z + clipped.z):
			for x in range(anchor.x, anchor.x + clipped.x):
				var cell := Vector3i(x, y, z)
				if get_voxel_material(cell) > 0:
					cells.append(cell)
	return _tasks.add_mine_tasks(cells)


func _cell_contains_worker(cell: Vector3i) -> bool:
	# Także kapsułka innego pracownika W POŁOWIE kroku może zajmować projekt.
	# Grupa jest rejestrowana przez configure; filtr nie obejmuje innych światów.
	var block := AABB(Vector3(cell), Vector3.ONE)
	var actors := get_tree().get_nodes_in_group("voxel_workers") + get_tree().get_nodes_in_group("voxel_enemies")
	for node in actors:
		if node.get("_world") != self or not node.visible:
			continue
		var feet := to_local(node.global_position)
		var capsule_bounds := AABB(feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
		if block.intersects(capsule_bounds):
			return true
	return false


func _crystal_occupies(cell: Vector3i) -> bool:
	return is_instance_valid(_crystal) and _crystal.is_alive() \
		and (cell == _crystal.cell + Vector3i.UP or cell == _crystal.cell + Vector3i.UP * 2)


func _prune_blueprints() -> void:
	# Remove entire multi-cell plans atomically, then repeat for upper plans.
	var removed: Array[Vector3i] = []
	var repeat := true
	while repeat:
		repeat = false
		for anchor: Vector3i in blueprint_states.keys():
			var state: Dictionary = blueprint_states[anchor]
			for occupied in _footprint(anchor, state.id, state.rotation):
				if (preset == 7 and occupied.y == 0) or (occupied.y > 0 and get_voxel_material(occupied + Vector3i.DOWN) == 0 \
						and not has_blueprint(occupied + Vector3i.DOWN)):
					removed.append(anchor)
					_erase_blueprint(anchor)
					repeat = true
					break
	if not removed.is_empty():
		_tasks.invalidate_build_cells(removed)
		_rebuild_blueprints()
		blueprints_changed.emit()


func _configure_blueprint_mesh() -> void:
	var material := StandardMaterial3D.new()
	_ghost_material = material
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.15, 0.65, 1.0, 0.38)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.98
	box.material = material
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = box
	instances.custom_aabb = AABB(Vector3.ZERO, Vector3.ONE * SIZE)
	_blueprint_mesh.multimesh = instances
	_blueprint_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _rebuild_blueprints() -> void:
	# Retain the cube MultiMesh; group other plans by type with rotated instances.
	var cubes: Array[Vector3i] = []
	var groups: Dictionary = {}
	for anchor: Vector3i in blueprint_states:
		var state: Dictionary = blueprint_states[anchor]
		if state.id == Blocks.SMALL:
			cubes.append(anchor)
		else:
			if not groups.has(state.id):
				groups[state.id] = []
			groups[state.id].append(Blocks.placement_transform(state.id, state.rotation, anchor))
	_blueprint_mesh.multimesh.instance_count = cubes.size()
	for i in range(cubes.size()):
		_blueprint_mesh.multimesh.set_instance_transform(i,
			Transform3D(Basis.IDENTITY, Vector3(cubes[i]) + Vector3.ONE * 0.5))
	for child in _blueprint_mesh.get_children():
		child.free()
	for block_id: int in groups:
		var group := MultiMeshInstance3D.new()
		group.name = "Type%d" % block_id
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.material_override = _ghost_material
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = _special_mesh(block_id)
		instances.instance_count = groups[block_id].size()
		for i in range(instances.instance_count):
			instances.set_instance_transform(i, groups[block_id][i])
		group.multimesh = instances
		_blueprint_mesh.add_child(group)


func _pick_blueprint_cell(screen_position: Vector2) -> Vector3i:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3i(-1, -1, -1)
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	# Podłoże spoza chunku też pozwala zaplanować fundament y=0.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * camera.far, 1)
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	var length := origin.distance_to(ground.position) if not ground.is_empty() else camera.far
	var cell := _trace_build_cell(to_local(origin), global_basis.inverse() * direction, length)
	if cell != NO_BUILD_HIT:
		return cell
	if not ground.is_empty():
		return Vector3i(to_local(ground.position + ground.normal * 0.001).floor())
	return Vector3i(-1, -1, -1)


func _trace_build_cell(origin: Vector3, direction: Vector3, max_distance: float) -> Vector3i:
	# Dokładny grid-DDA: trafia także w duchy bez nadawania im fizycznych kolizji.
	# Dzięki temu PPM na górze projektu dodaje następne piętro.
	var cell := Vector3i(origin.floor())
	var step := Vector3i.ZERO
	var next := Vector3(INF, INF, INF)
	var stride := Vector3(INF, INF, INF)
	for axis in range(3):
		if absf(direction[axis]) < 0.000001:
			continue
		step[axis] = 1 if direction[axis] > 0.0 else -1
		stride[axis] = absf(1.0 / direction[axis])
		var boundary := float(cell[axis] + (1 if step[axis] > 0 else 0))
		next[axis] = (boundary - origin[axis]) / direction[axis]
	var normal := Vector3i.ZERO
	var distance := 0.0
	# Bound grid crossings by ray length, including diagonals from high cameras.
	var max_steps := ceili(max_distance * (absf(direction.x) + absf(direction.y) + absf(direction.z))) + 3
	for iteration in range(max_steps):
		if distance > max_distance:
			break
		if Integrity.contains(cell) and (get_voxel_material(cell) > 0 or has_blueprint(cell)):
			# Trafienie z kandydatem poza chunkiem nadal zasłania dalsze podłoże.
			var block_id := get_voxel_material(cell)
			var state := get_block_state(cell)
			if block_id == 0:
				block_id = _sample(blueprints_voxels, cell)
				state = get_blueprint_state(cell)
			if block_id in [Blocks.STAIRS, Blocks.STOCKPILE]:
				var face := _trace_shaped_face(cell, block_id, int(state.get("rotation", 0)), origin, direction, max_distance)
				if face != NO_BUILD_HIT:
					return cell + face if face != Vector3i.ZERO else Vector3i(-1, -1, -1)
			else:
				return cell + normal if normal != Vector3i.ZERO else Vector3i(-1, -1, -1)
		var axis := 0 if next.x <= next.y and next.x <= next.z else (1 if next.y <= next.z else 2)
		distance = next[axis]
		cell[axis] += step[axis]
		next[axis] += stride[axis]
		normal = Vector3i.ZERO
		normal[axis] = -step[axis]
	return NO_BUILD_HIT


func _trace_shaped_face(cell: Vector3i, block_id: int, rotation: int, origin: Vector3, direction: Vector3, max_distance: float) -> Vector3i:
	# A grid cell does not fill the missing half above the lower stair tread.
	var transform := Blocks.placement_transform(block_id, rotation, cell)
	var local_origin := transform.affine_inverse() * origin
	var local_direction := transform.basis.inverse() * direction
	var nearest := INF
	var face := NO_BUILD_HIT
	for box in Blocks.geometry_boxes(block_id):
		var enter := 0.0
		var leave := max_distance
		var normal := Vector3.ZERO
		var intersects := true
		for axis in range(3):
			if absf(local_direction[axis]) < 0.000001:
				if local_origin[axis] < box.position[axis] or local_origin[axis] > box.end[axis]:
					intersects = false
					break
				continue
			var first := (box.position[axis] - local_origin[axis]) / local_direction[axis]
			var last := (box.end[axis] - local_origin[axis]) / local_direction[axis]
			var sign_normal := -1.0
			if first > last:
				var swap := first
				first = last
				last = swap
				sign_normal = 1.0
			if first > enter:
				enter = first
				normal = Vector3.ZERO
				normal[axis] = sign_normal
			leave = minf(leave, last)
			if enter > leave:
				intersects = false
				break
		if intersects and enter < nearest:
			nearest = enter
			face = Vector3i((transform.basis * normal).round())
	return face


func _rebuild_static() -> void:
	_sync_functional_blocks()
	var mesh := _build_mesh(voxels)
	_mesh.mesh = mesh
	# Concave/trimesh TYLKO na StaticBody3D, nigdy na ruchomym gruzie.
	# Pień ma dekoracyjny model, lecz rezerwuje fizycznie całą komórkę 1³.
	# Pozostałe kształty (np. płytka i schody) zachowują własną geometrię.
	var collision_mesh := _build_mesh(voxels, true) if (voxels.has(Blocks.CHOPPING_BLOCK) or voxels.has(Blocks.FORGE)) else mesh
	_shape.shape = collision_mesh.create_trimesh_shape() if collision_mesh != null else null


func _sample(data: PackedByteArray, p: Vector3i) -> int:
	return data[Integrity.index_of(p)] if Integrity.contains(p) else 0


func _build_mesh(data: PackedByteArray, for_collision: bool = false) -> ArrayMesh:
	# Greedy meshing: skan trzech osi, maska ścian między warstwami.
	# W masce znak = kierunek normalnej, wartość bezwzględna = materiał.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var ore_indices := PackedInt32Array()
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
					var a := _cube_sample(data, p, for_collision)
					var b := _cube_sample(data, p + step, for_collision)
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
						var color := Blocks.terrain_color(Blocks.resource_material(absi(face)))
						# Zielona górna powierzchnia ziemi, gliniane boki.
						if absi(face) == 1 and normal == Vector3.UP:
							color = Blocks.GREEN_LIGHT
						colors.append(color)
					# Godot: clockwise winding patrząc z zewnątrz bryły.
					var order := [0, 2, 1, 0, 3, 2] if face > 0 else [0, 1, 2, 0, 2, 3]
					for k: int in order:
						if absi(face) == 3:
							ore_indices.append(base + k)
						else:
							indices.append(base + k)
					for y in range(height):
						for x in range(width):
							mask[i + x + (j + y) * SIZE] = 0
					i += width
	# Stair treads and functional details share the static render/collision mesh.
	for y in range(SIZE):
		for z in range(SIZE):
			for x in range(SIZE):
				var cell := Vector3i(x, y, z)
				var block_id := _sample(data, cell)
				if block_id not in [Blocks.STOCKPILE, Blocks.STAIRS, Blocks.WEAPON_RACK, Blocks.CHOPPING_BLOCK, Blocks.FORGE]:
					continue
				if for_collision and block_id in [Blocks.CHOPPING_BLOCK, Blocks.FORGE]:
					continue # Pełną kolizję pnia wygenerował powyższy greedy mesher.
				var rotation: int = _pending_rotations.get(cell, 0) if data == pending_voxels else get_block_state(cell).rotation
				var transform := Blocks.placement_transform(block_id, rotation, cell)
				var source := _special_mesh(block_id).surface_get_arrays(0)
				var base := vertices.size()
				var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
				var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
				var source_colors: PackedColorArray = source[Mesh.ARRAY_COLOR]
				for i in range(points.size()):
					vertices.append(transform * points[i])
					normals.append(transform.basis * source_normals[i])
					colors.append(source_colors[i])
				var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				if source_indices.is_empty():
					for i in range(points.size()):
						indices.append(base + i)
				else:
					for i in source_indices:
						indices.append(base + i)
	if vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Blocks.terrain_material(2))
	if not ore_indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = ore_indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Blocks.terrain_material(3))
	return mesh


func _cube_sample(data: PackedByteArray, cell: Vector3i, for_collision: bool = false) -> int:
	var block_id := _sample(data, cell)
	if for_collision and block_id in [Blocks.CHOPPING_BLOCK, Blocks.FORGE]:
		return block_id
	return 0 if block_id in [Blocks.STOCKPILE, Blocks.STAIRS, Blocks.WEAPON_RACK, Blocks.CHOPPING_BLOCK, Blocks.FORGE] else block_id


func _special_mesh(block_id: int) -> ArrayMesh:
	if not _special_meshes.has(block_id):
		_special_meshes[block_id] = Blocks.create_mesh(block_id)
	return _special_meshes[block_id]


func _rack_occupies(cell: Vector3i) -> bool:
	# Built racks already occupy the voxel grid; only legacy props extend above it.
	return _rack.occupies(cell)


func _sync_functional_blocks() -> void:
	_warehouse.set_stockpile_cells(get_stockpile_cells())
	var needed: Dictionary = {}
	for anchor: Vector3i in block_states:
		if block_states[anchor].id == Blocks.WEAPON_RACK and get_voxel_material(anchor) == Blocks.WEAPON_RACK:
			needed[anchor] = block_states[anchor].rotation
	for i in range(_additional_racks.size() - 1, -1, -1):
		var rack := _additional_racks[i]
		if not needed.has(rack.cell):
			rack.set_active(false)
			rack.queue_free()
			_additional_racks.remove_at(i)
		else:
			needed.erase(rack.cell)
	for anchor: Vector3i in needed:
		var rack := WeaponRack.new()
		rack.name = "BuiltWeaponRack_%d_%d_%d" % [anchor.x, anchor.y, anchor.z]
		rack.cell = anchor
		rack.built_block = true
		add_child(rack)
		rack.configure(self)
		rack.set_active(true)
		_additional_racks.append(rack)
