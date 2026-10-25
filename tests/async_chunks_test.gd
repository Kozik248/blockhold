extends SceneTree
## Real WorkerThreadPool integration: revision races, boundaries, physics custody,
## save/load while a chunk is rebuilding, and disposal of unfinished jobs.
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const TARGET := Vector3i(15, 1, 8)
const NEXT := Vector3i(16, 1, 8)
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func _fixture(threaded: bool = true) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.tree_probability = 0.0
	world.preset = 7
	world.threaded_chunk_updates = threaded
	world.max_chunk_jobs = 2
	world.chunk_uploads_per_frame = 1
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
	world.get_node("WorkerAI").reset_to(Vector3i(8, 0, 8))
	return scene


func _update(world: Node, cell: Vector3i) -> void:
	var changed: Array[Vector3i] = [cell]
	world._rebuild_static(changed)


func _wait_updates(world: Node, limit: int = 1200) -> bool:
	# Process frames are intentional: chunk uploads must also progress outside a
	# manual physics callback. The loop never blocks the pool with wait().
	for _frame in range(limit):
		await process_frame
		if not world.is_chunk_update_pending():
			return true
	return false


func _run() -> void:
	print("SECTION: upload budget")
	await _test_upload_budget_per_physics_frame()
	print("SECTION: revisions")
	await _test_revision_coalescing()
	print("SECTION: delayed resource/save")
	await _test_delayed_resource_and_save()
	print("SECTION: collapse")
	await _test_collapse_barrier()
	print("SECTION: epoch/shutdown")
	await _test_epoch_and_shutdown()
	print("SECTION: mutation race")
	await _test_integrity_mutation_race()
	print("SECTION: anchor race")
	await _test_integrity_anchor_race()
	print("SECTION: load/reset")
	await _test_integrity_load_and_reset()
	print("SECTION: save before commit")
	_test_save_before_integrity_commit()
	print("SECTION: loaded BFS")
	_test_loaded_bfs_repair_rebuilds_all_chunks()
	print("SECTION: synchronous fallback")
	_test_synchronous_fallback()
	print("SECTION: CCD")
	_test_adaptive_ccd()
	print("SECTION: large island")
	await _profile_large_island_removal()
	print("%s: async chunks (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_upload_budget_per_physics_frame() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.set_process(false) # The test alone controls upload polling.
	var original: Dictionary = {}
	for key: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0)]:
		original[key] = world._render_chunks[key].shape_rid
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	world.voxels[Integrity.index_of(NEXT)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(world._chunk_jobs.size() == 2, "upload budget fixture schedules two actual neighboring worker jobs")
	# wait_for_task_completion would delete task metadata before world._process
	# reclaims it. Leave both real task IDs intact while waiting for completion.
	var completed := false
	for _frame in range(1200):
		completed = true
		for record: Dictionary in world._chunk_jobs.values():
			if not WorkerThreadPool.is_task_completed(record.id):
				completed = false
				break
		if completed:
			break
		await process_frame
	_check(completed, "both real geometry jobs finish before manually polling their uploads")
	if not completed:
		scene.free()
		return
	var frame := Engine.get_physics_frames()
	world._process(0.0)
	_check(world._chunk_jobs.size() == 1 and world._chunk_uploads.size() == 1,
		"the first render poll schedules exactly one completed collider upload")
	world._process(0.0)
	_check(Engine.get_physics_frames() == frame and world._chunk_jobs.size() == 1
		and world._chunk_uploads.size() == 1,
		"a second render poll in the same physics frame cannot accumulate another BVH upload")
	await physics_frame
	_check(Engine.get_physics_frames() != frame, "the upload budget resumes only after a real physics frame advances")
	world._process(0.0)
	_check(world._chunk_jobs.is_empty(), "the remaining completed worker result becomes eligible after physics sync")
	world.set_process(true)
	_check(await _wait_updates(world), "deferred collider assignments complete after both budgeted uploads")
	for key: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0)]:
		var record: Dictionary = world._render_chunks[key]
		_check(world._chunk_applied.get(key, -1) == world._chunk_revisions.get(key, -2)
			and record.shape_rid != original[key] and record.shape_rid.is_valid()
			and PhysicsServer3D.shape_get_data(record.shape_rid).faces == record.faces,
			"each budgeted neighboring result eventually installs its latest real collision faces")
	scene.free()


func _test_revision_coalescing() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_check(not world.is_chunk_update_pending(), "initial generation completes collision meshes before agents start")
	_check(world._render_chunks.has(Vector3i.ZERO) and world._render_chunks.has(Vector3i(1, 0, 0)),
		"fixture crosses the X=16 render chunk boundary")
	var original_shapes: Dictionary = {}
	for key: Vector3i in world._render_chunks:
		original_shapes[key] = world._render_chunks[key].shape_rid
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(world.is_chunk_update_pending(), "a gameplay edit schedules background work instead of waiting for meshes")
	_check(world.last_updated_render_chunks == 2, "boundary edit invalidates both touching chunks")
	for key: Vector3i in original_shapes:
		_check(world._render_chunks[key].shape_rid == original_shapes[key],
			"enqueue preserves the existing collider until the main-thread upload")
	var first_revision: int = world._chunk_revisions[Vector3i.ZERO]
	# The first worker result now belongs to an old snapshot. Intermediate edits
	# must coalesce, while the very last snapshot still contains the ore cell.
	for edit in range(7):
		world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR if edit % 2 == 0 else Catalog.BlockType.STONE
		_update(world, TARGET)
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.ORE
	_update(world, TARGET)
	_check(world._chunk_revisions[Vector3i.ZERO] > first_revision, "each new edit invalidates older results")
	_check(await _wait_updates(world), "coalesced background updates finish without a blocking wait")
	for key: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0)]:
		_check(world._chunk_applied.get(key, -1) == world._chunk_revisions.get(key, -2),
			"only the final revision becomes the active collider")
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.ORE, "worker jobs never mutate authoritative voxel buffers")
	_check(world.max_observed_chunk_jobs <= world.max_chunk_jobs, "in-flight job count respects the configured limit")
	_check(world.chunk_jobs_started > 0, "gameplay actually used WorkerThreadPool")
	_check(world.chunk_discarded_results > 0, "outdated snapshot results were discarded")
	var shape: RID = world._render_chunks[Vector3i.ZERO].shape_rid
	_check(shape.is_valid() and PhysicsServer3D.shape_get_type(shape) == PhysicsServer3D.SHAPE_CONCAVE_POLYGON
		and not PhysicsServer3D.shape_get_data(shape).faces.is_empty(),
		"the uploaded static collider uses generated triangle faces")
	scene.free()


func _test_delayed_resource_and_save() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.request_remove_voxel(TARGET)
	var started := Time.get_ticks_usec()
	world._physics_process(1.0 / 60.0)
	var tick_usec := Time.get_ticks_usec() - started
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.AIR, "removal updates authoritative occupancy immediately")
	_check(world.is_chunk_update_pending(), "mined terrain collision is still being replaced asynchronously")
	_check(world.get_node("Debris").get_child_count() == 0, "ore cannot materialize inside the old static collider")
	var snapshot: Dictionary = world.serialize()
	var ore_records := 0
	for record: Dictionary in snapshot.debris:
		if record.material_id == Catalog.BlockType.ORE:
			ore_records += 1
	_check(ore_records == 1, "saving before collision completion preserves the delayed resource exactly once")
	_check(await _wait_updates(world), "mined chunk collision catches up")
	_print_physics_profile(world, "small", tick_usec)
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 1, "finished collision update releases one physical ore chunk")
	var body: Node3D = world.get_node("Debris").get_child(0)
	_check(body.material_id == Catalog.BlockType.ORE and not body.freeze, "released resource keeps its type and active physics")
	_check(body.global_position.is_equal_approx(world.to_global(Vector3(TARGET) + Vector3.ONE * 0.5)),
		"the delayed drop preserves its exact original position")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 1, "later world ticks do not duplicate an already released resource")
	_check(world.deserialize(snapshot) == OK, "save taken during a background update restores successfully")
	_check(not world.is_chunk_update_pending(), "load establishes all static collision before restoring physical debris")
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.AIR and world.get_node("Debris").get_child_count() == 1,
		"load restores the removal and its resource without resurrecting or losing either")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 1, "post-load world tick cannot replay the delayed drop")
	scene.free()


func _test_adaptive_ccd() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var point: Vector3 = world.to_global(Vector3(8.5, 8.0, 8.5))
	var small: RigidBody3D = world.spawn_debris(Catalog.BlockType.STONE, point)
	var full: RigidBody3D = world.spawn_debris(Catalog.BlockType.STONE, point + Vector3.RIGHT * 2.0, false, true)
	var stored: Node3D = world.spawn_debris(Catalog.BlockType.WOOD_PLANK, point + Vector3.LEFT * 2.0, true)
	_check(not small.continuous_cd, "a normal resource avoids CCD when first dropped slowly")
	_check(full.continuous_cd, "full-size collapse debris keeps CCD protection")
	_check(not stored is RigidBody3D and stored.freeze and not stored.continuous_cd,
		"a static warehouse record has no dynamic body or CCD")
	small.linear_velocity = Vector3(0, -4, 0)
	small._physics_process(0.01)
	_check(small.continuous_cd, "a fast small resource enables CCD before a long fall can tunnel")
	small.linear_velocity = Vector3.ZERO
	small.sleeping = true
	small._physics_process(0.01)
	_check(not small.continuous_cd and small.sleeping, "a settled small resource stops CCD without waking up")
	full.store_on_stockpile()
	_check(full.freeze and not full.continuous_cd, "storing full-size rubble also disables CCD")
	scene.free()


func _profile_large_island_removal() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.island_seed = 93177
	world.surface_ore_probability = 0.03
	world._generate_demo()
	for worker: Node in world.get_workers():
		worker.set_physics_process(false)
		worker.autonomy_enabled = false
	var target := Vector3i(-1, -1, -1)
	for z in range(1, Integrity.SIZE_Z - 1):
		for x in range(1, Integrity.SIZE_X - 1):
			var top: Vector3i = world._top_cell(x, z)
			if world.get_voxel_material(top) == Catalog.BlockType.ORE:
				target = top
				break
		if target.x >= 0:
			break
	_check(target.x >= 0, "real-island profile finds naturally generated surface ore")
	if target.x >= 0:
		world.request_remove_voxel(target)
		var started := Time.get_ticks_usec()
		world._physics_process(1.0 / 60.0)
		var tick_usec := Time.get_ticks_usec() - started
		_check(world.is_chunk_update_pending(), "large-island mining enqueues meshes without blocking for geometry")
		_check(await _wait_updates(world), "large-island changed chunks finish via bounded uploads")
		_print_physics_profile(world, "seed=93177", tick_usec)
	scene.free()


func _print_physics_profile(world: Node, label: String, tick_usec: int = -1) -> void:
	print("PHYSICS_PROFILE: %s tick=%.3fms integrity_enqueue=%.3fms worker_bfs=%.3fms integrity_apply=%.3fms navigation=%.3fms chunk_enqueue=%.3fms." % [
		label, tick_usec / 1000.0, world.last_integrity_usec / 1000.0,
		world.last_integrity_worker_usec / 1000.0, world.last_integrity_apply_usec / 1000.0,
		world.last_navigation_update_usec / 1000.0, world.last_chunk_enqueue_usec / 1000.0])


func _test_collapse_barrier() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var support := Vector3i(7, 0, 7)
	var top := support + Vector3i.UP
	world.voxels[Integrity.index_of(top)] = Catalog.BlockType.STONE
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.request_remove_voxel(support)
	world._physics_process(1.0 / 60.0)
	_check(world.voxels[Integrity.index_of(support)] == Catalog.BlockType.AIR and world.is_chunk_update_pending(),
		"removed support disappears immediately while structural proof runs in the background")
	_check(world.get_node("Debris").get_child_count() == 0,
		"collapse and mining both wait for outdated colliders to disappear")
	_check(await _wait_updates(world), "collapsing chunk upload finishes")
	_check(world.voxels[Integrity.index_of(top)] == Catalog.BlockType.AIR and world.pending_voxels[Integrity.index_of(top)] != Catalog.BlockType.AIR,
		"completed BFS moves disconnected geometry to pending collapse before releasing physics")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 2, "mined support and detached top each become one physical resource")
	_check(world.pending_voxels[Integrity.index_of(top)] == Catalog.BlockType.AIR, "collapse consumes its pending voxel only after collider completion")
	scene.free()


func _test_integrity_mutation_race() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var support := Vector3i(7, 1, 7)
	var top := support + Vector3i.UP
	world.voxels[Integrity.index_of(support)] = Catalog.BlockType.STONE
	world.voxels[Integrity.index_of(top)] = Catalog.BlockType.STONE
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.get_home_crystal().reset_crystal(true)
	world.request_remove_voxel(support)
	world._physics_process(1.0 / 60.0)
	_check(not world._integrity_job.is_empty(), "removal starts a real background structural scan")
	_check(world.get_voxel_material(top) == Catalog.BlockType.STONE, "detachment is deferred until the scan result is accepted")
	_check(world.place_blueprint(support, Catalog.BlockType.STONE), "a supported replacement blueprint can be issued during a structural scan")
	_check(world.commit_build(support, Catalog.BlockType.STONE), "construction can change the scan snapshot before its deferred commit")
	world.request_remove_voxel(NEXT)
	world._physics_process(1.0 / 60.0)
	var discarded: int = world.integrity_discarded_results
	_check(await _wait_updates(world), "build and another removal coalesce into a fresh structural proof")
	_check(world.integrity_discarded_results > discarded, "the obsolete unsupported snapshot is discarded")
	_check(world.get_voxel_material(support) == Catalog.BlockType.STONE and world.get_voxel_material(top) == Catalog.BlockType.STONE,
		"a newly rebuilt support prevents stale BFS from collapsing the supported top")
	_check(world.pending_voxels[Integrity.index_of(top)] == Catalog.BlockType.AIR,
		"discarded structural results cannot leave false pending-collapse material")
	_check(world.get_voxel_material(NEXT) == Catalog.BlockType.AIR, "the later removal is present in the accepted snapshot")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 2, "both accepted mining operations retain exactly one resource")
	scene.free()


func _test_integrity_load_and_reset() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var snapshot: Dictionary = world.serialize()
	var epoch: int = world._integrity_epoch
	world.request_remove_voxel(TARGET)
	world._physics_process(1.0 / 60.0)
	_check(not world._integrity_job.is_empty(), "load race begins while a structural job is outstanding")
	_check(world.deserialize(snapshot) == OK, "loading cancels the current-world structural job safely")
	_check(world._integrity_epoch > epoch and world._integrity_job.is_empty(),
		"load changes the integrity epoch before making restored geometry live")
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.ORE and not world.is_chunk_update_pending(),
		"the loaded world uses synchronous structural proof and collision even while an old job retires")
	world.flush_chunk_updates()
	await process_frame
	world._physics_process(1.0 / 60.0)
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.ORE and world.get_node("Debris").get_child_count() == 0,
		"a cancelled structural result and its deferred mining reward cannot leak into the loaded world")
	epoch = world._integrity_epoch
	world.request_remove_voxel(TARGET)
	world._physics_process(1.0 / 60.0)
	_check(not world._integrity_job.is_empty(), "reset race begins with another live structural scan")
	world.preset = 0
	world._generate_demo()
	var generated: PackedByteArray = world.voxels.duplicate()
	_check(world._integrity_epoch > epoch and not world.is_chunk_update_pending(),
		"reset advances the integrity epoch and starts with finished static collision")
	world.flush_chunk_updates()
	await process_frame
	world._physics_process(1.0 / 60.0)
	_check(world.voxels == generated and world.get_node("Debris").get_child_count() == 0,
		"retired integrity jobs cannot alter a reset map or release old-world resources")
	scene.free()


func _test_integrity_anchor_race() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var support := Vector3i(7, 1, 7)
	var top := support + Vector3i.UP
	world.voxels[Integrity.index_of(support)] = Catalog.BlockType.STONE
	world.voxels[Integrity.index_of(top)] = Catalog.BlockType.STONE
	world._rebuild_static()
	world.request_remove_voxel(support)
	world._physics_process(1.0 / 60.0)
	var discarded: int = world.integrity_discarded_results
	# Occupancy remains identical to the worker snapshot. Only its support
	# configuration changes, so comparing voxel bytes alone would be unsafe.
	var anchors: Array[Vector3i] = [Vector3i(8, 0, 8), top]
	world.get_node("StructuralIntegrityManager").set_anchors(anchors, false)
	_check(await _wait_updates(world), "changing anchors and ground support restarts structural proof")
	_check(world.integrity_discarded_results > discarded, "support configuration is part of structural snapshot validation")
	_check(world.get_voxel_material(top) == Catalog.BlockType.STONE and world.pending_voxels[Integrity.index_of(top)] == Catalog.BlockType.AIR,
		"a newly anchored component cannot collapse using an obsolete support configuration")
	_check(world.get_voxel_material(Vector3i(8, 0, 8)) == Catalog.BlockType.STONE,
		"the new floor anchor retains the surrounding grounded component")
	scene.free()


func _test_save_before_integrity_commit() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var support := Vector3i(7, 1, 7)
	var station := support + Vector3i.UP
	world.voxels[Integrity.index_of(support)] = Catalog.BlockType.STONE
	world._register_block(station, Catalog.BlockType.FORGE, 0, Catalog.BlockType.STONE, Catalog.build_materials(Catalog.BlockType.FORGE))
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.request_remove_voxel(support)
	world._physics_process(1.0 / 60.0)
	_check(not world._integrity_job.is_empty() and world.get_voxel_material(station) == Catalog.BlockType.FORGE,
		"snapshot captures an uncommitted structural scan with a physically unsupported workstation")
	var snapshot: Dictionary = world.serialize()
	_check(snapshot.debris.size() == 1 and snapshot.debris[0].material_id == Catalog.BlockType.STONE,
		"pre-proof save records its mining reward without prematurely creating collapse salvage")
	_check(world.deserialize(snapshot) == OK, "pre-proof snapshot restores through the synchronous load barrier")
	_check(world.get_voxel_material(station) == Catalog.BlockType.AIR and world.pending_voxels[Integrity.index_of(station)] == Catalog.BlockType.FORGE,
		"load-time BFS reconstructs the pending collapse that had not committed before save")
	_check(world._pending_salvage.get(station, []) == Catalog.build_materials(Catalog.BlockType.FORGE),
		"workstation collapse keeps its exact two-stone construction receipt")
	_check(not world.get_node("TaskManager").active_workstations.has(station),
		"reconstructed task registry excludes a workstation detached during load")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 3,
		"restored mining and forge collapse create exactly one plus two physical resources")
	world.flush_chunk_updates()
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 3,
		"retired pre-proof jobs cannot duplicate mining or collapse rewards after load")
	scene.free()


func _test_epoch_and_shutdown() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var snapshot: Dictionary = world.serialize()
	var epoch: int = world._chunk_epoch
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(world.is_chunk_update_pending(), "epoch test has a live job when load begins")
	_check(world.deserialize(snapshot) == OK, "loading while an old-world job runs succeeds")
	_check(world._chunk_epoch > epoch, "restore advances the epoch before replacing old-world state")
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.ORE and not world.is_chunk_update_pending(),
		"restore synchronously establishes the saved world's colliders")
	for _frame in range(8):
		await process_frame
	_check(world.get_voxel_material(TARGET) == Catalog.BlockType.ORE, "late old-world results cannot overwrite the loaded state")
	for key: Vector3i in world._render_chunks:
		_check(world._chunk_applied.get(key, -1) == world._chunk_revisions.get(key, -2),
			"loaded collider revisions remain coherent after old results arrive")
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(world.is_chunk_update_pending(), "shutdown test leaves a background job outstanding")
	scene.free()
	await process_frame
	_check(not is_instance_valid(scene), "freeing a world safely drains its outstanding jobs")


func _test_synchronous_fallback() -> void:
	var scene := _fixture(false)
	var world: Node = scene.get_node("VoxelWorldManager")
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.AIR
	_update(world, TARGET)
	_check(not world.is_chunk_update_pending(), "debug fallback applies gameplay edits synchronously")
	world.threaded_chunk_updates = true
	world.voxels[Integrity.index_of(TARGET)] = Catalog.BlockType.ORE
	_update(world, TARGET)
	_check(world.is_chunk_update_pending(), "threading can be enabled again after a synchronous edit")
	world.flush_chunk_updates()
	_check(not world.is_chunk_update_pending(), "explicit offline flush completes all queued chunk work")
	for key: Vector3i in world._render_chunks:
		_check(world._chunk_applied.get(key, -1) == world._chunk_revisions.get(key, -2),
			"offline flush applies the current chunk revision")
	scene.free()


func _test_loaded_bfs_repair_rebuilds_all_chunks() -> void:
	# Schema-valid input may contain an unsupported cell. The required BFS must
	# repair it without reducing the full restore to a partial gameplay rebuild.
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var snapshot: Dictionary = world.serialize()
	var newly_supported := Vector3i(40, 0, 40)
	var unsupported := Vector3i(55, 2, 36)
	var grid: PackedByteArray = snapshot.voxels.duplicate()
	grid[Integrity.index_of(newly_supported)] = Catalog.BlockType.STONE
	grid[Integrity.index_of(unsupported)] = Catalog.BlockType.STONE
	snapshot.voxels = grid
	_check(world.deserialize(snapshot) == OK, "a valid snapshot with unsupported geometry is repaired during load")
	_check(world.get_voxel_material(unsupported) == Catalog.BlockType.AIR and world.pending_voxels[Integrity.index_of(unsupported)] != Catalog.BlockType.AIR,
		"load-time BFS separates unsupported saved geometry into pending collapse")
	_check(not world.is_chunk_update_pending(), "BFS repairs cannot turn the load barrier into an asynchronous gameplay edit")
	var key: Vector3i = newly_supported / world.RENDER_CHUNK_SIZE
	_check(world._render_chunks.has(key), "load rebuilds saved geometry outside the chunks changed by its BFS")
	if world._render_chunks.has(key):
		var shape: RID = world._render_chunks[key].shape_rid
		_check(shape.is_valid() and PhysicsServer3D.shape_get_type(shape) == PhysicsServer3D.SHAPE_CONCAVE_POLYGON,
			"an unrelated supported saved chunk has real collision before units spawn")
	scene.free()
