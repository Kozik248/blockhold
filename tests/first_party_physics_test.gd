extends SceneTree
## One native civilian starts with no buildings/items and earns every guide goal.
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const T = preload("res://scripts/system/tutorial_progress.gd")
const CHOP := Vector3i(5, 1, 3)
const FORGE := Vector3i(8, 1, 3)
const RACK := Vector3i(10, 1, 3)
const PLATES := [Vector3i(2, 1, 2), Vector3i(4, 1, 2), Vector3i(6, 1, 2)]
var checks := 0
var failures := 0
var world: VoxelWorldManager
var worker: WorkerAI
var scene: Node3D
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
		if is_instance_valid(worker):
			printerr("First party: state=%d cell=%s task=%s reason=%s flags=%d" % [worker.state, worker.current_cell,
				str(worker.current_task), worker.last_interrupt_reason, world.tutorial_progress.flags])
	return ok
func _until(condition: Callable, seconds: float = 90.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _plan(cell: Vector3i, block: int) -> bool:
	return world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT, cell, {"block": block, "rotation": 0})).accepted == 1
func _mine(cell: Vector3i) -> bool:
	if not _check(world.execute_game_command(world.make_world_command(Cmd.Kind.MINE, cell)).accepted == 1, "Mine command creates flag for %s" % cell): return false
	var marker: TaskMarker3D
	for candidate: TaskMarker3D in world.get_task_markers():
		if candidate.anchor == cell: marker = candidate
	if not _check(is_instance_valid(marker), "mine flag exists at requested cell"): return false
	var command := world.make_game_command(Cmd.Kind.ASSIGN_MARKER, [world.get_entity_id(worker)],
		Vector3i.ZERO, world.get_entity_id(marker), marker.revision)
	if not _check(world.execute_game_command(command).accepted == 1, "selected native civilian is assigned to mine flag"): return false
	return _check(await _until(func(): return world.get_voxel_material(cell) == C.BlockType.AIR \
		and worker.assigned_marker() == null and worker.current_task.is_empty(), 30.0), "actual mining and receipt completion release civilian")
func _run() -> void:
	root.size = Vector2i(1280, 800)
	scene = Fixture.create(self, true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.preset = 7
	world.last_island_seed = 17
	world.new_game_mode = 0
	world.start_game_session()
	worker = world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.ai_tick_interval = 1
	var tree := world.spawn_tree(Vector3i(9, 0, 9))
	for cell: Vector3i in [Vector3i(6, 1, 6), Vector3i(7, 1, 6), Vector3i(8, 1, 6)]:
		Fixture.set_cell(world, cell, C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(9, 1, 6), C.BlockType.ORE)
	Fixture.sync(world)
	_check(world.get_warehouse().get_stockpile_cells().is_empty() and world.block_states.is_empty(), "start has no free completed buildings")
	_check(world.tutorial_progress.flags == 0 and world.get_node("Debris").get_child_count() == 0, "start has no earned goals or free resource items")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.CHOP, [], Vector3i.ZERO, world.get_entity_id(tree))).accepted == 1,
		"player requests tree harvest through command boundary")
	if not _check(await _until(func(): return world.tutorial_progress.step_complete(0), 25.0), "real harvest completes first exercise"):
		_finish(); return
	for cell: Vector3i in [Vector3i(6, 1, 6), Vector3i(7, 1, 6), Vector3i(8, 1, 6), Vector3i(9, 1, 6)]:
		if not await _mine(cell):
			_finish(); return
	_check(_plan(CHOP, C.BlockType.CHOPPING_BLOCK), "player plans carpenter with one harvested stone")
	if not _check(await _until(func(): return world.tutorial_progress.achieved(T.Goal.CHOPPING), 35.0), "civilian physically constructs first carpenter"):
		_finish(); return
	for cell: Vector3i in PLATES:
		_check(_plan(cell, C.BlockType.STOCKPILE), "player plans separate pallet from a real plank")
	_check(_plan(FORGE, C.BlockType.FORGE), "player plans forge with two harvested stones")
	var prepared: bool = await _until(func(): return world.tutorial_progress.step_complete(1) \
		and world.tutorial_progress.achieved(T.Goal.FORGE) and world.get_warehouse().get_stockpile_cells().size() == 3 \
		and worker.state == WorkerAI.State.IDLE and worker.current_task.is_empty() and not worker.is_moving, 120.0)
	if not _check(prepared, "real crafting/building/hauling finishes bootstrap without injected items"):
		_finish(); return
	_check(not world.tutorial_progress.step_complete(2), "preview/building forge does not count as forged sword")
	world.tutorial_progress.step = 2
	world.tutorial_progress.collapsed = true
	var checkpoint := world.serialize()
	var flags_before: int = world.tutorial_progress.flags
	_check(world.deserialize(checkpoint) == OK, "first-party production checkpoint restores actual economy and goals")
	worker = world.get_workers()[0] as WorkerAI
	worker.ai_tick_interval = 1
	_check(world.tutorial_progress.flags == flags_before and world.tutorial_progress.step == 2
		and world.tutorial_progress.collapsed, "checkpoint retains earned work and dismissed guide")
	if not _check(await _until(func(): return not world._world_loading, 30.0), "restored native scene becomes ready"):
		_finish(); return
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT, FORGE)).accepted == 1, "player requests one sword at finished forge")
	if not _check(await _until(func(): return world.tutorial_progress.step_complete(2), 70.0), "restored civilian physically produces sword from original ore/plank"):
		_finish(); return
	_check(_plan(RACK, C.BlockType.WEAPON_RACK), "player plans rack from remaining tree output")
	var stocked: bool = await _until(func():
		var rack := world.get_rack_at(RACK)
		return is_instance_valid(rack) and rack.charges == 1 and worker.carried_material == C.BlockType.AIR, 100.0)
	if not _check(stocked, "civilian builds and supplies real rack with exactly one forged sword"):
		_finish(); return
	var rack := world.get_rack_at(RACK)
	_check(world.execute_game_command(world.make_rearm_command(worker, rack)).accepted == 1, "player arms selected civilian using stocked equipment")
	if not _check(await _until(func(): return world.tutorial_progress.step_complete(3), 40.0), "native paid promotion completes equipment exercise"):
		_finish(); return
	_check(rack.charges == 0 and worker.role == WorkerAI.Role.KNIGHT, "one sword equips one actual knight")
	var defense := world.make_game_command(Cmd.Kind.DEFEND, [world.get_entity_id(worker)], Vector3i(10, 0, 7))
	_check(world.execute_game_command(defense).accepted == 1 and world.tutorial_progress.step_complete(4),
		"reachable player defense command completes last exercise")
	_check(await _until(func(): return not worker.is_moving and worker.current_cell == Vector3i(10, 0, 7), 20.0), "knight physically reaches designated defense point")
	for step in range(5):
		_check(world.tutorial_progress.step_complete(step), "all first-party exercise %d goals are earned" % step)
	_check(world.get_home_crystal().health == 100 and worker.health == 100, "bootstrap protects living civilian and crystal")
	world.tutorial_progress.step = 4
	world.tutorial_progress.collapsed = false
	var hud := scene.get_node("MainHUD") as MainHUD
	hud.configure_task_tracking(world)
	var selected: Array[WorkerAI] = [worker]
	scene.get_node("PlayerController").set_selected_workers(selected)
	hud.refresh_general_cards()
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/first-party-complete.png") == OK, "GPU renders earned exercise and actual defender")
	_finish()
func _finish() -> void:
	if is_instance_valid(scene): scene.free()
	print("%s: first party native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
