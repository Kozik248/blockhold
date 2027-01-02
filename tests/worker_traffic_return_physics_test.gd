extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds := 4.0) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _case(manual: bool) -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	worker.set_physics_process(false)
	var requester := Fixture.extra_worker(world, Vector3i(4,0,3), true)
	requester.command_stop()
	var goal := Vector3i(11,0,3)
	var material_id := 0
	var task_id := 0
	if manual:
		_check(worker.command_direct_move(goal), "manual original movement accepts a currently supported goal")
	else:
		world._register_block(Vector3i(3,0,6), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
		Fixture.sync(world)
		world.deposit_resource(C.BlockType.STONE, Vector3i(3,0,6))
		_check(world.place_blueprint(Vector3i(12,1,3)), "build creates a real paid task before siding")
		var tasks := world.get_node("TaskManager") as TaskManager
		worker.current_task = tasks.get_next_task(worker.current_cell, worker.get_instance_id())
		if worker.current_task.is_empty():
			_check(false, "builder claims real material reservation")
			scene.free()
			return
		task_id = worker.current_task.id
		material_id = world.get_resource_id(tasks.get_build_resource(task_id))
		worker.carried_material = tasks.take_build_resource(task_id, worker.get_instance_id())
		worker.carried_resource_id = material_id
		worker.state = WorkerAI.State.MOVING_TO_TASK
		_check(material_id > 0 and worker.carried_material == C.BlockType.STONE and worker.move_to(goal), "builder carries exact withdrawn stone into the blocked approach")
	var siding: Array[Vector3i] = [worker.current_cell, Vector3i(3,0,4)]
	_check(worker.traffic_yield_to(siding, requester), "blocked actor accepts a supported siding while preserving original goal")
	worker.set_physics_process(true)
	_check(await _until(func(): return not worker.is_moving and worker._traffic_resume_goal == goal), "native capsule reaches siding without completing original work")
	worker.set_physics_process(false)
	requester.reset_to(Vector3i(7,0,7))
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	nav.synchronous_update_limit = 1
	nav.set_process(false)
	var changed: Array[Vector3i] = []
	for z in range(10,14):
		var cell := Vector3i(15,1,z)
		world._register_block(cell,C.BlockType.STONE,0,C.BlockType.STONE)
		changed.append(cell)
	world._rebuild_static()
	world.flush_chunk_updates()
	nav.update_cells(world.voxels,changed)
	_check(nav._ordinary_pending, "real voxel edits leave return navigation incomplete")
	worker.set_physics_process(true)
	await create_timer(0.4).timeout
	worker.set_physics_process(false)
	_check(worker._traffic_resume_goal == goal and not worker.is_moving, "incomplete graph retains siding intent rather than reporting permanent loss")
	_check(Help.worker_reason(worker).contains("spójny graf"), "parked actor explains navigation rebuild")
	if not manual:
		_check(worker._tasks.owns_task(task_id,worker.get_instance_id()) and worker.get_carried_resource_id() == material_id, "partial navigation preserves exact claim and carried identity")
	nav.flush_updates()
	world._register_block(goal + Vector3i.UP, C.BlockType.STONE, 0, C.BlockType.STONE)
	world._register_block(goal + Vector3i.UP * 2, C.BlockType.STONE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	worker.set_physics_process(true)
	_check(await _until(func(): return worker._traffic_resume_goal.x < 0, 2.0), "lost return route releases transient siding rather than waiting forever")
	worker.set_physics_process(false)
	if manual:
		_check(worker.unit_order.kind == Orders.Kind.MOVE and worker.unit_order.cell == goal, "manual unavailable destination retains player intent")
		_check(Help.worker_reason(worker).contains("Droga po ustąpieniu"), "manual failed return explains missing route rather than blaming another worker")
		if DisplayServer.get_name() != "headless":
			root.size = Vector2i(1280,720)
			var selection: Array[WorkerAI] = [worker]
			scene.get_node("PlayerController").set_selected_workers(selection)
			var hud := scene.get_node("MainHUD") as MainHUD
			hud.refresh_general_cards()
			await process_frame
			await process_frame
			_check(hud.unit_orders_panel.explanation.text.contains("Droga po ustąpieniu"), "selected worker panel displays actual return failure")
			_check(not hud.unit_orders_panel.get_global_rect().intersects(hud.task_list_panel.get_global_rect()), "return explanation leaves task cards accessible at 720p")
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://output/traffic-return.png") == OK, "GPU captures failed return guidance")
		world.block_states.erase(goal + Vector3i.UP)
		world.block_states.erase(goal + Vector3i.UP * 2)
		Fixture.set_cell(world, goal + Vector3i.UP, C.BlockType.AIR)
		Fixture.set_cell(world, goal + Vector3i.UP * 2, C.BlockType.AIR)
		Fixture.sync(world)
		worker.set_physics_process(true)
		_check(await _until(func(): return worker.current_cell == goal and not worker.is_moving, 8.0), "restored route resumes the exact original manual destination")
		_check(not Help.worker_reason(worker).contains("Droga po ustąpieniu"), "successful return clears obsolete route explanation")
	else:
		_check(worker.current_task.is_empty() and not worker._tasks.owns_task(task_id,worker.get_instance_id()), "lost access releases original build reservation")
		_check(worker.carried_material == C.BlockType.AIR, "interrupted builder returns cargo to a physical resource")
		var snapshot := world.serialize()
		var copies: Array = snapshot.debris.filter(func(item: Dictionary): return item.resource_id == material_id)
		_check(copies.size() == 1 and copies[0].material_id == C.BlockType.STONE, "one original stone identity survives failed return")
		_check(world.deserialize(snapshot) == OK and world.resolve_resource(material_id) != null, "failed-return checkpoint restores original stone")
	scene.free()
func _run() -> void:
	await _case(false)
	await _case(true)
	print("%s: worker traffic return native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
