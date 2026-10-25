extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Autonomous paid summoning and recovery with actual Jolt-settled resources.
## Optional -- --capture exercises the real HUD button and crystal raycast.

const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
var _checks := 0
var _failures := 0
var _scene: Node
var _world: Node
var _crystal: Node
var _manager: Node
var _inventory: Node
var _first: Node
var _capture := false
var _owners: Dictionary = {}


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if _capture:
		root.size = Vector2i(1280, 800)
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _run() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	_world = _scene.get_node("VoxelWorldManager")
	_world.preset = 3
	_world.enable_controls = false
	root.add_child(_scene)
	_first = _world.get_node("WorkerAI")
	_first.move_speed = 8.0
	_crystal = _world.get_home_crystal()
	_crystal.reset_crystal(true)
	_manager = _world.get_node("TaskManager")
	_inventory = _world.get_warehouse()
	_world.get_enemy_spawner().spawning_enabled = false
	_scene.get_node("PlayerController").set_physics_process(false)
	_scene.get_node("CameraBase").controls_enabled = false
	if _capture:
		_scene.get_node("CameraBase").set_view(_world.to_global(Vector3(7.5, -2.5, 6.5)), 40.0, -45.0, 22.0, true)
	await _exercise()
	_scene.free()
	print("%s: population physics (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)
	return ok


func _until(predicate: Callable, stage: String, frames := 2400) -> bool:
	for _frame in range(frames):
		await physics_frame
		for task: Dictionary in _manager.tasks:
			if task.type == Tasks.TaskType.MINE and task.state == Tasks.TaskState.RESERVED:
				_owners[task.owner_id] = true
		if predicate.call():
			print("PHYSICS: " + stage)
			return true
	printerr("TIMEOUT: ", stage, " tasks=", _manager.tasks, " stock=", _inventory.count_by_material())
	for worker in _world.get_workers(false):
		printerr("WORKER: ", worker.name, " alive=", worker.is_alive(), " state=", worker.state,
			" cell=", worker.current_cell, " cargo=", worker.carried_material)
	return false


func _exercise() -> void:
	_check(_world.get_workers().size() == 1 and _inventory.total_count() == 0, "world starts with one civilian and no invented ore")
	_check(_world.request_mine(Vector3i(9, 1, 5)), "ordinary MINE supplies the summoning currency")
	_first.command_assign_marker(_world.get_task_markers()[0])
	if not _check(await _until(func(): return _inventory.material_count(Catalog.BlockType.ORE) == 1, "ore mined, settled and hauled"),
		"first civilian physically mines and stores one ore"):
		return
	_check(await _order_summon(), "player queues paid summoning")
	if not _check(await _until(func(): return _first.carried_material == Catalog.BlockType.ORE, "reserved ore picked up"),
		"summoning worker actually carries its ore"):
		return
	_check(_world.get_workers().size() == 1, "pickup does not prematurely create a worker")
	if not _check(await _until(func(): return _first.state == Worker.State.WORKING, "energy transfer started"),
		"worker reaches crystal before the three-second transfer"):
		return
	if not _check(await _until(func(): return _world.get_workers().size() == 2, "paid worker summoned"),
		"one paid ritual creates exactly one additional worker"):
		return
	var newcomer: Node
	for worker in _world.get_workers():
		if worker != _first:
			newcomer = worker
	_check(newcomer != null and newcomer.role == Worker.Role.CIVILIAN and newcomer.autonomy_enabled,
		"summoned capsule is a living autonomous civilian")
	_check(newcomer._tasks == _manager and newcomer._world == _world
		and newcomer._pathfinder == _world.get_node("VoxelPathfinder") and newcomer._home_crystal == _crystal,
		"newborn shares navigation, tasks, world and panic target")
	_check(_inventory.material_count(Catalog.BlockType.ORE) == 0 and _first.carried_material == Catalog.BlockType.AIR,
		"one real ore was consumed without leaving duplicate cargo")
	_check(newcomer.global_position.distance_to(_first.global_position) >= 0.56,
		"new capsule does not spawn inside the summoner")
	newcomer.move_speed = 8.0
	await _screenshot("res://output/population-paid.png")
	_owners.clear()
	_check(_world.request_mine(Vector3i(10, 1, 5)) and _world.request_mine(Vector3i(11, 1, 5)),
		"two workers receive independent ordinary mining orders")
	_first.command_assign_marker(_world.get_task_markers()[0])
	newcomer.command_assign_marker(_world.get_task_markers()[1])
	if not _check(await _until(func(): return _inventory.material_count(Catalog.BlockType.ORE) == 2, "both workers mined and hauled"),
		"newborn immediately participates in the physical economy"):
		return
	_check(_owners.has(_first.get_instance_id()) and _owners.has(newcomer.get_instance_id()),
		"global queue assigns mining to both distinct workers")
	_check(_world.request_summon(), "a further paid ritual is queued before the population is lost")
	_first.take_damage(10000)
	newcomer.take_damage(10000)
	_check(_world.get_workers().is_empty(), "death of both civilians leaves zero living workers")
	_check(_inventory.material_count(Catalog.BlockType.ORE) == 2, "pending unperformed ritual does not debit ore")
	for _frame in range(720):
		await physics_frame # 12 simulated seconds, below the emergency threshold.
	_check(_world.get_workers().is_empty(), "emergency recovery waits instead of spawning immediately")
	var messages: Array[String] = []
	_crystal.status_changed.connect(func(message: String): messages.append(message))
	if not _check(await _until(func(): return _world.get_workers().size() == 1, "emergency civilian summoned", 600),
		"pending paid task cannot prevent free recovery after fifteen seconds"):
		return
	var rescue: Node = _world.get_workers()[0]
	_check(rescue != _first and rescue != newcomer and not _first.is_alive() and not newcomer.is_alive(),
		"emergency creates a new civilian without resurrecting old units")
	_check(_inventory.material_count(Catalog.BlockType.ORE) == 2 and "Awaryjne przyzwanie cywila!" in messages,
		"emergency is free and emits the required HUD notification")
	rescue.move_speed = 8.0
	await _screenshot("res://output/population-emergency.png")
	if not _check(await _until(func(): return _world.get_workers().size() == 2, "rescued economy finishes pending summon"),
		"emergency civilian resumes the existing paid queue"):
		return
	_check(_inventory.material_count(Catalog.BlockType.ORE) == 1, "resumed paid task still costs exactly one ore")
	for _frame in range(960):
		await physics_frame
	_check(_world.get_workers().size() == 2, "living civilians stop repeated free population growth")
	_world._generate_demo()
	_check(_world.get_workers(false).size() == 1 and _world.get_workers()[0] == _first,
		"world reset deletes all summoned and dead extra workers and restores the initial civilian")
	_check(_manager.tasks.is_empty() and _inventory.total_count() == 0,
		"reset clears old ore, summoning receipts and assignments")


func _order_summon() -> bool:
	if not _capture:
		return _world.request_summon()
	_world.enable_controls = true
	_scene.get_node("PlayerController").set_physics_process(true)
	var hud: Node = _scene.get_node("MainHUD")
	await _click(hud._tool_buttons[MainHUD.SUMMON].get_global_rect().get_center())
	var camera: Camera3D = root.get_camera_3d()
	await _click(camera.unproject_position(_crystal.global_position + Vector3.UP * 1.1))
	for task: Dictionary in _manager.tasks:
		if task.type == Tasks.TaskType.SUMMON_WORKER:
			return true
	return false


func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await physics_frame
	await physics_frame


func _screenshot(path: String) -> void:
	if not _capture:
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("CAPTURE: " + path)
