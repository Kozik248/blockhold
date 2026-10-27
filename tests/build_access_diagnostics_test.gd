extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for y in range(1, 5):
		world._register_block(Vector3i(11, y, 11), C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	_check(world.deposit_resource(C.BlockType.STONE) != null, "unreachable project has actual payment")
	var target := Vector3i(11, 5, 11)
	_check(world.place_blueprint(target, C.BlockType.STONE), "supported fifth level may be planned before access exists")
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker._retry_round_time = 2.0 # Observe a claim within an ordinary retry round.
	worker._claim_task()
	_check(worker.current_task.is_empty() and not worker._skipped_tasks.is_empty(), "real claim rejects absent high work stand")
	var snapshot := world.serialize()
	var polling := worker.polling_metrics.duplicate(true)
	var reason := Help.worker_reason(worker, Diagnostics.capture(worker._tasks))
	_check(reason.contains("wysokości") and reason.contains("11, 5, 11"), "diagnostic identifies missing elevated stand and exact project")
	for i in range(5): Help.worker_reason(worker, Diagnostics.capture(worker._tasks))
	_check(world.serialize() == snapshot and worker.polling_metrics == polling, "HUD diagnosis does not query routes, claim work or mutate materials")
	await _render_reason(scene, worker, "wysokości", "height")
	worker.reset_to(Vector3i(4, 0, 4))
	_check(worker.build_access_reason().is_empty(), "moving actor invalidates old access observation")
	worker._retry_round_time = 2.0
	worker._claim_task()
	_check(not worker.build_access_reason().is_empty(), "next real attempt establishes a fresh observation")
	Fixture.sync(world)
	_check(worker.build_access_reason().is_empty(), "updated navigation hides obsolete diagnosis until another attempt")
	worker._skipped_tasks.clear()
	worker._retry_round_time = 2.0
	worker._claim_task()
	_check(not worker.build_access_reason().is_empty(), "failure can be observed again on the coherent graph")
	_check(world.cancel_blueprint_targets([{ "cell": target, "construction_id": world.get_construction_id(target, true) }]) == 1, "actual cancellation removes failed project")
	_check(worker.build_access_reason().is_empty(), "cancelled project cannot retain a build warning")
	scene.free()
	await _test_traffic()
	await _test_route()
	await _test_jump_route()
	await _test_exit()
	print("%s: build access diagnostics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)

func _funded_scene(target: Vector3i) -> Node3D:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(world.deposit_resource(C.BlockType.STONE) != null, "access fixture supplies actual payment")
	_check(world.place_blueprint(target), "access fixture plans supported construction")
	return scene

func _attempt(world: VoxelWorldManager) -> WorkerAI:
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker._retry_round_time = 2.0
	worker._claim_task()
	return worker

func _occupy(world: VoxelWorldManager, cell: Vector3i) -> WorkerAI:
	var peer := Fixture.extra_worker(world, cell)
	peer.command_stop()
	return peer

func _test_traffic() -> void:
	var target := Vector3i(8, 1, 8)
	var scene := _funded_scene(target)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var peers: Array[WorkerAI] = []
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		peers.append(_occupy(world, target + direction + Vector3i.DOWN))
	var worker := _attempt(world)
	_check(worker.current_task.is_empty() and worker.build_access_reason().contains("zajmują inne"), "stopped peers produce occupied-stand diagnosis instead of missing stairs")
	await _render_reason(scene, worker, "zajmują inne", "traffic")
	for peer: WorkerAI in peers: peer.free()
	worker._skipped_tasks.clear()
	worker._claim_task()
	_check(not worker.current_task.is_empty() and worker.build_access_reason().is_empty(), "freeing actual stands allows work and removes old traffic warning")
	scene.free()

func _test_route() -> void:
	var target := Vector3i(8, 1, 8)
	var scene := _funded_scene(target)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for x in range(I.SIZE_X):
		for z in [5, 6]: world.voxels[I.index_of(Vector3i(x, 0, z))] = C.BlockType.AIR
	var worker := _attempt(world)
	_check(worker.current_task.is_empty() and worker.build_access_reason().contains("Brak drogi"), "two-cell gap separates stock from otherwise valid work stands")
	await _render_reason(scene, worker, "Brak drogi", "route")
	for z in [5, 6]: world.voxels[I.index_of(Vector3i(8, 0, z))] = C.BlockType.STONE
	Fixture.sync(world)
	worker._skipped_tasks.clear()
	worker._claim_task()
	_check(not worker.current_task.is_empty() and worker.build_access_reason().is_empty(), "physical bridge over gap restores route and clears warning")
	scene.free()

func _test_jump_route() -> void:
	var scene := _funded_scene(Vector3i(8, 1, 8))
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for x in range(I.SIZE_X):
		world.voxels[I.index_of(Vector3i(x, 0, 5))] = C.BlockType.AIR
	var worker := _attempt(world)
	_check(not worker.current_task.is_empty() and worker.build_access_reason().is_empty(), "legal one-cell jump allows actual paid construction claim without false route warning")
	scene.free()


func _test_exit() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for cell: Vector3i in [Vector3i(6,1,7), Vector3i(7,1,7), Vector3i(8,1,7), Vector3i(8,2,7), Vector3i(9,1,7), Vector3i(9,2,7)]:
		world._register_block(cell, C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	_check(world.deposit_resource(C.BlockType.STONE) != null and world.place_blueprint(Vector3i(7,2,7)), "closing step has paid stock and real roof geometry")
	for cell: Vector3i in [Vector3i(7,0,6), Vector3i(7,0,8), Vector3i(6,1,7)]:
		_occupy(world, cell)
	var worker := _attempt(world)
	_check(worker.current_task.is_empty() and worker.build_access_reason().contains("odcięłaby"), "only remaining roof stand would lose return route after closing step")
	await _render_reason(scene, worker, "odcięłaby", "exit")
	scene.free()

func _render_reason(scene: Node3D, worker: WorkerAI, expected: String, caption: String) -> void:
	if DisplayServer.get_name() == "headless": return
	current_scene = scene
	var selected: Array[WorkerAI] = [worker]
	scene.get_node("PlayerController").set_selected_workers(selected)
	var hud := scene.get_node("MainHUD") as MainHUD
	hud.refresh_general_cards()
	await process_frame
	await process_frame
	_check(hud.unit_orders_panel.explanation.text.contains(expected), "GPU displays actual %s diagnosis in selected civilian panel" % caption)
	_check(not hud.unit_orders_panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()), "diagnosis leaves task cards accessible at 720p")
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://output/build-access-%s.png" % caption) == OK, "GPU exports %s blocked construction" % caption)
