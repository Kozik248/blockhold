extends SceneTree
## Acceptance of actual multi-stage logistics; no mocked task ticks or teleports after setup.
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
var max_active := 0
var max_working := 0
var max_moving := 0
var began_ms := 0
var loaded_ms := 0
var original_ids: Array[int] = []
var failure_diagnostic: Array = []
var world: VoxelWorldManager
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _observe() -> void:
	var active := 0
	var working := 0
	var moving := 0
	for worker: WorkerAI in world.get_workers():
		if worker.state not in [WorkerAI.State.IDLE, WorkerAI.State.MARKER_WAITING]: active += 1
		if worker.state == WorkerAI.State.WORKING: working += 1
		if worker.is_moving: moving += 1
	max_active = maxi(max_active, active)
	max_working = maxi(max_working, working)
	max_moving = maxi(max_moving, moving)
func _until(condition: Callable, timeout_ms: int = 180000) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(timeout_ms * 0.001 * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		_observe()
		await physics_frame
		await process_frame
	_observe()
	return bool(condition.call())
func _totals() -> Dictionary:
	var manager := world.get_task_manager()
	var result := {}
	for key: String in ["logs", "ore", "planks", "swords"]:
		var material: int = {"logs": C.BlockType.WOOD_LOG, "ore": C.BlockType.ORE, "planks": C.BlockType.WOOD_PLANK, "swords": C.BlockType.SWORD}[key]
		var count: int = manager._production_total(material)
		# Target-policy total includes planned output; acceptance requires physical products.
		for task: Dictionary in manager.tasks:
			if manager._is_crafting(task) and task.get("intent_active", true) and not task.get("consumed", false) and manager._work_target_exists(task) \
				and int(C.craft_output_material(task.station_id)) == material: count -= C.craft_output_count(task.station_id)
		result[key] = count
	return result

func _diagnostic() -> Array:
	var workers: Array = []
	for worker: WorkerAI in world.get_workers():
		workers.append({"id": world.get_entity_id(worker), "cell": str(worker.current_cell), "position": str(worker.global_position),
			"state": WorkerAI.State.keys()[worker.state], "cargo": worker.carried_material, "task": worker.current_task.get("id", -1),
			"target": str(worker.current_task.get("target_cell", Vector3i.ZERO)), "moving": worker.is_moving,
			"at_anchor": worker._at_anchor, "goal": str(worker._path.back() if not worker._path.is_empty() else Vector3i(-1, -1, -1)),
			"next": str(worker._path[worker._path_index] if not worker._path.is_empty() and worker._path_index < worker._path.size() else Vector3i(-1, -1, -1)),
			"traffic_waiting": worker._traffic_waiting, "reason": preload("res://scripts/ui/first_game_help.gd").worker_reason(worker)})
	return workers
func _run() -> void:
	var scene := Fixture.create(self, true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for z in range(1, 35):
		for x in range(1, 35): world.voxels[I.index_of(Vector3i(x, 0, z))] = C.BlockType.DIRT
	for z in [12, 15]:
		for x in range(2, 24, 3): world._register_block(Vector3i(x, 0, z), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	for x in [8, 14, 20, 26]:
		world._register_block(Vector3i(x, 1, 20), C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
		world._register_block(Vector3i(x, 1, 25), C.BlockType.FORGE, 0, C.BlockType.STONE)
	for x in range(26, 30): Fixture.set_cell(world, Vector3i(x, 1, 30), C.BlockType.ORE)
	Fixture.sync(world)
	for index in range(4):
		var log_body := world.deposit_resource(C.BlockType.WOOD_LOG, Vector3i(2, 0, 12))
		var ore_body := world.deposit_resource(C.BlockType.ORE, Vector3i(5, 0, 12))
		_check(log_body != null and ore_body != null, "original physical log and ore supplied")
		if log_body != null: original_ids.append(log_body.resource_id)
		if ore_body != null: original_ids.append(ore_body.resource_id)
	var first := world.get_workers()[0] as WorkerAI
	first.reset_to(Vector3i(2, 0, 2))
	for index in range(1, 24):
		var worker := Fixture.extra_worker(world, Vector3i(2 + (index % 8) * 3, 0, 2 + floori(float(index) / 8.0) * 3), true)
		worker.autonomy_enabled = false
	var marker := Fixture.marker(world, Vector3i(26, 1, 30), Vector3i(4, 1, 1))
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_STAFFING, [], Vector3i.ZERO,
		world.get_entity_id(marker), marker.revision, {"count": 4, "priority": 5})).accepted == 1, "four-member ore crew requested through production command")
	var manager := world.get_task_manager()
	for x in [8, 14, 20, 26]:
		_check(manager.add_craft_batches(Vector3i(x, 1, 20), 1) == 1, "one original log batch queued per carpenter")
		_check(manager.add_craft_batches(Vector3i(x, 1, 25), 2) == 2, "two sword batches queued per forge")
	for worker: WorkerAI in world.get_workers(): worker.autonomy_enabled = true
	began_ms = Time.get_ticks_msec()
	var working := await _until(func():
		return world.get_workers().any(func(worker: WorkerAI): return worker.state == WorkerAI.State.WORKING and worker._work_time > 0.25), 90000)
	_check(working and world.get_workers().size() == 24, "24 native Jolt actors reach earned incomplete production")
	if working:
		var snapshot := world.serialize()
		_check(snapshot.task_intents.size() > 0, "checkpoint contains actual queued and in-progress durable production")
		_check(world.deserialize(snapshot) == OK, "multi-worker production and ore-crew checkpoint loads")
		loaded_ms = Time.get_ticks_msec()
		_check(world.get_workers().size() == 24 and world.get_task_markers().size() == 1 and world.get_task_markers()[0].auto_workers == 4,
			"checkpoint restores full population, eight workstations and automatic ore policy")
		var finished := await _until(func():
			var total := _totals()
			return total.swords == 8 and total.logs == 0 and total.ore == 0 and total.planks == 0, 180000)
		_check(finished, "four logs plus four stored/four mined ores become exactly eight swords after Load")
		if not finished:
			failure_diagnostic = _diagnostic()
			print("Parallel economy diagnostic totals=%s workers=%s" % [str(_totals()), str(_diagnostic())])
		_check(world.get_warehouse().material_count(C.BlockType.SWORD) == 8 if not finished else await _until(func(): return world.get_warehouse().material_count(C.BlockType.SWORD) == 8, 45000), "all eight products reach actual physical storage")
		_check(max_active >= 8 and max_working >= 2 and max_moving >= 4, "observed concurrent workers, workstation work and logistics rather than serial simulation")
		var identities: Dictionary = {}
		for body: Node3D in world.get_warehouse()._stock:
			if body.material_id != C.BlockType.SWORD: continue
			_check(body.material_id == C.BlockType.SWORD and body.resource_id not in original_ids and body.resource_id > 0,
				"each stored sword is a new product rather than resurrected original input")
			identities[body.resource_id] = true
		_check(identities.size() == 8, "eight unique products preserve exact batch and resource count")
		_check(await _until(func(): return world.get_task_markers().is_empty(), 10000), "completed automatic ore crew closes after final delivered ore")
		var final := world.serialize()
		_check(world.deserialize(final) == OK and world.get_warehouse().material_count(C.BlockType.SWORD) == 8,
			"completed concurrent economy has a valid checkpoint without product duplication")
	var metrics := {"workers": 24, "carpenters": 4, "forges": 4, "products": _totals(), "max_active": max_active,
		"max_working": max_working, "max_moving": max_moving, "wall_ms": Time.get_ticks_msec() - began_ms,
		"load_at_wall_ms": loaded_ms - began_ms if loaded_ms > 0 else -1,
		"time_scale": Engine.time_scale, "physics_ticks_per_second": Engine.physics_ticks_per_second,
		"renderer": DisplayServer.get_name(), "passed": failures == 0, "checks": checks,
		"workers_diagnostic": _diagnostic(),
		"failure_diagnostic": failure_diagnostic,
		"note": "Controlled 34x34 fixture, existing recipes; concurrency proof, not production-map FPS or complete M3."}
	var file := FileAccess.open("res://output/parallel-economy-metrics-%s.json" % ("cpu" if DisplayServer.get_name() == "headless" else "gpu"), FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(metrics, "\t"))
	scene.free()
	print("%s: parallel economy native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
