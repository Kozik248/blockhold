class_name VoxelWorldManager
extends Node3D

const EntityRegistry = preload("res://scripts/entity_registry.gd")
const Commands = preload("res://scripts/game_command.gd")
const GroupDestinations = preload("res://scripts/group_destinations.gd")
const GroupMovementOrders = preload("res://scripts/group_movement_orders.gd")
var group_orders := GroupMovementOrders.new()
const WorkerTraffic = preload("res://scripts/worker_traffic.gd")
var worker_traffic := WorkerTraffic.new()
const SelectionGroups = preload("res://scripts/selection_groups.gd")
var selection_groups := SelectionGroups.new()
const SessionRng = preload("res://scripts/session_rng.gd")
const GameSession = preload("res://scripts/game_session.gd")
const TutorialProgress = preload("res://scripts/tutorial_progress.gd")
var tutorial_progress := TutorialProgress.new()
const WaveDirector = preload("res://scripts/wave_director.gd")
var wave_director: RefCounted
const ModeRules = preload("res://scripts/mode_rules.gd")
var game_session := GameSession.new()
var new_game_mode: int = ModeRules.Mode.SANDBOX
var _session_rng := SessionRng.new()
var _entity_registry := EntityRegistry.new()
var _command_epoch: int = 1
var _command_context := Crypto.new().generate_random_bytes(16).hex_encode()
var _next_command_id: int = 1
var _last_command_id: int = 0
var _marker_drag_states: Dictionary = {} # EntityId -> authoritative gesture snapshot.
## Świat 128×64×128. Voxel = bajt danych, nie osobny Node3D.

signal map_geometry_changed(cells: Array[Vector3i])
signal blueprints_changed
signal planning_history_changed
var planning_history = preload("res://scripts/blueprint_history.gd").new()
signal world_reset
signal session_finished
signal world_ready # All initial colliders have reached the physics server.
signal world_generation_started
signal world_generation_complete
signal world_generation_failed(message: String)

const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Debris = preload("res://scripts/debris_block.gd")
const Pool = preload("res://scripts/debris_pool.gd")
const Blocks = preload("res://scripts/block_catalog.gd")
const TreeScene := preload("res://scenes/tree.tscn")
const TaskMarkerScene := preload("res://scenes/task_marker.tscn")
const Dust = preload("res://scripts/voxel_dust.gd")
const SpatialAudio = preload("res://scripts/audio_manager.gd")
const DustScene := preload("res://scenes/voxel_dust.tscn")
const ChunkMesher = preload("res://scripts/voxel_chunk_mesher.gd")
const ChunkJob = preload("res://scripts/voxel_chunk_job.gd")
const IntegrityJob = preload("res://scripts/voxel_integrity_job.gd")
const GenerationJob = preload("res://scripts/voxel_generation_job.gd")
const SIZE_X := Integrity.SIZE_X
const SIZE_Y := Integrity.SIZE_Y
const SIZE_Z := Integrity.SIZE_Z
const DIMENSIONS := Integrity.DIMENSIONS
const DEMO_SIZE := 16 # Historyczne demonstratory zachowują swój układ.
const VOLUME := Integrity.VOLUME
const RENDER_CHUNK_SIZE := 16
const STARTING_CIVILIANS := 4
const ISLAND_TERRACE_HEIGHT := GenerationJob.ISLAND_TERRACE_HEIGHT
const NO_BUILD_HIT := Vector3i(-999, -999, -999)

@export_enum("Tower", "Solid chunk", "Stairs + Worker", "Mine + Haul + Build", "Siege + Crystal", "Knight + Combat", "Builder sandbox", "Floating island") var preset := 0
@export var island_seed: int = 0 # 0 = nowy losowy seed przy każdym resecie.
@export_range(0.0, 1.0) var tree_probability := 0.065
@export_range(0.0, 1.0, 0.01) var surface_ore_probability := 0.03
@export_group("Island terraces")
@export_range(2, 8, 1) var terrace_height: int = 4
@export_range(0.5, 4.0, 0.05) var terrace_noise_scale: float = 1.4
@export_range(0.3, 0.46, 0.01) var island_radius_fraction: float = 0.43
var last_generation_usec := 0
var last_island_seed: int = 0
var island_anchors: Array[Vector3i] = []
var base_cell := Vector3i(-1, -1, -1)
var _trees: Dictionary = {} # Podpora -> TreeEntity (nigdy nie trafia do voxels).
var _resetting_environment := false
var _world_loading := false
var _loading_release_frame := -1
var _loading_total_chunks := 0
var _loading_modes: Dictionary[int, Dictionary] = {}
var _loading_overlay: CanvasLayer
var _loading_caption: Label
var _loading_progress: ProgressBar
var _initial_generation_pending := false
var _generation_task_id := -1
var _generation_job: RefCounted
var _generation_result: Dictionary = {}
var _generation_chunk_keys: Array = []
var _generation_tree_cursor := 0
var _generation_chunk_cursor := 0
var _generation_active := false
var _generation_previous_process_mode := Node.PROCESS_MODE_INHERIT
var _generation_process_modes: Dictionary = {}
var last_generation_slice_usec := 0
@export var generate_on_ready := true
@export var audio_feedback_enabled := true
@export var enable_controls := true
## Opt-in demo tools; never persisted as part of a game save.
@export var developer_mode := false:
	set(value):
		if developer_mode == value:
			return
		developer_mode = value
		_clicks.clear()
		_mine_clicks.clear()
		_build_clicks.clear()
		_move_clicks.clear()
		_reset_requested = false
		_developer_preset_requested = -1
		_developer_base_removal_requested = false
		_toggle_spawner_requested = false
		_clear_enemies_requested = false
		if is_node_ready():
			var controller := get_node_or_null("../PlayerController")
			if controller != null:
				controller.suspend_player_input()
			_update_developer_badge()
@export_range(1, 64) var debris_per_wave := 24
@export_range(0.05, 1.0) var wave_interval := 0.05
@export_group("Visual feedback")
@export var visual_feedback_enabled := true
@export_range(1, 128) var max_feedback_effects := 64
@export_range(1, 64) var feedback_effects_per_tick := 24
var _effects_root: Node3D
var _render_chunks: Dictionary = {} # Vector3i -> {mesh, root, body_rid, shape_rid, faces}.
@export_group("Resource pool")
@export_range(16, 4096, 16) var debris_pool_capacity := 300
var _debris_pool: Node
var last_collision_upload_usec := 0
var collision_upload_count := 0
var collision_unchanged_count := 0
var last_updated_render_chunks: int = 0
@export_group("Chunk updates")
@export var threaded_chunk_updates := true
@export_range(1, 4) var max_chunk_jobs := 2
@export_range(1, 4) var chunk_uploads_per_frame := 1
const PENDING_PREVIEW_KEY := Vector3i(-1, -1, -1)
var _chunk_epoch := 0
var _chunk_revisions: Dictionary = {}
var _chunk_applied: Dictionary = {}
var _chunk_dirty: Dictionary = {}
var _chunk_jobs: Dictionary = {}
var _chunk_uploads: Dictionary = {}
var _last_chunk_upload_frame := -1
var _retired_chunk_jobs: Array[Dictionary] = []
var _special_arrays: Dictionary = {} # Wyłącznie niemutowalne tablice, bez Mesh.
var _catalog_revision := -1
var _functional_root: Node3D
var _functional_entities: Dictionary = {} # Anchor -> authored prefab instance.
var _deferred_mined: Array[Dictionary] = []
var _markers_root: Node3D
var _marker_mine_orders: Array[Dictionary] = []
var _deconstruction_root: Node3D
var _deconstruction_previews: Dictionary = {} # Anchor -> {visual, token}.
var _deconstruction_material: StandardMaterial3D
var _deconstruction_highlight_update_pending := false
var _deconstruction_orders: Array[Dictionary] = []
# Runtime generations are separate from serialized block definitions. A queued
# command must never demolish a new building placed at an old target's anchor.
var _block_generations: Dictionary[Vector3i, int] = {}
var _next_block_generation := 0
var last_chunk_enqueue_usec := 0
var last_chunk_upload_usec := 0
var last_chunk_worker_usec := 0
var chunk_discarded_results := 0
var chunk_jobs_started := 0
var max_observed_chunk_jobs := 0
var last_integrity_usec := 0
var last_integrity_worker_usec := 0
var last_integrity_apply_usec := 0
var integrity_discarded_results := 0
var _integrity_epoch := 0
var _integrity_revision := 0
var _integrity_requested := false
var _integrity_job: Dictionary = {}
var _integrity_upload: Dictionary = {}
var _retired_integrity_jobs: Array[Dictionary] = []
var last_navigation_update_usec := 0
var _task_counts_dirty := false
var _applying_integrity_result := false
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
var _pending_resource_ids: Dictionary = {}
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
var _developer_preset_requested := -1
var _developer_base_removal_requested := false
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
	if island_seed != 0:
		_session_rng = SessionRng.new(island_seed)
	_update_developer_badge()
	# Jednostka = metr. Skalowanie fizycznego świata nie jest obsługiwane.
	assert(global_basis.is_equal_approx(global_basis.orthonormalized()))
	_effects_root = Node3D.new()
	_effects_root.name = "Effects"
	add_child(_effects_root)
	_functional_root = Node3D.new()
	_functional_root.name = "FunctionalEntities"
	add_child(_functional_root)
	_markers_root = Node3D.new()
	_markers_root.name = "TaskMarkers"
	add_child(_markers_root)
	_deconstruction_root = Node3D.new()
	_deconstruction_root.name = "DeconstructionHighlights"
	add_child(_deconstruction_root)
	_deconstruction_material = StandardMaterial3D.new()
	_deconstruction_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_deconstruction_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_deconstruction_material.albedo_color = Color(1.0, 0.16, 0.12, 0.32)
	_deconstruction_material.no_depth_test = true
	_feedback_budget = feedback_effects_per_tick
	voxels.resize(VOLUME)
	pending_voxels.resize(VOLUME)
	blueprints_voxels.resize(VOLUME)
	_configure_blueprint_mesh()
	# Materiały na powierzchniach ArrayMesh: ruda może mieć własną metaliczność.
	_mesh.material_override = null
	_waiting_mesh.material_override = null
	_block_shape.size = Vector3.ONE
	for material_index in range(Blocks.BlockType.SWORD + 1):
		var material_id := material_index as Blocks.BlockType
		var block := BoxMesh.new()
		block.size = Vector3.ONE
		var block_material := Blocks.resource_visual_material(material_id)
		block.material = block_material
		_block_meshes.append(block)
	# Resources są czytane tylko teraz, na głównym wątku. Worker dostaje tablice.
	_snapshot_special_arrays()
	_debris_pool = Pool.new()
	_debris_pool.name = "DebrisPool"
	add_child(_debris_pool)
	# Jednorazowa alokacja podczas ładowania, przed startem autonomii i fizyki.
	_debris_pool.configure(self, _debris_root, _tasks, debris_pool_capacity, _block_meshes, _block_shape)
	_warehouse.configure(self, _debris_root, WAREHOUSE)
	_tasks.configure(self)
	group_orders.configure(self)
	worker_traffic.configure(self)
	selection_groups.configure(self)
	_tasks.tasks_changed.connect(_show_task_counts)
	_tasks.tasks_changed.connect(_queue_deconstruction_highlights)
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
	var saves := get_node_or_null("/root/SaveManager")
	if saves != null and saves.has_pending_load():
		if saves.apply_pending_load(self) == OK:
			return # Nie generuj losowej wyspy ani darmowego startu przed restore.
	if generate_on_ready:
		if preset == 7 and get_tree().current_scene == get_parent():
			_initial_generation_pending = true # GameFlowManager owns the loading UI.
		else:
			_generate_demo(true) # Isolated scenes retain chunk readiness gating.


func is_world_generating() -> bool:
	return _generation_active


func begin_world_generation() -> bool:
	if _generation_active or not is_inside_tree() or preset != 7:
		return false
	_initial_generation_pending = false
	_generation_active = true
	_generation_previous_process_mode = process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	world_generation_started.emit()
	_reset_world_for_generation()
	_free_render_chunks()
	_mesh.mesh = null
	_shape.shape = null
	_generation_process_modes.clear()
	for child in get_children():
		_generation_process_modes[child] = child.process_mode
		child.process_mode = Node.PROCESS_MODE_DISABLED
	_generation_job = GenerationJob.new()
	_generation_job.seed_value = _session_rng.choose_map_seed(island_seed)
	_generation_job.tree_probability = tree_probability
	_generation_job.surface_ore_probability = surface_ore_probability
	_generation_job.terrace_height = terrace_height
	_generation_job.terrace_noise_scale = terrace_noise_scale
	_generation_job.island_radius_fraction = island_radius_fraction
	_generation_job.special_arrays = _snapshot_special_arrays()
	_generation_task_id = WorkerThreadPool.add_task(_generation_job._generate_island_thread, true, "World Generation")
	return true


func _poll_world_generation() -> void:
	if _generation_task_id >= 0:
		if not WorkerThreadPool.is_task_completed(_generation_task_id):
			return
		WorkerThreadPool.wait_for_task_completion(_generation_task_id) # Completed task only.
		_generation_task_id = -1
		_generation_result = _generation_job.take_result()
		_generation_job = null
		if _generation_result.is_empty():
			_cancel_world_generation()
			world_generation_failed.emit("Nie udało się wygenerować świata.")
			return
		voxels = _generation_result.voxels
		last_island_seed = _generation_result.seed
		island_anchors = _generation_result.anchors
		base_cell = _generation_result.base
		_crystal.cell = base_cell
		_integrity.set_anchors(island_anchors)
		_generation_chunk_keys = _generation_result.chunks.keys()
		_resetting_environment = true
		_pathfinder.begin_generated_rebuild(voxels, _generation_result.solid_ids,
			_generation_result.walkable_ids, _generation_result.tree_occupancy)
	var started := Time.get_ticks_usec()
	# Nodes and physics uploads stay on the main thread, spread across frames.
	while _generation_tree_cursor < _generation_result.trees.size():
		spawn_tree(_generation_result.trees[_generation_tree_cursor])
		_generation_tree_cursor += 1
		if Time.get_ticks_usec() - started >= 2000:
			break
	if _generation_chunk_cursor < _generation_chunk_keys.size():
		var key: Vector3i = _generation_chunk_keys[_generation_chunk_cursor]
		_apply_chunk_geometry(key, _generation_result.chunks[key])
		_generation_result.chunks.erase(key)
		_chunk_revisions[key] = 1
		_chunk_applied[key] = 1
		_generation_chunk_cursor += 1
	_pathfinder.advance_generated_rebuild(2000)
	last_generation_slice_usec = Time.get_ticks_usec() - started
	if _generation_tree_cursor < _generation_result.trees.size() \
			or _generation_chunk_cursor < _generation_chunk_keys.size() or _pathfinder.is_update_pending():
		return
	_generation_result = {}
	_generation_chunk_keys.clear()
	_generation_tree_cursor = 0
	_generation_chunk_cursor = 0
	_resetting_environment = false
	process_mode = _generation_previous_process_mode
	_restore_generation_process_modes()
	_tasks.rebuild_workstations()
	_finish_demo_startup()
	_generation_active = false
	world_generation_complete.emit()


func _restore_generation_process_modes() -> void:
	for child: Node in _generation_process_modes:
		if is_instance_valid(child):
			child.process_mode = _generation_process_modes[child]
	_generation_process_modes.clear()


func _cancel_world_generation() -> void:
	var was_generating := _generation_active
	if _generation_task_id >= 0:
		_generation_job.cancel()
		# Cooperative cancellation checks bound shutdown to the current work slice.
		WorkerThreadPool.wait_for_task_completion(_generation_task_id)
	_generation_task_id = -1
	_generation_job = null
	_generation_result = {}
	_generation_chunk_keys.clear()
	_generation_tree_cursor = 0
	_generation_chunk_cursor = 0
	_generation_active = false
	_resetting_environment = false
	if was_generating:
		process_mode = _generation_previous_process_mode
	_restore_generation_process_modes()


func serialize() -> Dictionary:
	_warehouse.refresh_now()
	var blocks: Array[Dictionary] = []
	var plans: Array[Dictionary] = []
	var workers: Array[Dictionary] = []
	var enemies: Array[Dictionary] = []
	var trees: Array[Dictionary] = []
	var debris: Array[Dictionary] = []
	var racks: Array[Dictionary] = []
	var debris_indices: Dictionary = {}
	for anchor: Vector3i in block_states:
		_ensure_construction_id(block_states[anchor])
		var state: Dictionary = block_states[anchor].duplicate(true)
		state.anchor = anchor
		state.footprint_dimensions = Blocks.dimensions(state.id as Blocks.BlockType)
		blocks.append(state)
	for anchor: Vector3i in blueprint_states:
		var state: Dictionary = blueprint_states[anchor]
		plans.append({"anchor": anchor, "id": state.id, "rotation": state.rotation, "construction_id": _ensure_construction_id(state),
			"footprint_dimensions": Blocks.dimensions(state.id as Blocks.BlockType)})
	for worker: WorkerAI in get_workers():
		workers.append(_identity_record(worker, worker.serialize()))
	for enemy: EnemyAI in _enemies.get_children():
		if enemy.is_alive():
			enemies.append(_identity_record(enemy, enemy.serialize()))
	for tree: TreeEntity in _environment.get_children():
		if tree.is_available():
			trees.append(_identity_record(tree, tree.serialize()))
	for body: Node3D in _debris_root.get_children():
		if not body.picked_up and not body.is_queued_for_deletion():
			get_resource_id(body)
			debris_indices[body.get_instance_id()] = debris.size()
			debris.append(body.serialize())
	# Pełna pula nie kasuje dropów: zapisujemy także żądania czekające na slot.
	debris.append_array(_debris_pool.serialize_pending())
	for rack: WeaponRack in get_weapon_racks():
		if rack.built_block or rack.get("_active"):
			racks.append(_identity_record(rack, rack.serialize()))
	var logistics := _tasks.serialize()
	var markers: Array[Dictionary] = []
	for marker in get_task_markers():
		markers.append(_identity_record(marker, marker.serialize()))
	# Escrow nie jest aktywną kolejką: zmieniamy już dostarczone, lecz
	# jeszcze niezużyte składniki w dane fizycznych zwrotów po odczycie.
	for input: Dictionary in logistics.delivered_resources:
		debris.append({"resource_id": input.resource_id, "position": input.position, "transform": Transform3D(global_basis, input.position),
			"rotation": global_rotation, "material_id": input.material_id,
			"resource_type": _warehouse._resource_type(input.material_id), "stored": false,
			"full_size": false, "sleeping": false,
			"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO})
	# Wykopany materiał może czekać na wymianę starego kolidera. Stan logiczny
	# jest już usunięty: snapshot musi zachować również ten przyszły fizyczny drop.
	for item: Dictionary in _deferred_mined:
		var position := to_global(Vector3(item.cell) + Vector3.ONE * 0.5 + item.get("offset", Vector3.ZERO))
		debris.append({"resource_id": item.resource_id, "position": position, "transform": Transform3D(global_basis, position),
			"rotation": global_rotation, "material_id": item.material,
			"resource_type": _warehouse._resource_type(item.material), "stored": false,
			"full_size": false, "sleeping": false,
			"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO})
	var rig := get_node_or_null("../CameraBase") as RTSCameraController
	var camera := {"position": to_global(Vector3(base_cell)), "yaw": 40.0, "pitch": -40.0, "distance": 30.0}
	if rig != null:
		camera = {"position": rig.global_position, "yaw": rad_to_deg(rig.global_rotation.y),
			"pitch": rad_to_deg(rig.get_node("CameraElevation").rotation.x),
			"distance": rig.get_node("CameraElevation/Camera3D").position.z}
	# An accepted demolition is already a world mutation, like queued mining.
	# Reuse the existing save field; pending TaskManager jobs remain transient.
	var queued_removals := _removals.duplicate()
	for order: Dictionary in _deconstruction_orders:
		var target := get_deconstruction_state(order.anchor)
		if not target.is_empty() and int(target.token) == int(order.token) \
				and order.anchor not in queued_removals:
			queued_removals.append(order.anchor)
	var crystal_record := _identity_record(_crystal, _crystal.serialize())
	for index in range(_pending_head, _pending.size()):
		_ensure_pending_resource_ids(_pending[index])
	var snapshot := {
		"dimensions": DIMENSIONS, "transform": global_transform, "preset": preset,
		"unit_health_version": preload("res://scripts/unit_health_values.gd").VERSION,
		"construction_materials_version": Blocks.Economy.CONSTRUCTION_MATERIALS_VERSION,
		"entity_identity": {"version": 5, "next_id": _entity_registry.next_id},
		"pending_group_orders": group_orders.serialize(),
		"selection_groups": selection_groups.serialize(),
		"session_rng": _session_rng.serialize(),
		"island_seed": island_seed, "last_island_seed": last_island_seed, "base_cell": base_cell,
		"voxels": voxels.duplicate(), "pending_voxels": pending_voxels.duplicate(),
		"blueprints_voxels": blueprints_voxels.duplicate(), "block_states": blocks, "blueprint_states": plans,
		"integrity": {"anchors": _integrity.anchors.duplicate(), "use_ground": _integrity.use_ground},
		"pending_rotations": _pending_rotations.duplicate(true), "pending_salvage": _pending_salvage.duplicate(true),
		"pending_resource_ids": _pending_resource_ids.duplicate(true),
		"queued_removals": queued_removals, "collapse_remaining": _wave_time,
		"workers": workers, "enemies": enemies, "trees": trees, "debris": debris, "racks": racks,
		"warehouses": _warehouse.serialize(debris_indices), "active_workstations": logistics.active_workstations,
		"crystal": crystal_record, "spawner": _spawner.serialize(), "camera": camera,
		"task_markers": markers,
		"task_intents": logistics.task_intents,
		"production_policies": logistics.production_policies,
		"stockpile_filters": _warehouse.serialize_filters(),
	}
	if game_session.active:
		snapshot.game_session = game_session.serialize()
		snapshot.tutorial_progress = tutorial_progress.serialize()
	if wave_director != null:
		snapshot.wave_director = wave_director.serialize()
	Blocks.Economy.augment_snapshot(snapshot)
	return snapshot


func deserialize(data: Dictionary) -> Error:
	var validator = preload("res://scripts/save_state_validator.gd")
	var normalized: Dictionary = validator.normalize_world(data)
	var error: Error = normalized.error
	if error != OK:
		return error # Bezpieczna granica: obecny świat nadal istnieje w całości.
	data = normalized.data
	game_session = GameSession.new()
	tutorial_progress = TutorialProgress.new()
	wave_director = null
	new_game_mode = ModeRules.Mode.SANDBOX
	if data.has("game_session"):
		game_session.restore(data.game_session)
		new_game_mode = game_session.mode
	if data.has("tutorial_progress"):
		tutorial_progress.restore(data.tutorial_progress)
	if data.has("wave_director"):
		wave_director = WaveDirector.new()
		wave_director.restore(data.wave_director)
	if data.has("session_rng"):
		_session_rng.restore(data.session_rng)
	else:
		_session_rng = SessionRng.new(int(data.last_island_seed) if data.last_island_seed != 0 else 1)
	_reset_command_context(int(data.get("entity_identity", {}).get("next_id", 1)))
	_cancel_world_loading() # Restore old actor modes before a synchronous restore.
	_cancel_world_generation()
	_resetting_environment = true
	_stop_world_audio()
	_cancel_chunk_updates(true)
	_deconstruction_orders.clear()
	_clear_deconstruction_highlights()
	# 1. Czyścimy uchwyty przed encjami. Bez refundów, lootów i śmierci
	# przy resetowaniu: zapas nowego świata pochodzi wyłącznie ze snapshotu.
	_tasks.clear_tasks()
	_clear_task_markers()
	_clear_functional_entities()
	for worker: WorkerAI in get_workers(false):
		worker.autonomy_enabled = false
		worker.clear_assignment()
		worker.free()
	for enemy in _enemies.get_children():
		enemy.free()
	_clear_debris()
	for tree in _environment.get_children():
		tree.free()
	for effect in _effects_root.get_children():
		effect.free()
	for rack in _additional_racks:
		rack.reset_inventory()
		rack.free()
	_additional_racks.clear()
	_rack.reset_inventory()
	_rack.faction_id = Faction.Id.PLAYER
	_rack.set_active(false)
	_crystal.reset_crystal(false)
	_crystal.faction_id = Faction.Id.PLAYER
	_trees.clear()
	_picked_rack = null
	_warehouse.set_stockpile_cells([])
	_pathfinder.set_tree_occupancy([])
	_pathfinder.set_stockpile_occupancy([])
	clear_pending_player_input()
	_reset_requested = false
	_clear_enemies_requested = false
	_toggle_spawner_requested = false
	_rearm_requested = false
	# 2. Dane siatki i właściciele obiektów, następnie pełny sześciokierunkowy BFS.
	global_transform = data.transform
	preset = data.preset
	island_seed = data.island_seed
	last_island_seed = data.last_island_seed
	base_cell = data.base_cell
	voxels = data.voxels.duplicate()
	pending_voxels = data.pending_voxels.duplicate()
	blueprints_voxels = data.blueprints_voxels.duplicate()
	block_states.clear()
	_block_generations.clear()
	blueprint_states.clear()
	_block_owners.clear()
	_blueprint_owners.clear()
	for record: Dictionary in data.block_states:
		var materials: Array[int] = []
		materials.assign(record.materials)
		_register_block(record.anchor, record.id as Blocks.BlockType, record.rotation, record.material as Blocks.BlockType, materials, int(record.get("construction_id", 0)))
	for record: Dictionary in data.blueprint_states:
		blueprint_states[record.anchor] = {"id": record.id, "rotation": record.rotation}
		blueprint_states[record.anchor].construction_id = _allocate_construction_id(int(record.get("construction_id", 0)))
		for cell in _footprint(record.anchor, record.id as Blocks.BlockType, record.rotation):
			_blueprint_owners[cell] = record.anchor
	_pending_rotations = data.pending_rotations.duplicate(true)
	_pending_salvage = data.pending_salvage.duplicate(true)
	_pending_resource_ids = data.get("pending_resource_ids", {}).duplicate(true)
	_pending.clear()
	_pending_head = 0
	for i in range(pending_voxels.size()):
		if pending_voxels[i] != Blocks.BlockType.AIR:
			_pending.append(Integrity.cell_of(i))
	for cell: Vector3i in _pending:
		_ensure_pending_resource_ids(cell)
	_removals.assign(data.queued_removals)
	_wave_time = float(data.collapse_remaining)
	island_anchors.assign(data.integrity.anchors)
	_integrity.set_anchors(island_anchors, data.integrity.use_ground)
	_restore_ground()
	var detached: Array[Vector3i] = []
	_begin_collapse(detached) # Przebudowuje statyczne meshe/kolidery po BFS.
	_prune_blueprints()
	_rebuild_blueprints()
	_waiting_mesh.mesh = _build_mesh(pending_voxels)
	# 3. Pełny graf statycznej siatki; osobna maska drzew przed jednostkami.
	_pathfinder.rebuild(voxels)
	for record: Dictionary in data.trees:
		var tree := spawn_tree(record.cell)
		if tree != null:
			tree.deserialize(record)
			_restore_identity(tree, record)
	_sync_tree_navigation()
	_pathfinder.flush_updates() # Bariera odczytu: drzewa przed jednostkami.
	_crystal.deserialize(data.crystal)
	_restore_identity(_crystal, data.crystal)
	# Przywracamy wyposażenie dopiero po odtworzeniu fizycznych stojaków.
	for record: Dictionary in data.racks:
		var rack: WeaponRack = _rack if not record.built_block else get_rack_at(record.cell)
		if rack != null:
			rack.deserialize(record)
			_restore_identity(rack, record)
	# 4. Ciała oraz stosy. Rezerwacje nie są przenoszone między instancjami.
	var bodies: Array[Node3D] = []
	for record: Dictionary in data.debris:
		var body: Node3D
		if record.stored:
			body = _warehouse.create_stored_resource(record.material_id as Blocks.BlockType, record.position, record)
		else:
			body = _debris_pool.request_spawn(record.material_id as Blocks.BlockType, record.position, record.full_size, record)
		# Przy >capacity wolnych ciał reszta czeka w puli; indeksy stosów zawsze
		# wskazują utworzone lekkie wpisy magazynowe, nigdy odroczony drop.
		bodies.append(body)
	_warehouse.deserialize(data.warehouses, bodies)
	_warehouse.restore_filters(data.get("stockpile_filters", []))
	_pathfinder.flush_updates(preset in [4, 5]) # Monumental siege graph stays lazy/time-sliced.
	# 5. Wszystkie jednostki otrzymują aktualny świat/graf/kolejkę/kryształ.
	var worker_scene := load("res://scenes/worker.tscn") as PackedScene
	var workers_root := get_node_or_null("Workers") as Node3D
	if workers_root == null:
		workers_root = Node3D.new()
		workers_root.name = "Workers"
		add_child(workers_root)
	for i in range(data.workers.size()):
		var worker := worker_scene.instantiate() as WorkerAI
		if i == 0:
			worker.name = "WorkerAI"
			add_child(worker)
			_worker = worker
		else:
			workers_root.add_child(worker)
		_configure_worker(worker)
		worker.deserialize(data.workers[i])
		_restore_identity(worker, data.workers[i])
	if data.workers.is_empty():
		# Nie jest żywą jednostką; utrzymuje referencję wymaganą przez stare
		# demonstratory/reset. Ratunek kryształu nadal widzi ZERO cywilów.
		_worker = worker_scene.instantiate() as WorkerAI
		_worker.name = "WorkerAI"
		add_child(_worker)
		_configure_worker(_worker)
		_worker.deserialize({"health": 0, "autonomy_enabled": false})
	var enemy_scene := load("res://scenes/enemy.tscn") as PackedScene
	for record: Dictionary in data.enemies:
		var enemy := enemy_scene.instantiate() as EnemyAI
		_enemies.add_child(enemy)
		enemy.configure(_pathfinder, self, _crystal, record.cell, true)
		enemy.deserialize(record)
		_restore_identity(enemy, record)
		_bind_wave_enemy(enemy)
	_spawner.deserialize(data.spawner)
	# 6. Brak dawnej kolejki. BUILD z ghostów, HAUL z leżących surowców,
	# SUPPLY_RACK z pustych stojaków; auto-craft rozwiązuje dalsze zależności.
	_tasks.deserialize(data)
	# Flagi są trwałą intencją gracza, nie zapisem aktywnych roszczeń AI.
	# Ręczne ekipy są intencją; Auto rekrutuje po logistyce. Brak starych roszczeń.
	for record: Dictionary in data.get("task_markers", []):
		var marker := _spawn_quarry_marker(record.anchor, record.volume, record.get("preserve_stairs", false), record.task_type as TaskMarker3D.TaskType)
		marker.set_work_enabled(record.get("work_enabled", true))
		marker.set_worker_limit(record.get("worker_limit", 0))
		marker.set_staffing(record.get("auto_workers", 0), record.get("staffing_priority", 0))
		marker.set_material_filter(record.get("material_filter", Blocks.Economy.all_group_mask() if marker.task_type == TaskMarker3D.TaskType.CLEANUP else TaskMarker3D.FILTER_ALL))
		_restore_identity(marker, record)
	for record: Dictionary in data.get("task_markers", []):
		var marker := resolve_entity(record.get("entity_id", 0)) as TaskMarker3D
		if marker == null: continue
		# Obniżony limit nie usuwa istniejącej ekipy. Podczas odczytu świat jest
		# zatrzymany; odtwórz zatwierdzone członkostwo przed przywróceniem limitu.
		var saved_limit := marker.worker_limit
		marker.worker_limit = 0
		for id: int in record.get("manual_workers", []):
			var worker := resolve_entity(id) as WorkerAI
			if _tasks.assign_marker(worker, marker): worker._attach_marker(marker)
		marker.worker_limit = saved_limit
	group_orders.deserialize(data.get("pending_group_orders", []))
	selection_groups.deserialize(data.get("selection_groups", []))
	_resetting_environment = false
	var rig := get_node_or_null("../CameraBase") as RTSCameraController
	if rig != null:
		rig.set_view(data.camera.position, data.camera.yaw, data.camera.pitch, data.camera.distance, true)
	blueprints_changed.emit()
	world_reset.emit()
	_show_task_counts()
	_show_threat_status()
	if data.crystal.active and _crystal.health <= 0:
		_crystal.crystal_destroyed.emit()
	elif game_session.active and game_session.status == GameSession.Status.VICTORY:
		session_finished.emit()
	return OK


func _restore_ground() -> void:
	var ground := get_node_or_null("../Ground") as StaticBody3D
	if ground == null:
		return
	ground.visible = preset != 7
	ground.collision_layer = 0 if preset == 7 else 1
	ground.collision_mask = 0 if preset == 7 else 4
	var collision := ground.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision != null:
		collision.disabled = preset == 7


func get_weapon_racks() -> Array[WeaponRack]:
	var racks: Array[WeaponRack] = []
	if is_instance_valid(_rack):
		racks.append(_rack)
	for rack in _additional_racks:
		if is_instance_valid(rack) and not rack.is_queued_for_deletion():
			racks.append(rack)
	return racks


func _reset_world_for_generation() -> void:
	_reset_command_context()
	_stop_world_audio()
	_resetting_environment = true
	_cancel_chunk_updates(true)
	_deconstruction_orders.clear()
	_clear_deconstruction_highlights()
	# Reset nie zostawia dymu ani nakładek poprzedniej mapy.
	for effect in _effects_root.get_children():
		effect.queue_free()
	_feedback_budget = feedback_effects_per_tick
	_crystal.reset_crystal(false)
	_crystal.faction_id = Faction.Id.PLAYER
	_tasks.clear_tasks()
	_clear_task_markers()
	_clear_functional_entities()
	# Najpierw kasujemy stare pokwitowania, potem jednostki. Reset nie zwraca
	# materiałów z usuwanego świata i nie zostawia przywołanych kapsułek.
	for worker in get_workers(false):
		worker.autonomy_enabled = false
		worker.clear_assignment()
		if worker != _worker:
			worker.free()
	_spawner.reset_spawner(false)
	_rack.reset_inventory()
	_rack.faction_id = Faction.Id.PLAYER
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
	voxels.fill(Blocks.BlockType.AIR)
	pending_voxels.fill(Blocks.BlockType.AIR)
	blueprints_voxels.fill(Blocks.BlockType.AIR)
	block_states.clear()
	_block_generations.clear()
	blueprint_states.clear()
	_block_owners.clear()
	_blueprint_owners.clear()
	_pending_rotations.clear()
	_pending_salvage.clear()
	_pending_resource_ids.clear()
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
	_clear_debris()


func _generate_demo(async_startup: bool = false) -> void:
	game_session = GameSession.new()
	tutorial_progress = TutorialProgress.new()
	wave_director = null
	_spawner.spawn_interval = 15.0
	_spawner.max_enemies = 8
	_cancel_world_generation()
	_cancel_world_loading()
	if async_startup and preset == 7 and threaded_chunk_updates and is_inside_tree():
		_begin_world_loading()
	_reset_world_for_generation()
	if preset == 7:
		generate_island(island_seed)
		_spawn_island_trees()
		base_cell = _find_base_site()
		if base_cell.x < 0:
			base_cell = _make_base_terrace()
		_crystal.cell = base_cell
		_integrity.set_anchors(island_anchors)
	elif preset == 1:
		voxels.fill(Blocks.BlockType.STONE) # Pełna siatka -> nadal tylko 6 greedy quadów.
	elif preset == 2:
		# Wąski trakt: płasko, cztery schodki, następnie wysoki podest.
		# Kolumny sięgają y=0, aby usunięcie stopnia nie burzyło całej mapy.
		for x in range(2, 13):
			var top := clampi(x - 4, 0, 4)
			for y in range(top + 1):
				voxels[Integrity.index_of(Vector3i(x, y, 8))] = Blocks.BlockType.STONE
		voxels[Integrity.index_of(Vector3i(7, 3, 8))] = Blocks.BlockType.ORE
		voxels[Integrity.index_of(Vector3i(12, 4, 8))] = Blocks.BlockType.GOLD
	elif preset == 6:
		# Five terrain layers make the default 3-deep quarry useful immediately.
		for x in range(DEMO_SIZE):
			for z in range(DEMO_SIZE):
				for y in range(5):
					voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.ORE if y == 2 else Blocks.BlockType.STONE
	elif preset >= 4:
		# Gotowa zamknięta obrona do natychmiastowego testu oblężenia.
		# Trzy poziomy uniemożliwiają zwykłe wejście jednym schodkiem.
		for x in range(DEMO_SIZE):
			for z in range(DEMO_SIZE):
				voxels[Integrity.index_of(Vector3i(x, 0, z))] = Blocks.BlockType.STONE
		for x in range(6, 11):
			for z in range(6, 11):
				if x in [6, 10] or z in [6, 10]:
					for y in range(1, 4):
						voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.STONE
		for x in range(3, 6):
			voxels[Integrity.index_of(Vector3i(x, 1, 4))] = Blocks.BlockType.ORE
	elif preset == 3:
		# Stały chodnik wokselowy oraz trzy klocki rudy do oznaczenia LPM.
		for x in range(1, 14):
			for z in range(1, 12):
				voxels[Integrity.index_of(Vector3i(x, 0, z))] = Blocks.BlockType.STONE
		for x in range(9, 12):
			voxels[Integrity.index_of(Vector3i(x, 1, 5))] = Blocks.BlockType.ORE
	else:
		# Wąska podpora i szeroka korona. Spacja usuwa złotą podstawę.
		for y in range(8):
			voxels[Integrity.index_of(Vector3i(8, y, 8))] = Blocks.BlockType.STONE
		voxels[Integrity.index_of(Vector3i(8, 0, 8))] = Blocks.BlockType.GOLD
		for y in range(8, 11):
			for z in range(7, 10):
				for x in range(7, 10):
					voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.STONE
	if preset in [3, 4, 5]:
		# Historical scenarios start with a completed physical stockpile.
		_register_block(WAREHOUSE, Blocks.BlockType.STOCKPILE, 0, Blocks.build_material(Blocks.BlockType.STOCKPILE))
	_tasks.rebuild_workstations()
	_rebuild_static()
	_waiting_mesh.mesh = null
	# Pełny rebuild tylko przy generowaniu/resetowaniu mapy.
	_pathfinder.rebuild(voxels)
	# Wstępny cache oblężenia należy do ładowania mapy, nie pierwszego
	# physics ticku wroga. Późniejsze korekty dużych fal są time-sliced.
	_pathfinder.flush_updates(preset in [4, 5])
	_finish_demo_startup()


func _finish_demo_startup() -> void:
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
	$WarehouseMarker.visible = false # Storage is represented by built STOCKPILE blocks.
	_crystal.reset_crystal(preset in [4, 5, 7])
	_spawner.reset_spawner(preset in [4, 5])
	_rack.set_active(preset == 5)
	if preset == 7:
		# Płaskie 3×3 bez drzew zapewnia cztery różne pola przy krysztale.
		# Nie tworzymy debugowego lootu: kamień trzeba wydobyć, drewno ściąć.
		var starting_population := _crystal.spawn_initial_workers(STARTING_CIVILIANS)
		assert(starting_population == STARTING_CIVILIANS)
		_spawner.spawn_cell = _island_enemy_spawn()
		_show_worker_status("Wyspa · seed %d · 4 cywilów · Wydobądź kamień i zetnij drzewo. Pień Cieśli przetwarza kłody w deski." % last_island_seed)
	if preset == 6:
		for offset in range(3):
			spawn_debris(Blocks.BlockType.STONE, to_global(Vector3(4.5 + offset * 0.45, 5.25, 8.5)))
		# Płaski historyczny sandbox nie ma drzew; startowa kłoda pozwala
		# sprawdzić tę samą recepturę bez dodawania darmowych gotowych desek.
		spawn_debris(Blocks.BlockType.WOOD_LOG, to_global(Vector3(5.5, 5.3, 9.5)))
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
		# Większa odległość pokazuje całe plateau; rolka pozwala przybliżyć bazę.
		var overview_zoom := maxf(SIZE_X, SIZE_Z) * 1.28
		if preset == 7:
			camera_rig.max_zoom = maxf(camera_rig.max_zoom, overview_zoom)
		camera_rig.set_view(pivot, 40.0, -40.0 if preset == 7 else (-57.5 if preset >= 4 else -35.0), overview_zoom if preset == 7 else 34.0, preset == 7)
	world_reset.emit()
	if not _world_loading:
		world_ready.emit()


func generate_island(seed_value: int) -> void:
	var job := GenerationJob.new()
	job.surface_ore_probability = surface_ore_probability
	job.terrace_height = terrace_height
	job.terrace_noise_scale = terrace_noise_scale
	job.island_radius_fraction = island_radius_fraction
	job.generate_island(_session_rng.choose_map_seed(seed_value))
	voxels = job.voxels
	last_island_seed = job.last_island_seed
	island_anchors = job.island_anchors
	last_generation_usec = job.last_generation_usec


func _generate_surface_ore() -> void:
	var job := GenerationJob.new()
	job.voxels = voxels
	job.last_island_seed = last_island_seed
	job.surface_ore_probability = surface_ore_probability
	job.terrace_height = terrace_height
	job.terrace_noise_scale = terrace_noise_scale
	job.island_radius_fraction = island_radius_fraction
	job._generate_surface_ore()
	voxels = job.voxels


func _top_cell(x: int, z: int) -> Vector3i:
	for y in range(SIZE_Y - 2, 0, -1):
		if get_voxel_material(Vector3i(x, y, z)) != Blocks.BlockType.AIR:
			return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)


func _spawn_island_trees() -> void:
	# Czterokrotna powierzchnia daje znacznie więcej drzew przy 4% pokrycia,
	# pozostawiając otwarte półki do budowy bazy.
	var rng := RandomNumberGenerator.new()
	rng.seed = last_island_seed ^ 0x51f03
	_resetting_environment = true # Jedna aktualizacja maski po całym generowaniu.
	for z in range(1, SIZE_Z - 1):
		for x in range(1, SIZE_X - 1):
			var top := _top_cell(x, z)
			# Najwyższy voxel złoża ma typ ORE, więc drzewo nie powstanie na rudzie.
			if get_voxel_material(top) == Blocks.BlockType.DIRT and rng.randf() < tree_probability:
				spawn_tree(top)
	_resetting_environment = false
	_sync_tree_navigation()


func _find_base_site() -> Vector3i:
	# Search outward from the center. On a broad plateau a safe 3×3 patch is
	# normally found within the first few candidates; scanning every column
	# and all nine neighbor heights first would stall monumental startup.
	var center := Vector2i(SIZE_X / 2, SIZE_Z / 2)
	var world_center := Vector2(SIZE_X * 0.5, SIZE_Z * 0.5)
	var max_radius := maxi(maxi(center.x - 3, SIZE_X - 4 - center.x),
		maxi(center.y - 3, SIZE_Z - 4 - center.y))
	for radius in range(max_radius + 1):
		var best := Vector3i(-1, -1, -1)
		var score := INF
		var candidates: Array[Vector2i] = []
		if radius == 0:
			candidates.append(center)
		else:
			for offset in range(-radius, radius + 1):
				candidates.append(center + Vector2i(offset, -radius))
				candidates.append(center + Vector2i(offset, radius))
			for offset in range(-radius + 1, radius):
				candidates.append(center + Vector2i(-radius, offset))
				candidates.append(center + Vector2i(radius, offset))
		for candidate: Vector2i in candidates:
			var x := candidate.x
			var z := candidate.y
			if x < 3 or z < 3 or x >= SIZE_X - 3 or z >= SIZE_Z - 3:
				continue
			var top := _top_cell(x, z)
			if not _is_clear_base_patch(top):
				continue
			var distance := (Vector2(x + 0.5, z + 0.5) - world_center).length_squared()
			if distance < score:
				best = top
				score = distance
		if best.x >= 0:
			return best
	return Vector3i(-1, -1, -1)


func _is_clear_base_patch(top: Vector3i) -> bool:
	# Flat dirt, no trees, no surface ore; reject at the first bad column.
	if top.y <= 1 or top.y >= SIZE_Y - 2:
		return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var neighbor := _top_cell(top.x + dx, top.z + dz)
			if neighbor.y != top.y or get_voxel_material(neighbor) != Blocks.BlockType.DIRT \
					or tree_at(neighbor) != null:
				return false
	return true


func _make_base_terrace() -> Vector3i:
	# Awaryjnie, gdy szum/drzewa/ruda nie pozostawiły płaskiego 3×3: mały taras.
	# Czyści też wystające złoża i daje ziemię bez tworzenia darmowego lootu.
	# Nie spłaszczamy całej wyspy i nie tworzymy bloków na marginesach.
	var center_x := SIZE_X / 2
	var center_z := SIZE_Z / 2
	var center := _top_cell(center_x, center_z)
	var height := clampi(center.y, floori(SIZE_Y * 0.5), SIZE_Y - 4)
	for z in range(center_z - 1, center_z + 2):
		for x in range(center_x - 1, center_x + 2):
			var tree := tree_at(_top_cell(x, z))
			if tree != null:
				tree.support_removed()
			for y in range(height + 1, SIZE_Y - 1):
				voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.AIR
			for y in range(floori(SIZE_Y * 0.375), height + 1):
				voxels[Integrity.index_of(Vector3i(x, y, z))] = Blocks.BlockType.DIRT if y >= height - 1 else Blocks.BlockType.STONE
	return Vector3i(center_x, height, center_z)


func _island_enemy_spawn() -> Vector3i:
	# Jeden BFS po GOTOWYM grafie. A* dla każdego z tysięcy kandydatów
	# niepotrzebnie wielokrotnie przechodziłby te same ścieżki.
	var start := Integrity.index_of(base_cell)
	if not _pathfinder.astar.has_point(start):
		return base_cell
	var queue := PackedInt64Array([start])
	var visited := {start: true}
	var head := 0
	var best := base_cell
	var distance := 0.0
	while head < queue.size():
		var id := queue[head]
		head += 1
		var cell := Integrity.cell_of(id)
		var squared := Vector3(cell).distance_squared_to(Vector3(base_cell))
		if squared > distance:
			best = cell
			distance = squared
		for next in _pathfinder.astar.get_point_connections(id):
			if not visited.has(next):
				visited[next] = true
				queue.append(next)
	return best


func spawn_tree(cell: Vector3i) -> TreeEntity:
	if tree_at(cell) != null or get_voxel_material(cell) == Blocks.BlockType.AIR \
			or get_voxel_material(cell + Vector3i.UP) != Blocks.BlockType.AIR or get_voxel_material(cell + Vector3i.UP * 2) != Blocks.BlockType.AIR:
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

func get_trees() -> Array[TreeEntity]:
	var result: Array[TreeEntity] = []
	for tree: TreeEntity in _trees.values():
		if is_instance_valid(tree) and not tree.is_queued_for_deletion(): result.append(tree)
	result.sort_custom(func(a: TreeEntity, b: TreeEntity): return get_entity_id(a) < get_entity_id(b))
	return result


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
		if tree != null and get_voxel_material(cell) == Blocks.BlockType.AIR:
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


func can_deconstruct(cell: Vector3i) -> bool:
	return not get_deconstruction_state(cell).is_empty()


func get_deconstruction_state(cell: Vector3i) -> Dictionary:
	# STONE is both natural rock and the small authored brick. ID alone cannot
	# distinguish them: only a completed prefab has an owner and paid materials.
	if not _block_owners.has(cell):
		return {}
	var anchor: Vector3i = _block_owners[cell]
	if not block_states.has(anchor) or not _block_generations.has(anchor):
		return {}
	var state := get_block_state(cell)
	if not Blocks.is_buildable(state.id as Blocks.BlockType):
		return {}
	for occupied: Vector3i in get_block_cells(cell):
		if get_voxel_material(occupied) != int(state.id) \
				or _block_owners.get(occupied, NO_BUILD_HIT) != anchor:
			return {}
	state.token = _block_generations[anchor]
	state.materials = _salvage_materials(state)
	return state


func request_deconstruct_voxel(cell: Vector3i, expected_token: int = -1) -> bool:
	var target := get_deconstruction_state(cell)
	if target.is_empty() or (expected_token >= 0 and int(target.token) != expected_token):
		return false
	for order: Dictionary in _deconstruction_orders:
		if order.anchor == target.anchor and order.token == target.token:
			return true # One refund per logical block, even for duplicate commands.
	_deconstruction_orders.append({"anchor": target.anchor, "token": target.token})
	return true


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


func _update_developer_badge() -> void:
	var badge := get_node_or_null("../HUD/Panel/Text/DeveloperStatus") as Label
	if badge != null:
		badge.visible = developer_mode


func _unhandled_input(event: InputEvent) -> void:
	if not enable_controls or _world_loading or _generation_active or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		developer_mode = not developer_mode
		get_viewport().set_input_as_handled()
		return
	var has_controller := has_node("../PlayerController")
	if event is InputEventMouseButton and event.pressed:
		if not developer_mode:
			return # Normal mouse orders belong to PlayerController.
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
			if has_controller:
				return # PlayerController jest jedynym właścicielem rozkazów PPM.
			if _worker.autonomy_enabled:
				_build_clicks.append(event.position)
			else:
				_move_clicks.append(event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		if has_controller and event.ctrl_pressed and event.keycode >= KEY_1 and event.keycode <= KEY_9: return
		if event.keycode == KEY_F:
			_rearm_requested = true # Paid gameplay order, independent of demo tools.
			return
		if not developer_mode:
			return
		match event.keycode:
			KEY_SPACE: _developer_base_removal_requested = true
			KEY_HOME: _reset_requested = true
			KEY_R:
				if not has_controller:
					_reset_requested = true
			KEY_P: _toggle_spawner_requested = true
			KEY_K: _clear_enemies_requested = true
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				_developer_preset_requested = event.keycode - KEY_1
				_reset_requested = true


func _physics_process(delta: float) -> void:
	if _world_loading or _generation_active or get_tree().paused:
		return
	game_session.advance(delta)
	group_orders.advance(delta)
	# Stan świata/AI zmieniamy tylko na main thread. Ciężkie obliczenia
	# WorkerThreadPool wykonuje na niezmiennych kopiach buforów.
	_feedback_budget = feedback_effects_per_tick
	if _developer_base_removal_requested:
		_developer_base_removal_requested = false
		request_remove_voxel(Vector3i(8, 0, 8))
	if _reset_requested:
		_reset_requested = false
		if _developer_preset_requested >= 0:
			preset = _developer_preset_requested
			_developer_preset_requested = -1
		if preset == 7 and get_tree().current_scene == get_parent():
			begin_world_generation()
			return
		_generate_demo(true)
		if _world_loading:
			return
	if _clear_enemies_requested:
		_clear_enemies_requested = false
		_spawner.clear_enemies()
	if _toggle_spawner_requested:
		_toggle_spawner_requested = false
		if preset >= 4 and _crystal.is_alive() and game_session.allows_enemies() and not game_session.uses_waves():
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
			request_mine(_pick_voxel(screen_position))
	_mine_clicks.clear()
	var changed_cells: Array[Vector3i] = []
	var mined: Array[Dictionary] = []
	for cell in _removals:
		_remove_block(cell, changed_cells, mined)
	_removals.clear()
	# Apply on the same main-thread transaction as mining/enemy damage. The
	# shared _remove_block returns paid materials once and _begin_collapse below
	# performs the very same six-neighbour BFS (including threaded islands).
	var demolition_orders := _deconstruction_orders.duplicate()
	_deconstruction_orders.clear()
	for order: Dictionary in demolition_orders:
		var target := get_deconstruction_state(order.anchor)
		if not target.is_empty() and int(target.token) == int(order.token):
			_remove_block(target.anchor, changed_cells, mined)
	_apply_marker_mine_orders(changed_cells, mined)
	if not changed_cells.is_empty():
		_begin_collapse(changed_cells)
		_notify_grid_changed(changed_cells)
		# Gruz czeka na gotowe nowe kolidery, również sąsiednich chunków.
		for item in mined:
			if item.material != Blocks.BlockType.AIR:
				_deferred_mined.append(item)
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
	if not is_chunk_update_pending(false):
		var ready_drops := _deferred_mined.duplicate()
		_deferred_mined.clear()
		for item: Dictionary in ready_drops:
			var position := to_global(Vector3(item.cell) + Vector3.ONE * 0.5 + item.get("offset", Vector3.ZERO))
			if item.has("marker_batch"):
				_debris_pool.request_spawn(item.material as Blocks.BlockType, position, false, {"resource_id": item.resource_id},
					_on_marker_drop_spawned.bind(item.marker_batch))
			else:
				spawn_resource_with_id(item.material as Blocks.BlockType, position, item.resource_id)
	_wave_time = maxf(0.0, _wave_time - delta)
	var spawned := false
	if _pending_head < _pending.size() and _wave_time <= 0.0 and not is_chunk_update_pending(false):
		_spawn_wave()
		_wave_time = wave_interval # Bez nadrabiania wielu fal w jednej klatce.
		spawned = true
	if not changed_cells.is_empty() or spawned:
		_rebuild_pending_mesh()
	advance_session_waves(delta)
	_threat_hud_time -= delta
	if _threat_hud_time <= 0.0:
		_threat_hud_time = 0.25
		_show_threat_status()
		if _task_counts_dirty:
			_refresh_task_counts()


func _begin_collapse(changed_cells: Array[Vector3i]) -> void:
	var integrity_started := Time.get_ticks_usec()
	if preset == 7 and threaded_chunk_updates and not _resetting_environment:
		# Globalny BFS również nie może zajmować całego kroku fizyki.
		# Wykopana komórka znika z grafu natychmiast; odłączone konstrukcje
		# zatwierdzamy po zakończeniu skanu aktualnej kopii danych.
		_integrity_requested = true
		_kick_integrity_job()
		last_integrity_usec = Time.get_ticks_usec() - integrity_started
		_rebuild_static(changed_cells)
		return
	var detached := Integrity.compute_detached(voxels, _integrity.anchors, _integrity.use_ground, _required_support_objects())
	last_integrity_usec = Time.get_ticks_usec() - integrity_started
	_transfer_detached(detached, changed_cells)
	# Odczyt może naprawić odłączone voxele przez BFS. Mimo niepustej listy
	# odłączeń przebudowujemy wtedy CAŁY świat przed spawnem zapisanych ciał.
	if _resetting_environment:
		_rebuild_static()
	else:
		_rebuild_static(changed_cells)


func _notify_grid_changed(changed_cells: Array[Vector3i]) -> void:
	_tasks.invalidate_mine_cells(changed_cells)
	_tasks.invalidate_deconstruct_cells(changed_cells)
	_tasks.invalidate_craft_cells(changed_cells)
	_prune_blueprints()
	# Nawigacja/interrupt jest natychmiastowy dla edycji gracza. Wynik BFS
	# publikuje drugi, lokalny update dla odłączonych części wyspy.
	var navigation_started := Time.get_ticks_usec()
	_pathfinder.update_cells(voxels, changed_cells)
	last_navigation_update_usec = Time.get_ticks_usec() - navigation_started
	_prune_trees()
	_crystal.notify_world_changed()


func _transfer_detached(detached: Array[Vector3i], changed_cells: Array[Vector3i]) -> void:
	if detached.is_empty():
		return
	# Zachowujemy ID materiałów w osobnym buforze. Te voxele już nie
	# podpierają konstrukcji ani nie należą do statycznego kolidera.
	_pending = _pending.slice(_pending_head)
	_pending_head = 0
	for cell in detached:
		var i := Integrity.index_of(cell)
		var anchor: Vector3i = _block_owners.get(cell, cell)
		var state: Dictionary = block_states.get(anchor, {})
		_pending_rotations[cell] = int(state.get("rotation", 0))
		_pending_salvage[cell] = _salvage_materials(state if not state.is_empty() else {"id": voxels[i], "material": _mined_material(voxels[i] as Blocks.BlockType)}) if cell == anchor else []
		pending_voxels[i] = voxels[i]
		_ensure_pending_resource_ids(cell)
		voxels[i] = Blocks.BlockType.AIR
		_pending.append(cell)
		changed_cells.append(cell)
	for cell in detached:
		var anchor: Vector3i = _block_owners.get(cell, cell)
		block_states.erase(anchor)
		_block_generations.erase(anchor)
		_block_owners.erase(cell)
		_tasks.unregister_workstation(anchor)
	_pending.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)


func _required_support_objects() -> Array:
	var objects: Array = []
	var anchors: Array = block_states.keys()
	anchors.sort()
	for anchor: Vector3i in anchors:
		var state: Dictionary = block_states[anchor]
		var id := state.id as Blocks.BlockType
		var required := Blocks.required_support_cells(id, int(state.rotation))
		if required.is_empty(): continue
		var contacts: Array[Vector3i] = []
		for offset: Vector3i in required: contacts.append(anchor + offset)
		objects.append({"cells": _footprint(anchor, id, int(state.rotation)), "required": contacts})
	return objects


func _kick_integrity_job() -> void:
	if not _integrity_requested or not _integrity_job.is_empty() \
			or not _integrity_upload.is_empty() or not _retired_integrity_jobs.is_empty():
		return # Najwyżej jeden BFS, także po resetach; edycje się scalają.
	_integrity_requested = false
	_integrity_revision += 1
	var job := IntegrityJob.new(voxels, _integrity.anchors, _integrity.use_ground, _required_support_objects())
	var task_id := WorkerThreadPool.add_task(job.run, false, "Voxel integrity")
	_integrity_job = {"id": task_id, "job": job,
		"epoch": _integrity_epoch, "revision": _integrity_revision}


func _poll_integrity_job() -> void:
	if _integrity_job.is_empty() or not WorkerThreadPool.is_task_completed(_integrity_job.id):
		return
	WorkerThreadPool.wait_for_task_completion(_integrity_job.id)
	_collect_integrity_result()


func _collect_integrity_result() -> void:
	_integrity_upload = _integrity_job
	_integrity_job = {}
	_integrity_upload.result = _integrity_upload.job.take_result()
	_apply_integrity_result.call_deferred(_integrity_upload.epoch, _integrity_upload.revision)


func _apply_integrity_result(epoch: int, revision: int) -> void:
	if _integrity_upload.is_empty() or epoch != _integrity_upload.epoch \
			or revision != _integrity_upload.revision:
		return
	var record := _integrity_upload
	_integrity_upload = {}
	if epoch != _integrity_epoch:
		return
	# BUILD, kolejne wykopanie lub zmiana kotwic mogą nastąpić podczas BFS.
	# Nigdy nie odłączamy nowej konstrukcji na podstawie starego snapshotu.
	if not record.job.matches_snapshot(voxels, _integrity.anchors, _integrity.use_ground, _required_support_objects()):
		integrity_discarded_results += 1
		_integrity_requested = true
		_kick_integrity_job()
		return
	_integrity_requested = false
	last_integrity_worker_usec = record.job.elapsed_usec
	var started := Time.get_ticks_usec()
	var changed: Array[Vector3i] = []
	_applying_integrity_result = true
	_transfer_detached(record.result, changed)
	if not changed.is_empty():
		_notify_grid_changed(changed)
		_rebuild_static(changed)
		_rebuild_pending_mesh()
	_applying_integrity_result = false
	last_integrity_apply_usec = Time.get_ticks_usec() - started


func _cancel_integrity_updates() -> void:
	_integrity_epoch += 1
	_integrity_requested = false
	if not _integrity_job.is_empty():
		_retired_integrity_jobs.append(_integrity_job)
	_integrity_job = {}
	_integrity_upload = {}


func _reap_retired_integrity_jobs() -> void:
	for index in range(_retired_integrity_jobs.size() - 1, -1, -1):
		var record: Dictionary = _retired_integrity_jobs[index]
		if WorkerThreadPool.is_task_completed(record.id):
			WorkerThreadPool.wait_for_task_completion(record.id)
			_retired_integrity_jobs.remove_at(index)


func _ensure_pending_resource_ids(cell: Vector3i) -> Array:
	if not _pending_salvage.has(cell):
		_pending_salvage[cell] = _salvage_materials({"id": pending_voxels[Integrity.index_of(cell)],
			"material": _mined_material(pending_voxels[Integrity.index_of(cell)] as Blocks.BlockType)})
	if not _pending_resource_ids.has(cell):
		var ids: Array[int] = []
		for material in _pending_salvage[cell]:
			ids.append(reserve_resource_id())
		_pending_resource_ids[cell] = ids
	return _pending_resource_ids[cell]


func _spawn_wave() -> void:
	var end := mini(_pending_head + debris_per_wave, _pending.size())
	while _pending_head < end:
		var cell := _pending[_pending_head]
		_pending_head += 1
		var i := Integrity.index_of(cell)
		# Zawalenie zachowuje pełnowymiarowe bryły; każda też może być zabrana.
		var salvage: Array = _pending_salvage.get(cell, _salvage_materials({"id": pending_voxels[i], "material": _mined_material(pending_voxels[i] as Blocks.BlockType)}))
		var logical_ids := _ensure_pending_resource_ids(cell)
		var block_id := pending_voxels[i] as Blocks.BlockType
		pending_voxels[i] = Blocks.BlockType.AIR
		_pending_rotations.erase(cell)
		_pending_salvage.erase(cell)
		_pending_resource_ids.erase(cell)
		for slot in range(salvage.size()):
			var offset := _salvage_offset(slot,salvage.size())
			_debris_pool.request_spawn(salvage[slot] as Blocks.BlockType,
				to_global(Vector3(cell) + Vector3.ONE * 0.5 + offset), salvage.size() == 1, {"resource_id": logical_ids[slot]})
		# Pył w chwili zamiany oczekującego mesha w spadający gruz,
		# nie wszystkie efekty w jednym przebiegu BFS.
		spawn_voxel_feedback(cell, block_id)
		# Jedno trzaśnięcie na uwolniony voxel, niezależne od limitu cząsteczek
		# oraz aktywacji z puli. Po odczycie nie odgrywamy historycznej katastrofy.
		play_world_sound(SpatialAudio.COLLAPSE_DEBRIS, to_global(Vector3(cell) + Vector3.ONE * 0.5))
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
		var cell := Vector3i(local_point.floor())
		# Kolider może przez chwilę reprezentować wcześniejszą rewizję chunka.
		return cell if get_voxel_material(cell) != Blocks.BlockType.AIR else Vector3i(-1, -1, -1)
	return Vector3i(-1, -1, -1)


func _show_worker_status(message: String) -> void:
	var label := get_node_or_null("../HUD/Panel/Text/WorkerStatus") as Label
	if label != null:
		label.text = message


func _show_task_counts() -> void:
	if _resetting_environment:
		return # Odtwarzanie dużej kolejki publikuje HUD dopiero po całej transakcji.
	_task_counts_dirty = true
	if not Engine.is_in_physics_frame() and not _applying_integrity_result:
		_refresh_task_counts() # Init i narzędzia nadal mają natychmiastowy podgląd.


func _refresh_task_counts() -> void:
	_task_counts_dirty = false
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
	label.text += "\nKamień: %d · Ruda: %d\nKłody: %d · Deski: %d" % [stock.get(Blocks.BlockType.STONE, 0), stock.get(Blocks.BlockType.ORE, 0), stock.get(Blocks.BlockType.WOOD_LOG, 0), stock.get(Blocks.BlockType.WOOD_PLANK, 0)]
	label.text += " · Miecze: %d" % stock.get(Blocks.BlockType.SWORD, 0)
	var civilians := 0
	var knights := 0
	for worker in get_workers():
		if worker.role == WorkerAI.Role.CIVILIAN:
			civilians += 1
		else:
			knights += 1
	label.text += "\nCywile: %d · Rycerze: %d" % [civilians, knights]


func get_voxel_material(cell: Vector3i) -> Blocks.BlockType:
	return _sample(voxels, cell) if voxels.size() == VOLUME else Blocks.BlockType.AIR


func _solid(cell: Vector3i) -> bool:
	return get_voxel_material(cell) != Blocks.BlockType.AIR


func get_home_crystal() -> HomeCrystal:
	return _crystal


func reserve_resource_id(id: int = 0) -> int:
	if id <= 0:
		return _entity_registry.allocate_id()
	_entity_registry.reserve_id(id)
	return id


func get_resource_id(resource: Node3D) -> int:
	if not is_instance_valid(resource) or not (resource is DebrisBlock or resource is StoredResource) \
			or resource.voxel_world != self or resource.picked_up or resource.is_queued_for_deletion():
		return 0
	if resource.resource_id == 0:
		resource.resource_id = reserve_resource_id()
	else:
		_entity_registry.reserve_id(resource.resource_id)
	return resource.resource_id


func resolve_resource(id: int) -> Node3D:
	if id <= 0:
		return null
	for resource: Node3D in _debris_root.get_children():
		if (resource is DebrisBlock or resource is StoredResource) and resource.resource_id == id \
				and not resource.picked_up and not resource.is_queued_for_deletion() and resource.voxel_world == self:
			return resource
	return null # Queued drops have an ID but no physical representation yet.


func spawn_resource_with_id(material: Blocks.BlockType, point: Vector3, id: int) -> DebrisBlock:
	return _debris_pool.request_spawn(material, point, false, {"resource_id": id})


func get_entity_id(entity: Node) -> int:
	if not is_instance_valid(entity):
		return 0
	if entity is TreeEntity:
		if entity.voxel_world != self:
			return 0
	elif not (entity is WorkerAI or entity is EnemyAI or entity is TaskMarker3D or entity is WeaponRack or entity is HomeCrystal) or entity.get("_world") != self:
		return 0
	return _entity_registry.register(entity)


func resolve_entity(id: int) -> Node:
	return _entity_registry.resolve(id)


func _identity_record(entity: Node, record: Dictionary) -> Dictionary:
	record.entity_id = get_entity_id(entity)
	record.faction_id = entity.faction_id
	return record


func _restore_identity(entity: Node, record: Dictionary) -> void:
	if record.has("entity_id"):
		_entity_registry.register(entity, record.entity_id)
		entity.faction_id = record.faction_id


func _reset_command_context(minimum_next_id: int = 1) -> void:
	planning_history.clear()
	planning_history_changed.emit()
	group_orders.clear()
	selection_groups.clear()
	_marker_drag_states.clear()
	_entity_registry.reset(minimum_next_id)
	_command_epoch += 1
	_last_command_id = 0
	_next_command_id = 1


func make_game_command(kind: Commands.Kind, actors: Array[int], cell: Vector3i = Vector3i.ZERO,
		target_id: int = 0, target_revision: int = 0, payload: Dictionary = {}) -> Dictionary:
	var command := Commands.create(_next_command_id, _command_epoch, Faction.Id.PLAYER,
		kind, actors, cell, target_id, target_revision, _command_context, payload)
	_next_command_id += 1
	return command


## Execute on the simulation thread after picking, never inside _input.
## Sender is trusted by the local adapter, not inferred from the envelope.
## Structural/ownership failures reject the entire group before any abort_task.
## Valid groups retain the existing per-unit path success/partial success rules.
func execute_game_command(command: Dictionary, trusted_sender: int = Faction.Id.PLAYER) -> Dictionary:
	if not Commands.valid(command):
		return {"accepted": 0, "reason": "format"}
	if command.sender != trusted_sender or trusted_sender != Faction.Id.PLAYER:
		return {"accepted": 0, "reason": "sender"}
	if command.context != _command_context or command.epoch != _command_epoch:
		return {"accepted": 0, "reason": "epoch"}
	if command.id <= _last_command_id:
		return {"accepted": 0, "reason": "duplicate"}
	var rollback: bool = command.kind == Commands.Kind.MARKER_FINISH and command.payload.restore
	if not can_issue_orders() and not rollback:
		return {"accepted": 0, "reason": "unavailable"}
	if command.kind == Commands.Kind.SET_RACK_LOADOUT:
		var rack := resolve_entity(command.target_id) as WeaponRack
		if rack == null or rack._world != self or rack.faction_id != trusted_sender or not rack.is_available() \
				or rack.built_block and command.target_revision != get_command_target_revision(rack.cell):
			return {"accepted":0,"reason":"target"}
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id,command.id+1)
		return {"accepted":int(rack.configure_loadout(command.payload.key)),"reason":"executed"}
	if command.kind == Commands.Kind.SET_AUTOMATIC_TARGETING:
		var actors: Array[WorkerAI] = []
		for id: int in command.actors:
			var worker := resolve_entity(id) as WorkerAI
			if worker == null or worker._world != self or not worker.is_alive() or worker.faction_id != trusted_sender:
				return {"accepted":0,"reason":"ownership"}
			actors.append(worker)
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id,command.id + 1)
		for worker: WorkerAI in actors: worker.automatic_targeting = command.payload.enabled
		return {"accepted":actors.size(),"reason":"executed"}
	if command.kind == Commands.Kind.SUMMON:
		var crystal := resolve_entity(command.target_id) as HomeCrystal
		if crystal == null or crystal != _crystal or crystal._world != self or not crystal.is_alive() \
				or crystal.faction_id != trusted_sender or command.target_revision != crystal.lifecycle_id:
			return {"accepted": 0, "reason": "target"}
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id, command.id + 1)
		return {"accepted": int(request_summon()), "reason": "executed"}
	if command.kind == Commands.Kind.REARM:
		var worker := resolve_entity(command.actors[0]) as WorkerAI
		if worker == null or worker._world != self or not worker.is_alive() or worker.faction_id != trusted_sender:
			return {"accepted": 0, "reason": "ownership"}
		var rack := resolve_entity(command.target_id) as WeaponRack
		if rack == null or rack._world != self or rack.faction_id != trusted_sender or not rack.is_available() \
				or rack.built_block and command.target_revision != get_command_target_revision(rack.cell):
			return {"accepted": 0, "reason": "target"}
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id, command.id + 1)
		var accepted := rack.request_equip(worker)
		if accepted: group_orders.cancel(command.actors)
		return {"accepted": int(accepted), "reason": "executed"}
	if command.kind == Commands.Kind.CHOP:
		var tree := resolve_entity(command.target_id) as TreeEntity
		if tree == null or tree.voxel_world != self or not tree.is_available() \
				or tree.faction_id not in [Faction.Id.NEUTRAL, trusted_sender]:
			return {"accepted": 0, "reason": "target"}
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id, command.id + 1)
		return {"accepted": int(request_chop(tree)), "reason": "executed"}
	if command.kind in [Commands.Kind.FORESTRY_AREA, Commands.Kind.CLEANUP_AREA, Commands.Kind.TUNNEL_AREA]:
		if not Integrity.contains(command.cell) or not Integrity.contains(command.payload.end):
			return {"accepted": 0, "reason": "target"}
		if get_task_markers().size() >= 4096: return {"accepted": 0, "reason": "queue_capacity"}
		if _entity_registry.next_id >= _entity_registry.MAX_ID: return {"accepted": 0, "reason": "identity_capacity"}
		if command.kind == Commands.Kind.TUNNEL_AREA and (command.cell.y < 1 or command.cell.y + command.payload.height > SIZE_Y):
			return {"accepted": 0, "reason": "target"}
		var low: Vector3i = command.cell.min(command.payload.end)
		var high: Vector3i = command.cell.max(command.payload.end)
		var origin := Vector3i(low.x, command.cell.y, low.z)
		var height: int = command.payload.height if command.kind == Commands.Kind.TUNNEL_AREA else 1
		origin.y += height - 1
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id, command.id + 1)
		var kind: TaskMarker3D.TaskType = TaskMarker3D.TaskType.FORESTRY
		if command.kind == Commands.Kind.CLEANUP_AREA: kind = TaskMarker3D.TaskType.CLEANUP
		elif command.kind == Commands.Kind.TUNNEL_AREA: kind = TaskMarker3D.TaskType.TUNNEL
		var marker := _spawn_quarry_marker(origin, Vector3i(high.x - low.x + 1, height, high.z - low.z + 1), false, kind)
		return {"accepted": 1, "reason": "executed", "entity_id": get_entity_id(marker)}
	if command.kind == Commands.Kind.CHOP_AREA:
		if not Integrity.contains(command.cell) or not Integrity.contains(command.payload.end):
			return {"accepted": 0, "reason": "target"}
		var low: Vector3i = command.cell.min(command.payload.end)
		var high: Vector3i = command.cell.max(command.payload.end)
		var trees: Array[TreeEntity] = []
		for child: Node3D in _environment.get_children():
			if child is TreeEntity and child.is_available() and child.faction_id in [Faction.Id.NEUTRAL, trusted_sender] \
					and child.cell.x >= low.x and child.cell.x <= high.x and child.cell.z >= low.z and child.cell.z <= high.z:
				trees.append(child)
		trees.sort_custom(func(a: TreeEntity, b: TreeEntity): return get_entity_id(a) < get_entity_id(b))
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id, command.id + 1)
		return _tasks.add_chop_batch(trees)
	if command.kind in range(Commands.Kind.MARKER_BEGIN, Commands.Kind.MARKER_FINISH + 1) or command.kind in [Commands.Kind.SET_MARKER_ACTIVE, Commands.Kind.SET_MARKER_LIMIT, Commands.Kind.SET_MARKER_FILTER, Commands.Kind.SET_MARKER_STAFFING]:
		return _execute_marker_command(command)
	if command.kind in [Commands.Kind.SET_INTENT_ACTIVE, Commands.Kind.CANCEL_INTENT, Commands.Kind.SET_INTENT_PRIORITY]:
		if _tasks.find_intent(command.target_id).is_empty():
			return {"accepted": 0, "reason": "target"}
		_last_command_id = command.id
		_next_command_id = maxi(_next_command_id, command.id + 1)
		if command.kind == Commands.Kind.SET_INTENT_PRIORITY:
			return {"accepted": int(_tasks.set_intent_priority(command.target_id, command.payload.priority)), "reason": "executed"}
		var canceled: bool = command.kind == Commands.Kind.CANCEL_INTENT
		var active: bool = bool(command.payload.get("active", false))
		return {"accepted": int(_tasks.edit_intent(command.target_id, active, canceled)), "reason": "executed"}
	if command.kind in range(Commands.Kind.STOP, Commands.Kind.RETURN_WORK + 1):
		return _execute_unit_order(command, trusted_sender)
	if command.kind > Commands.Kind.ASSIGN_MARKER:
		return _execute_world_command(command)
	var actors: Array[WorkerAI] = []
	for id: int in command.actors:
		var worker := resolve_entity(id) as WorkerAI
		if worker == null or not worker.is_alive() or worker._world != self or worker.faction_id != trusted_sender:
			return {"accepted": 0, "reason": "ownership"}
		actors.append(worker)
	var marker: TaskMarker3D
	if command.kind == Commands.Kind.MOVE:
		if command.version >= 8 and _pathfinder._ordinary_pending:
			return _defer_group_order(command, actors)
		if not Integrity.contains(command.cell) or not _pathfinder.is_walkable(command.cell):
			return {"accepted": 0, "reason": "target"}
	else:
		marker = resolve_entity(command.target_id) as TaskMarker3D
		if marker == null or marker._world != self or marker.faction_id != trusted_sender \
				or marker.revision != command.target_revision or marker not in get_task_markers():
			return {"accepted": 0, "reason": "target"}
	var destinations: Dictionary = {}
	if marker != null and not marker.can_accept_workers(actors):
		return {"accepted": 0, "reason": "marker_capacity"}
	if command.kind == Commands.Kind.MOVE and command.version >= 8:
		var planned := GroupDestinations.plan(self, actors, command.cell, _uses_group_destinations(command))
		if planned.reason != "": return {"accepted": 0, "reason": planned.reason}
		destinations = planned.cells
	group_orders.cancel(command.actors)
	_last_command_id = command.id
	_next_command_id = maxi(_next_command_id, command.id + 1)
	var accepted := 0
	for worker: WorkerAI in actors:
		var destination: Vector3i = destinations.get(get_entity_id(worker), command.cell)
		var result := worker.command_direct_move(destination) if command.kind == Commands.Kind.MOVE \
			else worker.command_assign_marker(marker)
		if result:
			accepted += 1
	return {"accepted": accepted, "reason": "executed"}


func _uses_group_destinations(command: Dictionary) -> bool:
	return command.version >= 8 and command.actors.size() > 1 and command.payload.get("spread", true)


func _defer_group_order(command: Dictionary, actors: Array[WorkerAI]) -> Dictionary:
	if not Integrity.contains(command.cell): return {"accepted": 0, "reason": "target"}
	for worker: WorkerAI in actors:
		if worker.state == WorkerAI.State.FALLING: return {"accepted": 0, "reason": "state"}
	if not group_orders.enqueue(command, actors): return {"accepted": 0, "reason": "formation_capacity"}
	_last_command_id = command.id
	_next_command_id = maxi(_next_command_id, command.id + 1)
	return {"accepted": actors.size(), "reason": "navigation_pending"}


func _execute_unit_order(command: Dictionary, sender: int) -> Dictionary:
	var actors: Array[WorkerAI] = []
	for id: int in command.actors:
		var worker := resolve_entity(id) as WorkerAI
		if worker == null or worker._world != self or not worker.is_alive() or worker.faction_id != sender:
			return {"accepted": 0, "reason": "ownership"}
		actors.append(worker)
	if command.kind in [Commands.Kind.DEFEND, Commands.Kind.ATTACK, Commands.Kind.ATTACK_MOVE]:
		for worker: WorkerAI in actors:
			if worker.role != WorkerAI.Role.KNIGHT:
				return {"accepted": 0, "reason": "role"}
	var enemy: EnemyAI
	if command.kind == Commands.Kind.ATTACK:
		enemy = resolve_entity(command.target_id) as EnemyAI
		if enemy == null or enemy._world != self or not enemy.is_alive() or enemy.faction_id != Faction.Id.HOSTILE:
			return {"accepted": 0, "reason": "target"}
	elif command.kind in [Commands.Kind.DEFEND, Commands.Kind.ATTACK_MOVE]:
		if command.version >= 8 and _pathfinder._ordinary_pending:
			return _defer_group_order(command, actors)
		if not Integrity.contains(command.cell) or not _pathfinder.is_walkable(command.cell):
			return {"accepted": 0, "reason": "target"}
	var destinations: Dictionary = {}
	if command.kind in [Commands.Kind.DEFEND, Commands.Kind.ATTACK_MOVE] and command.version >= 8:
		var planned := GroupDestinations.plan(self, actors, command.cell, _uses_group_destinations(command))
		if planned.reason != "": return {"accepted": 0, "reason": planned.reason}
		destinations = planned.cells
	group_orders.cancel(command.actors)
	_last_command_id = command.id
	_next_command_id = maxi(_next_command_id, command.id + 1)
	var accepted := 0
	for worker: WorkerAI in actors:
		var result := false
		var destination: Vector3i = destinations.get(get_entity_id(worker), command.cell)
		match int(command.kind):
			Commands.Kind.STOP: result = worker.command_stop()
			Commands.Kind.DEFEND: result = worker.command_defend(destination)
			Commands.Kind.ATTACK: result = worker.command_attack(enemy)
			Commands.Kind.ATTACK_MOVE: result = worker.command_attack_move(destination)
			Commands.Kind.RETURN_WORK: result = worker.command_return_work()
		accepted += int(result)
	return {"accepted": accepted, "reason": "executed"}


func _execute_marker_command(command: Dictionary) -> Dictionary:
	var marker := resolve_entity(command.target_id) as TaskMarker3D
	if marker == null or marker._world != self or marker.faction_id != command.sender \
			or marker.revision != command.target_revision or marker not in get_task_markers():
		return {"accepted": 0, "reason": "target"}
	var id: int = command.target_id
	if command.kind == Commands.Kind.MARKER_BEGIN and _marker_drag_states.has(id) \
			or command.kind == Commands.Kind.MARKER_FINISH and not _marker_drag_states.has(id):
		return {"accepted": 0, "reason": "gesture"}
	if command.kind == Commands.Kind.MARKER_MOVE and not Integrity.contains(command.cell):
		return {"accepted": 0, "reason": "target"}
	_last_command_id = command.id
	_next_command_id = maxi(_next_command_id, command.id + 1)
	var accepted := 1
	var reason := "executed"
	match command.kind:
		Commands.Kind.SET_MARKER_STAFFING:
			accepted = int(marker.set_staffing(command.payload.count, command.payload.priority))
		Commands.Kind.SET_MARKER_FILTER:
			accepted = int(marker.set_material_filter(command.payload.mask))
		Commands.Kind.SET_MARKER_LIMIT:
			accepted = int(marker.set_worker_limit(command.payload.limit))
		Commands.Kind.SET_MARKER_ACTIVE:
			marker.set_work_enabled(command.payload.active)
		Commands.Kind.MARKER_BEGIN:
			_marker_drag_states[id] = {"anchor": marker.anchor, "size": marker.volume, "revision": marker.revision}
			var removed_callback := _on_command_marker_removed.bind(id)
			if not marker.marker_removed.is_connected(removed_callback):
				marker.marker_removed.connect(removed_callback, CONNECT_ONE_SHOT)
			marker.begin_relocation()
		Commands.Kind.MARKER_MOVE:
			accepted = int(marker.relocate(command.cell, command.payload.size))
		Commands.Kind.MARKER_RESIZE:
			accepted = int(marker.set_volume(command.payload.size))
		Commands.Kind.MARKER_DELETE:
			_marker_drag_states.erase(id)
			marker.end_relocation()
			marker.remove_marker()
		Commands.Kind.MARKER_FINISH:
			var state: Dictionary = _marker_drag_states[id]
			_marker_drag_states.erase(id)
			if command.payload.restore:
				if marker.revision == state.revision:
					marker.relocate(state.anchor, state.size)
				else:
					reason = "conflict" # Preserve a newer edit from outside this gesture.
			marker.end_relocation()
	if _marker_drag_states.has(id):
		_marker_drag_states[id].revision = marker.revision
	return {"accepted": accepted, "reason": reason}


func _on_command_marker_removed(_marker: TaskMarker3D, id: int) -> void:
	_marker_drag_states.erase(id)


func make_world_command(kind: Commands.Kind, cell: Vector3i = Vector3i.ZERO, payload: Dictionary = {}) -> Dictionary:
	if kind in [Commands.Kind.CANCEL_BLUEPRINTS, Commands.Kind.UNDO_PLANNING, Commands.Kind.REDO_PLANNING]: return make_game_command(kind, [], Vector3i.ZERO, 0, 0, payload)
	if kind == Commands.Kind.MOVE_BLUEPRINTS: return make_game_command(kind, [], cell, 0, 0, payload)
	if kind in [Commands.Kind.CHOP_AREA, Commands.Kind.FORESTRY_AREA, Commands.Kind.CLEANUP_AREA, Commands.Kind.TUNNEL_AREA, Commands.Kind.BUILD_DESIGN]: return make_game_command(kind, [], cell, 0, 0, payload)
	if kind == Commands.Kind.SUMMON:
		return make_game_command(kind, [], cell, get_entity_id(_crystal), _crystal.lifecycle_id, payload)
	if kind in [Commands.Kind.MINE, Commands.Kind.CRAFT, Commands.Kind.DECONSTRUCT, Commands.Kind.SET_PRODUCTION_POLICY, Commands.Kind.SET_STOCKPILE_FILTER, Commands.Kind.SET_GATE_OPEN]:
		return make_game_command(kind, [], cell, get_construction_id(cell), get_command_target_revision(cell), payload)
	return make_game_command(kind, [], cell, 0, get_command_target_revision(cell), payload)


func get_command_target_revision(cell: Vector3i) -> int:
	var anchor: Vector3i = _block_owners.get(cell, cell)
	return int(_block_generations.get(anchor, 0))


func _execute_world_command(command: Dictionary) -> Dictionary:
	if command.kind != Commands.Kind.SUMMON and not Integrity.contains(command.cell):
		return {"accepted": 0, "reason": "target"}
	if command.kind in [Commands.Kind.MINE, Commands.Kind.CRAFT, Commands.Kind.DECONSTRUCT, Commands.Kind.SET_PRODUCTION_POLICY, Commands.Kind.SET_STOCKPILE_FILTER, Commands.Kind.SET_GATE_OPEN] \
			and (command.target_id != get_construction_id(command.cell) \
			or command.target_revision != get_command_target_revision(command.cell)):
		return {"accepted": 0, "reason": "target"}
	if command.kind in [Commands.Kind.CRAFT, Commands.Kind.SET_PRODUCTION_POLICY] and not is_crafting_station(command.cell) \
			or command.kind == Commands.Kind.DECONSTRUCT and not can_deconstruct(command.cell) \
			or command.kind == Commands.Kind.MINE and get_voxel_material(command.cell) == Blocks.BlockType.AIR:
		return {"accepted": 0, "reason": "target"}
	_last_command_id = command.id
	_next_command_id = maxi(_next_command_id, command.id + 1)
	var accepted := 0
	var entity_id := 0
	match command.kind:
		Commands.Kind.SET_GATE_OPEN:
			return preload("res://scripts/gate_state.gd").set_open(self, command.cell, command.payload.open)
		Commands.Kind.MINE: accepted = int(request_mine(command.cell))
		Commands.Kind.BLUEPRINT:
			accepted = int(request_blueprint(command.cell, command.payload.block as Blocks.BlockType, command.payload.rotation))
		Commands.Kind.BUILD_DESIGN:
			accepted = place_blueprint_design(command.cell, command.payload.entries)
		Commands.Kind.CANCEL_BLUEPRINTS:
			accepted = cancel_blueprint_targets(command.payload.targets)
		Commands.Kind.UNDO_PLANNING:
			accepted = planning_history.undo(self)
			planning_history_changed.emit()
		Commands.Kind.REDO_PLANNING:
			accepted = planning_history.redo(self)
			planning_history_changed.emit()
		Commands.Kind.MOVE_BLUEPRINTS:
			accepted = move_blueprint_targets(command.cell, command.payload.targets, command.payload.rotation)
		Commands.Kind.BUILD_LINE:
			var cells: Array[Vector3i] = []
			cells.assign(command.payload.cells)
			accepted = place_bulk_blueprints(cells, command.payload.block as Blocks.BlockType, command.payload.rotation)
		Commands.Kind.CRAFT:
			var batches: Variant = command.get("payload", {}).get("batches", 1)
			if command.payload.has("bundle_key"):
				var bundle_rejection := _tasks.craft_bundle_rejection(command.cell,batches,command.payload.bundle_key)
				if not bundle_rejection.is_empty(): return {"accepted":0,"reason":bundle_rejection}
				accepted = _tasks.add_craft_bundle(command.cell,batches,command.payload.bundle_key)
				return {"accepted":accepted,"reason":"executed","entity_id":0}
			var recipe_key: String = command.get("payload", {}).get("recipe_key", "")
			var rejection := _tasks.craft_batch_rejection(command.cell, batches, recipe_key)
			if not rejection.is_empty():
				return {"accepted": 0, "reason": rejection}
			accepted = request_craft_batches(command.cell, batches, recipe_key)
		Commands.Kind.SET_PRODUCTION_POLICY:
			accepted = int(_tasks.set_production_policy(command.cell, command.payload.mode, command.payload.limit, command.payload.active, str(command.payload.get("recipe_key", ""))))
		Commands.Kind.SET_STOCKPILE_FILTER:
			accepted = int(_warehouse.set_stockpile_filter(command.cell, command.payload.material_key, command.payload.max_count))
		Commands.Kind.DECONSTRUCT: accepted = int(_tasks.add_deconstruct_task(command.cell) >= 0)
		Commands.Kind.QUARRY:
			var marker := create_quarry_marker(command.cell, command.payload.size, command.payload.preserve_stairs)
			if marker != null:
				accepted = 1
				entity_id = get_entity_id(marker)
	return {"accepted": accepted, "reason": "executed", "entity_id": entity_id}


func simulation_random_int(minimum: int, maximum: int) -> int:
	return _session_rng.simulation_int(minimum, maximum)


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
	if _world_loading:
		_suspend_loading_node(_new_worker)
	_on_population_changed()


func _on_population_changed(_role: int = 0) -> void:
	_show_task_counts()
	_show_threat_status()


func request_summon() -> bool:
	return can_issue_orders() and _crystal.is_alive() and _tasks.add_summon_task(_crystal) > 0


func start_game_session() -> void:
	game_session.start(new_game_mode, last_island_seed)
	tutorial_progress = TutorialProgress.new()
	wave_director = WaveDirector.new() if game_session.uses_waves() else null
	if wave_director != null:
		wave_director.start()
	_spawner.spawn_interval = ModeRules.INVASION_PREPARATION
	_spawner.max_enemies = ModeRules.INVASION_LIMIT
	_spawner.reset_spawner(game_session.allows_enemies())
	_show_threat_status()


func record_tutorial_goal(worker: WorkerAI, goal: int) -> void:
	if game_session.active and game_session.status == GameSession.Status.RUNNING \
			and is_instance_valid(worker) and worker._world == self and worker.is_alive() \
			and worker.faction_id == Faction.Id.PLAYER:
		tutorial_progress.mark(goal)


func _bind_wave_enemy(enemy: EnemyAI) -> void:
	if wave_director == null:
		return
	var id := get_entity_id(enemy)
	var callback := _on_wave_enemy_removed.bind(id)
	if not enemy.removed_from_battle.is_connected(callback):
		enemy.removed_from_battle.connect(callback)


func _on_wave_enemy_removed(defeated: bool, id: int) -> void:
	if wave_director != null and not _resetting_environment:
		wave_director.enemy_removed(id, defeated)


func _spawn_wave_enemy() -> int:
	var enemy := _spawner.spawn_enemy(true)
	if enemy == null:
		return 0
	_bind_wave_enemy(enemy)
	return get_entity_id(enemy)


func advance_session_waves(delta: float) -> void:
	if wave_director == null or game_session.status != GameSession.Status.RUNNING \
			or _generation_active or _world_loading or get_tree().paused:
		return
	wave_director.advance(delta, _spawn_wave_enemy)
	_spawner.seconds_remaining = wave_director.remaining
	if wave_director.phase == WaveDirector.Phase.VICTORY:
		game_session.victory()
		_spawner.spawning_enabled = false
		_show_threat_status()
		session_finished.emit()


func get_enemy_spawner() -> EnemySpawner:
	return _spawner


func get_weapon_rack() -> WeaponRack:
	return _rack


func _request_rearm() -> void:
	var controller := get_node_or_null("../PlayerController")
	if controller != null and not controller.selected_workers.is_empty():
		controller.issue_selected_rearm(_picked_rack if is_instance_valid(_picked_rack) else null)
		_picked_rack = null
		return
	if game_session.active and not developer_mode:
		_show_worker_status("Zaznacz cywilów, których chcesz uzbroić.")
		return
	# Bez systemu zaznaczania F obsługuje pierwszego żywego cywila świata.
	# Po śmierci/przezbrojeniu początkowej jednostki obejmuje też przywołanych.
	var civilian: WorkerAI
	for worker in get_workers():
		if worker.role == WorkerAI.Role.CIVILIAN and worker.autonomy_enabled and worker.faction_id == Faction.Id.PLAYER:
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
			if rack.faction_id == Faction.Id.PLAYER and rack.is_available() and rack.get_access_cell(civilian._planning_start()).x >= 0:
				if chosen == null or (rack.has_equipment() and not chosen.has_equipment()):
					chosen = rack
	if chosen == null:
		_show_worker_status("Przezbrojenie wymaga żywego cywila i dostępnego stojaka na broń.")
	else:
		execute_game_command(make_rearm_command(civilian, chosen))


func make_rearm_command(worker: WorkerAI, rack: WeaponRack) -> Dictionary:
	return make_game_command(Commands.Kind.REARM, [get_entity_id(worker)], Vector3i.ZERO,
		get_entity_id(rack), get_command_target_revision(rack.cell) if rack.built_block else 0)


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


func _show_threat_status(_health: float = 0.0, _maximum: float = 0.0) -> void:
	if _resetting_environment or not is_instance_valid(_worker):
		return # Kryształ może emitować HP między skasowaniem a odtworzeniem jednostek.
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
		combat_label.text = "%s: %s/%s HP" % ["Rycerz" if representative.role == WorkerAI.Role.KNIGHT else "Cywil", preload("res://scripts/unit_health_values.gd").label(representative.health), preload("res://scripts/unit_health_values.gd").label(representative.max_health)]
		for enemy in _enemies.get_children():
			if enemy.is_alive():
				combat_label.text += " | Wróg: %s/%s" % [preload("res://scripts/unit_health_values.gd").label(enemy.health), preload("res://scripts/unit_health_values.gd").label(enemy.max_health)]
				break
	if not _crystal.is_alive():
		label.text = "Kryształ zniszczony — baza upadła. Spróbuj ponownie."
	else:
		label.text = "Kryształ: %d/%d | Wrogowie: %d\n%s" % [_crystal.health,
			_crystal.max_health, _spawner.alive_count(),
			"Następny wróg: %d s" % ceili(_spawner.seconds_remaining) if _spawner.spawning_enabled else
			("Spokojna budowa" if game_session.active and game_session.mode == ModeRules.Mode.SANDBOX else "Zagrożenie wstrzymane")]
	if game_session.active:
		var seconds := int(game_session.elapsed_seconds)
		label.text = "%s · %02d:%02d\n%s" % [ModeRules.title(game_session.mode), seconds / 60, seconds % 60, label.text]
		if wave_director != null:
			label.text = "%s · %02d:%02d\nKryształ: %d/%d | Wrogowie: %d\n%s" % [
				ModeRules.title(game_session.mode), seconds / 60, seconds % 60,
				_crystal.health, _crystal.max_health, _spawner.alive_count(), wave_director.caption()]


func _on_crystal_destroyed() -> void:
	game_session.defeat()
	if wave_director != null:
		wave_director.defeat()
	_spawner.spawning_enabled = false
	for worker in get_workers(false):
		if worker.is_alive():
			worker.abort_task("Kryształ zniszczony — koniec próby. Spróbuj ponownie.")
			worker.clear_assignment()
		worker.autonomy_enabled = false
	_tasks.clear_tasks()
	_show_threat_status()


func material_for(material_id: Blocks.BlockType) -> Material:
	return Blocks.resource_visual_material(Blocks.resource_material(material_id))


func spawn_debris(
	material_id: Blocks.BlockType, world_position: Vector3, stored: bool = false,
	full_size: bool = false
) -> Node3D:
	material_id = Blocks.resource_material(material_id)
	assert(Blocks.is_resource_material(material_id))
	if stored:
		return _warehouse.create_stored_resource(material_id, world_position)
	return _debris_pool.request_spawn(material_id, world_position, full_size)


func get_debris_pool() -> Node:
	return _debris_pool

func get_loose_resources() -> Array[DebrisBlock]:
	var result: Array[DebrisBlock] = []
	for node: Node in _debris_root.get_children():
		if node is DebrisBlock and node.pool_active and not node.pool_release_pending \
			and not node.picked_up and not node.stored and not node.is_queued_for_deletion():
			result.append(node)
	result.sort_custom(func(a: DebrisBlock, b: DebrisBlock): return a.resource_id < b.resource_id)
	return result


func _clear_debris() -> void:
	# Aktywne RigidBody wracają do puli; tylko lekkie wizualne wpisy są usuwane.
	_debris_pool.reset()
	_warehouse.stockpile_filters.clear()
	for child in _debris_root.get_children():
		if not child is DebrisBlock:
			child.free()
	_warehouse.mark_dirty()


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


func deposit_resource(material_id: Blocks.BlockType, stockpile_cell := Vector3i(-1, -1, -1), resource_id: int = 0) -> Node3D:
	# Pojemność i typ sprawdzamy ponownie w tej samej transakcji co dostawa.
	# Slot nie jest rezerwowany podczas marszu: inny cywil mógł zająć go wcześniej.
	material_id = Blocks.resource_material(material_id)
	var body: Node3D = _warehouse.deposit_resource(material_id, stockpile_cell, resource_id)
	if body == null:
		return null # Worker zachowuje ładunek, gdy brak miejsca na stosie.
	# Lekki rekord otrzymuje wysokość stosu przed aktualizacją wspólnego kolidera/A*.
	_show_task_counts()
	return body


func _on_stockpile_occupancy_changed(_changed_cells: Array[Vector3i]) -> void:
	_pathfinder.set_stockpile_occupancy(_warehouse.get_occupied_cells())


func get_cell_collision_boxes(cell: Vector3i, pending: bool = false) -> Array[AABB]:
	var result: Array[AABB] = []
	var block_type := _sample(pending_voxels, cell) if pending else get_voxel_material(cell)
	if block_type == Blocks.BlockType.AIR:
		return result
	if pending or not Blocks.is_buildable(block_type) \
			or (block_type == Blocks.BlockType.STONE and not _block_owners.has(cell)):
		result.append(AABB(Vector3(cell), Vector3.ONE))
		return result
	var state := get_block_state(cell)
	var anchor: Vector3i = cell if pending else state.anchor
	var rotation: int = _pending_rotations.get(cell, 0) if pending else state.rotation
	var placement := Blocks.placement_transform(block_type, rotation, anchor)
	for box in Blocks.geometry_boxes(block_type):
		result.append(placement * box)
	return result


func is_solid_at(local_point: Vector3) -> bool:
	for box in get_cell_collision_boxes(Vector3i(local_point.floor())):
		if box.has_point(local_point):
			return true
	return false


func get_warehouse() -> WarehouseInventory:
	return _warehouse


func get_task_manager() -> TaskManager:
	return _tasks


func has_blueprint(cell: Vector3i) -> bool:
	return blueprints_voxels.size() == VOLUME and _sample(blueprints_voxels, cell) != Blocks.BlockType.AIR


func allocate_intent_id(restored_id: int = 0) -> int:
	if restored_id > 0:
		_entity_registry.reserve_id(restored_id)
		return restored_id
	return _entity_registry.allocate_id()


func _allocate_construction_id(restored_id: int = 0) -> int:
	if restored_id > 0:
		_entity_registry.reserve_id(restored_id)
		return restored_id
	return _entity_registry.allocate_id()


func _ensure_construction_id(state: Dictionary) -> int:
	if int(state.get("construction_id", 0)) == 0:
		state.construction_id = _allocate_construction_id()
	return int(state.construction_id)


func get_construction_id(cell: Vector3i, blueprint: bool = false) -> int:
	var owners: Dictionary = _blueprint_owners if blueprint else _block_owners
	var states: Dictionary = blueprint_states if blueprint else block_states
	var anchor: Vector3i = owners.get(cell, cell)
	return _ensure_construction_id(states[anchor]) if states.has(anchor) else 0


func resolve_construction(id: int) -> Dictionary:
	if id <= 0:
		return {}
	for blueprint: bool in [false, true]:
		var states: Dictionary = blueprint_states if blueprint else block_states
		for anchor: Vector3i in states:
			if int(states[anchor].get("construction_id", 0)) == id:
				var record: Dictionary = states[anchor].duplicate(true)
				record.anchor = anchor
				record.is_blueprint = blueprint
				return record
	return {}


func get_block_state(cell: Vector3i) -> Dictionary:
	var anchor: Vector3i = _block_owners.get(cell, cell)
	if block_states.has(anchor):
		var result: Dictionary = block_states[anchor].duplicate()
		result.anchor = anchor
		return result
	var material := get_voxel_material(cell)
	return {"id": material, "rotation": 0, "anchor": cell, "material": _mined_material(material)}


func get_block_cells(cell: Vector3i) -> Array[Vector3i]:
	# Skała naturalna współdzieli typ STONE z Małym Klockiem, lecz
	# nie ma właściciela prefabu: edycja jego obrysu nie powiększa żyły skały.
	if not _block_owners.has(cell):
		return [cell]
	var state := get_block_state(cell)
	return _footprint(state.anchor, state.id as Blocks.BlockType, state.rotation)


func get_blueprint_state(cell: Vector3i) -> Dictionary:
	var anchor: Vector3i = _blueprint_owners.get(cell, cell)
	return blueprint_states.get(anchor, {}).duplicate()


func _footprint(anchor: Vector3i, block_type: Blocks.BlockType, rotation: int) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	# Natural DIRT/ORE/GOLD voxels still have one-cell footprints.
	if not Blocks.is_buildable(block_type):
		cells.append(anchor)
		return cells
	for offset in Blocks.footprint(block_type, rotation):
		cells.append(anchor + offset)
	return cells


func can_place_blueprint(cell: Vector3i, block_type: Blocks.BlockType = Blocks.BlockType.STONE, rotation: int = 0) -> bool:
	if not can_issue_orders() or not Blocks.is_buildable(block_type) or not Blocks.definition(block_type).get("build_visible", true):
		return false
	return _can_place_with_support(cell, block_type, posmod(rotation, 4), {}, _rooted_blueprint_cells())


func _can_place_with_support(cell: Vector3i, block_type: Blocks.BlockType, rotation: int,
		accepted_cells: Dictionary, rooted_blueprints: Dictionary) -> bool:
	if not Blocks.definition(block_type).get("build_visible", true): return false
	var cells := _footprint(cell, block_type, rotation)
	# Cały obrys nadal musi być wolny i mieścić się w mapie (ALL).
	for occupied in cells:
		if not Integrity.contains(occupied) or get_voxel_material(occupied) != Blocks.BlockType.AIR \
				or has_blueprint(occupied) or accepted_cells.has(occupied) \
				or _sample(pending_voxels, occupied) != Blocks.BlockType.AIR \
				or _crystal_occupies(occupied) or _rack_occupies(occupied) or _tree_occupies(occupied) or _cell_contains_worker(occupied):
			return false
		if preset == 7 and occupied.y == 0:
			return false # Pod wyspą nie ma niezniszczalnej płaszczyzny.
	# ANY podpora nadal wystarcza dla całego obiektu. Konstrukcje strukturalne
	# mogą też przekazywać ją poziomo, dzięki czemu kolejne przęsło mostu nie
	# potrzebuje nowego filaru. Stacje funkcjonalne wymagają podpory od dołu.
	return not _supported_cells(cells, block_type, rooted_blueprints, cell, rotation).is_empty()


func _support_directions(block_type: Blocks.BlockType) -> Array[Vector3i]:
	var directions: Array[Vector3i] = [Vector3i.DOWN]
	if not Blocks.is_functional(block_type):
		directions.append_array([Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK])
	return directions


func _supported_cells(cells: Array[Vector3i], block_type: Blocks.BlockType,
		rooted_blueprints: Dictionary = {}, anchor: Vector3i = NO_BUILD_HIT, rotation: int = 0) -> Array[Vector3i]:
	var required := Blocks.required_support_cells(block_type, rotation)
	if not required.is_empty():
		for offset: Vector3i in required:
			var contact := anchor + offset
			if not ((contact.y == -1 and preset != 7) or _solid(contact) or rooted_blueprints.has(contact)):
				return []
		return cells.duplicate()
	var footprint: Dictionary = {}
	for occupied in cells:
		footprint[occupied] = true
	var supported: Array[Vector3i] = []
	var directions := _support_directions(block_type)
	for occupied in cells:
		if occupied.y == 0 and preset != 7:
			supported.append(occupied)
			continue
		for direction in directions:
			var neighbor := occupied + direction
			if footprint.has(neighbor):
				continue # Własny voxel nie jest zewnętrzną podporą.
			if _solid(neighbor) or rooted_blueprints.has(neighbor):
				supported.append(occupied)
				break
	return supported


func _blueprint_support_groups(anchor: Vector3i, block_type: Blocks.BlockType, rotation: int) -> Array:
	var required := Blocks.required_support_cells(block_type, rotation)
	var groups: Array = []
	if not required.is_empty():
		for contact: Vector3i in required:
			groups.append([anchor + contact])
		return groups
	var own: Dictionary = {}
	for cell: Vector3i in _footprint(anchor, block_type, rotation): own[cell] = true
	var candidates: Dictionary = {}
	for cell: Vector3i in own:
		for direction: Vector3i in _support_directions(block_type):
			var neighbor := cell + direction
			if not own.has(neighbor): candidates[neighbor] = true
	groups.append(candidates.keys())
	return groups


func _resolve_plan_support(records: Array, existing: Dictionary = {}) -> Dictionary:
	# Each object requires ALL groups; each group accepts ANY rooted contact.
	# A satisfied group is counted once, even if several contacts later root.
	var owners: Dictionary = {}
	var missing: Array[int] = []
	var satisfied: Dictionary = {}
	var dependents: Dictionary = {}
	var queue: Array[int] = []
	var rooted: Dictionary = {}
	for index in range(records.size()):
		for cell: Vector3i in records[index].cells: owners[cell] = index
	for index in range(records.size()):
		var groups: Array = records[index].groups
		missing.append(groups.size())
		for group_index in range(groups.size()):
			var token := Vector2i(index, group_index)
			var sources: Dictionary = {}
			for contact: Vector3i in groups[group_index]:
				if owners.get(contact, -1) == index: continue
				if (contact.y == -1 and preset != 7) or _solid(contact) or existing.has(contact):
					satisfied[token] = true
				elif owners.has(contact): sources[owners[contact]] = true
			if satisfied.has(token):
				missing[index] -= 1
			else:
				for source: int in sources:
					if not dependents.has(source): dependents[source] = []
					dependents[source].append(token)
		if missing[index] == 0:
			rooted[index] = true
			queue.append(index)
	var head := 0
	while head < queue.size():
		var source := queue[head]
		head += 1
		for token: Vector2i in dependents.get(source, []):
			if satisfied.has(token): continue
			satisfied[token] = true
			missing[token.x] -= 1
			if missing[token.x] == 0:
				rooted[token.x] = true
				queue.append(token.x)
	return rooted


func _rooted_blueprint_cells(excluded: Dictionary = {}) -> Dictionary:
	var records: Array = []
	for anchor: Vector3i in blueprint_states:
		if excluded.has(anchor): continue
		var state: Dictionary = blueprint_states[anchor]
		var id := state.id as Blocks.BlockType
		records.append({"cells": _footprint(anchor, id, int(state.rotation)),
			"groups": _blueprint_support_groups(anchor, id, int(state.rotation))})
	var rooted := _resolve_plan_support(records)
	var result: Dictionary = {}
	for index: int in rooted:
		for cell: Vector3i in records[index].cells: result[cell] = true
	return result

func get_blueprint_support_cells(cell: Vector3i, allow_blueprints: bool = false) -> Array[Vector3i]:
	var anchor: Vector3i = _blueprint_owners.get(cell, cell)
	if not blueprint_states.has(anchor):
		return []
	var state: Dictionary = blueprint_states[anchor]
	var block_type := state.id as Blocks.BlockType
	# Zwracamy komórki BUDOWANEGO bloku, nie komórki jego podpory. Worker
	# dzięki temu pracuje z poprzedniego, ukończonego przęsła obok nowego.
	var rooted_blueprints := _rooted_blueprint_cells() if allow_blueprints else {}
	return _supported_cells(_footprint(anchor, block_type, int(state.rotation)), block_type, rooted_blueprints, anchor, int(state.rotation))


func preview_bulk_blueprints(cells: Array[Vector3i], block_type: Blocks.BlockType,
		rotation: int = 0) -> Array[bool]:
	# Pure preview: brak zmian tablic, właścicieli, meshy, sygnałów i zadań.
	# Odrzucony projekt nie może stać się podporą dla dalszej części linii.
	var result: Array[bool] = []
	var selected_id := Blocks.BlockType.STONE if block_type == Blocks.BlockType.AIR else block_type
	var accepted_cells: Dictionary = {}
	var rooted_blueprints := _rooted_blueprint_cells()
	var allowed := can_issue_orders() and Blocks.is_buildable(selected_id)
	rotation = posmod(rotation, 4)
	for anchor in cells:
		var accepted := allowed and _can_place_with_support(anchor, selected_id, rotation,
			accepted_cells, rooted_blueprints)
		result.append(accepted)
		if accepted:
			for occupied in _footprint(anchor, selected_id, rotation):
				accepted_cells[occupied] = true
				rooted_blueprints[occupied] = true
	return result


func place_bulk_blueprints(cells: Array[Vector3i], block_type: Blocks.BlockType,
		rotation: int = 0) -> int:
	# Taka sama walidacja jak w podglądzie, ponowiona w chwili puszczenia LPM.
	# Zapisujemy całą partię przed publikacją zadań; render i sygnał są pojedyncze.
	var accepted := preview_bulk_blueprints(cells, block_type, rotation)
	var selected_id := Blocks.BlockType.STONE if block_type == Blocks.BlockType.AIR else block_type
	var anchors: Array[Vector3i] = []
	rotation = posmod(rotation, 4)
	for i in range(cells.size()):
		if not accepted[i]:
			continue
		var anchor := cells[i]
		blueprint_states[anchor] = {"id": selected_id, "rotation": rotation, "construction_id": _allocate_construction_id()}
		for occupied in _footprint(anchor, selected_id, rotation):
			blueprints_voxels[Integrity.index_of(occupied)] = selected_id
			_blueprint_owners[occupied] = anchor
		anchors.append(anchor)
	if anchors.is_empty():
		return 0
	_rebuild_blueprints()
	for anchor in anchors:
		_tasks.add_build_task(anchor)
	blueprints_changed.emit()
	planning_history.record("place", planning_history.snapshot(self, anchors))
	planning_history_changed.emit()
	return anchors.size()


func preview_blueprint_design(origin: Vector3i, entries: Array, excluded: Dictionary = {}) -> bool:
	if not can_issue_orders() or not preload("res://scripts/blueprint_library.gd").valid_entries(entries): return false
	if _entity_registry.next_id + entries.size() > _entity_registry.MAX_ID: return false
	var occupied: Dictionary = {}
	var footprints: Array = []
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var cells := _footprint(origin + entry.cell, entry.block as Blocks.BlockType, entry.rotation)
		footprints.append(cells)
		for cell: Vector3i in cells:
			if not Integrity.contains(cell) or occupied.has(cell) or get_voxel_material(cell) != Blocks.BlockType.AIR \
					or (has_blueprint(cell) and not excluded.has(_blueprint_owners.get(cell, NO_BUILD_HIT))) or _sample(pending_voxels, cell) != Blocks.BlockType.AIR \
					or _crystal_occupies(cell) or _rack_occupies(cell) or _tree_occupies(cell) or _cell_contains_worker(cell) \
					or (preset == 7 and cell.y == 0): return false
			occupied[cell] = true
	var records: Array = []
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		records.append({"cells": footprints[index], "groups": _blueprint_support_groups(
			origin + entry.cell, entry.block as Blocks.BlockType, int(entry.rotation))})
	return _resolve_plan_support(records, _rooted_blueprint_cells(excluded)).size() == entries.size()

func place_blueprint_design(origin: Vector3i, entries: Array, record_history: bool = true) -> int:
	# Revalidate once before all mutation; either the whole mixed group is planned
	# or no IDs, voxel owners, tasks or resources change.
	if not preview_blueprint_design(origin, entries): return 0
	var anchors: Array[Vector3i] = []
	for entry: Dictionary in entries:
		var anchor: Vector3i = origin + entry.cell
		blueprint_states[anchor] = {"id": entry.block, "rotation": entry.rotation, "construction_id": _allocate_construction_id()}
		for cell: Vector3i in _footprint(anchor, entry.block as Blocks.BlockType, entry.rotation):
			blueprints_voxels[Integrity.index_of(cell)] = entry.block
			_blueprint_owners[cell] = anchor
		anchors.append(anchor)
	_rebuild_blueprints()
	for anchor: Vector3i in anchors: _tasks.add_build_task(anchor)
	blueprints_changed.emit()
	if record_history:
		planning_history.record("place", planning_history.snapshot(self, anchors))
		planning_history_changed.emit()
	return anchors.size()

func can_remove_blueprint_targets(targets: Array) -> bool:
	if not can_issue_orders() or not preload("res://scripts/blueprint_history.gd").valid_targets(targets): return false
	var excluded: Dictionary = {}
	for target: Dictionary in targets:
		var state: Dictionary = blueprint_states.get(target.cell, {})
		if state.is_empty() or state.get("construction_id", 0) != target.construction_id: return false
		excluded[target.cell] = true
	var before := _rooted_blueprint_cells()
	var after := _rooted_blueprint_cells(excluded)
	for anchor: Vector3i in blueprint_states:
		if not excluded.has(anchor) and before.has(anchor) and not after.has(anchor): return false
	return true

func cancel_blueprint_targets(targets: Array, record_history: bool = true) -> int:
	if not can_remove_blueprint_targets(targets): return 0
	var anchors: Array[Vector3i] = []
	for target: Dictionary in targets: anchors.append(target.cell)
	var records: Array = planning_history.snapshot(self, anchors)
	for anchor: Vector3i in anchors: _erase_blueprint(anchor)
	# Existing transaction cleanup refunds escrow and releases untouched stock;
	# the worker's ordinary invalid-task abort returns any carried input itself.
	_tasks.invalidate_build_cells(anchors)
	_rebuild_blueprints()
	blueprints_changed.emit()
	if record_history:
		planning_history.record("remove", records)
		planning_history_changed.emit()
	return anchors.size()

func preview_move_blueprints(origin: Vector3i, targets: Array, rotation: int) -> bool:
	if rotation < 0 or rotation > 3 or not can_remove_blueprint_targets(targets): return false
	var anchors: Array[Vector3i] = []
	var excluded: Dictionary = {}
	for target: Dictionary in targets:
		anchors.append(target.cell)
		excluded[target.cell] = true
	var entries: Array = preload("res://scripts/blueprint_library.gd").rotated(preload("res://scripts/blueprint_library.gd").capture(self, anchors), rotation)
	return preview_blueprint_design(origin, entries, excluded)

func move_blueprint_targets(origin: Vector3i, targets: Array, rotation: int, record_history: bool = true) -> int:
	if not preview_move_blueprints(origin, targets, rotation): return 0
	var anchors: Array[Vector3i] = []
	for target: Dictionary in targets: anchors.append(target.cell)
	var original: Array = planning_history.snapshot(self, anchors)
	var entries: Array = preload("res://scripts/blueprint_library.gd").rotated(preload("res://scripts/blueprint_library.gd").capture(self, anchors), rotation)
	var changed := false
	for index in range(entries.size()):
		changed = changed or origin + entries[index].cell != original[index].cell or entries[index].rotation != original[index].rotation
	if not changed: return 0
	for anchor: Vector3i in anchors: _erase_blueprint(anchor)
	var placed: Array[Vector3i] = []
	for entry: Dictionary in entries:
		var anchor: Vector3i = origin + entry.cell
		blueprint_states[anchor] = {"id": entry.block, "rotation": entry.rotation, "construction_id": _allocate_construction_id()}
		for cell: Vector3i in _footprint(anchor, entry.block as Blocks.BlockType, entry.rotation):
			blueprints_voxels[Integrity.index_of(cell)] = entry.block
			_blueprint_owners[cell] = anchor
		placed.append(anchor)
	_tasks.invalidate_build_cells(anchors)
	_rebuild_blueprints()
	for anchor: Vector3i in placed: _tasks.add_build_task(anchor)
	if record_history:
		planning_history.record_move(original, planning_history.snapshot(self, placed))
		planning_history_changed.emit()
	blueprints_changed.emit()
	return placed.size()

func place_blueprint(cell: Vector3i, block_type: Blocks.BlockType = Blocks.BlockType.AIR, rotation: int = 0) -> bool:
	# Brak typu oznacza mały klocek; również to API przestrzega jego receptury.
	return place_bulk_blueprints([cell], block_type, rotation) == 1


func is_build_ready(cell: Vector3i) -> bool:
	if not blueprint_states.has(cell):
		return false
	var state: Dictionary = blueprint_states[cell]
	for occupied in _footprint(cell, state.id as Blocks.BlockType, state.rotation):
		if not Integrity.contains(occupied) or (preset == 7 and occupied.y == 0) \
				or get_voxel_material(occupied) != Blocks.BlockType.AIR or _sample(pending_voxels, occupied) != Blocks.BlockType.AIR:
			return false
	if _blueprint_intersects_stored_stock(cell, state):
		return false # Projekt czeka na odebranie zamrożonego stosu, bez zużycia kosztu.
	# Kolejność fizycznej budowy: ANY rzeczywista podpora dolna lub boczna.
	# Ghosty umożliwiają planowanie, lecz nie odblokowują fizycznego commit:
	# kolejne przęsło czeka na ukończenie poprzedniego i dojście pracownika.
	return not get_blueprint_support_cells(cell).is_empty()


func _blueprint_intersects_stored_stock(anchor: Vector3i, state: Dictionary) -> bool:
	# Sprawdzamy przyszłą fizyczną geometrię (np. dwa stopnie albo płytkę
	# 15 cm), zamiast całego metrowego obrysu komórki. Planowanie ghosta
	# pozostaje dozwolone; ani przydział BUILD, ani commit nie zatopią stosu.
	var placement := Blocks.placement_transform(state.id as Blocks.BlockType, int(state.rotation), anchor)
	var construction: Array[AABB] = []
	for box: AABB in Blocks.geometry_boxes(state.id as Blocks.BlockType):
		construction.append(placement * box)
	for child in _debris_root.get_children():
		var body := child as Node3D
		if body == null or not body.is_inside_tree() or body.is_queued_for_deletion() \
				or body.picked_up or not body.stored or not body.freeze:
			continue # Luźny gruz zachowuje wcześniejsze zachowanie fizyki.
		var center := to_local(body.global_position)
		var half := _warehouse._body_half_extents(body)
		# Dotknięcie powierzchni jest dozwolone, przecięcie brył już nie.
		var stock_bounds := AABB(center - half + Vector3.ONE * 0.0001,
			half * 2.0 - Vector3.ONE * 0.0002)
		for box: AABB in construction:
			if box.intersects(stock_bounds):
				return true
	return false


func commit_build(cell: Vector3i, payment: Variant = Blocks.BlockType.STONE, worker: Node3D = null) -> bool:
	# Ponowna walidacja obejmuje rzeczywiste kolidery zamrożonych surowców.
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
	var required := Blocks.build_materials(state.id as Blocks.BlockType)
	var ordered := materials.duplicate()
	ordered.sort()
	required.sort()
	if ordered != required or required.is_empty():
		return false # Drugi punkt kontroli kosztu, niezależnie od rezerwacji AI.
	var changed := _footprint(cell, state.id as Blocks.BlockType, state.rotation)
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
		worker.carried_material = Blocks.BlockType.AIR
	_erase_blueprint(cell)
	_register_block(cell, state.id as Blocks.BlockType, state.rotation, materials[0] as Blocks.BlockType, materials, _ensure_construction_id(state))
	if worker != null:
		var goal := 0
		match int(state.id):
			Blocks.BlockType.STOCKPILE: goal = TutorialProgress.Goal.STOCKPILE
			Blocks.BlockType.CHOPPING_BLOCK: goal = TutorialProgress.Goal.CHOPPING
			Blocks.BlockType.FORGE: goal = TutorialProgress.Goal.FORGE
			Blocks.BlockType.WEAPON_RACK: goal = TutorialProgress.Goal.RACK
		record_tutorial_goal(worker, goal)
	_rebuild_blueprints()
	_rebuild_static(changed)
	_tasks.invalidate_build_cells(changed)
	_pathfinder.update_cells(voxels, changed)
	blueprints_changed.emit()
	# Kosmetyka dopiero po udanym zatwierdzeniu kosztu i aktualizacji grafu.
	for occupied in changed:
		spawn_voxel_feedback(occupied, state.id as Blocks.BlockType, Dust.Kind.BUILD)
	play_world_sound(SpatialAudio.BUILD_BLOCK, to_global(Vector3(cell) + Vector3.ONE * 0.5))
	return true


func _register_block(anchor: Vector3i, block_type: Blocks.BlockType, rotation: int, material_id: Blocks.BlockType, paid: Array[int] = [], construction_id: int = 0) -> void:
	var materials: Array[int] = paid.duplicate()
	if materials.is_empty():
		if Blocks.build_materials(block_type).size() > 1:
			materials.assign(Blocks.build_materials(block_type))
		else:
			materials.append(material_id)
	block_states[anchor] = {"id": block_type, "rotation": posmod(rotation, 4), "material": material_id, "materials": materials,
		"construction_id": _allocate_construction_id(construction_id)}
	_next_block_generation += 1
	_block_generations[anchor] = _next_block_generation
	for occupied in _footprint(anchor, block_type, rotation):
		voxels[Integrity.index_of(occupied)] = block_type
		_block_owners[occupied] = anchor
	if is_crafting_station(anchor):
		_tasks.register_workstation(anchor)


func _erase_blueprint(anchor: Vector3i) -> void:
	if not blueprint_states.has(anchor):
		return
	var state: Dictionary = blueprint_states[anchor]
	for occupied in _footprint(anchor, state.id as Blocks.BlockType, state.rotation):
		blueprints_voxels[Integrity.index_of(occupied)] = Blocks.BlockType.AIR
		_blueprint_owners.erase(occupied)
	blueprint_states.erase(anchor)


func _remove_block(cell: Vector3i, changed: Array[Vector3i], mined: Array[Dictionary]) -> void:
	if get_voxel_material(cell) == Blocks.BlockType.AIR:
		return
	var anchor: Vector3i = _block_owners.get(cell, cell)
	var state := get_block_state(cell)
	var salvage := _salvage_materials(state)
	for slot in range(salvage.size()):
		mined.append({"resource_id": reserve_resource_id(), "cell": anchor, "material": salvage[slot],
			"offset": _salvage_offset(slot,salvage.size())})
	for occupied in get_block_cells(cell):
		spawn_voxel_feedback(occupied, state.id as Blocks.BlockType)
		voxels[Integrity.index_of(occupied)] = Blocks.BlockType.AIR
		_block_owners.erase(occupied)
		changed.append(occupied)
	block_states.erase(anchor)
	_block_generations.erase(anchor)
	_remove_functional_entity(anchor)
	_tasks.unregister_workstation(anchor)


func _queue_deconstruction_highlights() -> void:
	if _deconstruction_highlight_update_pending or not is_inside_tree():
		return
	_deconstruction_highlight_update_pending = true
	_refresh_deconstruction_highlights.call_deferred()


func _refresh_deconstruction_highlights() -> void:
	_deconstruction_highlight_update_pending = false
	if not is_inside_tree() or not is_instance_valid(_deconstruction_root):
		return
	var needed: Dictionary = {}
	for task: Dictionary in _tasks.tasks:
		if task.type != TaskManager.TaskType.DECONSTRUCT:
			continue
		var target := get_deconstruction_state(task.target_cell)
		if not target.is_empty() and int(target.token) == int(task.get("deconstruction_token", -1)):
			needed[target.anchor] = target
	for anchor: Vector3i in _deconstruction_previews.keys():
		var record: Dictionary = _deconstruction_previews[anchor]
		if not needed.has(anchor) or int(record.token) != int(needed[anchor].token):
			_remove_deconstruction_highlight(anchor)
	for anchor: Vector3i in needed:
		if _deconstruction_previews.has(anchor):
			continue
		var target: Dictionary = needed[anchor]
		var preview := Blocks.instantiate_preview(target.id as Blocks.BlockType)
		if preview == null:
			continue
		preview.name = "Deconstruct_%d_%d_%d" % [anchor.x, anchor.y, anchor.z]
		preview.transform = Blocks.placement_transform(target.id as Blocks.BlockType, int(target.rotation), anchor)
		_tint_deconstruction_preview(preview)
		_deconstruction_root.add_child(preview)
		_deconstruction_previews[anchor] = {"visual": preview, "token": target.token}


func _tint_deconstruction_preview(node: Node) -> void:
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		visual.material_override = _deconstruction_material
		visual.material_overlay = null
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_tint_deconstruction_preview(child)


func _remove_deconstruction_highlight(anchor: Vector3i) -> void:
	var record: Dictionary = _deconstruction_previews.get(anchor, {})
	_deconstruction_previews.erase(anchor)
	var preview := record.get("visual") as Node3D
	if is_instance_valid(preview):
		if preview.get_parent() != null:
			preview.get_parent().remove_child(preview)
		preview.queue_free()


func _clear_deconstruction_highlights() -> void:
	for anchor: Vector3i in _deconstruction_previews.keys():
		_remove_deconstruction_highlight(anchor)


func play_world_sound(sound_type: String, world_position: Vector3) -> bool:
	if not audio_feedback_enabled or _resetting_environment or not is_inside_tree():
		return false
	var audio := get_node_or_null("/root/AudioManager")
	return audio != null and audio.play_sound_3d(sound_type, world_position)


func _stop_world_audio() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.stop_all()


func spawn_voxel_feedback(cell: Vector3i, block_type: Blocks.BlockType, kind: Dust.Kind = Dust.Kind.BREAK) -> Node3D:
	var color := Blocks.terrain_color(block_type)
	if color.a == 0.0:
		color = Blocks.terrain_color(Blocks.resource_material(block_type))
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


func spawn_unit_death_feedback(unit: Node3D) -> Node3D:
	if not visual_feedback_enabled or _feedback_budget <= 0 or not is_instance_valid(_effects_root) \
			or _effects_root.get_child_count() >= max_feedback_effects \
			or not is_instance_valid(unit) or not is_ancestor_of(unit) or unit.get("_world") != self or unit.get("health") != 0:
		return null
	_feedback_budget -= 1
	var effect := preload("res://scripts/unit_death_visual.gd").new()
	_effects_root.add_child(effect)
	effect.global_transform = unit.global_transform
	effect.configure(unit)
	return effect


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
		if block_states[anchor].id == Blocks.BlockType.STOCKPILE and get_voxel_material(anchor) == Blocks.BlockType.STOCKPILE:
			cells.append(anchor)
	return cells


func _mined_material(block_type: Blocks.BlockType) -> Blocks.BlockType:
	return Blocks.BlockType.AIR if block_type == Blocks.BlockType.DIRT else Blocks.resource_material(block_type)


func _salvage_materials(state: Dictionary) -> Array[int]:
	var result: Array[int] = []
	if state.has("materials"):
		result.assign(state.materials)
	elif state.has("material"):
		if int(state.material) != Blocks.BlockType.AIR:
			result.append(int(state.material))
	elif Blocks.is_buildable(state.id as Blocks.BlockType):
		result = Blocks.build_materials(state.id as Blocks.BlockType)
	elif _mined_material(state.id as Blocks.BlockType) != Blocks.BlockType.AIR:
		result.append(_mined_material(state.id as Blocks.BlockType))
	return result


func pick_mine_cell(screen_position: Vector2) -> Vector3i:
	var cell := _pick_voxel(screen_position)
	return cell if Integrity.contains(cell) else NO_BUILD_HIT


func pick_build_cell(screen_position: Vector2) -> Vector3i:
	var cell := _pick_blueprint_cell(screen_position)
	return cell if Integrity.contains(cell) else NO_BUILD_HIT


func request_mine(cell: Vector3i) -> bool:
	return get_voxel_material(cell) != Blocks.BlockType.AIR and not is_marker_mine_protected(cell) \
		and create_quarry_marker(cell, Vector3i.ONE, false) != null


func is_crafting_station(cell: Vector3i) -> bool:
	# Projekt nie jest stacją. Rekord i fizyczna siatka muszą wskazywać gotowy pień.
	var id := get_voxel_material(cell)
	var anchor: Vector3i = _block_owners.get(cell, cell)
	return Blocks.is_functional(id) and not Blocks.craft_inputs(id).is_empty() \
		and block_states.get(anchor, {}).get("id", Blocks.BlockType.AIR) == id


func request_craft(cell: Vector3i) -> bool:
	return can_issue_orders() and _tasks.add_craft_task(cell) >= 0


func request_craft_batches(cell: Vector3i, batches: Variant = 1, recipe_key: String = "") -> int:
	return _tasks.add_craft_batches(cell, batches, recipe_key) if can_issue_orders() else 0


func complete_craft(cell: Vector3i, worker: Node3D, task_id: int) -> bool:
	# Jedna transakcja bez await: sprawdzenie, zużycie składników i fizyczne
	# utworzenie wyników. Ponowne wywołanie nic nie tworzy.
	if not can_issue_orders() or not is_crafting_station(cell) \
			or not is_instance_valid(worker) or worker.get("_world") != self:
		return false
	var task: Dictionary = worker.current_task
	var station_id := get_voxel_material(cell)
	var recipe_key := str(task.get("recipe_key", ""))
	var output := Blocks.craft_output_material(station_id, recipe_key)
	var count := Blocks.craft_output_count(station_id, recipe_key)
	if output == Blocks.BlockType.AIR or count <= 0:
		return false
	var expected_type := TaskManager.TaskType.CRAFT_SWORD if output == Blocks.BlockType.SWORD else TaskManager.TaskType.CRAFT_PLANKS
	if not worker.is_alive() or worker.role != WorkerAI.Role.CIVILIAN \
			or worker.state != WorkerAI.State.WORKING or worker.is_moving or not worker._at_anchor \
			or not worker._craft_work_complete(station_id, recipe_key) \
			or task.get("id", -1) != task_id or task.get("type", -1) != expected_type \
			or task.get("target_cell", NO_BUILD_HIT) != cell \
			or not _tasks.resources_ready(task_id, worker.get_instance_id(), worker.carried_material) or not worker._can_work_here():
		return false
	var positions := _craft_output_positions(cell, count, output)
	if positions.size() != count:
		return false # Brak miejsca nie zużywa żadnego składnika.
	if not _tasks.consume_resources(task_id, worker.get_instance_id(), worker.carried_material):
		return false
	worker.carried_material = Blocks.BlockType.AIR
	for point: Vector3 in positions:
		spawn_debris(output, point)
	if output in [Blocks.BlockType.SWORD, Blocks.BlockType.WOOD_PLANK]:
		record_tutorial_goal(worker, TutorialProgress.Goal.SWORD if output == Blocks.BlockType.SWORD else TutorialProgress.Goal.PLANK)
	# tasks_changed może synchronicznie wywołać auto-crafting. Wyniki muszą
	# już istnieć, zanim kolejka przestanie liczyć tę recepturę jako obietnicę.
	_tasks.complete_task(task_id, worker.get_instance_id())
	return true


func _craft_output_positions(cell: Vector3i, count: int = 2, material_id: Blocks.BlockType = Blocks.BlockType.WOOD_PLANK, reserved: Array[AABB] = []) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var bounds: Array[AABB] = reserved.duplicate()
	var resource_shape := Blocks.resource_shape(material_id) as BoxShape3D
	var half_size: Vector3 = resource_shape.size * 0.5 + Vector3.ONE * 0.01
	var seen: Dictionary = {}
	var state := get_block_state(cell)
	# Wyniki odkładamy przy całym obwodzie edytowalnej stacji, z uwzględnieniem
	# rozmiaru surowca. Obrys nie musi mieć dostępu od strony swojej kotwicy.
	for occupied: Vector3i in _footprint(state.anchor, state.id as Blocks.BlockType, state.rotation):
		for direction: Vector3i in VoxelPathfinder.CARDINAL:
			for dy in [-1, 0]:
				var support: Vector3i = occupied + direction + Vector3i.UP * dy
				if seen.has(support):
					continue
				seen[support] = true
				if not _pathfinder.is_walkable(support) or get_voxel_material(support) == Blocks.BlockType.STOCKPILE:
					continue
				for side in [-0.23, 0.23]:
					var point := _pathfinder.surface_position(support) + Vector3(side, maxf(0.25, half_size.y + 0.05), 0)
					var box := AABB(point - half_size, half_size * 2.0)
					if _warehouse._overlaps_voxels(point, pending_voxels) \
							or _cell_contains_worker(Vector3i(point.floor())):
						continue
					var blocked := false
					for previous: AABB in bounds:
						blocked = blocked or box.intersects(previous)
					for body: Node3D in _debris_root.get_children():
						if body.picked_up or body.is_queued_for_deletion():
							continue
						var half := _warehouse._body_half_extents(body)
						var body_bounds := AABB(to_local(body.global_position) - half, half * 2.0)
						blocked = blocked or box.intersects(body_bounds.grow(0.02))
					if blocked:
						continue
					positions.append(to_global(point))
					bounds.append(box)
					if positions.size() == count:
						return positions
	return []


func can_issue_orders() -> bool:
	if _world_loading or _generation_active:
		return false
	if game_session.active and game_session.status != GameSession.Status.RUNNING:
		return false
	if is_inside_tree() and get_tree().paused:
		return false
	return preset not in [4, 5, 7] or _crystal.is_alive()


func is_world_loading() -> bool:
	return _world_loading or _generation_active or _initial_generation_pending


func _suspend_loading_node(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var instance_id := node.get_instance_id()
	if not _loading_modes.has(instance_id):
		_loading_modes[instance_id] = {"node": node, "mode": node.process_mode}
	node.process_mode = Node.PROCESS_MODE_DISABLED


func _begin_world_loading() -> void:
	_world_loading = true
	_loading_release_frame = -1
	_loading_total_chunks = 0
	# Do not pause SceneTree: the main-thread upload pump must keep running.
	# Disabling CharacterBody scripts also prevents gravity before their floor exists.
	for node: Node in [_tasks, _warehouse, _crystal, _spawner, _enemies, _rack,
			get_node_or_null("../CameraBase")]:
		_suspend_loading_node(node)
	for worker: WorkerAI in get_workers(false):
		_suspend_loading_node(worker)
	var controller := get_node_or_null("../PlayerController")
	if controller != null and controller.has_method("suspend_player_input"):
		controller.suspend_player_input()
	_create_loading_overlay()
	_loading_overlay.show()
	_update_loading_status()


func _create_loading_overlay() -> void:
	if is_instance_valid(_loading_overlay):
		return
	_loading_overlay = CanvasLayer.new()
	_loading_overlay.name = "WorldLoadingOverlay"
	_loading_overlay.layer = 100
	_loading_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_loading_overlay)
	var overlay := Control.new()
	overlay.name = "Overlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.04, 0.9)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 420.0
	content.add_theme_constant_override("separation", 18)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(content)
	var title := Label.new()
	title.text = "Tworzenie wyspy…"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("f2cf58"))
	content.add_child(title)
	_loading_caption = Label.new()
	_loading_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_loading_caption)
	_loading_progress = ProgressBar.new()
	_loading_progress.custom_minimum_size.y = 18.0
	_loading_progress.show_percentage = false
	content.add_child(_loading_progress)


func _update_loading_status() -> void:
	if not _world_loading or not is_instance_valid(_loading_caption):
		return
	var applied := _chunk_applied.size() - int(_chunk_applied.has(PENDING_PREVIEW_KEY))
	_loading_caption.text = "Przygotowywanie terenu: %d / %d" % [applied, _loading_total_chunks]
	_loading_progress.value = 100.0 * applied / maxi(1, _loading_total_chunks)


func _poll_world_loading() -> void:
	if not _world_loading:
		return
	_update_loading_status()
	if is_chunk_update_pending(false):
		_loading_release_frame = -1
		return
	# Two physics synchronization boundaries after the final RID upload prevent
	# a newly enabled worker from falling through a shape still queued for Jolt.
	if _loading_release_frame < 0:
		_loading_release_frame = Engine.get_physics_frames() + 2
	elif Engine.get_physics_frames() >= _loading_release_frame:
		_finish_world_loading()


func _cancel_world_loading() -> void:
	_world_loading = false
	_loading_release_frame = -1
	for record: Dictionary in _loading_modes.values():
		# A reset may free old workers, and scene teardown may free siblings
		# before World exits. Check the stored handle before assigning a Node.
		if is_instance_valid(record.node):
			var node: Node = record.node
			node.process_mode = record.mode
	_loading_modes.clear()
	if is_instance_valid(_loading_overlay):
		_loading_overlay.hide()


func _finish_world_loading() -> void:
	if not _world_loading:
		return
	_cancel_world_loading()
	_show_worker_status("Wyspa gotowa · 4 cywilów · wydobądź kamień i zetnij drzewa.")
	world_ready.emit()


func request_blueprint(cell: Vector3i, block_type: Blocks.BlockType, rotation: int = 0) -> bool:
	return place_blueprint(cell, block_type, rotation)


func request_quarry(anchor: Vector3i, size: Vector3i) -> int:
	var marker := create_quarry_marker(anchor, size)
	if marker == null:
		return 0
	var targets: Dictionary = {}
	for y in range(marker.anchor.y, marker.anchor.y - marker.volume.y, -1):
		for z in range(marker.anchor.z, marker.anchor.z + marker.volume.z):
			for x in range(marker.anchor.x, marker.anchor.x + marker.volume.x):
				if get_voxel_material(Vector3i(x, y, z)) != Blocks.BlockType.AIR:
					var target: Vector3i = get_block_state(Vector3i(x, y, z)).anchor
					if not marker.is_mine_target_protected(target):
						targets[target] = true
	return targets.size() # Liczba logicznych bloków, bez kolejki luźnych MINE.


func create_quarry_marker(anchor: Vector3i, size: Vector3i, preserve_stairs: bool = true) -> TaskMarker3D:
	if not can_issue_orders() or not Integrity.contains(anchor) or size.x < 1 or size.y < 1 or size.z < 1:
		return null
	return _spawn_quarry_marker(anchor, size, preserve_stairs)


func _spawn_quarry_marker(anchor: Vector3i, size: Vector3i, preserve_stairs: bool = true, kind: TaskMarker3D.TaskType = TaskMarker3D.TaskType.QUARRY) -> TaskMarker3D:
	var marker := TaskMarkerScene.instantiate() as TaskMarker3D
	_markers_root.add_child(marker)
	marker.configure(self, _tasks, anchor, size, preserve_stairs, kind)
	return marker


func get_task_markers() -> Array[TaskMarker3D]:
	return _tasks.get_markers()


func is_marker_mine_protected(cell: Vector3i) -> bool:
	# Kopanie usuwa cały prefab. Także inna, nakładająca się flaga musi
	# respektować każdą chronioną komórkę w jego obrysie.
	var markers := get_task_markers()
	for occupied in get_block_cells(cell):
		for marker in markers:
			if marker.is_stair_block(occupied):
				return true
	return false


func _clear_task_markers() -> void:
	_marker_mine_orders.clear()
	for marker in _markers_root.get_children():
		marker.free() # Reset usuwa encje; nie tworzy refundów ze starego świata.


func pick_task_marker(screen: Vector2) -> TaskMarker3D:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin,
		origin + camera.project_ray_normal(screen) * 500.0, 1 | 2 | 8 | 16 | 32)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") as TaskMarker3D


func pick_marker_ground_cell(screen: Vector2) -> Vector3i:
	var cell := pick_mine_cell(screen)
	if cell != NO_BUILD_HIT:
		return cell
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return NO_BUILD_HIT
	var origin := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin,
		origin + camera.project_ray_normal(screen) * 500.0, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return NO_BUILD_HIT
	cell = Vector3i(to_local(hit.position - hit.normal * 0.001).floor())
	cell.y = maxi(0, cell.y)
	return cell if Integrity.contains(cell) else NO_BUILD_HIT


func request_marker_mine(cell: Vector3i, worker: WorkerAI, marker: TaskMarker3D, task_id: int) -> bool:
	if not can_issue_orders() or not is_instance_valid(worker) or not is_instance_valid(marker) \
			or not marker.work_enabled or marker not in get_task_markers() or not _tasks.owns_task(task_id, worker.get_instance_id()) \
			or not worker.is_waiting_marker_drop(marker, marker.revision, task_id):
		return false
	var matched := false
	for task: Dictionary in _tasks.tasks:
		if task.id == task_id and task.type == TaskManager.TaskType.MINE and task.target_cell == cell \
				and _tasks.get_marker_for_task(task) == marker and task.marker_revision == marker.revision:
			matched = true
			break
	if not matched or worker.get("_world") != self:
		return false
	if is_marker_mine_protected(cell):
		return false
	for order in _marker_mine_orders:
		if order.task_id == task_id:
			return true # Powtórzone potwierdzenie nie zamyka biletu przed dropem.
	_marker_mine_orders.append({"cell": cell, "worker": weakref(worker), "marker": weakref(marker),
		"revision": marker.revision, "task_id": task_id})
	return true


func _marker_order_valid(order: Dictionary) -> bool:
	var worker := (order.worker as WeakRef).get_ref() as WorkerAI
	var marker := (order.marker as WeakRef).get_ref() as TaskMarker3D
	return is_instance_valid(worker) and is_instance_valid(marker) \
		and worker.is_waiting_marker_drop(marker, order.revision, order.task_id)


func _apply_marker_mine_orders(changed: Array[Vector3i], mined: Array[Dictionary]) -> void:
	var orders := _marker_mine_orders.duplicate()
	_marker_mine_orders.clear()
	for order: Dictionary in orders:
		if not _marker_order_valid(order):
			continue # Przesunięta flaga nigdy nie wykopie starego celu.
		var order_marker := (order.marker as WeakRef).get_ref() as TaskMarker3D
		if not order_marker.work_enabled:
			_marker_mine_orders.append(order)
			continue # Potwierdzony cel czeka na wznowienie, bez nowego dropu.
		var batch: Dictionary = order.duplicate()
		batch.remaining = 0
		var worker := (order.worker as WeakRef).get_ref() as WorkerAI
		if is_marker_mine_protected(order.cell) or not _tasks.owns_task(order.task_id, worker.get_instance_id()):
			_tasks.release_task(order.task_id, worker.get_instance_id())
			_finish_marker_batch(batch) # Nowa flaga mogła właśnie chronić ten blok.
			continue
		var drops: Array[Dictionary] = []
		_remove_block(order.cell, changed, drops)
		for item in drops:
			if item.material != Blocks.BlockType.AIR:
				batch.remaining += 1
		for item in drops:
			item.marker_batch = batch
			mined.append(item)
		if batch.remaining == 0:
			_finish_marker_batch(batch) # Ziemia / już usunięty cel nie gubi górnika.


func _on_marker_drop_spawned(body: DebrisBlock, batch: Dictionary) -> void:
	if _marker_order_valid(batch):
		var worker := (batch.worker as WeakRef).get_ref() as WorkerAI
		var marker := (batch.marker as WeakRef).get_ref() as TaskMarker3D
		_tasks.register_marker_drop(worker, marker, body)
	batch.remaining -= 1
	if batch.remaining <= 0:
		_finish_marker_batch(batch)


func _finish_marker_batch(batch: Dictionary) -> void:
	if _marker_order_valid(batch):
		var worker := (batch.worker as WeakRef).get_ref() as WorkerAI
		var marker := (batch.marker as WeakRef).get_ref() as TaskMarker3D
		worker.on_marker_mining_finished(marker, batch.revision, batch.task_id)

func complete_marker_chop(worker: WorkerAI, marker: TaskMarker3D, task: Dictionary) -> bool:
	var tree := _tasks.get_tree_target(task) as TreeEntity
	if not can_issue_orders() or tree == null or marker == null or marker.task_type != TaskMarker3D.TaskType.FORESTRY \
		or not marker.work_enabled or not marker.is_assigned(worker) or task.marker_revision != marker.revision \
		or tree not in marker.zone_trees() or not _tasks.owns_task(task.id, worker.get_instance_id()) \
		or _entity_registry.next_id + TreeEntity.LOG_COUNT > _entity_registry.MAX_ID:
		return false
	# Rejestracja odbywa się w callbacku aktywacji także przy pełnej puli.
	var batch := {"worker": weakref(worker), "marker": weakref(marker), "revision": marker.revision,
		"task_id": task.id, "remaining": TreeEntity.LOG_COUNT}
	_tasks.begin_marker_drop_wait(worker, marker)
	worker._marker_revision = marker.revision
	worker._marker_mine_task_id = task.id
	worker._marker_spawn_pending = true
	worker.state = WorkerAI.State.MARKER_WAITING
	worker.current_task = {}
	return tree.chop(func(body: DebrisBlock): _on_marker_drop_spawned(body, batch))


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
	# Jeden BFS obejmuje pionowe kolumny, poziome mosty i całe prefaby.
	# Po zerwaniu ostatniego realnego połączenia cykl duchów nie może sam
	# utrzymywać się w powietrzu. Wynik nie zależy od kolejności słownika.
	var rooted_blueprints := _rooted_blueprint_cells()
	var removed: Array[Vector3i] = []
	for anchor: Vector3i in blueprint_states.keys():
		var state: Dictionary = blueprint_states[anchor]
		var cells := _footprint(anchor, state.id as Blocks.BlockType, int(state.rotation))
		if cells.is_empty() or not rooted_blueprints.has(cells[0]):
			removed.append(anchor)
			_erase_blueprint(anchor)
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
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = Blocks.create_mesh(Blocks.BlockType.STONE) # Authored prefab geometry.
	instances.custom_aabb = AABB(Vector3.ZERO, Vector3(DIMENSIONS))
	_blueprint_mesh.multimesh = instances
	_blueprint_mesh.material_override = material
	_blueprint_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _rebuild_blueprints() -> void:
	# Retain the cube MultiMesh; group other plans by type with rotated instances.
	var cubes: Array[Vector3i] = []
	var groups: Dictionary = {}
	for anchor: Vector3i in blueprint_states:
		var state: Dictionary = blueprint_states[anchor]
		if state.id == Blocks.BlockType.STONE:
			cubes.append(anchor)
		else:
			if not groups.has(state.id):
				groups[state.id] = []
			groups[state.id].append(Blocks.placement_transform(state.id as Blocks.BlockType, state.rotation, anchor))
	_blueprint_mesh.multimesh.instance_count = cubes.size()
	for i in range(cubes.size()):
		_blueprint_mesh.multimesh.set_instance_transform(i,
			Blocks.placement_transform(Blocks.BlockType.STONE, int(blueprint_states[cubes[i]].rotation), cubes[i]))
	for child in _blueprint_mesh.get_children():
		child.free()
	for stored_id: int in groups:
		var block_type := stored_id as Blocks.BlockType
		var group := MultiMeshInstance3D.new()
		group.name = "Type%d" % block_type
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.material_override = _ghost_material
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = _special_mesh(block_type)
		instances.instance_count = groups[block_type].size()
		for i in range(instances.instance_count):
			instances.set_instance_transform(i, groups[block_type][i])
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
		if Integrity.contains(cell) and (get_voxel_material(cell) != Blocks.BlockType.AIR or has_blueprint(cell)):
			# Trafienie z kandydatem poza chunkiem nadal zasłania dalsze podłoże.
			var block_type := get_voxel_material(cell)
			var state := get_block_state(cell)
			if block_type == Blocks.BlockType.AIR:
				block_type = _sample(blueprints_voxels, cell)
				state = get_blueprint_state(cell)
			if block_type in [Blocks.BlockType.STAIRS, Blocks.BlockType.STOCKPILE]:
				var face := _trace_shaped_face(cell, block_type, int(state.get("rotation", 0)), origin, direction, max_distance)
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


func _trace_shaped_face(cell: Vector3i, block_type: Blocks.BlockType, rotation: int, origin: Vector3, direction: Vector3, max_distance: float) -> Vector3i:
	# A grid cell does not fill the missing half above the lower stair tread.
	var transform := Blocks.placement_transform(block_type, rotation, cell)
	var local_origin := transform.affine_inverse() * origin
	var local_direction := transform.basis.inverse() * direction
	var nearest := INF
	var face := NO_BUILD_HIT
	for box in Blocks.geometry_boxes(block_type):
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


func _rebuild_static(changed_cells: Array[Vector3i] = []) -> void:
	map_geometry_changed.emit(changed_cells)
	_sync_functional_blocks()
	if preset == 7:
		# Jedna globalna siatka, lokalne meshe i kolidery. Powierzchnia na
		# granicy czyta sąsiada z voxels, więc nie tworzy ukrytych ścian.
		_mesh.mesh = null
		_shape.shape = null
		_rebuild_render_chunks(changed_cells)
		return
	_cancel_chunk_updates()
	_free_render_chunks()
	last_updated_render_chunks = 1
	var generated := ChunkMesher.build(voxels, _snapshot_rotations(false), _snapshot_special_arrays())
	_mesh.mesh = _mesh_from_surfaces(generated.surfaces)
	if generated.faces.is_empty():
		_shape.shape = null
	else:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(generated.faces)
		_shape.shape = shape


func _rebuild_render_chunks(changed_cells: Array[Vector3i]) -> void:
	var started := Time.get_ticks_usec()
	var dirty: Dictionary = {}
	if changed_cells.is_empty():
		for y in range(0, SIZE_Y, RENDER_CHUNK_SIZE):
			for z in range(0, SIZE_Z, RENDER_CHUNK_SIZE):
				for x in range(0, SIZE_X, RENDER_CHUNK_SIZE):
					dirty[Vector3i(x, y, z) / RENDER_CHUNK_SIZE] = true
	else:
		for cell in changed_cells:
			if Integrity.contains(cell):
				dirty[cell / RENDER_CHUNK_SIZE] = true
			for direction: Vector3i in Integrity.NEIGHBORS:
				var neighbor := cell + direction
				if Integrity.contains(neighbor):
					dirty[neighbor / RENDER_CHUNK_SIZE] = true
	last_updated_render_chunks = dirty.size()
	# Initial monumental terrain uses the same background queue as edits.
	# Restore and explicit test fixtures keep their synchronous collision barrier.
	if (changed_cells.is_empty() and not _world_loading) or not threaded_chunk_updates:
		for key: Vector3i in _chunk_dirty:
			if key != PENDING_PREVIEW_KEY:
				dirty[key] = true
		for key: Vector3i in _chunk_jobs:
			if key != PENDING_PREVIEW_KEY:
				dirty[key] = true
		for key: Vector3i in _chunk_uploads:
			if key != PENDING_PREVIEW_KEY:
				dirty[key] = true
		_cancel_chunk_updates()
		var rotations := _snapshot_rotations(false)
		for key: Vector3i in dirty:
			var region := _chunk_region(key)
			_apply_chunk_geometry(key, ChunkMesher.build(voxels, rotations,
				_snapshot_special_arrays(), region.from, region.to))
			_chunk_revisions[key] = 1
			_chunk_applied[key] = 1
	else:
		if changed_cells.is_empty():
			_cancel_chunk_updates()
			_loading_total_chunks = dirty.size()
		for key: Vector3i in dirty:
			_queue_chunk_key(key)
		_kick_chunk_jobs()
	last_chunk_enqueue_usec = Time.get_ticks_usec() - started


func _chunk_region(key: Vector3i) -> Dictionary:
	var start := key * RENDER_CHUNK_SIZE
	return {"from": start, "to": (start + Vector3i.ONE * RENDER_CHUNK_SIZE).min(DIMENSIONS)}


func _snapshot_special_arrays() -> Dictionary:
	if _catalog_revision != Blocks.registry_revision:
		_special_arrays = Blocks.snapshot_mesher_definitions()
		_special_meshes.clear()
		_catalog_revision = Blocks.registry_revision
	return _special_arrays.duplicate() # Nigdy nie mutujemy tablic źródłowych.


func _snapshot_rotations(pending: bool) -> Dictionary:
	if pending:
		var fragments := _pending_rotations.duplicate()
		# Ten bufor jest opróżniany pojedynczymi komórkami. Całego prefabu
		# nie powielamy na każdym fragmencie ani po usunięciu jego kotwicy.
		fragments["__fragments"] = true
		return fragments
	var rotations: Dictionary = {}
	var owners: Dictionary = {}
	var definitions := _snapshot_special_arrays()
	for anchor: Vector3i in block_states:
		var state: Dictionary = block_states[anchor]
		if not bool(definitions.get(state.id, {}).get("greedy_cube", false)):
			rotations[anchor] = state.rotation
			for occupied: Vector3i in _footprint(anchor, state.id as Blocks.BlockType, state.rotation):
				owners[Integrity.index_of(occupied)] = anchor
	rotations["__owners"] = owners # Deduplicate authored multi-cell special geometry.
	return rotations


func _queue_chunk_key(key: Vector3i) -> void:
	_chunk_revisions[key] = int(_chunk_revisions.get(key, 0)) + 1
	_chunk_dirty[key] = true # Wiele edycji zastępuje jedno oczekujące zlecenie.


func _kick_chunk_jobs() -> void:
	for key: Vector3i in _chunk_dirty.keys():
		if _chunk_jobs.size() + _retired_chunk_jobs.size() >= max_chunk_jobs:
			break
		if _chunk_jobs.has(key) or _chunk_uploads.has(key):
			continue
		var job := ChunkJob.new()
		job.data = pending_voxels.duplicate() if key == PENDING_PREVIEW_KEY else voxels.duplicate()
		job.rotations = _snapshot_rotations(key == PENDING_PREVIEW_KEY)
		job.special_arrays = _snapshot_special_arrays()
		job.render_only = key == PENDING_PREVIEW_KEY
		if not job.render_only:
			var region := _chunk_region(key)
			job.region_from = region.from
			job.region_to = region.to
		var task_id := WorkerThreadPool.add_task(job.run, false, "Voxel geometry")
		_chunk_jobs[key] = {"id": task_id, "job": job, "epoch": _chunk_epoch,
			"revision": _chunk_revisions[key]}
		_chunk_dirty.erase(key)
		chunk_jobs_started += 1
		max_observed_chunk_jobs = maxi(max_observed_chunk_jobs, _chunk_jobs.size() + _retired_chunk_jobs.size())


func _process(_delta: float) -> void:
	if _generation_active:
		_poll_world_generation()
		return
	if get_tree().paused:
		return
	_reap_retired_integrity_jobs()
	_kick_integrity_job()
	_poll_integrity_job()
	_reap_retired_chunk_jobs()
	var uploads := 0
	for key: Vector3i in _chunk_jobs.keys():
		var record: Dictionary = _chunk_jobs[key]
		if not WorkerThreadPool.is_task_completed(record.id):
			continue # Brak blokującego wait w zwykłej klatce.
		if record.epoch == _chunk_epoch and record.revision == _chunk_revisions.get(key, -1) \
				and (uploads >= mini(chunk_uploads_per_frame, 1) \
				or _last_chunk_upload_frame == Engine.get_physics_frames()):
			continue
		WorkerThreadPool.wait_for_task_completion(record.id) # Już zakończony task: zwolnienie metadanych.
		_chunk_jobs.erase(key)
		if record.epoch != _chunk_epoch or record.revision != _chunk_revisions.get(key, -1):
			chunk_discarded_results += 1
			continue
		last_chunk_worker_usec = record.job.elapsed_usec
		record.result = record.job.take_result()
		_chunk_uploads[key] = record
		# Bez V-Sync wiele render frames może poprzedzać jeden physics sync.
		# Limit obejmuje ten krok fizyki, nie tylko pojedyncze wywołanie _process.
		_last_chunk_upload_frame = Engine.get_physics_frames()
		_apply_chunk_result.call_deferred(key, record.epoch, record.revision)
		uploads += 1
	_kick_chunk_jobs()
	_poll_world_loading()


func _apply_chunk_result(key: Vector3i, epoch: int, revision: int) -> void:
	var record: Dictionary = _chunk_uploads.get(key, {})
	if record.is_empty() or record.epoch != epoch or record.revision != revision:
		return
	_chunk_uploads.erase(key)
	if epoch != _chunk_epoch or revision != _chunk_revisions.get(key, -1):
		chunk_discarded_results += 1
		return
	var started := Time.get_ticks_usec()
	if key == PENDING_PREVIEW_KEY:
		_waiting_mesh.mesh = _mesh_from_surfaces(record.result.surfaces)
	else:
		_apply_chunk_geometry(key, record.result)
	_chunk_applied[key] = revision
	last_chunk_upload_usec = Time.get_ticks_usec() - started


func _apply_chunk_geometry(key: Vector3i, generated: Dictionary) -> void:
	# TYLKO main thread. RID omija CollisionShape/Shape Resource, ale Jolt
	# nadal buduje BVH. Nigdy nie wywołuj shape_set_data z zadania WorkerPool.
	var surfaces: Array = generated.surfaces
	if surfaces.is_empty() and not _render_chunks.has(key):
		return
	if not _render_chunks.has(key):
		var chunk := Node3D.new()
		chunk.name = "RenderChunk_%d_%d_%d" % [key.x, key.y, key.z]
		$Chunk.add_child(chunk)
		var visual := MeshInstance3D.new()
		chunk.add_child(visual)
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_layer(body, _shape.get_parent().collision_layer)
		PhysicsServer3D.body_set_collision_mask(body, _shape.get_parent().collision_mask)
		PhysicsServer3D.body_attach_object_instance_id(body, chunk.get_instance_id())
		PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
		PhysicsServer3D.body_set_space(body, get_world_3d().space)
		_render_chunks[key] = {"root": chunk, "mesh": visual, "body_rid": body,
			"shape_rid": RID(), "faces": PackedVector3Array()}
	var record: Dictionary = _render_chunks[key]
	record.mesh.mesh = _mesh_from_surfaces(surfaces)
	# Wczytanie/transformacja świata musi działać także przy identycznych faces.
	PhysicsServer3D.body_set_state(record.body_rid, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	var faces: PackedVector3Array = generated.faces
	if faces == record.faces:
		collision_unchanged_count += 1
		last_collision_upload_usec = 0
		return # Kolor albo sąsiedni chunk nie wymaga nowego BVH.
	var collision_started := Time.get_ticks_usec()
	var previous: RID = record.shape_rid
	if faces.is_empty():
		PhysicsServer3D.body_clear_shapes(record.body_rid)
		record.shape_rid = RID()
	else:
		var next := PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(next, {"faces": faces, "backface_collision": false})
		if previous.is_valid():
			PhysicsServer3D.body_set_shape(record.body_rid, 0, next)
		else:
			PhysicsServer3D.body_add_shape(record.body_rid, next)
		record.shape_rid = next
	if previous.is_valid():
		PhysicsServer3D.free_rid(previous)
	record.faces = faces # PackedArray jest współdzielona tylko do odczytu.
	collision_upload_count += 1
	# To czas wysłania do serwera, NIE pełny koszt BVH następnego kroku Jolta.
	last_collision_upload_usec = Time.get_ticks_usec() - collision_started


func _free_render_chunks(remove_nodes: bool = true) -> void:
	for record: Dictionary in _render_chunks.values():
		var body: RID = record.body_rid
		if body.is_valid():
			PhysicsServer3D.body_set_space(body, RID())
			PhysicsServer3D.body_clear_shapes(body)
			PhysicsServer3D.free_rid(body)
			record.body_rid = RID()
		var shape: RID = record.shape_rid
		if shape.is_valid():
			PhysicsServer3D.free_rid(shape)
			record.shape_rid = RID()
		if remove_nodes and is_instance_valid(record.root):
			record.root.free()
	_render_chunks.clear()


func _mesh_from_surfaces(surfaces: Array) -> ArrayMesh:
	if surfaces.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for surface: Dictionary in surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.arrays)
		var material: Material = Blocks.mesh_material(surface.block_id as Blocks.BlockType, surface.material_index) \
			if surface.has("block_id") else Blocks.terrain_material(surface.material as Blocks.BlockType)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


func is_chunk_update_pending(include_preview: bool = true) -> bool:
	if _integrity_requested or not _integrity_job.is_empty() or not _integrity_upload.is_empty():
		return true
	for queue: Dictionary in [_chunk_dirty, _chunk_jobs, _chunk_uploads]:
		for key: Vector3i in queue:
			if include_preview or key != PENDING_PREVIEW_KEY:
				return true
	return false # Podgląd oczekujących brył nie blokuje fizycznego gruzu.


func _cancel_chunk_updates(discard_drops: bool = false) -> void:
	_chunk_epoch += 1
	_last_chunk_upload_frame = -1
	for record: Dictionary in _chunk_jobs.values():
		_retired_chunk_jobs.append(record)
	_chunk_jobs.clear()
	_chunk_dirty.clear()
	_chunk_uploads.clear()
	_chunk_revisions.clear()
	_chunk_applied.clear()
	if discard_drops:
		_cancel_integrity_updates()
		_deferred_mined.clear()


func _reap_retired_chunk_jobs() -> void:
	for index in range(_retired_chunk_jobs.size() - 1, -1, -1):
		var record: Dictionary = _retired_chunk_jobs[index]
		if WorkerThreadPool.is_task_completed(record.id):
			WorkerThreadPool.wait_for_task_completion(record.id)
			_retired_chunk_jobs.remove_at(index)


func flush_chunk_updates() -> void:
	# Wyłącznie kontrolowana bariera narzędzi/testów. Nie wywołuj per physics tick.
	for record: Dictionary in _retired_integrity_jobs:
		WorkerThreadPool.wait_for_task_completion(record.id)
	_retired_integrity_jobs.clear()
	for record: Dictionary in _retired_chunk_jobs:
		WorkerThreadPool.wait_for_task_completion(record.id)
	_retired_chunk_jobs.clear()
	while is_chunk_update_pending():
		_kick_integrity_job()
		if not _integrity_job.is_empty():
			WorkerThreadPool.wait_for_task_completion(_integrity_job.id)
			_collect_integrity_result()
		if not _integrity_upload.is_empty():
			_apply_integrity_result(_integrity_upload.epoch, _integrity_upload.revision)
		_kick_chunk_jobs()
		for key: Vector3i in _chunk_jobs.keys():
			var record: Dictionary = _chunk_jobs[key]
			WorkerThreadPool.wait_for_task_completion(record.id)
			_chunk_jobs.erase(key)
			if record.epoch != _chunk_epoch or record.revision != _chunk_revisions.get(key, -1):
				chunk_discarded_results += 1
				continue
			record.result = record.job.take_result()
			_chunk_uploads[key] = record
		for key: Vector3i in _chunk_uploads.keys():
			var record: Dictionary = _chunk_uploads[key]
			_apply_chunk_result(key, record.epoch, record.revision)
	_pathfinder.flush_updates()
	# Explicit tools/tests already chose a blocking geometry barrier.
	# Normal startup instead waits for the two non-blocking physics boundaries.
	_finish_world_loading()


func _exit_tree() -> void:
	_cancel_world_loading()
	_cancel_world_generation()
	_stop_world_audio()
	# Żadnych callbacków do usuniętej sceny. Pozostaje najwyżej mała pula jobów.
	if not _integrity_job.is_empty():
		WorkerThreadPool.wait_for_task_completion(_integrity_job.id)
	for record: Dictionary in _retired_integrity_jobs:
		WorkerThreadPool.wait_for_task_completion(record.id)
	_integrity_job = {}
	_integrity_upload = {}
	_retired_integrity_jobs.clear()
	for record: Dictionary in _chunk_jobs.values():
		WorkerThreadPool.wait_for_task_completion(record.id)
	for record: Dictionary in _retired_chunk_jobs:
		WorkerThreadPool.wait_for_task_completion(record.id)
	_chunk_jobs.clear()
	_retired_chunk_jobs.clear()
	_chunk_uploads.clear()
	# PhysicsServer nie zwalnia samodzielnie RIDów utworzonych poza SceneTree.
	_free_render_chunks(false)


func _rebuild_pending_mesh() -> void:
	if not threaded_chunk_updates or preset != 7:
		_waiting_mesh.mesh = _build_mesh(pending_voxels) if not _pending.is_empty() else null
		return
	_queue_chunk_key(PENDING_PREVIEW_KEY)
	if _pending.is_empty():
		# Pusty podgląd unieważnia stary job bez ponownego skanowania 1 MiB.
		_waiting_mesh.mesh = null
		_chunk_dirty.erase(PENDING_PREVIEW_KEY)
		_chunk_applied[PENDING_PREVIEW_KEY] = _chunk_revisions[PENDING_PREVIEW_KEY]
	else:
		_kick_chunk_jobs()

func _sample(data: PackedByteArray, p: Vector3i) -> Blocks.BlockType:
	return (data[Integrity.index_of(p)] as Blocks.BlockType) if Integrity.contains(p) else Blocks.BlockType.AIR


func _build_mesh(data: PackedByteArray, for_collision: bool = false,
		region_from := Vector3i.ZERO, region_to := DIMENSIONS) -> ArrayMesh:
	# Synchronous helper dla inicjalizacji/legacy oraz narzędzi. Aktualizacje
	# chunków w grze wywołują czysty mesher przez WorkerThreadPool.
	return _mesh_from_surfaces(ChunkMesher.build_arrays(data,
		_snapshot_rotations(data == pending_voxels), _snapshot_special_arrays(),
		for_collision, region_from, region_to))

func _cube_sample(data: PackedByteArray, cell: Vector3i, for_collision: bool = false) -> Blocks.BlockType:
	var block_type := _sample(data, cell)
	var entry: Dictionary = _snapshot_special_arrays().get(block_type, {})
	return Blocks.BlockType.AIR if not entry.is_empty() and (entry.is_functional or not entry.greedy_cube) else block_type


func _special_mesh(block_type: Blocks.BlockType) -> ArrayMesh:
	if not _special_meshes.has(block_type):
		_special_meshes[block_type] = Blocks.create_mesh(block_type)
	return _special_meshes[block_type]


func _rack_occupies(cell: Vector3i) -> bool:
	# Built racks already occupy the voxel grid; only legacy props extend above it.
	return _rack.occupies(cell)


func _sync_functional_blocks() -> void:
	_sync_prefab_entities()
	_warehouse.set_stockpile_cells(get_stockpile_cells())
	var needed: Dictionary = {}
	for anchor: Vector3i in block_states:
		if block_states[anchor].id == Blocks.BlockType.WEAPON_RACK and get_voxel_material(anchor) == Blocks.BlockType.WEAPON_RACK:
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


func get_functional_entity(cell: Vector3i) -> Node3D:
	var anchor: Vector3i = _block_owners.get(cell, cell)
	return _functional_entities.get(anchor) as Node3D


func _sync_prefab_entities() -> void:
	if not is_instance_valid(_functional_root):
		return
	var needed: Dictionary = {}
	for anchor: Vector3i in block_states:
		var state: Dictionary = block_states[anchor]
		if Blocks.is_functional(state.id as Blocks.BlockType) and get_voxel_material(anchor) == state.id:
			needed[anchor] = state
	for anchor: Vector3i in _functional_entities.keys():
		var instance := _functional_entities[anchor] as Node3D
		if not needed.has(anchor) or not is_instance_valid(instance) \
				or instance.get_meta("block_id", -1) != int(needed[anchor].id) \
				or instance.get_meta("rotation", -1) != int(needed[anchor].rotation):
			_remove_functional_entity(anchor)
	for anchor: Vector3i in needed:
		if _functional_entities.has(anchor):
			continue
		var state: Dictionary = needed[anchor]
		var scene := Blocks.get_scene(state.id as Blocks.BlockType)
		var instance := scene.instantiate() as Node3D
		instance.name = "Block%d_%d_%d_%d" % [state.id, anchor.x, anchor.y, anchor.z]
		var offset: Vector3 = Blocks.definition(state.id as Blocks.BlockType).anchor_offset
		instance.transform = Blocks.placement_transform(state.id as Blocks.BlockType, state.rotation, anchor) \
			* Transform3D(Basis.IDENTITY, offset)
		instance.set_meta("world", self)
		instance.set_meta("cell", anchor)
		instance.set_meta("block_id", int(state.id))
		instance.set_meta("rotation", int(state.rotation))
		_functional_entities[anchor] = instance
		if instance.has_method("configure_block"):
			instance.configure_block(self, anchor, state.rotation)
		_functional_root.add_child(instance) # Business scripts start only on a real build.


func _remove_functional_entity(anchor: Vector3i) -> void:
	var instance := _functional_entities.get(anchor) as Node3D
	_functional_entities.erase(anchor)
	if is_instance_valid(instance):
		instance.free() # Removes its physical RID before the next grid/collider update.


func _clear_functional_entities() -> void:
	for anchor: Vector3i in _functional_entities.keys():
		_remove_functional_entity(anchor)

static func _salvage_offset(slot: int, count: int) -> Vector3:
	if count <= 16: return Vector3((slot-(count-1)*0.5)*0.44,0,0)
	# New large receipts stay over their own support cell instead of a long line.
	@warning_ignore("integer_division")
	var layer := slot/4
	var within := slot%4
	@warning_ignore("integer_division")
	var row := within/2
	return Vector3((within%2-0.5)*0.44,layer*0.44,(row-0.5)*0.44)
