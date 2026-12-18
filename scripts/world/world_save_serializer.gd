class_name WorldSaveSerializer
extends RefCounted
## Handles serialization and deserialization of the voxel world state.
## Keeps VoxelWorldManager focused on live simulation and orchestrating systems.

const Blocks = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const WorkerRole = preload("res://scripts/ai/worker_role.gd")
const ModeRules = preload("res://scripts/system/mode_rules.gd")
const ResourceClearance = preload("res://scripts/economy/resource_clearance.gd")
const GameSession = preload("res://scripts/system/game_session.gd")
const TutorialProgress = preload("res://scripts/system/tutorial_progress.gd")
const WaveDirector = preload("res://scripts/combat/wave_director.gd")
const SessionRng = preload("res://scripts/system/session_rng.gd")
const Faction = preload("res://scripts/combat/faction.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const HealthValues = preload("res://scripts/combat/unit_health_values.gd")


static func serialize(world: VoxelWorldManager) -> Dictionary:
	world._warehouse.refresh_now()
	var blocks: Array[Dictionary] = []
	var plans: Array[Dictionary] = []
	var workers: Array[Dictionary] = []
	var enemies: Array[Dictionary] = []
	var trees: Array[Dictionary] = []
	var debris: Array[Dictionary] = []
	var racks: Array[Dictionary] = []
	var debris_indices: Dictionary = {}
	for anchor: Vector3i in world.block_states:
		world._ensure_construction_id(world.block_states[anchor])
		var state: Dictionary = world.block_states[anchor].duplicate(true)
		state.anchor = anchor
		state.footprint_dimensions = Blocks.dimensions(state.id as Blocks.BlockType)
		blocks.append(state)
	for anchor: Vector3i in world.blueprint_states:
		var state: Dictionary = world.blueprint_states[anchor]
		plans.append({"anchor": anchor, "id": state.id, "rotation": state.rotation, "construction_id": world._ensure_construction_id(state),
			"footprint_dimensions": Blocks.dimensions(state.id as Blocks.BlockType)})
	var landing_crews := {}
	for worker: WorkerAI in world.get_workers():
		workers.append(world._identity_record(worker, worker.serialize()))
		if worker.state == WorkerAI.State.FALLING:
			var pending := WorkerAI.MarkerTracker.landing_marker(worker)
			if pending != null:
				if not landing_crews.has(pending): landing_crews[pending] = []
				landing_crews[pending].append(world.get_entity_id(worker))
	for enemy: EnemyAI in world._enemies.get_children():
		if enemy.is_alive():
			enemies.append(world._identity_record(enemy, enemy.serialize()))
	for tree: TreeEntity in world._environment.get_children():
		if tree.is_available():
			trees.append(world._identity_record(tree, tree.serialize()))
	for body: Node3D in world._debris_root.get_children():
		if not body.picked_up and not body.is_queued_for_deletion():
			world.get_resource_id(body)
			debris_indices[body.get_instance_id()] = debris.size()
			debris.append(body.serialize())
	# Pełna pula nie kasuje dropów: zapisujemy także żądania czekające na slot.
	debris.append_array(world._debris_pool.serialize_pending())
	for rack: WeaponRack in world.get_weapon_racks():
		if rack.built_block or rack.get("_active"):
			racks.append(world._identity_record(rack, rack.serialize()))
	var logistics := world._tasks.serialize()
	var markers: Array[Dictionary] = []
	for marker in world.get_task_markers():
		var record := world._identity_record(marker, marker.serialize())
		if landing_crews.has(marker): record.landing_workers = landing_crews[marker]
		markers.append(record)
	# Escrow nie jest aktywną kolejką: zmieniamy już dostarczone, lecz
	# jeszcze niezużyte składniki w dane fizycznych zwrotów po odczycie.
	for input: Dictionary in logistics.delivered_resources:
		debris.append({"resource_id": input.resource_id, "position": input.position, "transform": Transform3D(world.global_basis, input.position),
			"rotation": world.global_rotation, "material_id": input.material_id,
			"resource_type": world._warehouse._resource_type(input.material_id), "stored": false,
			"full_size": false, "sleeping": false,
			"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO})
	# Wykopany materiał może czekać na wymianę starego kolidera. Stan logiczny
	# jest już usunięty: snapshot musi zachować również ten przyszły fizyczny drop.
	for item: Dictionary in world._deferred_mined:
		var position := world.to_global(Vector3(item.cell) + Vector3.ONE * 0.5 + item.get("offset", Vector3.ZERO))
		debris.append({"resource_id": item.resource_id, "position": position, "transform": Transform3D(world.global_basis, position),
			"rotation": world.global_rotation, "material_id": item.material,
			"resource_type": world._warehouse._resource_type(item.material), "stored": false,
			"full_size": false, "sleeping": false,
			"linear_velocity": Vector3.ZERO, "angular_velocity": Vector3.ZERO})
	var rig := world.get_node_or_null("../CameraBase") as RTSCameraController
	var camera := {"position": world.to_global(Vector3(world.base_cell)), "yaw": 40.0, "pitch": -40.0, "distance": 30.0}
	if rig != null:
		camera = {"position": rig.global_position, "yaw": rad_to_deg(rig.global_rotation.y),
			"pitch": rad_to_deg(rig.get_node("CameraElevation").rotation.x),
			"distance": rig.get_node("CameraElevation/Camera3D").position.z}
	# An accepted demolition is already a world mutation, like queued mining.
	# Reuse the existing save field; pending TaskManager jobs remain transient.
	var queued_removals := world._removals.duplicate()
	for order: Dictionary in world._deconstruction_orders:
		var target := world.get_deconstruction_state(order.anchor)
		if not target.is_empty() and int(target.token) == int(order.token) \
				and order.anchor not in queued_removals:
			queued_removals.append(order.anchor)
	var crystal_record := world._identity_record(world._crystal, world._crystal.serialize())
	for index in range(world._pending_head, world._pending.size()):
		world._ensure_pending_resource_ids(world._pending[index])
	var snapshot := {
		"dimensions": world.DIMENSIONS, "transform": world.global_transform, "preset": world.preset,
		"worker_roles_version": 1,
		"unit_health_version": HealthValues.VERSION,
		"construction_materials_version": Blocks.Economy.CONSTRUCTION_MATERIALS_VERSION,
		"entity_identity": {"version": 5, "next_id": world._entity_registry.next_id},
		"pending_group_orders": world.group_orders.serialize(),
		"selection_groups": world.selection_groups.serialize(),
		"session_rng": world._session_rng.serialize(),
		"map_layout": world.map_layout, "island_seed": world.island_seed, "last_island_seed": world.last_island_seed, "base_cell": world.base_cell,
		"voxels": world.voxels.duplicate(), "pending_voxels": world.pending_voxels.duplicate(),
		"blueprints_voxels": world.blueprints_voxels.duplicate(), "block_states": blocks, "blueprint_states": plans,
		"integrity": {"anchors": world._integrity.anchors.duplicate(), "use_ground": world._integrity.use_ground},
		"pending_rotations": world._pending_rotations.duplicate(true), "pending_salvage": world._pending_salvage.duplicate(true),
		"pending_resource_ids": world._pending_resource_ids.duplicate(true),
		"queued_removals": queued_removals, "collapse_remaining": world._wave_time,
		"workers": workers, "enemies": enemies, "trees": trees, "debris": debris, "racks": racks,
		"warehouses": world._warehouse.serialize(debris_indices), "active_workstations": logistics.active_workstations,
		"crystal": crystal_record, "spawner": world._spawner.serialize(), "camera": camera,
		"task_markers": markers,
		"task_intents": logistics.task_intents,
		"production_policies": logistics.production_policies,
		"stockpile_filters": world._warehouse.serialize_filters(),
	}
	if world.game_session.active:
		snapshot.game_session = world.game_session.serialize()
		snapshot.tutorial_progress = world.tutorial_progress.serialize()
	if world.wave_director != null:
		snapshot.wave_director = world.wave_director.serialize()
	if world.projectiles.count() > 0 or workers.any(func(record: Dictionary): return WorkerRole.is_ranged(int(record.role))):
		snapshot.projectile_state_version = 1
		snapshot.projectiles = world.projectiles.serialize()
	if not world.authored_map.is_empty():snapshot.authored_map=world.authored_map.duplicate(true)
	Blocks.Economy.augment_snapshot(snapshot)
	return snapshot


static func deserialize(world: VoxelWorldManager, data: Dictionary) -> Error:
	var normalized: Dictionary = Validator.normalize_world(data)
	var error: Error = normalized.error
	if error != OK:
		return error # Bezpieczna granica: obecny świat nadal istnieje w całości.
	data = normalized.data
	world.game_session = GameSession.new()
	world.tutorial_progress = TutorialProgress.new()
	world.wave_director = null
	world.new_game_mode = ModeRules.Mode.SANDBOX
	world.new_game_rule_profile = ModeRules.PROFILE_STANDARD
	if data.has("game_session"):
		world.game_session.restore(data.game_session)
		world.new_game_mode = world.game_session.mode
		world.new_game_rule_profile = world.game_session.rule_profile
	if data.has("tutorial_progress"):
		world.tutorial_progress.restore(data.tutorial_progress)
	if data.has("wave_director"):
		world.wave_director = WaveDirector.new()
		world.wave_director.restore(data.wave_director)
	if data.has("session_rng"):
		world._session_rng.restore(data.session_rng)
	else:
		world._session_rng = SessionRng.new(int(data.last_island_seed) if data.last_island_seed != 0 else 1)
	world._reset_command_context(int(data.get("entity_identity", {}).get("next_id", 1)))
	world._cancel_world_loading() # Restore old actor modes before a synchronous restore.
	world._cancel_world_generation()
	world._resetting_environment = true
	world._stop_world_audio()
	world._cancel_chunk_updates(true)
	world._deconstruction_orders.clear()
	world._clear_deconstruction_highlights()
	# 1. Czyścimy uchwyty przed encjami. Bez refundów, lootów i śmierci
	# przy resetowaniu: zapas nowego świata pochodzi wyłącznie ze snapshotu.
	world._tasks.clear_tasks()
	world._clear_task_markers()
	world._clear_functional_entities()
	for worker: WorkerAI in world.get_workers(false):
		worker.autonomy_enabled = false
		worker.clear_assignment()
		worker.free()
	for enemy in world._enemies.get_children():
		enemy.free()
	world._clear_debris()
	for tree in world._environment.get_children():
		tree.free()
	for effect in world._effects_root.get_children():
		effect.free()
	for rack in world._additional_racks:
		rack.reset_inventory()
		rack.free()
	world._additional_racks.clear()
	world._rack.reset_inventory()
	world._rack.faction_id = Faction.Id.PLAYER
	world._rack.set_active(false)
	world._crystal.reset_crystal(false)
	world._crystal.faction_id = Faction.Id.PLAYER
	world._trees.clear()
	world._picked_rack = null
	world._warehouse.set_stockpile_cells([])
	world._pathfinder.set_tree_occupancy([])
	world._pathfinder.set_stockpile_occupancy([])
	world.clear_pending_player_input()
	world._reset_requested = false
	world._clear_enemies_requested = false
	world._toggle_spawner_requested = false
	world._rearm_requested = false
	# 2. Dane siatki i właściciele obiektów, następnie pełny sześciokierunkowy BFS.
	world.global_transform = data.transform
	world.preset = data.preset
	world.authored_map=data.get("authored_map",{}).duplicate(true)
	world.map_biome=world.authored_map.get("biome",world.MapBiome.DEFAULT)
	world.map_layout = data.get("map_layout", "single.v1")
	world.island_seed = data.island_seed
	world.last_island_seed = data.last_island_seed
	world.base_cell = data.base_cell
	world.voxels = data.voxels.duplicate()
	world.pending_voxels = data.pending_voxels.duplicate()
	world.blueprints_voxels = data.blueprints_voxels.duplicate()
	world.block_states.clear()
	world._block_generations.clear()
	world.blueprint_states.clear()
	world._block_owners.clear()
	world._blueprint_owners.clear()
	for record: Dictionary in data.block_states:
		var materials: Array[int] = []
		materials.assign(record.materials)
		world._register_block(record.anchor, record.id as Blocks.BlockType, record.rotation, record.material as Blocks.BlockType, materials, int(record.get("construction_id", 0)))
	for record: Dictionary in data.blueprint_states:
		world.blueprint_states[record.anchor] = {"id": record.id, "rotation": record.rotation}
		world.blueprint_states[record.anchor].construction_id = world._allocate_construction_id(int(record.get("construction_id", 0)))
		for cell in world._footprint(record.anchor, record.id as Blocks.BlockType, record.rotation):
			world._blueprint_owners[cell] = record.anchor
	world._pending_rotations = data.pending_rotations.duplicate(true)
	world._pending_salvage = data.pending_salvage.duplicate(true)
	world._pending_resource_ids = data.get("pending_resource_ids", {}).duplicate(true)
	world._pending.clear()
	world._pending_head = 0
	for i in range(world.pending_voxels.size()):
		if world.pending_voxels[i] != Blocks.BlockType.AIR:
			world._pending.append(Integrity.cell_of(i))
	for cell: Vector3i in world._pending:
		world._ensure_pending_resource_ids(cell)
	world._removals.assign(data.queued_removals)
	world._wave_time = float(data.collapse_remaining)
	world.island_anchors.assign(data.integrity.anchors)
	world._integrity.set_anchors(world.island_anchors, data.integrity.use_ground)
	world._restore_ground()
	var detached: Array[Vector3i] = []
	world._begin_collapse(detached) # Przebudowuje statyczne meshe/kolidery po BFS.
	world._prune_blueprints()
	world._rebuild_blueprints()
	world._waiting_mesh.mesh = world._build_mesh(world.pending_voxels)
	# 3. Pełny graf statycznej siatki; osobna maska drzew przed jednostkami.
	world._pathfinder.rebuild(world.voxels)
	for record: Dictionary in data.trees:
		var tree := world.spawn_tree(record.cell, record.get("harvest_kind", "tree"))
		if tree != null:
			tree.deserialize(record)
			world._restore_identity(tree, record)
	world._sync_tree_navigation()
	world._pathfinder.flush_updates() # Bariera odczytu: drzewa przed jednostkami.
	world._crystal.deserialize(data.crystal)
	world._restore_identity(world._crystal, data.crystal)
	# Przywracamy wyposażenie dopiero po odtworzeniu fizycznych stojaków.
	for record: Dictionary in data.racks:
		var rack: WeaponRack = world._rack if not record.built_block else world.get_rack_at(record.cell)
		if rack != null:
			rack.deserialize(record)
			world._restore_identity(rack, record)
	# 4. Ciała oraz stosy. Rezerwacje nie są przenoszone między instancjami.
	var bodies: Array[Node3D] = []
	# Repair only deeply enclosed small loose items; keep caller save data intact.
	var restored_debris := ResourceClearance.prepare_saved(world, data.debris)
	for record: Dictionary in restored_debris:
		var body: Node3D
		if record.stored:
			body = world._warehouse.create_stored_resource(record.material_id as Blocks.BlockType, record.position, record)
		else:
			body = world._debris_pool.request_spawn(record.material_id as Blocks.BlockType, record.position, record.full_size, record)
		# Przy >capacity wolnych ciał reszta czeka w puli; indeksy stosów zawsze
		# wskazują utworzone lekkie wpisy magazynowe, nigdy odroczony drop.
		bodies.append(body)
	world._warehouse.deserialize(data.warehouses, bodies)
	world._warehouse.restore_filters(data.get("stockpile_filters", []))
	world._pathfinder.flush_updates(world.preset in [4, 5]) # Monumental siege graph stays lazy/time-sliced.
	# 5. Wszystkie jednostki otrzymują aktualny świat/graf/kolejkę/kryształ.
	var worker_scene := load("res://scenes/worker.tscn") as PackedScene
	var workers_root := world.get_node_or_null("Workers") as Node3D
	if workers_root == null:
		workers_root = Node3D.new()
		workers_root.name = "Workers"
		world.add_child(workers_root)
	for i in range(data.workers.size()):
		var worker := worker_scene.instantiate() as WorkerAI
		if i == 0:
			worker.name = "WorkerAI"
			world.add_child(worker)
			world._worker = worker
		else:
			workers_root.add_child(worker)
		world._configure_worker(worker)
		worker.deserialize(data.workers[i])
		world._restore_identity(worker, data.workers[i])
	if data.workers.is_empty():
		# Nie jest żywą jednostką; utrzymuje referencję wymaganą przez stare
		# demonstratory/reset. Ratunek kryształu nadal widzi ZERO cywilów.
		world._worker = worker_scene.instantiate() as WorkerAI
		world._worker.name = "WorkerAI"
		world.add_child(world._worker)
		world._configure_worker(world._worker)
		world._worker.deserialize({"health": 0, "autonomy_enabled": false})
	var enemy_scene := load("res://scenes/enemy.tscn") as PackedScene
	for record: Dictionary in data.enemies:
		var enemy := enemy_scene.instantiate() as EnemyAI
		world._enemies.add_child(enemy)
		enemy.configure(world._pathfinder, world, world._crystal, record.cell, true)
		enemy.deserialize(record)
		world._restore_identity(enemy, record)
		world._bind_wave_enemy(enemy)
	world.projectiles.restore(data.get("projectiles", []))
	world._spawner.deserialize(data.spawner)
	# 6. Brak dawnej kolejki. BUILD z ghostów, HAUL z leżących surowców,
	# SUPPLY_RACK z pustych stojaków; auto-craft rozwiązuje dalsze zależności.
	world._tasks.deserialize(data)
	# Flagi są trwałą intencją gracza, nie zapisem aktywnych roszczeń AI.
	# Ręczne ekipy są intencją; Auto rekrutuje po logistyce. Brak starych roszczeń.
	for record: Dictionary in data.get("task_markers", []):
		var marker := world._spawn_quarry_marker(record.anchor, record.volume, record.get("preserve_stairs", false), record.task_type as TaskMarker3D.TaskType)
		marker.set_work_enabled(record.get("work_enabled", true))
		marker.set_worker_limit(record.get("worker_limit", 0))
		marker.set_staffing(record.get("auto_workers", 0), record.get("staffing_priority", 0))
		marker.set_material_filter(record.get("material_filter", Blocks.Economy.all_group_mask() if marker.task_type == TaskMarker3D.TaskType.CLEANUP else TaskMarker3D.FILTER_ALL))
		world._restore_identity(marker, record)
	for record: Dictionary in data.get("task_markers", []):
		var marker := world.resolve_entity(record.get("entity_id", 0)) as TaskMarker3D
		if marker == null: continue
		# Obniżony limit nie usuwa istniejącej ekipy. Podczas odczytu świat jest
		# zatrzymany; odtwórz zatwierdzone członkostwo przed przywróceniem limitu.
		var saved_limit := marker.worker_limit
		marker.worker_limit = 0
		for id: int in record.get("manual_workers", []):
			var worker := world.resolve_entity(id) as WorkerAI
			if world._tasks.assign_marker(worker, marker): worker._attach_marker(marker)
		marker.worker_limit = saved_limit
		for id: int in record.get("landing_workers", []):
			var worker := world.resolve_entity(id) as WorkerAI
			if worker != null: WorkerAI.MarkerTracker.remember_landing_marker(worker, marker)
	world.group_orders.deserialize(data.get("pending_group_orders", []))
	world.selection_groups.deserialize(data.get("selection_groups", []))
	world._resetting_environment = false
	var rig := world.get_node_or_null("../CameraBase") as RTSCameraController
	if rig != null:
		rig.set_view(data.camera.position, data.camera.yaw, data.camera.pitch, data.camera.distance, true)
	world.blueprints_changed.emit()
	world.world_reset.emit()
	# Publish the completed transaction even when Load runs in a paused physics frame.
	world._refresh_task_counts()
	world._show_threat_status()
	if data.crystal.active and world._crystal.health <= 0:
		world._crystal.crystal_destroyed.emit()
	elif world.game_session.active and world.game_session.status == GameSession.Status.VICTORY:
		world.session_finished.emit()
	return OK
