extends SceneTree
## Loading is a lifecycle boundary: cancelled jobs cannot resurrect an old map.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
var _checks := 0
var _failures := 0
var _ready_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _on_ready() -> void:
	_ready_count += 1


func _run() -> void:
	var scene := load("res://scenes/main.tscn").instantiate() as Node3D
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.generate_on_ready = false
	world.island_seed = 12345
	world.tree_probability = 0.0
	world.surface_ore_probability = 0.0
	world.visual_feedback_enabled = false
	world.audio_feedback_enabled = false
	world.enable_controls = false
	root.add_child(scene)
	current_scene = scene
	world.world_ready.connect(_on_ready)
	world._generate_demo(true)
	_check(world.is_world_loading() and world.is_chunk_update_pending(false),
		"real startup queues chunks and remains behind a readiness gate")
	_check(_ready_count == 0 and not world.can_issue_orders(),
		"readiness is not announced and gameplay commands are refused before collisions")
	_check(world.get_workers().size() == 4, "initial population is prepared before release")
	for worker: WorkerAI in world.get_workers():
		_check(worker.process_mode == Node.PROCESS_MODE_DISABLED,
			"prepared worker cannot apply gravity to an unfinished map")
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	_check(not flow.pause_game() and not paused,
		"pause cannot deadlock the loading upload pump")
	var base := world.base_cell
	var old_material := world.get_voxel_material(base)
	world.request_remove_voxel(base)
	world._physics_process(1.0 / 60.0)
	_check(world.get_voxel_material(base) == old_material,
		"world simulation does not mutate the terrain during initialization")
	# Reset while workers may still be meshing their first snapshots. A new
	# epoch must discard them and restore local process modes, without pausing.
	world.preset = 0
	world._generate_demo()
	_check(not world.is_world_loading() and not world.is_chunk_update_pending(false),
		"synchronous reset cancels the old async readiness gate")
	var retained := world.get_workers(false) # Tower demo intentionally hides its placeholder worker.
	_check(retained.size() == 1 and retained[0].process_mode != Node.PROCESS_MODE_DISABLED,
		"reset removes extra population and restores the retained actor's process mode")
	_check(_ready_count == 1, "only the replacement map announces readiness")
	for frame in range(12):
		await physics_frame
		await process_frame
	_check(world._render_chunks.is_empty() and world.get_voxel_material(base) == Catalog.BlockType.AIR,
		"finished stale island jobs cannot replace the new tower geometry")
	_check(world._retired_chunk_jobs.is_empty(), "cancelled worker tasks are joined and retired")
	_check(world.get_node("WorldLoadingOverlay").visible == false,
		"cancelled loading screen no longer intercepts gameplay input")
	# Tools may deliberately request a synchronous geometry barrier. It must
	# also release the gate, exactly once; ordinary startup never uses this.
	world.preset = 7
	world._generate_demo(true)
	_check(world.is_world_loading(), "another island starts a fresh loading epoch")
	world.flush_chunk_updates()
	_check(not world.is_world_loading() and not world.is_chunk_update_pending(false),
		"explicit geometry barrier completes every chunk and releases loading")
	_check(_ready_count == 2, "explicit barrier announces the new island exactly once")
	for worker: WorkerAI in world.get_workers():
		worker.autonomy_enabled = false
		_check(worker.process_mode != Node.PROCESS_MODE_DISABLED,
			"explicit barrier restores each worker's original processing mode")
	for frame in range(15):
		await physics_frame
		await process_frame
	for worker: WorkerAI in world.get_workers():
		_check(worker.is_on_floor(), "actors have a real Jolt floor after the explicit barrier")
	# Scene teardown is also valid halfway through a new asynchronous reset.
	world._generate_demo(true)
	_check(world.is_world_loading(), "teardown fixture has unfinished terrain jobs")
	scene.free()
	await process_frame
	await physics_frame
	_check(not is_instance_valid(scene) and not paused,
		"teardown joins owned jobs and leaves no global pause behind")
	print("%s: monumental loading lifecycle (%d checks, %d failures)." % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
