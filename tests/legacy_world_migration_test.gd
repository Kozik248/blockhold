extends SceneTree
## Old 64x48x64 saves are validated and restrided without changing gameplay data.
## Godot --headless --path . --script res://tests/legacy_world_migration_test.gd
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const V = preload("res://scripts/system/save_state_validator.gd")
const OLD := Vector3i(64, 48, 64)
const OLD_VOLUME := 64 * 48 * 64
const TEST_PATH := "res://.godot/legacy-world-migration-test.sav"
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _index(cell: Vector3i) -> int:
	return cell.x + OLD.x * (cell.z + OLD.z * cell.y)


func _placement(data: Dictionary, cell: Vector3i, id: C.BlockType, rotation: int = 0,
		blueprint: bool = false) -> void:
	var key := "blueprints_voxels" if blueprint else "voxels"
	for offset: Vector3i in C.footprint(id, rotation):
		data[key][_index(cell + offset)] = id
	var record := {"anchor": cell, "id": id, "rotation": rotation,
		"footprint_dimensions": C.dimensions(id)}
	if not blueprint:
		record.material = C.BlockType.STONE
		record.materials = [C.BlockType.STONE]
	data["blueprint_states" if blueprint else "block_states"].append(record)


func _entity(cell: Vector3i) -> Dictionary:
	var position := Vector3(cell) + Vector3(0.5, 1.0, 0.5)
	return {"position": position, "transform": Transform3D(Basis.IDENTITY, position)}


func _unit(cell: Vector3i, hp: int = 80) -> Dictionary:
	var record := _entity(cell)
	record.merge({"cell": cell, "max_health": hp, "health": hp - 3, "falling": false,
		"velocity": Vector3(0.3, 0.0, 0.2),
		"segment": {"at_anchor": false, "target": cell + Vector3i.RIGHT,
			"return_support": cell, "waypoints": [record.position + Vector3.RIGHT], "waypoint_index": 0}})
	return record


func _body(cell: Vector3i, stored: bool, material: C.BlockType, resource: int) -> Dictionary:
	var body := _entity(cell)
	body.merge({"material_id": material, "resource_type": resource, "stored": stored,
		"sleeping": stored, "full_size": false, "linear_velocity": Vector3.ZERO,
		"angular_velocity": Vector3.ZERO})
	return body


func _fixture() -> Dictionary:
	var data := {"dimensions": OLD, "transform": Transform3D.IDENTITY, "preset": 7,
		"island_seed": 53179, "last_island_seed": 53179, "base_cell": Vector3i(32, 27, 32),
		"block_states": [], "blueprint_states": [], "pending_rotations": {}, "pending_salvage": {},
		"integrity": {"use_ground": false, "anchors": [Vector3i(4, 5, 6)]},
		"queued_removals": [Vector3i(10, 7, 18), Vector3i(17, 10, 41)], "collapse_remaining": 0.35,
		"workers": [], "enemies": [], "trees": [], "debris": [], "racks": [],
		"warehouses": [], "active_workstations": [], "task_markers": []}
	for key: String in ["voxels", "pending_voxels", "blueprints_voxels"]:
		var buffer := PackedByteArray()
		buffer.resize(OLD_VOLUME)
		data[key] = buffer
	for cell: Vector3i in [Vector3i(4, 5, 6), Vector3i(63, 47, 63)]:
		data.voxels[_index(cell)] = C.BlockType.STONE
	data.voxels[_index(Vector3i(17, 10, 41))] = C.BlockType.ORE
	data.voxels[_index(Vector3i(29, 16, 35))] = C.BlockType.DIRT
	_placement(data, Vector3i(10, 7, 18), C.BlockType.LARGE_BLOCK, 2)
	_placement(data, Vector3i(20, 9, 24), C.BlockType.STOCKPILE)
	_placement(data, Vector3i(25, 9, 24), C.BlockType.CHOPPING_BLOCK)
	_placement(data, Vector3i(22, 9, 30), C.BlockType.WEAPON_RACK)
	_placement(data, Vector3i(14, 13, 30), C.BlockType.LARGE_BLOCK, 3, true)
	var pending := Vector3i(48, 12, 49)
	data.pending_voxels[_index(pending)] = C.BlockType.STONE
	data.pending_rotations[pending] = 2
	data.pending_salvage[pending] = [C.BlockType.WOOD_PLANK]
	var worker := _unit(Vector3i(60, 7, 45), 100)
	worker.merge({"role": 0, "carried_material": C.BlockType.WOOD_PLANK, "autonomy_enabled": true})
	data.workers.append(worker)
	data.enemies.append(_unit(Vector3i(61, 7, 45)))
	var tree := _entity(Vector3i(29, 16, 35))
	tree.cell = Vector3i(29, 16, 35)
	data.trees.append(tree)
	data.debris.append(_body(Vector3i(20, 9, 24), true, C.BlockType.STONE, 0))
	data.debris.append(_body(Vector3i(50, 15, 37), false, C.BlockType.ORE, 1))
	data.warehouses.append({"cell": Vector3i(20, 9, 24), "stored_type": 0,
		"current_count": 1, "item_indices": [0]})
	data.racks.append({"cell": Vector3i(22, 9, 30), "built_block": true, "active": true, "charges": 1})
	data.active_workstations.append({"cell": Vector3i(25, 9, 24), "id": C.BlockType.CHOPPING_BLOCK})
	data.task_markers.append({"anchor": Vector3i(40, 30, 33), "volume": Vector3i(9, 7, 9),
		"task_type": 0, "preserve_stairs": true})
	var crystal := _entity(data.base_cell)
	crystal.merge({"cell": data.base_cell, "max_health": 100, "health": 73, "active": true,
		"emergency_seconds": 15.0, "emergency_elapsed": 4.0, "retry_time": 0.0})
	data.crystal = crystal
	data.spawner = {"spawn_cell": Vector3i(61, 7, 45), "spawn_interval": 15.0,
		"seconds_remaining": 7.0, "spawning_enabled": true, "max_enemies": 12}
	data.camera = {"position": Vector3(32, 28, 32), "yaw": 40.0, "pitch": -40.0, "distance": 30.0}
	return data


func _run() -> void:
	var source := _fixture()
	_check(V.validate(source) != OK, "legacy layout requires explicit normalization, not current byte strides")
	var normalized := V.normalize_world(source)
	_check(normalized.error == OK, "former complete document migrates")
	if normalized.error != OK:
		print("FAIL: legacy migration source rejected (%d)." % normalized.error)
		quit(1)
		return
	var migrated: Dictionary = normalized.data
	_check(migrated.dimensions == Vector3i(128, 64, 128), "destination dimensions are128x64x128")
	_check(V.validate(migrated) == OK, "migrated document passes current strict validation")
	_check(source.dimensions == OLD and source.voxels.size() == OLD_VOLUME, "normalizer leaves caller's source unchanged")
	for key: String in ["voxels", "pending_voxels", "blueprints_voxels"]:
		_check(migrated[key].size() == I.VOLUME, key + " grows to exactly1MiB")
		var matches := true
		for y in range(OLD.y):
			for z in range(OLD.z):
				for x in range(OLD.x):
					var cell := Vector3i(x, y, z)
					if migrated[key][I.index_of(cell)] != source[key][_index(cell)]:
						matches = false
		_check(matches, key + " preserves every former cell despite changed row and layer strides")
		_check(migrated[key].count(C.BlockType.AIR) - source[key].count(C.BlockType.AIR) == I.VOLUME - OLD_VOLUME,
			key + " newly added space contains only AIR")
	for key: String in source:
		if key not in ["dimensions", "voxels", "pending_voxels", "blueprints_voxels"]:
			_check(migrated[key] == source[key], key + " keeps coordinates, IDs and gameplay state unchanged")
	_check(V.normalize_world(migrated).data == migrated, "normalizing current saves is idempotent")
	_test_rejected_sources(source)
	_test_compressed_load(source, migrated)
	print("%s: legacy world migration (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_rejected_sources(source: Dictionary) -> void:
	var broken := source.duplicate(true)
	broken.dimensions = Vector3i(32, 32, 32)
	_check(V.normalize_world(broken).error != OK, "unsupported grid layout rejected")
	broken = source.duplicate(true)
	broken.voxels.resize(OLD_VOLUME - 1)
	_check(V.normalize_world(broken).error != OK, "truncated former buffer rejected before copying")
	broken = source.duplicate(true)
	broken.voxels[_index(Vector3i(14, 13, 30))] = C.BlockType.STONE
	_check(V.normalize_world(broken).error != OK, "former solid/blueprint overlap rejected")
	broken = source.duplicate(true)
	broken.pending_voxels[_index(Vector3i(7, 8, 9))] = 255
	_check(V.normalize_world(broken).error != OK, "unknown former voxel ID rejected")
	broken = source.duplicate(true)
	broken.queued_removals.append(Vector3i(64, 12, 4))
	_check(V.normalize_world(broken).error != OK, "newly possible X coordinate still invalid in former queued removals")
	broken = source.duplicate(true)
	broken.integrity.anchors.append(Vector3i(12, 48, 4))
	_check(V.normalize_world(broken).error != OK, "newly possible Y coordinate still invalid in former supports")
	broken = source.duplicate(true)
	broken.workers[0].segment.target = Vector3i(12, 5, 64)
	_check(V.normalize_world(broken).error != OK, "former agent segment cannot reach beyond former Z bounds")
	broken = source.duplicate(true)
	broken.task_markers[0].volume.x = 40
	_check(V.normalize_world(broken).error != OK, "former flag volume cannot stretch into newly available area")
	broken = source.duplicate(true)
	broken.pending_rotations[Vector3i(64, 12, 49)] = 1
	_check(V.normalize_world(broken).error != OK, "former per-cell metadata bounds are checked before voxel indexing")
	broken = source.duplicate(true)
	broken.voxels[_index(Vector3i(10, 7, 18))] = C.BlockType.AIR
	_check(V.normalize_world(broken).error != OK, "former ownership metadata must still cover its exact footprint")


func _test_compressed_load(source: Dictionary, expected: Dictionary) -> void:
	var manager := root.get_node_or_null("SaveManager")
	_check(manager != null, "SaveManager autoload available for real compressed migration")
	if manager == null:
		return
	var original_path: String = manager.save_path
	manager.save_path = TEST_PATH
	for suffix: String in ["", ".tmp", ".bak"]:
		var path := ProjectSettings.globalize_path(TEST_PATH + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var written: Error = manager._write_snapshot({"version": 1, "world": source})
	_check(written == OK, "real ZSTD snapshot with original former layout written")
	if written == OK:
		var result: Dictionary = manager.read_save()
		_check(result.error == OK and result.data.world == expected, "SaveManager.read_save migrates compressed former document before world teardown")
		var file := FileAccess.open_compressed(TEST_PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if file != null:
			file.get_buffer(44)
			var raw: Dictionary = bytes_to_var(file.get_buffer(file.get_length() - 44))
			_check(raw.world.dimensions == OLD, "loading does not silently overwrite player's former save on disk")
			file.close()
	for suffix: String in ["", ".tmp", ".bak"]:
		var path := ProjectSettings.globalize_path(TEST_PATH + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	manager.save_path = original_path
