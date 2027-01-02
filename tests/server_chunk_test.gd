extends SceneTree
## Direct PhysicsServer3D chunk ownership under the real Jolt backend.
## No settings.cfg writes. Queries also force Jolt's deferred shape/BVH build,
## so this test does not mistake cheap RID uploads for eliminated BVH work.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const TARGET := Vector3i(15, 1, 8)
const NEXT := Vector3i(16, 1, 8)
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _fixture(offset := Vector3.ZERO, yaw := 0.0) -> Node3D:
	var scene: Node3D = load("res://scenes/main.tscn").instantiate()
	scene.position = offset
	scene.rotation.y = yaw
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.tree_probability = 0.0
	world.preset = 7
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_node("WorkerAI").autonomy_enabled = false
	for z in range(2, 13):
		for x in range(2, 19):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.STONE
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.ORE
	world.voxels[Integrity.index_of(NEXT)] = Catalog.BlockType.STONE
	var anchors: Array[Vector3i] = []
	world.get_node("StructuralIntegrityManager").set_anchors(anchors, true)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	return scene


func _ray(world: Node3D, cell: Vector3i) -> Dictionary:
	var middle := Vector3(cell) + Vector3(0.5, 0.5, 0.5)
	var query := PhysicsRayQueryParameters3D.create(world.to_global(middle + Vector3.UP * 5.0),
		world.to_global(middle + Vector3.DOWN * 5.0), 2)
	return world.get_world_3d().direct_space_state.intersect_ray(query)


func _update(world: Node, cell: Vector3i) -> void:
	var cells: Array[Vector3i] = [cell]
	world._rebuild_static(cells)


func _wait(world: Node) -> bool:
	var deadline := Time.get_ticks_msec() + 1200000 # Background geometry needs time, not frames.
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if not world.is_chunk_update_pending():
			# Separate physics thread permits direct queries only in its sync window.
			await physics_frame
			return true
	return false


func _run() -> void:
	await _test_server_contract()
	await _test_chunk_rays_and_reuse()
	await _test_epoch_and_lifetime()
	print("%s: server chunks (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_server_contract() -> void:
	var owner := Node3D.new()
	root.add_child(owner)
	owner.position = Vector3(-30.0, 2.0, -30.0)
	var faces := BoxMesh.new().get_faces()
	var shape := PhysicsServer3D.concave_polygon_shape_create()
	PhysicsServer3D.shape_set_data(shape, {"faces": faces, "backface_collision": false})
	var data: Dictionary = PhysicsServer3D.shape_get_data(shape)
	_check(data.faces == faces and data.backface_collision == false, "concave server data round-trips both required keys")
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, 2)
	PhysicsServer3D.body_set_collision_mask(body, 4)
	PhysicsServer3D.body_attach_object_instance_id(body, owner.get_instance_id())
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, owner.global_transform)
	PhysicsServer3D.body_add_shape(body, shape)
	PhysicsServer3D.body_set_space(body, owner.get_world_3d().space)
	await physics_frame
	var query := PhysicsRayQueryParameters3D.create(owner.position + Vector3.UP * 3.0,
		owner.position + Vector3.DOWN * 3.0, 2)
	var started := Time.get_ticks_usec()
	var hit := owner.get_world_3d().direct_space_state.intersect_ray(query)
	print("SERVER_QUERY_DIAGNOSTIC first_query_usec=", Time.get_ticks_usec() - started,
		" (may include pending Jolt shape build; not a performance assertion)")
	_check(not hit.is_empty() and hit.rid == body, "server body is queryable without a StaticBody3D node")
	if not hit.is_empty():
		_check(hit.collider == owner and hit.collider_id == owner.get_instance_id(), "attached Node3D resolves raycast collider and instance ID")
	_check(PhysicsServer3D.body_get_shape_count(body) == 1
		and PhysicsServer3D.body_get_shape(body, 0) == shape, "server body owns exactly its registered concave shape")
	PhysicsServer3D.body_clear_shapes(body)
	_check(PhysicsServer3D.body_get_shape_count(body) == 0, "clear shapes removes collision membership")
	_check(PhysicsServer3D.shape_get_data(shape).faces == faces, "clear shapes does not free an independently owned shape RID")
	_check(owner.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "cleared collision stops ray hits immediately after pending flush")
	PhysicsServer3D.body_set_space(body, RID())
	PhysicsServer3D.free_rid(body)
	PhysicsServer3D.free_rid(shape)
	owner.free()


func _test_chunk_rays_and_reuse() -> void:
	var scene := _fixture(Vector3(73.0, 12.0, -41.0), 0.3)
	var world: Node3D = scene.get_node("VoxelWorldManager")
	await physics_frame
	var record: Dictionary = world._render_chunks[Vector3i.ZERO]
	_check(record.body_rid.is_valid() and record.shape_rid.is_valid(), "nonempty chunk has direct body and shape handles")
	_check(record.root.find_children("*", "StaticBody3D", true, false).is_empty()
		and record.root.find_children("*", "CollisionShape3D", true, false).is_empty(), "chunk stores no physics body or shape scene nodes")
	_check(PhysicsServer3D.body_get_mode(record.body_rid) == PhysicsServer3D.BODY_MODE_STATIC
		and PhysicsServer3D.body_get_collision_layer(record.body_rid) == 2, "chunk server body is static and on terrain collision layer")
	_check(PhysicsServer3D.body_get_space(record.body_rid) == world.get_world_3d().space, "chunk uses its viewport physics space")
	var hit := _ray(world, TARGET)
	_check(not hit.is_empty(), "translated and rotated world still has its terrain collider in the right place")
	if not hit.is_empty():
		_check(hit.rid == record.body_rid and hit.collider == record.root
			and hit.collider_id == record.root.get_instance_id(), "chunk ray hit resolves its stable root identity")
		_check(world.to_local(hit.position).is_equal_approx(Vector3(TARGET) + Vector3(0.5, 1.0, 0.5)), "ray hits the visible voxel top after world transform")
	var body: RID = record.body_rid
	var original: RID = record.shape_rid
	var old_faces: PackedVector3Array = record.faces
	_update(world, TARGET) # Identical geometry must not rebuild Jolt's BVH.
	_check(await _wait(world), "unchanged revision uploads without blocking the main loop")
	record = world._render_chunks[Vector3i.ZERO]
	_check(record.body_rid == body and record.shape_rid == original
		and record.faces == old_faces, "identical collision faces reuse the body and shape RID")
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(world._render_chunks[Vector3i.ZERO].shape_rid == original, "enqueue retains collision until the replacement is committed")
	_check(await _wait(world), "changed collision eventually commits a latest revision")
	record = world._render_chunks[Vector3i.ZERO]
	_check(record.body_rid == body and record.shape_rid != original, "edited terrain replaces only the concave shape handle")
	_check(PhysicsServer3D.body_get_shape_count(body) == 1
		and PhysicsServer3D.body_get_shape(body, 0) == record.shape_rid, "old shape membership is replaced without accumulating collider copies")
	_check(PhysicsServer3D.shape_get_data(record.shape_rid).faces == record.faces,
		"backend shape receives the same immutable triangle faces as the chunk record")
	hit = _ray(world, TARGET)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, 1.0), "removed voxel no longer leaves a phantom top collision")
	for z in range(2, 13):
		for x in range(2, 16):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(await _wait(world), "emptying a chunk finishes its collision update")
	record = world._render_chunks[Vector3i.ZERO]
	_check(not record.shape_rid.is_valid() and PhysicsServer3D.body_get_shape_count(body) == 0
		and record.faces.is_empty(), "empty chunk clears and frees its shape while retaining its reusable body")
	_check(_ray(world, TARGET).is_empty() and not _ray(world, NEXT).is_empty(), "empty collision affects only the intended chunk")
	var remaining_ray := PhysicsRayQueryParameters3D.create(world.to_global(Vector3(NEXT) + Vector3(0.5, 6.0, 0.5)),
		world.to_global(Vector3(NEXT) + Vector3(0.5, -4.0, 0.5)), 2)
	var space := world.get_world_3d().direct_space_state
	scene.free()
	_check(space.intersect_ray(remaining_ray).is_empty(), "freeing the scene removes direct bodies from their physics space")


func _test_epoch_and_lifetime() -> void:
	var scene := _fixture()
	var world: Node3D = scene.get_node("VoxelWorldManager")
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	var obsolete_epoch: int = world._chunk_epoch
	var saved: Dictionary = world.serialize()
	_check(world.deserialize(saved) == OK, "load safely rebuilds direct colliders while old pool work is active")
	_check(world._chunk_epoch != obsolete_epoch and not world.is_chunk_update_pending(), "load advances epoch and completes a synchronous collider barrier")
	var current: RID = world._render_chunks[Vector3i.ZERO].shape_rid
	for _frame in range(20):
		await process_frame
	await physics_frame
	var loaded_hit := _ray(world, TARGET)
	_check(world._render_chunks[Vector3i.ZERO].shape_rid == current
		and not loaded_hit.is_empty() and is_equal_approx(world.to_local(loaded_hit.position).y, 1.0), "obsolete background result cannot overwrite the loaded collision")
	world.preset = 0
	world._generate_demo()
	_check(world._render_chunks.is_empty(), "preset change releases all direct render-chunk records")
	_check(_ray(world, TARGET).is_empty(), "old chunk physics disappears when returning to the legacy flat demo")
	scene.free()
	scene = _fixture(Vector3(110.0, 20.0, 90.0))
	world = scene.get_node("VoxelWorldManager")
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	var query := PhysicsRayQueryParameters3D.create(world.to_global(Vector3(NEXT) + Vector3(0.5, 6.0, 0.5)),
		world.to_global(Vector3(NEXT) + Vector3(0.5, -4.0, 0.5)), 2)
	var space := world.get_world_3d().direct_space_state
	scene.free()
	await process_frame
	await process_frame
	await physics_frame
	_check(space.intersect_ray(query).is_empty(), "shutdown with active jobs drains work and frees its server bodies")
