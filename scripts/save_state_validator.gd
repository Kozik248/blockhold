extends RefCounted
## Walidacja całego dokumentu PRZED skasowaniem choć jednej encji.
const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/block_catalog.gd")
const MAX_ENTITIES := Integrity.VOLUME
const LEGACY_DIMENSIONS := Vector3i(64, 48, 64)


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
	if not _placements(data.get("block_states"), data.voxels, false, dimensions) \
			or not _placements(data.get("blueprint_states"), data.blueprints_voxels, true, dimensions):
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
			if key == "pending_salvage" and not _materials(data[key][cell], true):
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
				or not _integer(marker.get("task_type"), 0, 0) \
				or not marker.get("volume") is Vector3i:
			return ERR_FILE_CORRUPT
		var size: Vector3i = marker.volume
		var anchor: Vector3i = marker.anchor
		if marker.has("preserve_stairs") and not marker.preserve_stairs is bool:
			return ERR_FILE_CORRUPT
		if marker.get("preserve_stairs", false) and (size.x < 3 or size.z < 3 or size.y > 2 * (size.x + size.z) - 4):
			return ERR_FILE_CORRUPT
		if size.x < 1 or size.y < 1 or size.z < 1 or size.x > dimensions.x - anchor.x \
				or size.y > anchor.y + 1 or size.z > dimensions.z - anchor.z:
			return ERR_FILE_CORRUPT
	for unit: Variant in data.workers:
		if not _unit(unit, dimensions) or not _integer(unit.get("role"), 0, 1) \
				or not _integer(unit.get("carried_material"), Catalog.BlockType.AIR, Catalog.BlockType.SWORD) or not unit.get("autonomy_enabled") is bool:
			return ERR_FILE_CORRUPT
	for unit: Variant in data.enemies:
		if not _unit(unit, dimensions):
			return ERR_FILE_CORRUPT
	var tree_cells: Dictionary = {}
	for tree: Variant in data.trees:
		if not tree is Dictionary or not _entity_transform(tree) or not _cell(tree.get("cell"), false, dimensions) \
				or tree_cells.has(tree.cell) or data.voxels[_index_of(tree.cell, dimensions)] == Catalog.BlockType.AIR:
			return ERR_FILE_CORRUPT
		tree_cells[tree.cell] = true
	for body: Variant in data.debris:
		if not body is Dictionary or not _entity_transform(body) \
				or not _integer(body.get("material_id"), Catalog.BlockType.DIRT, Catalog.BlockType.SWORD) \
				or not _integer(body.get("resource_type"), 0, 4) \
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
	if not spawner is Dictionary or not _cell(spawner.get("spawn_cell"), true, dimensions) \
			or not _number(spawner.get("spawn_interval"), 0.1, 300.0) \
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
	return OK


static func _placements(records: Variant, buffer: PackedByteArray, blueprints: bool,
		dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	if not records is Array or records.size() > dimensions.x * dimensions.y * dimensions.z:
		return false
	var seen: Dictionary = {}
	for record: Variant in records:
		if not record is Dictionary or not _cell(record.get("anchor"), false, dimensions) \
				or not record.get("id") is int or not Catalog.is_buildable(int(record.id) as Catalog.BlockType) or not _rotation(record.get("rotation")):
			return false
		# New saves pin the authored footprint to its ID. Legacy records without
		# this optional field keep loading, provided their voxel coverage is valid.
		if record.has("footprint_dimensions") and (not record.footprint_dimensions is Vector3i \
				or record.footprint_dimensions != Catalog.dimensions(int(record.id) as Catalog.BlockType)):
			return false
		if not blueprints and (not _integer(record.get("material"), Catalog.BlockType.DIRT, Catalog.BlockType.SWORD) \
				or not _materials(record.get("materials"))):
			return false
		for offset: Vector3i in Catalog.footprint(int(record.id) as Catalog.BlockType, record.rotation):
			var cell: Vector3i = record.anchor + offset
			if not _contains(cell, dimensions) or seen.has(cell) or buffer[_index_of(cell, dimensions)] != record.id:
				return false
			seen[cell] = true
	# Natural terrain IDs have no placement metadata; every ghost and functional
	# ID must, otherwise a large block or workstation would lose ownership.
	for i in range(buffer.size()):
		if buffer[i] != Catalog.BlockType.AIR and (blueprints or buffer[i] > Catalog.BlockType.SWORD) and not seen.has(_cell_of(i, dimensions)):
			return false
	return true


static func _warehouse_records(records: Array, debris: Array, voxels: PackedByteArray,
		dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	var cells: Dictionary = {}
	var used: Dictionary = {}
	for stack: Variant in records:
		if not stack is Dictionary or not _cell(stack.get("cell"), false, dimensions) or cells.has(stack.cell) \
				or voxels[_index_of(stack.cell, dimensions)] != Catalog.BlockType.STOCKPILE \
				or not _integer(stack.get("stored_type"), -1, 4) or not _integer(stack.get("current_count"), 0, 4) \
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


static func _unit(record: Variant, dimensions: Vector3i = Integrity.DIMENSIONS) -> bool:
	if not record is Dictionary or not _entity_transform(record) or not _cell(record.get("cell"), false, dimensions) \
			or not _integer(record.get("max_health"), 1, 10000) or not _integer(record.get("health"), 1, record.max_health):
		return false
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


static func _materials(values: Variant, allow_empty: bool = false) -> bool:
	if not values is Array or values.size() > 16 or (not allow_empty and values.is_empty()):
		return false
	for value: Variant in values:
		if not _integer(value, Catalog.BlockType.DIRT, Catalog.BlockType.SWORD):
			return false
	return true


# Wire IDs remain integers until validated; PackedByteArray and old saves retain the same byte values.
static func _voxel_id(id: int) -> bool:
	return id >= Catalog.BlockType.DIRT and id <= Catalog.BlockType.SWORD or Catalog.is_buildable(id as Catalog.BlockType)


static func _resource_type(material: Catalog.BlockType) -> DebrisBlock.ResourceType:
	match material:
		Catalog.BlockType.ORE, Catalog.BlockType.GOLD: return DebrisBlock.ResourceType.ORE_CHUNK
		Catalog.BlockType.WOOD_LOG: return DebrisBlock.ResourceType.WOOD_LOG
		Catalog.BlockType.WOOD_PLANK: return DebrisBlock.ResourceType.WOOD_PLANK
		Catalog.BlockType.SWORD: return DebrisBlock.ResourceType.SWORD
	return DebrisBlock.ResourceType.STONE_CHUNK
