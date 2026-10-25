extends SceneTree
## Persistent ID contract: these numeric expectations describe existing saves,
## not gameplay magic numbers. Changing an enum must never silently renumber it.
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Definition = preload("res://scripts/economy/block_definition.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Debris = preload("res://scripts/economy/debris_block.gd")
const PATH := "res://.godot/block-type-enum-test.sav"
const CUSTOM_FIXTURE: Catalog.BlockType = 42 as Catalog.BlockType
const LEGACY_BYTES := [0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15, 42, 255]
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
	return ok


func _run() -> void:
	_check(ProjectSettings.get_setting("debug/gdscript/warnings/int_as_enum_without_cast") == 2,
		"project rejects implicit raw integer assignments to enum APIs")
	var symbols: Array[Catalog.BlockType] = [Catalog.BlockType.AIR, Catalog.BlockType.DIRT,
		Catalog.BlockType.STONE, Catalog.BlockType.ORE, Catalog.BlockType.GOLD,
		Catalog.BlockType.WOOD_LOG, Catalog.BlockType.WOOD_PLANK, Catalog.BlockType.SWORD,
		Catalog.BlockType.LARGE_BLOCK, Catalog.BlockType.STOCKPILE, Catalog.BlockType.STAIRS,
		Catalog.BlockType.WEAPON_RACK, Catalog.BlockType.CHOPPING_BLOCK, Catalog.BlockType.FORGE,
		Catalog.BlockType.CUSTOM, CUSTOM_FIXTURE, 255 as Catalog.BlockType]
	var encoded := PackedByteArray()
	for symbol: Catalog.BlockType in symbols:
		_check(typeof(symbol) == TYPE_INT, "enum has an integer wire representation")
		encoded.append(symbol)
	_check(encoded == PackedByteArray(LEGACY_BYTES), "all named types and extension IDs preserve old save bytes")
	_check(Debris.ResourceType.STONE_CHUNK == 0 and Catalog.BlockType.STONE == 2,
		"resource category and voxel ID remain distinct namespaces")
	_check(Catalog.RESOURCE_TO_MATERIAL[Debris.ResourceType.ORE_CHUNK] == Catalog.BlockType.ORE,
		"resource recipe conversion preserves ore identity")
	var cost: Dictionary[Catalog.BlockType, int] = Catalog.build_cost(Catalog.BlockType.FORGE)
	_check(cost == {Catalog.BlockType.STONE: 2}, "forge cost uses exact stone type and quantity")
	cost.clear()
	_check(Catalog.build_cost(Catalog.BlockType.FORGE).get(Catalog.BlockType.STONE) == 2,
		"typed returned cost cannot mutate the registry")
	for block_type: Catalog.BlockType in Catalog.buildable_ids():
		var prefab: Definition = Catalog.get_scene(block_type).instantiate()
		_check(prefab.block_id == block_type, "existing numeric tscn identity binds to enum property")
		prefab.free()
	_check(Catalog.BlockType.LOOM == 200 and Catalog.BlockType.CUSTOM == 15 and Catalog.is_buildable(Catalog.BlockType.LOOM) and not Catalog.is_buildable(Catalog.BlockType.CUSTOM), "new Loom byte leaves the historical first custom prefab ID available")
	_compressed_round_trip(encoded)
	print("%s: block type enum persistence (%d checks, %d failures)." % [
		"PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _compressed_round_trip(encoded: PackedByteArray) -> void:
	var voxels := PackedByteArray()
	voxels.resize(Integrity.VOLUME)
	voxels.fill(Catalog.BlockType.AIR)
	var blueprints := voxels.duplicate()
	for index in range(encoded.size()):
		voxels[index * 7919 % voxels.size()] = encoded[index]
	blueprints[Integrity.index_of(Vector3i(4, 5, 6))] = Catalog.BlockType.LARGE_BLOCK
	var writer := FileAccess.open_compressed(PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if not _check(writer != null, "ZSTD writer opens for enum-filled byte grids"):
		return
	writer.store_var({"voxels": voxels, "pending_voxels": blueprints,
		"material_id": Catalog.BlockType.ORE})
	writer.close()
	var reader := FileAccess.open_compressed(PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if not _check(reader != null, "ZSTD reader opens the saved byte grids"):
		DirAccess.remove_absolute(PATH)
		return
	var restored: Dictionary = reader.get_var(false)
	reader.close()
	_check(restored.voxels is PackedByteArray and restored.voxels.size() == Integrity.VOLUME,
		"1048576-cell world remains a PackedByteArray after load")
	_check(restored.voxels == voxels and restored.pending_voxels == blueprints,
		"world and blueprint buffers round-trip byte-for-byte")
	var material: Catalog.BlockType = int(restored.material_id) as Catalog.BlockType
	_check(material == Catalog.BlockType.ORE, "wire integer decodes back to the exact enum")
	_check(restored.voxels[7919 * 15 % voxels.size()] == CUSTOM_FIXTURE,
		"custom prefab ID survives without being clamped to built-in enum members")
	DirAccess.remove_absolute(PATH)
