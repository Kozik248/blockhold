extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable) -> bool:
	var last_tick := Engine.get_physics_frames() + 45 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _transaction(world: VoxelWorldManager, height: int = 1) -> void:
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	nav.synchronous_update_limit = 1
	nav.set_process(false)
	var changed: Array[Vector3i] = []
	for z in range(3, 7):
		var cell := Vector3i(15, height, z)
		world._register_block(cell, C.BlockType.STONE, 0, C.BlockType.STONE)
		changed.append(cell)
	world._rebuild_static()
	world.flush_chunk_updates()
	nav.update_cells(world.voxels, changed)
	_check(nav._ordinary_pending, "real voxel edits begin incomplete navigation transaction")
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var target := Vector3i(8, 1, 8)
	Fixture.set_cell(world, target, C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, target, Vector3i.ONE)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	_check(await _until(func(): return worker.is_moving and worker.is_on_floor()), "miner begins physical approach before graph transaction")
	var task_id: int = worker.current_task.get("id", -1)
	_transaction(world)
	var position := worker.global_position
	await create_timer(0.8).timeout
	_check(worker.assigned_marker() == marker and worker.current_task.get("id", -1) == task_id and not worker.is_moving,
		"incomplete live graph retains crew and exact mine claim")
	_check(worker.global_position.distance_to(position) < 0.1 and world.get_voxel_material(target) == C.BlockType.STONE,
		"navigation hold neither teleports nor excavates old route")
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	nav.flush_updates()
	_check(await _until(func(): return worker.state == WorkerAI.State.WORKING), "same native miner automatically resumes approach")
	_transaction(world, 2)
	var elapsed: float = worker._work_time
	await create_timer(1.5).timeout
	_check(worker._work_time == elapsed and worker.current_task.get("id", -1) == task_id and not worker._feedback._working,
		"graph transaction during actual excavation freezes paid time, animation and claim")
	nav.flush_updates()
	_check(await _until(func(): return world.get_voxel_material(target) == C.BlockType.AIR), "coherent graph resumes existing excavation to actual completion")
	await create_timer(1.0).timeout
	var drops := 0
	for body: DebrisBlock in world.get_loose_resources():
		if body.material_id == C.BlockType.STONE: drops += 1
	_check(drops == 1, "two navigation holds still create exactly one physical mine drop")
	scene.free()
	await _cargo()
	await _riser()
	await _removed_cargo()
	await _lost_floor()
	await _lost_route()
	_landing_intent()
	print("%s: marker navigation native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
func _cargo() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var body := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(8.5, 2, 8.5))) as DebrisBlock
	var id: int = body.resource_id
	var marker := world._spawn_quarry_marker(Vector3i(7, 0, 7), Vector3i(4, 1, 4), false, TaskMarker3D.TaskType.CLEANUP)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	var carrying := await _until(func(): return worker.state == WorkerAI.State.HAULING and worker.carried_material == C.BlockType.STONE)
	_check(carrying, "collector physically holds original stone before graph transaction")
	if not carrying:
		scene.free()
		return
	_transaction(world)
	await create_timer(0.8).timeout
	_check(worker.carried_resource_id == id and worker.carried_material == C.BlockType.STONE and worker.assigned_marker() == marker,
		"partial graph preserves real cargo identity and crew without physical drop")
	_check(Help.worker_reason(worker).contains("Przejścia"), "cargo hold shows actionable automatic-wait guidance")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280, 720)
		var selection: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selection)
		scene.get_node("MainHUD").refresh_general_cards()
		scene.get_node("MainHUD").set_status(Help.worker_reason(worker))
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/marker-navigation-wait.png") == OK, "actual renderer captures navigation hold with cargo and selected crew")
	for index in range(4):
		_check(world.deposit_resource(C.BlockType.STONE, Vector3i(2, 0, 2)) != null, "fixture fills capacity while collector holds cargo")
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	nav.flush_updates()
	await create_timer(1.0).timeout
	_check(worker.carried_resource_id == id and worker._marker_navigation_waiting and worker.assigned_marker() == marker,
		"coherent but full warehouse retains held physical cargo")
	_check(Help.worker_reason(worker).contains("pełne"), "coherent full warehouse explains next required action")
	world._register_block(Vector3i(3, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._rebuild_static()
	world.flush_chunk_updates()
	nav.update_cells(world.voxels, [Vector3i(3, 0, 2)])
	nav.flush_updates()
	_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 5), "new capacity resumes held collector without reassignment")
	var found := false
	for stored: Node3D in world.get_warehouse()._stock:
		if stored.resource_id == id: found = true
	_check(found and worker.assigned_marker() == marker, "automatic resumed delivery stores exact original identity")
	scene.free()

func _removed_cargo() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var body := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(8.5, 2, 8.5))) as DebrisBlock
	var id: int = body.resource_id
	var marker := world._spawn_quarry_marker(Vector3i(7, 0, 7), Vector3i(4, 1, 4), false, TaskMarker3D.TaskType.CLEANUP)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	if not await _until(func(): return worker.state == WorkerAI.State.HAULING and worker.carried_material == C.BlockType.STONE):
		_check(false, "removed-flag fixture picks actual cargo")
		scene.free()
		return
	_transaction(world)
	var competing_tree := world.spawn_tree(Vector3i(5, 0, 5))
	world.request_chop(competing_tree)
	marker.remove_marker()
	await create_timer(0.8).timeout
	_check(worker.assigned_marker() == null and worker.carried_resource_id == id and worker._restored_cargo_pending,
		"removing a flag during navigation hold retains cargo for automatic standalone delivery")
	_check(worker.current_task.is_empty(), "held cargo prevents a competing ordinary tree intent from interrupting recovery")
	world.get_node("VoxelPathfinder").flush_updates()
	_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 1), "removed flag does not orphan cargo after graph resumes")
	_check(worker.assigned_marker() == null and world.get_warehouse()._stock[0].resource_id == id,
		"removed flag's last delivery stores original ID without resurrecting assignment")
	scene.free()

func _riser() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for z in range(7, 11):
		for x in range(7, 12): Fixture.set_cell(world, Vector3i(x, 1, z), C.BlockType.STONE)
	world.spawn_tree(Vector3i(9, 1, 8))
	Fixture.sync(world)
	var marker := world._spawn_quarry_marker(Vector3i(7, 1, 7), Vector3i(5, 1, 4), false, TaskMarker3D.TaskType.FORESTRY)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(Vector3i(3, 0, 8))
	worker.command_assign_marker(marker)
	var in_air := await _until(func(): return worker.is_moving and not worker._at_anchor \
		and preload("res://scripts/ai/agent_locomotion.gd").support_cell(worker, world) == Vector3i(-1, -1, -1))
	_check(in_air, "native forester enters physically controlled unsupported part of a riser")
	if in_air:
		var task_id: int = worker.current_task.id
		_transaction(world)
		_check(await _until(func(): return worker._marker_navigation_waiting and not worker.is_moving), "started riser safely completes before navigation hold")
		_check(worker.state != WorkerAI.State.FALLING and worker.is_alive() and worker.assigned_marker() == marker
			and worker.current_task.get("id", -1) == task_id, "riser hold preserves physical footing and reserved tree")
		world.get_node("VoxelPathfinder").flush_updates()
		_check(await _until(func(): return world.tree_at(Vector3i(9, 1, 8)) == null), "coherent graph automatically resumes uphill forester and cuts original tree")
		await create_timer(1.0).timeout
		var logs := 0
		for body: DebrisBlock in world.get_loose_resources():
			if body.material_id == C.BlockType.WOOD_LOG: logs += 1
		_check(logs == 3, "riser navigation hold produces exactly three original-tree logs")
	scene.free()

func _lost_floor() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var support := Vector3i(3, 1, 3)
	var target := Vector3i(8, 1, 8)
	Fixture.set_cell(world, support, C.BlockType.DIRT)
	Fixture.set_cell(world, target, C.BlockType.ORE)
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(support)
	var flag := Fixture.marker(world, target, Vector3i.ONE)
	_check(await _until(func(): return worker.is_on_floor()), "miner starts on a physical support")
	_check(worker.command_assign_marker(flag) and worker.is_moving, "ore job starts on raised floor")
	var old_claim: int = worker.current_task.get("id", -1)
	Fixture.set_cell(world, support, C.BlockType.AIR)
	Fixture.sync(world)
	_check(await _until(func(): return worker.state == WorkerAI.State.FALLING), "floor loss while walking starts a real fall")
	_check(worker.assigned_marker() == null and flag.get_assigned_worker_count() == 0
		and not world.get_task_manager().owns_task(old_claim, worker.get_instance_id()), "no airborne crew slot or retained claim")
	_check(await _until(func(): return worker.assigned_marker() == flag and not worker.current_task.is_empty()),
		"landing restores the manual assignment and replans work")
	_check(worker.current_task.get("id", -1) != old_claim, "fresh claim after landing")
	_check(await _until(func(): return world.get_voxel_material(target) == C.BlockType.AIR), "worker actually finishes the interrupted ore job")
	scene.free()

func _landing_intent() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var target := Vector3i(8, 1, 8)
	Fixture.set_cell(world, target, C.BlockType.ORE)
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	var flag := Fixture.marker(world, target, Vector3i.ONE)
	var id := world.get_entity_id(worker)
	var flag_id := world.get_entity_id(flag)
	_check(worker.command_assign_marker(flag), "manual crew assigned before save")
	worker._enter_falling()
	var saved := world.serialize()
	_check(saved.task_markers[0].manual_workers.is_empty() and saved.task_markers[0].get("landing_workers", []) == [id],
		"save records pending return separately from crew")
	var invalid := saved.duplicate(true)
	invalid.task_markers[0].landing_workers = [id, id]
	_check(world.deserialize(invalid) == ERR_FILE_CORRUPT, "duplicate pending worker is rejected before teardown")
	invalid = saved.duplicate(true)
	invalid.workers[0].falling = false
	_check(world.deserialize(invalid) == ERR_FILE_CORRUPT, "grounded worker cannot forge a pending return")
	_check(world.deserialize(saved) == OK, "mid-fall save loads")
	worker = world.resolve_entity(id) as WorkerAI
	flag = world.resolve_entity(flag_id) as TaskMarker3D
	_check(worker.state == WorkerAI.State.FALLING and worker.assigned_marker() == null, "load cannot assign in the air")
	worker._recover_landing(worker.current_cell)
	_check(worker.assigned_marker() == flag and not worker._auto_marker_assignment, "saved manual intent restores on landing")
	worker._enter_falling()
	flag.set_volume(Vector3i(2, 1, 1))
	worker._recover_landing(worker.current_cell)
	_check(worker.assigned_marker() == null, "a changed zone invalidates pending return")
	worker.command_assign_marker(flag)
	worker._auto_marker_assignment = true
	worker._enter_falling()
	worker._recover_landing(worker.current_cell)
	_check(worker.assigned_marker() == null, "automatic staffing never becomes manual after falling")
	worker.command_assign_marker(flag)
	worker._enter_falling()
	flag.set_worker_limit(1)
	var other := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	_check(other.command_assign_marker(flag), "another civilian can take the vacant slot")
	worker._recover_landing(worker.current_cell)
	_check(worker.assigned_marker() == null and flag.is_assigned(other), "landing respects the new crew limit")
	scene.free()

func _lost_route() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var target := Vector3i(13, 1, 3)
	Fixture.set_cell(world, target, C.BlockType.ORE)
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	var marker := Fixture.marker(world, target, Vector3i.ONE)
	_check(await _until(func(): return worker.is_on_floor()), "second miner starts on a stable floor")
	_check(worker.command_assign_marker(marker) and worker._path.size() > 5, "long route starts with a live ore claim")
	var claim: int = worker.current_task.get("id", -1)
	if worker._path.size() > 5:
		var removed: Vector3i = worker._path[4]
		Fixture.set_cell(world, removed, C.BlockType.AIR)
		world._rebuild_static()
		world.flush_chunk_updates()
		var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
		nav.update_cells(world.voxels, [removed])
		_check(not nav._ordinary_pending and worker.assigned_marker() == marker and worker.current_task.get("id", -1) == claim
			and worker._marker_navigation_waiting, "one immediate edit invalidates the route, not the existing mine claim")
		_check(await _until(func(): return world.get_voxel_material(target) == C.BlockType.AIR),
			"miner reaches ore via the alternate approach without another order")
	scene.free()
