extends SceneTree
## Real background terrain/meshing, paused UI, main-thread uploads and teardown.
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const World = preload("res://scripts/world/voxel_world_manager.gd")
const Nav = preload("res://scripts/world/voxel_pathfinder.gd")
const Flow = preload("res://scripts/system/game_flow_manager.gd")
var checks := 0
var failures := 0
var capture := false


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.island_seed = 12345
	world.enable_controls = false
	root.add_child(scene)
	current_scene = scene
	var flow: Node = scene.get_node("GameFlowManager")
	var signals := [0]
	var loading_states := [0]
	world.world_generation_complete.connect(func(): signals[0] += 1)
	flow.state_changed.connect(func(next: int):
		if next == Flow.State.LOADING:
			loading_states[0] += 1)
	var started := Time.get_ticks_usec()
	_check(flow.start_new_game(), "owned flow starts a real WorkerThreadPool task")
	var request_usec := Time.get_ticks_usec() - started
	_check(request_usec < 1000000, "generation request returns promptly instead of blocking for terrain")
	_check(flow.state == Flow.State.LOADING and paused and flow.get_node("LoadingScreen").visible,
		"loading screen covers gameplay while simulation is paused")
	_check(loading_states[0] == 1, "loading has one state transition per generation request")
	_check(not flow.start_new_game() and not flow.resume_game() and not flow.pause_game(),
		"duplicate starts and pause/resume cannot bypass loading")
	_check(not world.can_issue_orders() and not world.get_node("WorkerAI").can_process(),
		"loading rejects gameplay commands and keeps the initial worker stopped")
	var spinner: Control = flow.get_node("LoadingScreen/Center/Content/Spinner")
	var angle: float = spinner.angle
	for frame in range(12):
		await process_frame
	_check(spinner.angle != angle and spinner.can_process(), "loading animation advances during tree pause")
	_check(world.voxels.count(0) == Integrity.VOLUME and world.get_node("Environment").get_child_count() == 0,
		"worker uses private voxel/tree data before main-thread handoff")
	if capture:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/loading-screen.png") == OK,
			"rendered loading screen exported")
	var deadline := Time.get_ticks_msec() + 1200000
	var frames := 0
	var largest_slice := 0
	var largest_gap := 0
	var previous := Time.get_ticks_usec()
	var background_usec := 0
	while world.is_world_generating() and Time.get_ticks_msec() < deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		if background_usec == 0 and world._generation_task_id < 0:
			background_usec = now - started
		largest_gap = maxi(largest_gap, now - previous)
		previous = now
		largest_slice = maxi(largest_slice, world.last_generation_slice_usec)
		frames += 1
	_check(not world.is_world_generating() and signals[0] == 1, "completed task emits completion exactly once")
	if world.is_world_generating():
		flow.return_to_menu()
		quit(1)
		return
	_check(frames >= 100 and largest_gap < 1000000, "main loop continues throughout calculations and scene uploads")
	_check(flow.state == Flow.State.RUNNING and not paused and not flow.get_node("LoadingScreen").visible,
		"completion hides loading and resumes gameplay")
	_check(world.get_home_crystal().is_alive() and world.get_workers().size() == 4,
		"finished world has crystal and four civilians")
	_check(world._render_chunks.size() > 48 and world._render_chunks.size() <= 256,
		"background arrays become main-thread render chunks")
	var reference := World.new()
	reference.generate_island(12345)
	var original_terrain: PackedByteArray = world.voxels.duplicate()
	var added_outcrops_supported := true
	for id in range(original_terrain.size()):
		if original_terrain[id] in [BlockCatalog.BlockType.FUEL_CRYSTAL, BlockCatalog.BlockType.ORANGE_CRYSTAL]:
			added_outcrops_supported = added_outcrops_supported and reference.voxels[id] == BlockCatalog.BlockType.AIR
			added_outcrops_supported = added_outcrops_supported and reference.get_voxel_material(Integrity.cell_of(id) - Vector3i.UP) == BlockCatalog.BlockType.DIRT
			original_terrain[id] = BlockCatalog.BlockType.AIR
	_check(added_outcrops_supported and original_terrain == reference.voxels and world.island_anchors == reference.island_anchors,
		"async terrain and ore match the synchronous seed exactly beneath explicit new fuel and orange outcrops")
	_check(world.voxels.count(BlockCatalog.BlockType.FUEL_CRYSTAL) >= 7,
		"actual asynchronous new game installs finite mineable fuel for both furnace products")
	_check(world.voxels.count(BlockCatalog.BlockType.ORANGE_CRYSTAL) >= 30,
		"actual asynchronous new game installs finite mineable orange crystal for the backpack")
	reference.free()
	var tree_mask: Array[Vector3i] = []
	var trees_valid := true
	for tree: TreeEntity in world.get_node("Environment").get_children():
		trees_valid = trees_valid and tree.is_available() and world.tree_at(tree.cell) == tree
		for height in range(1, 4):
			tree_mask.append(tree.cell + Vector3i.UP * height)
	_check(trees_valid and tree_mask.size() > 450, "planned trees become real indexed scene entities")
	var actual: Node = world.get_node("VoxelPathfinder")
	var nav := Nav.new()
	# Compare full and sliced graphs under the same production traversal policy.
	nav.allow_gap_jumps = actual.allow_gap_jumps
	nav.set_tree_occupancy(tree_mask)
	nav.rebuild(world.voxels)
	var equivalent: bool = nav.astar.get_point_count() == actual.astar.get_point_count()
	for id in nav.astar.get_point_ids():
		if not actual.astar.has_point(id):
			equivalent = false
			break
		var expected_edges := nav.astar.get_point_connections(id)
		var actual_edges: PackedInt64Array = actual.astar.get_point_connections(id)
		expected_edges.sort()
		actual_edges.sort()
		equivalent = equivalent and expected_edges == actual_edges
	_check(equivalent, "incrementally installed navigation matches every point and edge of full rebuild")
	nav.free()
	_check(flow.pause_game() and not world.get_workers()[1].can_process(),
		"normal pause still stops workers created after asynchronous startup")
	flow.resume_game()
	world.island_seed = 42
	_check(flow.start_new_game(), "a new loading cycle can replace an already generated world")
	for frame in range(8):
		await process_frame
	var old_id := world.get_instance_id()
	var cancelled_job: RefCounted = world._generation_job
	started = Time.get_ticks_usec()
	flow.return_to_menu()
	await process_frame
	await process_frame
	var cancel_usec := Time.get_ticks_usec() - started
	_check(not is_instance_id_valid(old_id) and current_scene.scene_file_path == "res://scenes/main_menu.tscn" and not paused,
		"cancelled task cannot retain the old scene or leave global pause behind")
	# A finished task always leaves a result. The time also covers loading the menu, so the limit grows with
	# the generation that this computer completed above.
	_check(cancelled_job.is_cancelled() and cancelled_job.take_result().is_empty()
		and cancel_usec < maxi(2000000, background_usec / 4), "cooperative cancellation avoids waiting for full world generation")
	print("GENERATION_METRICS: request=%.3fms frames=%d max_gap=%.3fms max_upload_slice=%.3fms cancel=%.3fms background=%.3fms" %
		[request_usec / 1000.0, frames, largest_gap / 1000.0, largest_slice / 1000.0, cancel_usec / 1000.0, background_usec / 1000.0])
	print("%s: world generation (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
