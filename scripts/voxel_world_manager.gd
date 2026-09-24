class_name VoxelWorldManager
extends Node3D
## Jeden chunk 16³. Voxel = bajt danych, nie osobny Node3D.

signal blueprints_changed

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Debris = preload("res://scripts/debris_block.gd")
const SIZE := Integrity.SIZE
const VOLUME := Integrity.VOLUME
const NO_BUILD_HIT := Vector3i(-999, -999, -999)
const COLORS := [Color.TRANSPARENT, Color("806449"), Color("8cabb5"),
	Color("b66f47"), Color("efbd54")]

@export_enum("Tower", "Solid chunk", "Stairs + Worker", "Mine + Haul + Build", "Siege + Crystal", "Knight + Combat") var preset := 0
@export var generate_on_ready := true
@export var enable_controls := true
@export_range(1, 64) var debris_per_wave := 24
@export_range(0.05, 1.0) var wave_interval := 0.05

var voxels := PackedByteArray()
var pending_voxels := PackedByteArray()
var blueprints_voxels := PackedByteArray() # Nigdy nie są kolizją ani podporą A*.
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
var _camera_start := Transform3D.IDENTITY
var _block_meshes: Array[BoxMesh] = []
var _block_shape := BoxShape3D.new()
var _resource_meshes: Array[BoxMesh] = []
var _resource_shape := BoxShape3D.new()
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


func _ready() -> void:
	# Jednostka = metr. Skalowanie fizycznego świata nie jest obsługiwane.
	assert(global_basis.is_equal_approx(global_basis.orthonormalized()))
	var camera := get_node_or_null("../Camera3D") as Camera3D
	if camera != null:
		_camera_start = camera.global_transform
	voxels.resize(VOLUME)
	pending_voxels.resize(VOLUME)
	blueprints_voxels.resize(VOLUME)
	_configure_blueprint_mesh()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	_mesh.material_override = material
	_waiting_mesh.material_override = material
	_block_shape.size = Vector3.ONE
	_resource_shape.size = Vector3.ONE * 0.4
	for color: Color in COLORS:
		var block := BoxMesh.new()
		block.size = Vector3.ONE
		var block_material := StandardMaterial3D.new()
		block_material.albedo_color = color
		block_material.roughness = 0.9
		block.material = block_material
		_block_meshes.append(block)
		var resource := BoxMesh.new()
		resource.size = Vector3.ONE * 0.4
		resource.material = block_material
		_resource_meshes.append(resource)
	_warehouse.configure(self, _debris_root, WAREHOUSE)
	_tasks.configure(self)
	_tasks.tasks_changed.connect(_show_task_counts)
	_warehouse.stock_changed.connect(_show_task_counts)
	_worker.configure(_pathfinder, self)
	_worker.configure_tasks(_tasks, WAREHOUSE)
	_worker.status_changed.connect(_show_worker_status)
	_crystal.configure(self)
	_rack.configure(self)
	_spawner.configure(self, _pathfinder, _crystal, _enemies)
	_worker.configure_threats(_crystal)
	_crystal.health_changed.connect(_show_threat_status)
	_crystal.destroyed.connect(_on_crystal_destroyed)
	if generate_on_ready:
		_generate_demo()


func _generate_demo() -> void:
	_worker.clear_assignment()
	_tasks.clear_tasks()
	_spawner.reset_spawner(false)
	_crystal.reset_crystal(false)
	_rack.set_active(false)
	_worker.autonomy_enabled = preset >= 3
	voxels.fill(0)
	pending_voxels.fill(0)
	blueprints_voxels.fill(0)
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
	_worker.reset_to(spawn_cell)
	$WarehouseMarker.visible = preset >= 3
	_crystal.reset_crystal(preset >= 4)
	_spawner.reset_spawner(preset >= 4)
	_rack.set_active(preset == 5)
	if preset == 5:
		_show_worker_status("PPM na stojak z bronią lub E: przezbrój cywila. Pierwszy wróg za 15 s.")
	elif preset == 4:
		_show_worker_status("Oblężenie: przeciwnik za 15 s. P — pauza spawnera, K — usuń wrogów.")
	elif preset == 3:
		_show_worker_status("IDLE: LPM — kopanie. PPM — projekt. Budowa czeka na surowiec w magazynie.")
	elif preset != 2:
		_show_worker_status("3: schody i pracownik | PPM: wyznacz cel")
	_show_task_counts()
	_show_threat_status()
	var camera := get_node_or_null("../Camera3D") as Camera3D
	if camera != null:
		camera.global_transform = _camera_start
		if preset >= 4:
			# Wyższy kąt pokazuje cel i pracownika wewnątrz zamkniętego muru.
			camera.global_position = to_global(Vector3(28, 50, 32))
			camera.look_at(to_global(Vector3(8, 1, 8)), Vector3.UP)


func request_remove_voxel(cell: Vector3i) -> void:
	# Publiczne API: nie zmieniamy PhysicsServer w callbacku kolizji.
	if Integrity.contains(cell):
		_removals.append(cell)


func _unhandled_input(event: InputEvent) -> void:
	if not enable_controls:
		return
	if event is InputEventMouseButton and event.pressed:
		if preset >= 4 and not _crystal.is_alive():
			return # Po porażce dostępny jest reset i przełączenie demonstratora.
		if event.button_index == MOUSE_BUTTON_LEFT:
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
			KEY_R: _reset_requested = true
			KEY_P: _toggle_spawner_requested = true
			KEY_K: _clear_enemies_requested = true
			KEY_E: _rearm_requested = true
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				preset = event.keycode - KEY_1
				_reset_requested = true


func _physics_process(delta: float) -> void:
	# Cała transakcja odbywa się na głównym wątku, przed krokiem solvera.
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
		_tasks.add_mine_task(_pick_voxel(screen_position))
	_mine_clicks.clear()
	var changed_cells: Array[Vector3i] = []
	var mined: Array[Dictionary] = []
	for cell in _removals:
		var i := Integrity.index_of(cell)
		if voxels[i] != 0:
			mined.append({"cell": cell, "material": int(voxels[i])})
			voxels[i] = 0
			changed_cells.append(cell)
	_removals.clear()
	if not changed_cells.is_empty():
		_begin_collapse(changed_cells)
		_tasks.invalidate_mine_cells(changed_cells)
		_prune_blueprints() # Dopiero po odłączeniu rzeczywistych podpór przez BFS.
		# W jednej transakcji: wykopane ORAZ wszystkie odłączone przez BFS.
		# Sygnał grafu zatrzyma pracownika przed jego następnym krokiem.
		_pathfinder.update_cells(voxels, changed_cells)
		_crystal.notify_world_changed()
		# Dopiero PO usunięciu starego kolidera: jeden surowiec na wykopany blok.
		for item in mined:
			spawn_debris(item.material, to_global(Vector3(item.cell) + Vector3.ONE * 0.5))
	for screen_position in _build_clicks:
		if _pick_weapon_rack(screen_position):
			_request_rearm()
			continue # PPM na stojak jest rozkazem klasy, nie blueprintem.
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
		# Zawalenie zachowuje pełnowymiarowe bryły; każda też może być zabrana.
		spawn_debris(pending_voxels[i], to_global(Vector3(cell) + Vector3.ONE * 0.5), false, true)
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


func get_voxel_material(cell: Vector3i) -> int:
	return _sample(voxels, cell) if voxels.size() == VOLUME else 0


func _solid(cell: Vector3i) -> bool:
	return get_voxel_material(cell) > 0


func get_home_crystal() -> HomeCrystal:
	return _crystal


func get_enemy_spawner() -> EnemySpawner:
	return _spawner


func get_weapon_rack() -> WeaponRack:
	return _rack


func _request_rearm() -> void:
	if not _rack.request_equip(_worker):
		_show_worker_status("Przezbrojenie wymaga żywego cywila i dostępnej zbrojowni w trybie 6.")


func _pick_weapon_rack(screen_position: Vector2) -> bool:
	if not _rack.is_available():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var origin := camera.project_ray_origin(screen_position)
	var end := origin + camera.project_ray_normal(screen_position) * 200.0
	var query := PhysicsRayQueryParameters3D.create(origin, end, 2 | 8)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Statyczny mur zasłania interakcję. Area służy wyłącznie do trafienia myszą.
	return not hit.is_empty() and hit.collider.get_parent() == _rack


func _show_threat_status(_health: int = 0, _maximum: int = 0) -> void:
	var label := get_node_or_null("../HUD/Panel/Text/ThreatStatus") as Label
	if label == null:
		return
	label.visible = preset >= 4
	var combat_label := get_node_or_null("../HUD/Panel/Text/CombatStatus") as Label
	if combat_label != null:
		combat_label.visible = preset == 5
		combat_label.text = "%s: %d/%d HP" % ["Rycerz" if _worker.role == WorkerAI.Role.KNIGHT else "Cywil", _worker.health, _worker.max_health]
		for enemy in _enemies.get_children():
			if enemy.is_alive():
				combat_label.text += " | Wróg: %d/%d" % [enemy.health, enemy.max_health]
				break
	if not _crystal.is_alive():
		label.text = "Kryształ zniszczony — baza upadła. R: nowa próba."
	else:
		label.text = "Kryształ: %d/%d | Wrogowie: %d\n%s" % [_crystal.health,
			_crystal.max_health, _spawner.alive_count(),
			"Następny wróg: %d s" % ceili(_spawner.seconds_remaining) if _spawner.spawning_enabled else "Spawner wstrzymany (P)"]


func _on_crystal_destroyed() -> void:
	_spawner.spawning_enabled = false
	if _worker.is_alive():
		_worker.abort_task("Kryształ zniszczony — koniec próby. R: reset.")
		_worker.clear_assignment()
	_worker.autonomy_enabled = false
	_show_threat_status()


func material_for(material_id: int) -> Material:
	return _block_meshes[material_id].material


func spawn_debris(
	material_id: int, world_position: Vector3, stored: bool = false,
	full_size: bool = false
) -> DebrisBlock:
	assert(material_id > 0 and material_id < _block_meshes.size())
	var body := Debris.new()
	body.configure(_block_meshes[material_id] if full_size else _resource_meshes[material_id],
		_block_shape if full_size else _resource_shape)
	body.configure_resource(_tasks, self, material_id, stored)
	body.top_level = true
	body.transform = Transform3D(global_basis, world_position)
	_debris_root.add_child(body)
	return body


func deposit_resource(material_id: int) -> DebrisBlock:
	# Wolny slot wyznaczamy z istniejących ciał; wyjęcie surowca zwalnia miejsce.
	var drop_position := _warehouse.next_drop_position()
	if not drop_position.is_finite():
		return null # Worker zachowuje materiał, po czym upuszcza go z fizyką.
	var body := spawn_debris(material_id, drop_position, true)
	_show_task_counts()
	return body


func get_warehouse() -> WarehouseInventory:
	return _warehouse


func has_blueprint(cell: Vector3i) -> bool:
	return blueprints_voxels.size() == VOLUME and _sample(blueprints_voxels, cell) != 0


func place_blueprint(cell: Vector3i) -> bool:
	if not Integrity.contains(cell) or get_voxel_material(cell) != 0 \
			or has_blueprint(cell) or _sample(pending_voxels, cell) != 0 or _crystal_occupies(cell) or _rack.occupies(cell):
		return false
	# Ścisłe bottom-up: kontakt boczny nie wystarcza dla PROJEKTU.
	if cell.y > 0 and get_voxel_material(cell + Vector3i.DOWN) == 0 \
			and not has_blueprint(cell + Vector3i.DOWN):
		return false
	blueprints_voxels[Integrity.index_of(cell)] = 1
	_rebuild_blueprints()
	_tasks.add_build_task(cell)
	blueprints_changed.emit()
	return true


func is_build_ready(cell: Vector3i) -> bool:
	# Można zaplanować piętro na duchu, lecz zbudować dopiero na solidnym bloku.
	return has_blueprint(cell) and get_voxel_material(cell) == 0 \
		and (cell.y == 0 or get_voxel_material(cell + Vector3i.DOWN) > 0)


func commit_build(cell: Vector3i, material_id: int = 2) -> bool:
	# Worker wywołuje w swoim kroku fizyki, mając już pobrany materiał.
	# Nie wydajemy tu drugiej sztuki magazynowej; porażka pozostawia jego ładunek.
	if not is_build_ready(cell) or material_id <= 0 or material_id >= COLORS.size() \
			or _cell_contains_worker(cell) or _crystal_occupies(cell) or _rack.occupies(cell):
		return false
	var i := Integrity.index_of(cell)
	blueprints_voxels[i] = 0
	voxels[i] = material_id
	_rebuild_blueprints()
	_rebuild_static()
	var changed: Array[Vector3i] = [cell]
	_tasks.invalidate_build_cells(changed)
	_pathfinder.update_cells(voxels, changed)
	blueprints_changed.emit()
	return true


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
	var removed := _integrity.find_unsupported_blueprints(voxels, blueprints_voxels)
	if removed.is_empty():
		return
	for cell in removed:
		blueprints_voxels[Integrity.index_of(cell)] = 0
	_tasks.invalidate_build_cells(removed)
	_rebuild_blueprints()
	blueprints_changed.emit()


func _configure_blueprint_mesh() -> void:
	var material := StandardMaterial3D.new()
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
	# Jeden MultiMesh, bez węzłów/koliderów na komórkę. Osobny od greedy mesha.
	var cells: Array[Vector3i] = []
	for y in range(SIZE):
		for z in range(SIZE):
			for x in range(SIZE):
				var cell := Vector3i(x, y, z)
				if has_blueprint(cell):
					cells.append(cell)
	_blueprint_mesh.multimesh.instance_count = cells.size()
	for i in range(cells.size()):
		_blueprint_mesh.multimesh.set_instance_transform(i,
			Transform3D(Basis.IDENTITY, Vector3(cells[i]) + Vector3.ONE * 0.5))


func _pick_blueprint_cell(screen_position: Vector2) -> Vector3i:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3i(-1, -1, -1)
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	# Podłoże spoza chunku też pozwala zaplanować fundament y=0.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 200.0, 1)
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	var length := origin.distance_to(ground.position) if not ground.is_empty() else 200.0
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
	for iteration in range(1024):
		if distance > max_distance:
			break
		if Integrity.contains(cell) and (get_voxel_material(cell) > 0 or has_blueprint(cell)):
			# Trafienie z kandydatem poza chunkiem nadal zasłania dalsze podłoże.
			return cell + normal if normal != Vector3i.ZERO else Vector3i(-1, -1, -1)
		var axis := 0 if next.x <= next.y and next.x <= next.z else (1 if next.y <= next.z else 2)
		distance = next[axis]
		cell[axis] += step[axis]
		next[axis] += stride[axis]
		normal = Vector3i.ZERO
		normal[axis] = -step[axis]
	return NO_BUILD_HIT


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
