extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	check(C.register_scene(load("res://scenes/fixtures/test_bulk_construction.tscn")), "synthetic receipt fixture registers")
	var target := Vector3i(8,1,8)
	var materials: Array[int] = []
	for i in range(52): materials.append(C.BlockType.STONE if i < 40 else C.BlockType.WOOD_PLANK)
	world._register_block(target,49 as C.BlockType,0,C.BlockType.STONE,materials)
	Fixture.sync(world)
	var detached: Array[Vector3i] = [target]
	var changed: Array[Vector3i] = []
	world._transfer_detached(detached,changed)
	var staged := world.serialize()
	check(staged.pending_salvage[target].size() == 52 and staged.pending_resource_ids[target].size() == 52 and staged.pending_material_keys[target].size() == 52, "structural queue keeps all material, key and ID entries")
	check(Validator.validate(staged) == OK and world.deserialize(staged) == OK, "large structurally pending receipt survives normal validation/load")
	var worker := world.get_workers()[0]
	var legacy := staged.duplicate(true)
	legacy.erase("construction_materials_version")
	check(world.deserialize(legacy) == ERR_FILE_CORRUPT and world.get_workers()[0] == worker, "legacy pending receipt retains prior sixteen-item bound")
	var corrupt := staged.duplicate(true)
	corrupt.pending_resource_ids[target].pop_back()
	check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.get_workers()[0] == worker, "short pending ID array rejects before teardown")
	corrupt = staged.duplicate(true)
	corrupt.pending_material_keys[target][0] = "wood_plank"
	check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "pending semantic material mismatch rejects")
	corrupt = staged.duplicate(true)
	corrupt.pending_resource_ids[target][1] = corrupt.pending_resource_ids[target][0]
	check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "duplicate pending physical identity rejects")
	world.get_debris_pool().activations_per_frame = 0
	world._spawn_wave()
	var released := world.serialize()
	var center := world.to_global(Vector3(target)+Vector3.ONE*0.5)
	check(released.debris.size() == 52 and released.debris.all(func(item: Dictionary): return item.resource_id in staged.pending_resource_ids[target]), "structural release keeps every original queued identity")
	check(released.debris.all(func(item: Dictionary): return absf(item.position.x-center.x) <= 0.23 and absf(item.position.z-center.z) <= 0.23), "large structural release also uses compact support-cell columns")
	var hashes := {}
	for path: String in ["res://scripts/economy/economy_catalog.gd","res://scripts/economy/block_definition.gd","res://scripts/system/save_state_validator.gd","res://scripts/world/voxel_world_manager.gd","res://tools/check_large_pending_receipts.gd"]:
		hashes[path] = FileAccess.get_sha256(path)
	var report := {"schema_version":1,"checks":checks,"failures":failures,"passed":failures == 0,"scope":"synthetic 52-material structural queue; native payment/deconstruction tested separately","source_sha256":hashes}
	var out := FileAccess.open("res://output/m4-large-pending-receipts.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"  "))
	out.close()
	scene.free()
	print("%s: large pending structural receipts (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
