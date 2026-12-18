extends RefCounted
## Walidacja całego dokumentu PRZED skasowaniem choć jednej encji.
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Loadout = preload("res://scripts/economy/equipment_loadout.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const MAX_ENTITIES := Integrity.VOLUME
const LEGACY_DIMENSIONS := Vector3i(64, 48, 64)


static func _entity_identity(data: Dictionary) -> bool:
	const MAX_ID := 9007199254740991
	var header: Variant = data.get("entity_identity")
	if data.has("entity_identity") and (not header is Dictionary or not _integer(header.get("version"), 1, 5) \
			or not _integer(header.get("next_id"), 1, MAX_ID)):
		return false
	var seen: Dictionary = {}
	for key in ["workers", "enemies", "task_markers", "trees", "racks", "crystal"]:
		var records: Variant = [data.get(key)] if key == "crystal" else data.get(key, [] if key == "task_markers" else null)
		if not records is Array or records.size() > MAX_ENTITIES:
			return false
		for record: Variant in records:
			if not record is Dictionary:
				return false
			if header == null or key == "trees" and header.version == 1 or key == "racks" and header.version < 3 \
					or key == "crystal" and header.version < 4:
				if record.has("entity_id") or record.has("faction_id"):
					return false
				continue # Previous schema: allocate new identities on restore.
			if not _integer(record.get("entity_id"), 1, header.next_id - 1) \
					or not Faction.is_valid(record.get("faction_id")) or seen.has(record.entity_id):
				return false
			seen[record.entity_id] = true
	if not _equipment_identity(data, header, seen): return false
	for worker: Dictionary in data.get("workers", []):
		if worker.has("carried_resource_id"):
			var id: Variant = worker.carried_resource_id
			if header == null or not _integer(id, 1, header.next_id - 1) \
					or not worker.get("carried_material") is int \
					or not Catalog.is_resource_material(worker.carried_material) or seen.has(id):
				return false
			seen[id] = true
	var resources: Variant = data.get("debris")
	if not resources is Array:
		return false
	for record: Variant in resources:
		if not record is Dictionary:
			return false
		if record.has("resource_id"):
			if header == null or not _integer(record.resource_id, 1, header.next_id - 1) or seen.has(record.resource_id):
				return false
			seen[record.resource_id] = true
	if not preload("res://scripts/combat/projectile_state.gd").valid(data,header,seen): return false
	if data.has("pending_resource_ids"):
		var pending: Variant = data.pending_resource_ids
		var salvage: Variant = data.get("pending_salvage")
		if not pending is Dictionary or not salvage is Dictionary or pending.size() > MAX_ENTITIES:
			return false
		for cell: Variant in pending:
			var ids: Variant = pending[cell]
			if not salvage.has(cell) or not salvage[cell] is Array or not ids is Array or ids.size() != salvage[cell].size():
				return false
			for id: Variant in ids:
				if header == null or not _integer(id, 1, header.next_id - 1) or seen.has(id):
					return false
				seen[id] = true
	for key in ["block_states", "blueprint_states"]:
		var records: Variant = data.get(key)
		if not records is Array or records.size() > MAX_ENTITIES:
			return false
		for record: Variant in records:
			if not record is Dictionary:
				return false
			if record.has("construction_id"):
				var id: Variant = record.construction_id
				if header == null or not _integer(id, 1, header.next_id - 1) or seen.has(id):
					return false
				seen[id] = true
	var intents: Variant = data.get("task_intents", [])
	if not intents is Array or intents.size() > preload("res://scripts/ai/task_intent.gd").MAX_PENDING:
		return false
	for record: Variant in intents:
		if not preload("res://scripts/ai/task_intent.gd").valid(record) or header == null \
				or not _integer(record.id, 1, header.next_id - 1) or seen.has(record.id):
			return false
		seen[record.id] = true
	for collection: Variant in [data.get("task_intents",[]),data.get("production_policies",[])]:
		if not collection is Array:return false
		for record: Variant in collection:
			if not record is Dictionary:return false
			if not record.has("heat_state"):continue
			if header == null or not preload("res://scripts/economy/heat_process.gd").valid(record.heat_state):return false
			for id: int in record.heat_state.spent_fuel_ids:
				if id >= header.next_id or seen.has(id):return false
				seen[id] = true
	return true


static func _equipment_identity(data: Dictionary, header: Variant, seen: Dictionary) -> bool:
	for key: String in ["workers", "racks"]:
		for record: Dictionary in data.get(key, []):
			if record.has("equipment_loadout"):
				if header == null or header.version < 5 or not _loadout_identity(record,key,header,seen): return false
				continue
			if not record.has("equipment_resource_id"):
				if header != null and header.version >= 5: return false
				if record.has("equipment_key") and record.equipment_key != "": return false
				continue # Earlier schemas owned a sword by role/charge; allocate once on restore.
			var owns_item := false
			if key == "workers":
				if not _integer(record.get("role"),0,6) or not _number(record.get("health"),0,10000) or (record.role > 1 and record.health > 0): return false
				owns_item = record.role == 1 and record.health > 0
			else:
				if not _integer(record.get("charges"), 0, 1): return false
				owns_item = record.charges == 1
			var id: Variant = record.equipment_resource_id
			if record.has("equipment_key"):
				if not record.equipment_key is String or record.equipment_key != (Equipment.KNIGHT_KEY if owns_item else ""): return false
			elif header != null and header.version >= 5:
				return false
			if not owns_item:
				if not _integer(id, 0, 0): return false
				continue
			if header == null or not _integer(id, 1, header.next_id - 1) or seen.has(id): return false
			seen[id] = true
	return true


static func _loadout_identity(record: Dictionary, key: String, header: Dictionary, seen: Dictionary) -> bool:
	var manifest: Variant = record.equipment_loadout
	if not (Loadout.valid_owned(manifest) if key == "workers" else Loadout.valid(manifest,false)): return false
	if key == "workers":
		if not _integer(record.get("role"),1,6) or not WorkerRole.is_equippable(int(record.role)) or record.role != Equipment.definition(manifest.key).legacy_role or not _number(record.get("health"),0,10000) or record.health <= 0: return false
	else:
		if not _integer(record.get("charges"),0,1) or record.charges != (1 if Loadout.valid(manifest,true) else 0): return false
	var weapon := Loadout.weapon_id(manifest)
	if not _integer(record.get("equipment_resource_id"),weapon,weapon) or not record.get("equipment_key") is String \
			or record.equipment_key != (manifest.key if weapon > 0 else ""): return false
	for item: Dictionary in manifest.items:
		if not _integer(item.resource_id,1,header.next_id-1) or seen.has(item.resource_id): return false
		seen[item.resource_id] = true
	return true


static func validate(data: Dictionary) -> Error:
	return _validate_dimensions(data, Integrity.DIMENSIONS)


## A migration is a pure-data transaction before any current scene is removed.
## Retain coordinates, seed, receipts, agents, stacks and queued mutations;
## only change the row/plane strides of the three voxel byte buffers.
static func normalize_world(data: Dictionary) -> Dictionary:
	var dimensions: Variant = data.get("dimensions")
	if dimensions == Integrity.DIMENSIONS:
		var current_error := validate(data)
		return {"error": current_error, "data": data if current_error == OK else {}}
	if dimensions != LEGACY_DIMENSIONS:
		return {"error": ERR_FILE_CORRUPT, "data": {}}
	# Check against the ORIGINAL bounds, not just the larger destination.
	# A malformed former save must never gain validity merely by enlargement.
	var error := _validate_dimensions(data, LEGACY_DIMENSIONS)
	if error != OK:
		return {"error": error, "data": {}}
	var migrated := data.duplicate(true)
	for key: String in ["voxels", "pending_voxels", "blueprints_voxels"]:
		var source: PackedByteArray = data[key]
		var destination := PackedByteArray()
		destination.resize(Integrity.VOLUME) # New area is AIR (zero-filled).
		for y in range(LEGACY_DIMENSIONS.y):
			for z in range(LEGACY_DIMENSIONS.z):
				var source_row := LEGACY_DIMENSIONS.x * (z + LEGACY_DIMENSIONS.z * y)
				var destination_row := Integrity.SIZE_X * (z + Integrity.SIZE_Z * y)
				for x in range(LEGACY_DIMENSIONS.x):
					destination[destination_row + x] = source[source_row + x]
		migrated[key] = destination
	migrated.dimensions = Integrity.DIMENSIONS
	# The destination itself is rechecked before passing the teardown boundary.
	error = validate(migrated)
	return {"error": error, "data": migrated if error == OK else {}}


static func _validate_dimensions(data: Dictionary, dimensions: Vector3i) -> Error:
	if data.has("authored_map") and (dimensions!=Integrity.DIMENSIONS or not preload("res://scripts/system/map_definition.gd").valid_source(data.authored_map)):return ERR_FILE_CORRUPT
	if not preload("res://scripts/world/world_map_layout.gd").valid(data.get("map_layout", "single.v1")):return ERR_FILE_CORRUPT
	if data.has("worker_roles_version") and not _integer(data.worker_roles_version,1,1): return ERR_FILE_CORRUPT
	if data.has("unit_health_version") and not _integer(data.unit_health_version,1,1): return ERR_FILE_CORRUPT
	if not Catalog.Economy.valid_snapshot(data):
		return ERR_FILE_CORRUPT
	var maximum_materials := Catalog.Economy.MAX_BUILD_INPUTS if data.has("construction_materials_version") else 16
	if data.has("tutorial_progress") and (not data.has("game_session") \
			or not preload("res://scripts/system/tutorial_progress.gd").valid(data.tutorial_progress)):
		return ERR_FILE_CORRUPT
	if data.has("game_session"):
		var session: Variant = data.game_session
		var rules = preload("res://scripts/system/mode_rules.gd")
		var session_spawner: Variant = data.get("spawner")
		var session_crystal: Variant = data.get("crystal")
		if not preload("res://scripts/system/game_session.gd").valid(session) \
				or data.get("preset") != 7 or session.seed != data.get("last_island_seed") \
				or not session_spawner is Dictionary or not session_crystal is Dictionary:
			return ERR_FILE_CORRUPT
		if (session.mode == rules.Mode.SANDBOX or session.status == 1) \
				and session_spawner.get("spawning_enabled") != false:
			return ERR_FILE_CORRUPT
		if session.mode == rules.Mode.SANDBOX and data.get("enemies") != []:
			return ERR_FILE_CORRUPT
		if session_crystal.get("active") != true:
			return ERR_FILE_CORRUPT
		if not session_crystal.get("health") is int \
				or (session.status == 1) != (session_crystal.health <= 0):
			return ERR_FILE_CORRUPT
		if session.status == 2 and session_spawner.get("spawning_enabled") != false:
			return ERR_FILE_CORRUPT
		var uses_waves: bool = session.version >= 2 and session.mode == rules.Mode.INVASION
		if uses_waves != data.has("wave_director"):
			return ERR_FILE_CORRUPT
		if uses_waves:
			var director: Variant = data.wave_director
			var module = preload("res://scripts/combat/wave_director.gd")
			if not module.valid(director) \
					or session.get("rule_profile",rules.PROFILE_STANDARD) != director.get("rule_profile",rules.PROFILE_STANDARD) \
					or (session.status == 2) != (director.phase == module.Phase.VICTORY) \
					or (session.status == 1) != (director.phase == module.Phase.DEFEAT):
				return ERR_FILE_CORRUPT
			if session_spawner.get("seconds_remaining") != director.remaining \
					or session_spawner.get("spawning_enabled") != (session.status == 0):
				return ERR_FILE_CORRUPT
			var enemies: Variant = data.get("enemies")
			if not enemies is Array or enemies.size() != director.active_ids.size():
				return ERR_FILE_CORRUPT
			var enemy_ids := {}
			for enemy: Variant in enemies:
				if not enemy is Dictionary or not enemy.get("entity_id") is int \
						or enemy.entity_id not in director.active_ids or enemy_ids.has(enemy.entity_id) \
						or enemy.get("faction_id") != Faction.Id.HOSTILE:
					return ERR_FILE_CORRUPT
				enemy_ids[enemy.entity_id] = true
	elif data.has("wave_director"):
		return ERR_FILE_CORRUPT
	if data.has("session_rng") and not preload("res://scripts/system/session_rng.gd").valid(data.session_rng):
		return ERR_FILE_CORRUPT
	if not _entity_identity(data):
		return ERR_FILE_CORRUPT
	var volume := dimensions.x * dimensions.y * dimensions.z
	for key in ["preset", "island_seed", "last_island_seed"]:
		if not data.get(key) is int:
			return ERR_FILE_CORRUPT
	if data.preset < 0 or data.preset > 7 or data.get("dimensions") != dimensions \
			or not _transform(data.get("transform")) or not _cell(data.get("base_cell"), true, dimensions):
		return ERR_FILE_CORRUPT
	for key in ["voxels", "pending_voxels", "blueprints_voxels"]:
		if not data.get(key) is PackedByteArray or data[key].size() != volume:
			return ERR_FILE_CORRUPT
		for id: int in data[key]:
			if id != Catalog.BlockType.AIR and not _voxel_id(id):
				return ERR_FILE_CORRUPT
	for i in range(volume):
		if data.voxels[i] != Catalog.BlockType.AIR and (data.pending_voxels[i] != Catalog.BlockType.AIR or data.blueprints_voxels[i] != Catalog.BlockType.AIR) \
				or data.pending_voxels[i] != Catalog.BlockType.AIR and data.blueprints_voxels[i] != Catalog.BlockType.AIR:
			return ERR_FILE_CORRUPT
	if not _placements(data.get("block_states"), data.voxels, false, dimensions,maximum_materials) \
			or not _placements(data.get("blueprint_states"), data.blueprints_voxels, true, dimensions,maximum_materials):
		return ERR_FILE_CORRUPT
	var integrity: Variant = data.get("integrity")
	if not integrity is Dictionary or not integrity.get("use_ground") is bool or not _cells(integrity.get("anchors"), dimensions):
		return ERR_FILE_CORRUPT
	for key in ["pending_rotations", "pending_salvage"]:
		if not data.get(key) is Dictionary or data[key].size() > volume:
			return ERR_FILE_CORRUPT
		for cell: Variant in data[key]:
			if not _cell(cell, false, dimensions) or data.pending_voxels[_index_of(cell, dimensions)] == Catalog.BlockType.AIR:
				return ERR_FILE_CORRUPT
			if key == "pending_rotations" and not _rotation(data[key][cell]):
				return ERR_FILE_CORRUPT
			if key == "pending_salvage" and not _materials(data[key][cell], true,maximum_materials):
				return ERR_FILE_CORRUPT
	if not _cells(data.get("queued_removals"), dimensions) or not _number(data.get("collapse_remaining"), 0.0, 10.0):
		return ERR_FILE_CORRUPT
	for key in ["workers", "enemies", "trees", "debris", "racks", "warehouses"]:
		if not data.get(key) is Array or data[key].size() > volume:
			return ERR_FILE_CORRUPT
	# Starsze zapisy nie mają flag. Nowe definicje są walidowane przed
	# resetem świata, bez zapisywania rezerwacji/uchwytów pracowników.
	var markers: Variant = data.get("task_markers", [])
	if not markers is Array or markers.size() > 4096:
		return ERR_FILE_CORRUPT
	for marker: Variant in markers:
		# Dawne max_workers jest zbędnym polem starszego formatu i nie
		# ogranicza nowych flag. Nie odtwarzamy rezerwacji ani limitów AI.
		if not marker is Dictionary or not _cell(marker.get("anchor"), false, dimensions) \
				or not _integer(marker.get("task_type"), 0, 3) \
				or not marker.get("volume") is Vector3i:
			return ERR_FILE_CORRUPT
		var size: Vector3i = marker.volume
		var anchor: Vector3i = marker.anchor
		if marker.task_type in [1, 2] and (size.y != 1 or marker.get("preserve_stairs", false)):
			return ERR_FILE_CORRUPT
		if marker.task_type == 3 and (size.y < 2 or size.y > anchor.y or marker.get("preserve_stairs", false)):
			return ERR_FILE_CORRUPT
		if marker.has("preserve_stairs") and not marker.preserve_stairs is bool:
			return ERR_FILE_CORRUPT
		if marker.has("work_enabled") and not marker.work_enabled is bool:
			return ERR_FILE_CORRUPT
		if marker.has("worker_limit") and not _integer(marker.worker_limit, 0, 4096):
			return ERR_FILE_CORRUPT
		if marker.has("auto_workers") and not _integer(marker.auto_workers, 0, 4096): return ERR_FILE_CORRUPT
		if marker.has("staffing_priority") and not _integer(marker.staffing_priority, -10, 10): return ERR_FILE_CORRUPT
		if marker.has("material_filter") and not _integer(marker.material_filter, 0, Catalog.Economy.all_group_mask() if marker.task_type == 2 else 15):
			return ERR_FILE_CORRUPT
		if marker.task_type == 1 and marker.get("material_filter", 15) != 15:
			return ERR_FILE_CORRUPT
		if marker.get("preserve_stairs", false) and (size.x < 3 or size.z < 3 or size.y > 2 * (size.x + size.z) - 4):
			return ERR_FILE_CORRUPT
		if size.x < 1 or size.y < 1 or size.z < 1 or size.x > dimensions.x - anchor.x \
				or size.y > anchor.y + 1 or size.z > dimensions.z - anchor.z:
			return ERR_FILE_CORRUPT
	for unit: Variant in data.workers:
		if not _unit(unit, dimensions, int(data.get("unit_health_version",0))) or not _worker_role(unit,data.has("worker_roles_version"),data.has("projectile_state_version")) \
				or not _material(unit.get("carried_material"), true) or not unit.get("autonomy_enabled") is bool \
				or (unit.has("automatic_targeting") and not unit.automatic_targeting is bool) \
				or (unit.has("work_cycle_seconds") and not _number(unit.work_cycle_seconds,0.1,2.0)):
			return ERR_FILE_CORRUPT
	for unit: Variant in data.enemies:
		if not _unit(unit, dimensions, int(data.get("unit_health_version",0))):
			return ERR_FILE_CORRUPT
	var tree_cells: Dictionary = {}
	for tree: Variant in data.trees:
		if not tree is Dictionary or not _entity_transform(tree) or not _cell(tree.get("cell"), false, dimensions) \
				or tree_cells.has(tree.cell) or data.voxels[_index_of(tree.cell, dimensions)] == Catalog.BlockType.AIR \
				or tree.get("harvest_kind","tree") not in ["tree","fiber_plant"] \
				or (tree.get("harvest_kind","tree") == "fiber_plant" and Catalog.Economy.material_for_key("plant_fiber") <= 0):
			return ERR_FILE_CORRUPT
		tree_cells[tree.cell] = true
	for body: Variant in data.debris:
		if not body is Dictionary or not _entity_transform(body) \
				or not _material(body.get("material_id")) \
				or not _integer(body.get("resource_type"), 0, Catalog.Economy.group_count() - 1) \
				or not body.get("stored") is bool or not body.get("sleeping") is bool \
				or not body.get("full_size") is bool \
				or not _vector(body.get("linear_velocity")) or not _vector(body.get("angular_velocity")):
			return ERR_FILE_CORRUPT
	if not _warehouse_records(data.warehouses, data.debris, data.voxels, dimensions):
		return ERR_FILE_CORRUPT
	var rack_cells: Dictionary = {}
	for rack: Variant in data.racks:
		if not rack is Dictionary or not _cell(rack.get("cell"), false, dimensions) or not rack.get("built_block") is bool \
				or not rack.get("active") is bool or not _integer(rack.get("charges"), 0, 1) \
				or rack_cells.has(rack.cell):
			return ERR_FILE_CORRUPT
		if rack.built_block and data.voxels[_index_of(rack.cell, dimensions)] != Catalog.BlockType.WEAPON_RACK:
			return ERR_FILE_CORRUPT
		rack_cells[rack.cell] = true
	var crystal: Variant = data.get("crystal")
	if not crystal is Dictionary or not _entity_transform(crystal) or not _cell(crystal.get("cell"), false, dimensions) \
			or not _integer(crystal.get("max_health"), 1, 10000) \
			or not _integer(crystal.get("health"), 0, crystal.max_health) or not crystal.get("active") is bool \
			or not _number(crystal.get("emergency_seconds"), 0.1, 300.0) \
			or not _number(crystal.get("emergency_elapsed"), 0.0, crystal.emergency_seconds + 1.0) \
			or not _number(crystal.get("retry_time"), 0.0, 300.0):
		return ERR_FILE_CORRUPT
	var spawner: Variant = data.get("spawner")
	# A validated wave session mirrors preparation in the legacy timer fields.
	# Permit the authored bound there; non-wave formats retain their old cap.
	var maximum_interval := 300.0
	if data.has("wave_director"):
		var profile_key:String = data.game_session.get("rule_profile","standard.v1")
		maximum_interval = maxf(300.0,float(preload("res://scripts/system/mode_rules.gd").profile_data(profile_key).preparation))
	if not spawner is Dictionary or not _cell(spawner.get("spawn_cell"), true, dimensions) \
			or not _number(spawner.get("spawn_interval"), 0.1, maximum_interval) \
			or not _number(spawner.get("seconds_remaining"), -1.0, spawner.spawn_interval) \
			or not spawner.get("spawning_enabled") is bool or not _integer(spawner.get("max_enemies"), 1, 100):
		return ERR_FILE_CORRUPT
	if not data.get("active_workstations") is Array or not _workstations(data.active_workstations, data.voxels, dimensions):
		return ERR_FILE_CORRUPT
	var camera: Variant = data.get("camera")
	if not camera is Dictionary or not _vector(camera.get("position")) \
			or not _number(camera.get("yaw"), -1000000.0, 1000000.0) \
			or not _number(camera.get("pitch"), -89.0, 89.0) or not _number(camera.get("distance"), 0.1, 1000.0):
		return ERR_FILE_CORRUPT
	if not _task_intents(data, dimensions):
		return ERR_FILE_CORRUPT
	if not _unit_orders(data, dimensions):
		return ERR_FILE_CORRUPT
	if not _marker_crews(data): return ERR_FILE_CORRUPT
	if not _pending_group_orders(data, dimensions): return ERR_FILE_CORRUPT
	if not _selection_groups(data): return ERR_FILE_CORRUPT
	if not _production_policies(data, dimensions):
		return ERR_FILE_CORRUPT
	if not preload("res://scripts/economy/heat_dependency.gd").valid_snapshot(data):return ERR_FILE_CORRUPT
	if not _stockpile_filters(data, dimensions):
		return ERR_FILE_CORRUPT
	return OK

static func _marker_crews(data: Dictionary) -> bool:
	var workers: Dictionary = {}
	for worker: Dictionary in data.workers: workers[worker.get("entity_id", 0)] = worker
	var assigned: Dictionary = {}
	for marker: Dictionary in data.get("task_markers", []):
		for key: String in ["manual_workers", "landing_workers"]:
			var ids: Variant = marker.get(key, [])
			if not ids is Array or ids.size() > MAX_ENTITIES: return false
			for id: Variant in ids:
				if not id is int or id <= 0 or assigned.has(id): return false
				var worker: Dictionary = workers.get(id, {})
				if worker.is_empty() or worker.role != 0 or worker.health <= 0 or worker.get("falling", false) != (key == "landing_workers") \
					or worker.get("faction_id", Faction.Id.PLAYER) != marker.get("faction_id", Faction.Id.PLAYER) \
					or worker.get("unit_order", preload("res://scripts/combat/unit_order.gd").create()).kind != 0: return false
				assigned[id] = true
	return true


static func _selection_groups(data: Dictionary) -> bool:
	var module = preload("res://scripts/system/selection_groups.gd")
	var records: Variant = data.get("selection_groups", [])
	if not records is Array or records.size() > 9: return false
	var workers: Dictionary = {}
	for worker: Dictionary in data.workers: workers[worker.get("entity_id", 0)] = worker
	var slots: Dictionary = {}
	for record: Variant in records:
		if not module.valid(record) or slots.has(record.slot): return false
		slots[record.slot] = true
		for id: int in record.actors:
			var worker: Dictionary = workers.get(id, {})
			if worker.is_empty() or worker.health <= 0 or worker.get("faction_id", Faction.Id.PLAYER) != Faction.Id.PLAYER: return false
	return true


static func _pending_group_orders(data: Dictionary, dimensions: Vector3i) -> bool:
	var module = preload("res://scripts/system/group_movement_orders.gd")
	var records: Variant = data.get("pending_group_orders", [])
	if not records is Array or records.size() > module.MAX_REQUESTS: return false
	var workers: Dictionary = {}
	for worker: Dictionary in data.workers: workers[worker.get("entity_id", 0)] = worker
	var assigned: Dictionary = {}
	for record: Variant in records:
		if not module.valid(record) or not _cell(record.cell, false, dimensions): return false
		if record.version >= 3:
			for target: Variant in record.destinations.values():
				if not _cell(target, false, dimensions): return false
		for id: int in record.actors:
			var worker: Dictionary = workers.get(id, {})
			if worker.is_empty() or worker.health <= 0 or worker.get("faction_id", Faction.Id.PLAYER) != Faction.Id.PLAYER \
					or record.kind != GameCommand.Kind.MOVE and not WorkerRole.is_military(int(worker.role)) or assigned.has(id): return false
			assigned[id] = true
	return true


static func _production_policies(data: Dictionary, dimensions: Vector3i) -> bool:
	var records: Variant = data.get("production_policies", [])
	if not records is Array or records.size() > 4096: return false
	var blocks: Dictionary = {}
	for record: Dictionary in data.block_states: blocks[record.anchor] = record
	var seen: Dictionary = {}
	for record: Variant in records:
		if not preload("res://scripts/economy/production_policy.gd").valid(record) or not _cell(record.cell, false, dimensions) \
				or seen.has(record.cell) or not blocks.has(record.cell): return false
		var block: Dictionary = blocks[record.cell]
		var recipe_key := str(record.get("recipe_key", ""))
		if int(block.get("construction_id", 0)) != record.target_id \
				or Catalog.craft_inputs(int(block.id) as Catalog.BlockType, recipe_key).is_empty() \
				or not _craft_progress(record,int(block.id) as Catalog.BlockType,recipe_key): return false
		seen[record.cell] = true
	return true


static func _stockpile_filters(data: Dictionary, dimensions: Vector3i) -> bool:
	var records: Variant = data.get("stockpile_filters", [])
	if not records is Array or records.size() > 4096: return false
	var blocks: Dictionary = {}
	for record: Dictionary in data.block_states: blocks[record.anchor] = record
	var seen: Dictionary = {}
	for record: Variant in records:
		if not preload("res://scripts/economy/stockpile_filter.gd").valid(record) or not _cell(record.cell, false, dimensions) \
				or seen.has(record.cell) or not blocks.has(record.cell): return false
		var block: Dictionary = blocks[record.cell]
		if block.id != Catalog.BlockType.STOCKPILE or int(block.get("construction_id", 0)) != record.target_id: return false
		seen[record.cell] = true
	return true


static func _unit_orders(data: Dictionary, dimensions: Vector3i) -> bool:
	var module = preload("res://scripts/combat/unit_order.gd")
	var enemies := {}
	for record: Dictionary in data.enemies:
		if record.has("entity_id"):
			enemies[record.entity_id] = record
	for worker: Dictionary in data.workers:
		if not worker.has("unit_order"):
			continue
		var order: Variant = worker.unit_order
		if not module.valid(order) or not _cell(order.cell, true, dimensions):
			return false
		if order.kind in [module.Kind.DEFEND, module.Kind.ATTACK, module.Kind.ATTACK_MOVE, module.Kind.HOLD] and not WorkerRole.is_military(int(worker.role)):
			return false
		if order.kind == module.Kind.ATTACK:
			var target: Dictionary = enemies.get(order.target_id, {})
			if target.is_empty() or target.health <= 0 or not worker.get("faction_id") in [Faction.Id.PLAYER, Faction.Id.HOSTILE] \
					or target.faction_id not in [Faction.Id.PLAYER, Faction.Id.HOSTILE] or target.faction_id == worker.faction_id:
				return false
	return true


static func _task_intents(data: Dictionary, dimensions: Vector3i) -> bool:
	var blocks := {}
	var construction_cells := {}
	var trees := {}
	for record: Dictionary in data.block_states:
		for offset: Vector3i in Catalog.footprint(record.id as Catalog.BlockType, record.rotation):
			construction_cells[record.anchor + offset] = int(record.get("construction_id", -1))
		if record.has("construction_id"):
			blocks[record.construction_id] = record
	for record: Dictionary in data.trees:
		if record.has("entity_id"):
			trees[record.entity_id] = record
	var unique_work := {}
	for record: Dictionary in data.get("task_intents", []):
		if not _cell(record.cell, true, dimensions):
			return false
		var duration := 1.0
		var target: Dictionary = blocks.get(record.target_id, {})
		match int(record.kind):
			0:
				var index: int = record.cell.x + dimensions.x * (record.cell.z + dimensions.z * record.cell.y)
				if int(construction_cells.get(record.cell, 0)) != record.target_id \
						or record.material == 0 or int(data.voxels[index]) != record.material \
						or (record.target_id != 0 and (target.is_empty() or target.anchor != record.cell or target.id != record.material)):
					return false
			3:
				var tree: Dictionary = trees.get(record.target_id, {})
				if tree.is_empty() or tree.cell != record.cell or record.material != 0 \
						or tree.faction_id not in [Faction.Id.NEUTRAL, Faction.Id.PLAYER]:
					return false
			4, 5:
				if target.is_empty() or target.anchor != record.cell or record.material != 0:
					return false
				var recipe_key := str(record.get("recipe_key", ""))
				var output := Catalog.craft_output_material(target.id as Catalog.BlockType, recipe_key)
				if output == Catalog.BlockType.AIR or (record.kind == 5) != (output == Catalog.BlockType.SWORD):
					return false
				duration = Catalog.craft_seconds(target.id as Catalog.BlockType, recipe_key)
				if not _craft_progress(record,target.id as Catalog.BlockType,recipe_key): return false
			7:
				if data.crystal.get("entity_id") != record.target_id or data.crystal.cell != record.cell \
						or data.crystal.health <= 0 or not data.crystal.active or record.material != 0 \
						or data.crystal.faction_id != Faction.Id.PLAYER:
					return false
				duration = 3.0
			8:
				if target.is_empty() or target.anchor != record.cell or record.material != 0:
					return false
				duration = 2.0
		if record.work_seconds > duration:
			return false
		if record.kind in [0, 3, 8]:
			var key := "%d:%d:%s" % [record.kind, record.target_id, str(record.cell)]
			if unique_work.has(key):
				return false
			unique_work[key] = true
	return true


static func _placements(records: Variant, buffer: PackedByteArray, blueprints: bool,
		dimensions: Vector3i = Integrity.DIMENSIONS, maximum_materials: int = 16) -> bool:
	if not records is Array or records.size() > dimensions.x * dimensions.y * dimensions.z:
		return false
	var seen: Dictionary = {}
	for record: Variant in records:
		if not record is Dictionary or not _cell(record.get("anchor"), false, dimensions) \
				or not record.get("id") is int or not Catalog.is_buildable(int(record.id) as Catalog.BlockType) or not _rotation(record.get("rotation")):
			return false
		# New saves pin the authored footprint to its ID. Legacy records without
		if blueprints and not Catalog.definition(record.id as Catalog.BlockType).get("build_visible", true): return false
		# this optional field keep loading, provided their voxel coverage is valid.
		if record.has("footprint_dimensions") and (not record.footprint_dimensions is Vector3i \
				or record.footprint_dimensions != Catalog.dimensions(int(record.id) as Catalog.BlockType)):
			return false
		if not blueprints and (not _material(record.get("material")) \
				or not _materials(record.get("materials"),false,maximum_materials)):
			return false
		for offset: Vector3i in Catalog.footprint(int(record.id) as Catalog.BlockType, record.rotation):
			var cell: Vector3i = record.anchor + offset
			if not _contains(cell, dimensions) or seen.has(cell) or buffer[_index_of(cell, dimensions)] != record.id:
				return false
			seen[cell] = true
	# Natural terrain IDs have no placement metadata; every ghost and functional
	# ID must, otherwise a large block or workstation would lose ownership.
	for i in range(buffer.size()):
		if buffer[i] != Catalog.BlockType.AIR and (blueprints or buffer[i] > Catalog.BlockType.SWORD and buffer[i] not in [Catalog.BlockType.FUEL_CRYSTAL,Catalog.BlockType.ORANGE_CRYSTAL]) and not seen.has(_cell_of(i, dimensions)):
			return false
	return true


static func _warehouse_records(records: Array, debris: Array, voxels: PackedByteArray,
		dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	var cells: Dictionary = {}
	var used: Dictionary = {}
	for stack: Variant in records:
		if not stack is Dictionary or not _cell(stack.get("cell"), false, dimensions) or cells.has(stack.cell) \
				or voxels[_index_of(stack.cell, dimensions)] != Catalog.BlockType.STOCKPILE \
				or not _integer(stack.get("stored_type"), -1, Catalog.Economy.group_count() - 1) or not _integer(stack.get("current_count"), 0, 4) \
				or not stack.get("item_indices") is Array or stack.item_indices.size() != stack.current_count:
			return false
		if (stack.current_count == 0) != (stack.stored_type == -1):
			return false
		cells[stack.cell] = true
		for index: Variant in stack.item_indices:
			if not _integer(index, 0, debris.size() - 1) or used.has(index) or not debris[index].stored \
					or _resource_type(int(debris[index].material_id) as Catalog.BlockType) != stack.stored_type:
				return false
			used[index] = true
	for i in range(debris.size()):
		if debris[i].stored and not used.has(i):
			return false
	return true


static func _workstations(records: Array, voxels: PackedByteArray,
		dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	var seen: Dictionary = {}
	for record: Variant in records:
		if not record is Dictionary or not _cell(record.get("cell"), false, dimensions) \
				or not record.get("id") is int or not Catalog.is_functional(int(record.id) as Catalog.BlockType) \
				or Catalog.craft_inputs(int(record.id) as Catalog.BlockType).is_empty() or Catalog.craft_output_material(int(record.id) as Catalog.BlockType) == Catalog.BlockType.AIR \
				or Catalog.craft_output_count(int(record.id) as Catalog.BlockType) <= 0 or seen.has(record.cell) \
				or voxels[_index_of(record.cell, dimensions)] != record.id:
			return false
		seen[record.cell] = true
	return true


static func _unit(record: Variant, dimensions: Vector3i = Integrity.DIMENSIONS, health_version: int = 0) -> bool:
	if not record is Dictionary or not _entity_transform(record) or not _cell(record.get("cell"), false, dimensions) \
			or not _health_pair(record, health_version):
		return false
	if Loadout.valid_owned(record.get("equipment_loadout")) and Equipment.health_bonus_for(record.equipment_loadout) > 0 and not record.has("equipment_health"): return false
	if record.has("equipment_health"):
		var stats: Variant = record.equipment_health
		if health_version != 1 or not stats is Dictionary or stats.size() != 3 or not _integer(stats.get("version"),1,1) \
				or not _number(stats.get("base_maximum"),1,10000) or not _integer(stats.get("bonus"),1,8000) \
				or not _integer(record.get("role"),1,6) or not WorkerRole.is_equippable(int(record.role)) or not Loadout.valid_owned(record.get("equipment_loadout")) \
				or stats.bonus != Equipment.health_bonus_for(record.equipment_loadout) or record.max_health != stats.base_maximum+stats.bonus:
			return false
	if record.has("regeneration") and (health_version != 1 or not preload("res://scripts/combat/unit_regeneration.gd").valid_state(record.regeneration)): return false
	if record.has("damage_profile") and (health_version != 1 or not preload("res://scripts/combat/unit_damage_profile.gd").valid(record.damage_profile)): return false
	if (record.has("falling") and not record.falling is bool) \
			or (record.has("velocity") and not _vector(record.velocity)):
		return false
	var segment: Variant = record.get("segment")
	if not segment is Dictionary or not segment.get("at_anchor") is bool or not _cell(segment.get("target"), false, dimensions) \
			or not segment.get("waypoints") is Array or segment.waypoints.size() > 16 \
			or not _integer(segment.get("waypoint_index"), 0, segment.waypoints.size()):
		return false
	if segment.has("return_support") and not _cell(segment.return_support, false, dimensions):
		return false
	for point: Variant in segment.waypoints:
		if not _vector(point):
			return false
	return segment.at_anchor or segment.waypoint_index < segment.waypoints.size()


static func _entity_transform(record: Dictionary) -> bool:
	return _vector(record.get("position")) and _transform(record.get("transform"))


static func _transform(value: Variant) -> bool:
	return value is Transform3D and value.is_finite() and absf(value.basis.determinant()) > 0.0001 \
		and value.basis.is_equal_approx(value.basis.orthonormalized())


static func _vector(value: Variant) -> bool:
	return value is Vector3 and value.is_finite()


static func _integer(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high


static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high


static func _rotation(value: Variant) -> bool:
	return _integer(value, 0, 3)


static func _contains(cell: Vector3i, dimensions: Vector3i) -> bool:
	return cell.x >= 0 and cell.x < dimensions.x and cell.y >= 0 and cell.y < dimensions.y \
		and cell.z >= 0 and cell.z < dimensions.z


static func _index_of(cell: Vector3i, dimensions: Vector3i) -> int:
	return cell.x + dimensions.x * (cell.z + dimensions.z * cell.y)


static func _cell_of(index: int, dimensions: Vector3i) -> Vector3i:
	@warning_ignore("integer_division")
	var y := index / (dimensions.x * dimensions.z)
	@warning_ignore("integer_division")
	var z := (index / dimensions.x) % dimensions.z
	return Vector3i(index % dimensions.x, y, z)


static func _cell(value: Variant, allow_invalid: bool = false,
		dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	return value is Vector3i and (_contains(value, dimensions) or (allow_invalid and value == Vector3i(-1, -1, -1)))


static func _cells(values: Variant, dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	if not values is Array or values.size() > dimensions.x * dimensions.y * dimensions.z:
		return false
	for value: Variant in values:
		if not _cell(value, false, dimensions):
			return false
	return true


static func _materials(values: Variant, allow_empty: bool = false, maximum: int = 16) -> bool:
	if not values is Array or values.size() > maximum or (not allow_empty and values.is_empty()):
		return false
	for value: Variant in values:
		if not _material(value):
			return false
	return true


# Wire IDs remain integers until validated; PackedByteArray and old saves retain the same byte values.
static func _voxel_id(id: int) -> bool:
	return id >= Catalog.BlockType.DIRT and id <= Catalog.BlockType.SWORD or id in [Catalog.BlockType.FUEL_CRYSTAL,Catalog.BlockType.ORANGE_CRYSTAL] or Catalog.is_buildable(id as Catalog.BlockType)


static func _resource_type(material: Catalog.BlockType) -> int:
	return Catalog.Economy.stack_group_for_material(int(material))

static func _material(value: Variant, allow_air: bool = false) -> bool:
	return value is int and ((allow_air and value == 0) or Catalog.is_resource_material(value as Catalog.BlockType))

static func _health_pair(record: Dictionary, version: int) -> bool:
	if version == 0:
		return _integer(record.get("max_health"),1,10000) and _integer(record.get("health"),1,record.max_health)
	return _number(record.get("max_health"),1.0,10000.0) and _number(record.get("health"),0.0,record.max_health) and record.health > 0.0

static func _craft_progress(record: Dictionary, station: Catalog.BlockType, recipe_key: String) -> bool:
	var heat_profile := Catalog.craft_heat_profile(station,recipe_key)
	if not heat_profile.is_empty():
		return record.version in [4,5] and record.work_seconds == 0.0 and preload("res://scripts/economy/heat_process.gd").valid_for_profile(record.get("heat_state"),heat_profile)
	if record.has("heat_state") or record.version in [4,5]: return false
	var total := Catalog.craft_work_units(station,recipe_key)
	if total > 0:
		return record.version == 3 and record.get("work_units") is int and record.work_units >= 0 and record.work_units <= total and record.work_seconds == 0.0
	return record.version != 3 and not record.has("work_units") and record.work_seconds <= Catalog.craft_seconds(station,recipe_key)


static func _worker_role(record: Dictionary, extended: bool, projectile_version: bool = false) -> bool:
	if not _integer(record.get("role"),0,6): return false
	if not WorkerRole.is_ranged(int(record.role)) and record.has("ranged_cooldown_remaining"): return false
	if WorkerRole.is_ranged(int(record.role)):
		if not projectile_version: return false
		if record.get("health") == 0:
			if record.has("ranged_cooldown_remaining"): return false
		else:
			var manifest: Variant = record.get("equipment_loadout")
			if not Loadout.valid_owned(manifest): return false
			var profile := Equipment.projectile_profile(manifest.key)
			if profile.is_empty() or not _number(record.get("ranged_cooldown_remaining"),0.0,float(profile.cooldown)): return false
	if record.role in [0,1]: return true
	if not extended or not WorkerRole.is_equippable(int(record.role)): return false
	if record.get("health") == 0: return not record.has("equipment_loadout")
	if not Loadout.valid_owned(record.get("equipment_loadout")): return false
	return Equipment.definition(record.equipment_loadout.key).legacy_role == record.role
