extends SceneTree
## Real physics integration of a dedicated quarry worker and its physical loot.

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const TARGET := Vector3i(8, 1, 8)
const PLATE := Vector3i(2, 0, 2)
var checks := 0
var failures := 0
var completed := false
var diagnostic_stage := "not_started"


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
	return condition


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("MARKER_STAGE_TIMEOUT: ", diagnostic_stage, " checks=", checks, " failures=", failures)
		printerr("FAIL: marker worker suite timed out")
		quit(1)


func _until(predicate: Callable, label: String, frames: int = 1600) -> bool:
	for frame in range(frames):
		await physics_frame
		if predicate.call():
			return true
	printerr("TIMEOUT: " + label)
	return false


func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _run() -> void:
	_watchdog()
	diagnostic_stage = "mine_haul_loop"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_mine_haul_loop()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	diagnostic_stage = "threaded_mined_drop"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_threaded_mined_drop()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	diagnostic_stage = "move_interrupt"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_move_interrupt()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	diagnostic_stage = "cargo_survives_edits"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_cargo_survives_edits()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	diagnostic_stage = "no_warehouse_bootstrap"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_no_warehouse_bootstrap()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	diagnostic_stage = "panic_and_death"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_panic_and_death()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	diagnostic_stage = "falling_release"
	print("MARKER_STAGE_BEGIN: ", diagnostic_stage, " wall_ms=", Time.get_ticks_msec())
	await _test_falling_release()
	print("MARKER_STAGE_END: ", diagnostic_stage, " checks=", checks, " failures=", failures, " wall_ms=", Time.get_ticks_msec())
	completed = true
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	print("%s: marker worker Jolt (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _setup(two_blocks: bool = false) -> Node3D:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.set_cell(world, TARGET, C.BlockType.STONE)
	if two_blocks:
		Fixture.set_cell(world, TARGET + Vector3i.RIGHT, C.BlockType.STONE)
	Fixture.sync(world)
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.move_speed = 6.0
	worker.ai_tick_interval = 1
	worker.autonomy_enabled = false
	worker.reset_to(Vector3i(4, 0, 8))
	return scene


func _test_mine_haul_loop() -> void:
	var scene := _setup(true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var manager := world.get_node("TaskManager") as TaskManager
	var marker := Fixture.marker(world, TARGET, Vector3i(2, 1, 1))
	worker.autonomy_enabled = true
	worker.command_assign_marker(marker)
	var saw_mining := false
	var saw_own_pickup := false
	var started_second_before_deposit := false
	var finished := false
	for frame in range(2400):
		await physics_frame
		if worker.current_task.get("type", -1) == TaskManager.TaskType.MINE:
			saw_mining = true
			if worker.current_task.target_cell == TARGET + Vector3i.RIGHT and world.get_warehouse().total_count() == 0:
				started_second_before_deposit = true
		if worker.state == WorkerAI.State.HAULING and worker.carried_material == C.BlockType.STONE:
			saw_own_pickup = true
		if world.get_warehouse().material_count(C.BlockType.STONE) == 2:
			finished = true
			break
	_check(saw_mining, "autonomous civilian reserves a subtask from its flag")
	_check(saw_own_pickup, "the assigned miner physically picks up its own mined stone")
	_check(not started_second_before_deposit, "the next quarry block waits until the previous stone is delivered")
	_check(finished, "MINE -> settled pooled debris -> HAUL -> second MINE stores exactly two stones")
	_check(world.get_voxel_material(TARGET) == C.BlockType.AIR
		and world.get_voxel_material(TARGET + Vector3i.RIGHT) == C.BlockType.AIR,
		"the quarry's two solids are actually removed through WorldManager")
	await _frames(10)
	_check(manager.get_markers().is_empty() and worker.assigned_marker() == null,
		"exhausted zone deletes the flag and releases its miner after final transport")
	_check(worker.carried_material == C.BlockType.AIR and world.get_node("Debris").get_child_count() == 2,
		"the completed loop neither loses nor duplicates physical resources")
	_check(world.get_warehouse().get_stack(PLATE).current_count == 2,
		"both deliveries use the canonical typed warehouse stack")
	scene.free()


func _test_threaded_mined_drop() -> void:
	var scene := _setup()
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var manager := world.get_node("TaskManager") as TaskManager
	world.threaded_chunk_updates = true
	world.preset = 7
	var ground_anchors: Array[Vector3i] = []
	world.get_node("StructuralIntegrityManager").set_anchors(ground_anchors, true)
	Fixture.sync(world) # Establish the island collision backend before the actor starts.
	var marker := Fixture.marker(world, TARGET, Vector3i.ONE)
	worker.autonomy_enabled = true
	worker.command_assign_marker(marker)
	var waited_for_activation := false
	var transported := false
	var resource_id := 0
	# Real background BFS/geometry needs wall time as well as simulation ticks.
	# The suite watchdog still bounds this wait on both headless and GPU.
	var idle_ticks := 0 # Ticks that pass while the threads still work do not use up the budget.
	while idle_ticks < 6000:
		await physics_frame
		if not world.is_chunk_update_pending(false):
			idle_ticks += 1
		for item: Dictionary in world._deferred_mined:
			if item.has("marker_batch"):
				resource_id = item.resource_id
		if worker.state == WorkerAI.State.MARKER_WAITING:
			waited_for_activation = true
		if world.get_warehouse().material_count(C.BlockType.STONE) == 1:
			transported = true
			break
	_check(waited_for_activation, "threaded collision replacement exposes an explicit asynchronous mining/drop wait")
	if not transported:
		print("MARKER_DIAGNOSTIC: id=", resource_id, " worker=", worker.state, " reason=", worker.last_interrupt_reason,
			" pending_geometry=", world.is_chunk_update_pending(false), " deferred=", world._deferred_mined.size(),
			" pending_pool=", world.get_debris_pool().pending_count(), " resource=", world.resolve_resource(resource_id))
		for resource: Node3D in world.get_node("Debris").get_children():
			print("DROP_DIAGNOSTIC: id=", resource.resource_id, " position=", resource.global_position,
				" stored=", resource.stored, " picked=", resource.picked_up, " sleeping=", resource.sleeping)
	_check(transported, "a deferred chunk/pool drop is eventually claimed and physically delivered by its own miner")
	_check(resource_id > 0 and world.resolve_resource(resource_id) is StoredResource,
		"marker callback and physical haul preserve the ID allocated before collision completion")
	await _frames(10)
	_check(manager.get_markers().is_empty() and manager._marker_resource_owners.is_empty()
		and manager._marker_drops.is_empty(), "asynchronous completion releases the flag and all physical ownership receipts")
	_check(world.get_warehouse().total_count() == 1 and world.get_node("Debris").get_child_count() == 1,
		"the threaded mining callback produces one resource without duplicating its activation")
	scene.free()


func _test_move_interrupt() -> void:
	var scene := _setup()
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var manager := world.get_node("TaskManager") as TaskManager
	var new_target := Vector3i(13, 1, 8)
	Fixture.set_cell(world, new_target, C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, TARGET, Vector3i.ONE)
	worker.move_speed = 1.5
	worker.autonomy_enabled = true
	worker.command_assign_marker(marker)
	if _check(await _until(func(): return (worker.state == WorkerAI.State.MOVING_TO_TASK
		and not worker.current_task.is_empty()), "old quarry route begins"), "worker starts towards the original flag"):
		var old_task_id: int = worker.current_task.id
		_check(marker.relocate(new_target), "player relocation succeeds while an assigned civilian is moving")
		_check(worker.current_task.is_empty() and not manager.owns_task(old_task_id, worker.get_instance_id()),
			"moving the flag synchronously cancels the old MINE and exclusive claim")
		_check(worker.assigned_marker() == marker, "assigned miner remains allocated to the relocated flag")
		_check(await _until(func(): return (not worker.current_task.is_empty()
			and worker.current_task.target_cell == new_target), "new quarry route begins"),
			"the worker queries a fresh target from the relocated volume")
		_check(world.get_voxel_material(TARGET) == C.BlockType.STONE,
			"relocation never mines the stale original target")
		marker.remove_marker()
		_check(worker.assigned_marker() == null and worker.current_task.is_empty(),
			"delete task immediately ends both assignment and active mining")
	scene.free()


func _test_cargo_survives_edits() -> void:
	for remove_marker: bool in [false, true]:
		var scene := _setup(true)
		var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
		var worker := world.get_node("WorkerAI") as WorkerAI
		var manager := world.get_node("TaskManager") as TaskManager
		var marker := Fixture.marker(world, TARGET, Vector3i(2, 1, 1))
		var new_target := Vector3i(13, 1, 8)
		Fixture.set_cell(world, new_target, C.BlockType.STONE)
		Fixture.sync(world)
		worker.autonomy_enabled = true
		worker.command_assign_marker(marker)
		if _check(await _until(func(): return (worker.state == WorkerAI.State.HAULING
			and worker.carried_material == C.BlockType.STONE), "cargo leaves quarry"),
			"a mined stone enters a real return trip before editing the flag"):
			worker.move_speed = 1.5
			if remove_marker:
				marker.remove_marker()
				_check(worker.assigned_marker() == null and marker.is_queued_for_deletion(),
					"deleting a flag releases allocation while the miner has cargo")
			else:
				marker.relocate(new_target)
				_check(worker.assigned_marker() == marker, "relocation keeps the allocated miner's return trip")
			_check(worker.state == WorkerAI.State.HAULING and worker.carried_material == C.BlockType.STONE,
				"editing a flag preserves physical cargo and does not drop or teleport it")
			_check(await _until(func(): return world.get_warehouse().material_count(C.BlockType.STONE) == 1,
				"edited cargo delivery", 1500), "the already carried stone reaches its canonical stockpile")
			_check(world.get_voxel_material(TARGET + Vector3i.RIGHT) == C.BlockType.STONE,
				"the worker never mines the next obsolete cell after an edit")
			if not remove_marker:
				_check(await _until(func(): return (not worker.current_task.is_empty()
					and worker.current_task.get("target_cell") == new_target), "new target after cargo", 1000),
					"after delivery, the existing allocation resumes at the relocated flag")
			else:
				_check(manager.get_marker_task(worker).is_empty(), "deleted flags cannot silently recreate mining ownership")
		scene.free()


func _test_no_warehouse_bootstrap() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var manager := world.get_node("TaskManager") as TaskManager
	Fixture.set_cell(world, TARGET, C.BlockType.STONE)
	Fixture.set_cell(world, TARGET + Vector3i.RIGHT, C.BlockType.STONE)
	Fixture.sync(world)
	worker.reset_to(Vector3i(4, 0, 8))
	worker.move_speed = 6.0
	worker.ai_tick_interval = 1
	var project := Vector3i(2, 1, 2)
	_check(world.request_blueprint(project, C.BlockType.CHOPPING_BLOCK),
		"bootstrap creates a stone-cost workstation blueprint before a warehouse exists")
	_check(not world.get_warehouse().is_active(), "bootstrap begins without free inventory or a stockpile")
	var marker := Fixture.marker(world, TARGET, Vector3i(2, 1, 1))
	worker.autonomy_enabled = true
	worker.command_assign_marker(marker)
	if _check(await _until(func(): return world.get_voxel_material(TARGET) == C.BlockType.AIR,
		"first bootstrap mining"), "the assigned miner supplies stone from actual terrain"):
		var settled := await _until(func():
			for body: Node3D in world.get_node("Debris").get_children():
				if body.material_id == C.BlockType.STONE and body.is_available() \
						and not manager._marker_resource_owners.has(body.get_instance_id()):
					return true
			return false, "public bootstrap stone", 700)
		_check(settled, "without a depot the stone becomes a public loose build input instead of an endless private HAUL")
		worker.autonomy_enabled = false
		await _frames(20)
		var builder := Fixture.extra_worker(world, Vector3i(3, 0, 2))
		var task := manager.get_next_task(builder.current_cell, builder.get_instance_id())
		_check(task.get("type", -1) == TaskManager.TaskType.BUILD
			and manager.get_build_resource(task.get("id", -1)) != null,
			"another civilian can reserve the mined stone for the first functional building")
	scene.free()


func _test_panic_and_death() -> void:
	var scene := _setup()
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var marker := Fixture.marker(world, TARGET, Vector3i.ONE)
	worker.move_speed = 1.5
	worker.autonomy_enabled = true
	worker.command_assign_marker(marker)
	if _check(await _until(func(): return worker.assigned_marker() == marker, "quarry allocation"),
		"a live civilian accepts an explicit flag command"):
		var enemy := load("res://scenes/enemy.tscn").instantiate() as EnemyAI
		world.get_node("Enemies").add_child(enemy)
		enemy.configure(world.get_node("VoxelPathfinder"), world, world.get_home_crystal(), Vector3i(5, 0, 8))
		enemy.set_physics_process(false)
		if _check(await _until(func(): return worker.state == WorkerAI.State.FLEEING, "panic", 180),
			"real threat scanning interrupts a quarry worker"):
			_check(worker.assigned_marker() == null and marker.assigned_workers.is_empty(),
				"panic releases the flag slot and its mining claim")
		enemy.free()
		await _until(func(): return worker.state == WorkerAI.State.IDLE, "panic recovery", 1500)
		_check(worker.command_assign_marker(marker) and worker.assigned_marker() == marker,
			"civilian can be reassigned to the surviving flag after the threat disappears")
		worker.take_damage(1000)
		_check(not worker.is_alive() and worker.assigned_marker() == null and marker.assigned_workers.is_empty(),
			"death releases marker ownership immediately for population recovery")
	scene.free()


func _test_falling_release() -> void:
	var scene := _setup()
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	var pillar := Vector3i(5, 4, 5)
	var high_target := Vector3i(6, 4, 5)
	for y in range(1, 5):
		Fixture.set_cell(world, Vector3i(5, y, 5), C.BlockType.DIRT)
		Fixture.set_cell(world, Vector3i(6, y, 5), C.BlockType.DIRT)
	Fixture.set_cell(world, high_target, C.BlockType.STONE)
	Fixture.sync(world)
	worker.reset_to(pillar)
	worker.autonomy_enabled = true
	var marker := Fixture.marker(world, high_target, Vector3i.ONE)
	worker.command_assign_marker(marker)
	if _check(await _until(func(): return worker.is_on_floor() and worker.assigned_marker() == marker,
		"pillar allocation", 400), "a miner begins work beside its tall physical support"):
		world.request_remove_voxel(pillar)
		if _check(await _until(func(): return worker.state == WorkerAI.State.FALLING, "actual floor loss", 180),
			"removing the supporting collider starts a physical FALLING interrupt"):
			_check(worker.assigned_marker() == null and marker.assigned_workers.is_empty(),
				"falling releases the mining slot rather than keeping invisible ownership")
		_check(await _until(func(): return worker.is_on_floor() and worker.current_cell.y < pillar.y,
			"lower landing", 300), "released worker physically lands on a lower voxel")
	scene.free()
