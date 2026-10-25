extends SceneTree
## Explicit RTS ownership, unlimited crews, centered flag and global economy.

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	_test_centered_flag()
	await _test_unlimited_ownership()
	await _test_command_interrupts()
	_test_unassigned_logistics()
	completed = true
	print("%s: RTS task assignment (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_centered_flag() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.position = Vector3(10, -3, 7)
	var marker := Fixture.marker(world, Vector3i(8, 5, 8), Vector3i(4, 3, 5))
	marker.set_process(false)
	var expected := world.to_global(Vector3(10, 6, 10.5))
	_check(marker.global_position.is_equal_approx(expected), "flag is centered on top of an asymmetric volume through the world transform")
	_check(marker.anchor == Vector3i(8, 5, 8), "visual centering keeps the original integer data anchor")
	var zone := marker.get_node("Zone") as MeshInstance3D
	_check(zone.global_position.is_equal_approx(world.to_global(marker.volume_bounds.get_center())), "yellow box remains at its true volume center")
	var count := marker.get_node("WorkerCount") as Label3D
	_check(count.billboard == BaseMaterial3D.BILLBOARD_ENABLED and count.text == "Górnicy: 0", "Label3D starts with a camera-facing zero count")
	_check(count.position.y > 1.0, "count label floats above the flag cloth")
	marker.set_volume(Vector3i(7, 2, 3))
	_check(marker.global_position.is_equal_approx(world.to_global(Vector3(11.5, 6, 9.5))), "resizing recenters the flag without changing the volume corner")
	marker.relocate(Vector3i(12, 6, 13))
	_check(marker.global_position.is_equal_approx(world.to_global(Vector3(15.5, 7, 14.5))), "relocation centers the flag above its new volume")
	_check(not marker.serialize().has("max_workers"), "marker snapshot contains no obsolete worker capacity")
	scene.free()


func _test_unlimited_ownership() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	marker.set_process(false)
	var workers: Array[WorkerAI] = [world.get_workers()[0]]
	for index in range(69):
		workers.append(Fixture.extra_worker(world, Vector3i(3, 0, 3)))
	_check(manager.claim_marker(workers[0]) == null and marker.assigned_workers.is_empty(), "idle claim query does not silently allocate any civilian")
	var accepted := true
	for worker: WorkerAI in workers:
		accepted = accepted and manager.assign_marker(worker, marker)
		worker._attach_marker(marker)
	_check(accepted and marker.assigned_workers.size() == 70, "one flag accepts seventy actual civilian nodes beyond the former 64 limit")
	_check(marker.get_node("WorkerCount").text == "Górnicy: 70", "live Label3D reflects all seventy workers")
	_check(manager.assign_marker(workers[0], marker) and marker.assigned_workers.size() == 70, "repeated assignment is idempotent")
	var second := Fixture.marker(world, Vector3i(12, 0, 8), Vector3i(3, 1, 3))
	second.set_process(false)
	manager.assign_marker(workers[0], second)
	_check(marker.assigned_workers.size() == 69 and second.assigned_workers.size() == 1, "reassignment moves ownership rather than copying a worker between flags")
	_check(marker.get_node("WorkerCount").text == "Górnicy: 69" and second.get_node("WorkerCount").text == "Górnicy: 1", "both live counters refresh on reassignment")
	var knight := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	knight.role = WorkerAI.Role.KNIGHT
	_check(not manager.assign_marker(knight, marker) and not marker.assign_worker(knight), "knights cannot consume mining membership")
	var falling := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	falling.state = WorkerAI.State.FALLING
	_check(not manager.assign_marker(falling, marker) and not falling.command_assign_marker(marker), "falling civilians reject mining commands")
	var foreign := Fixture.extra_worker(world, Vector3i(6, 0, 3))
	var other_world := Node3D.new()
	scene.add_child(other_world)
	foreign._world = other_world
	_check(not manager.assign_marker(foreign, marker) and not marker.assign_worker(foreign), "foreign-world civilians are rejected by both public allocation APIs")
	workers[1]._die("assignment count test")
	_check(marker.assigned_workers.size() == 68 and marker.get_node("WorkerCount").text == "Górnicy: 68", "death immediately removes its attached membership and refreshes count")
	workers[2].queue_free()
	await process_frame
	marker._prune_workers()
	_check(marker.assigned_workers.size() == 67 and marker.get_node("WorkerCount").text == "Górnicy: 67", "an externally freed worker is safely removed from the count")
	scene.free()


func _test_command_interrupts() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	var manager := world.get_node("TaskManager") as TaskManager
	var old_cell := Vector3i(8, 1, 8)
	var new_cell := Vector3i(12, 1, 8)
	Fixture.set_cell(world, old_cell, C.BlockType.STONE)
	Fixture.set_cell(world, new_cell, C.BlockType.STONE)
	Fixture.sync(world)
	var old_marker := Fixture.marker(world, old_cell, Vector3i.ONE)
	var new_marker := Fixture.marker(world, new_cell, Vector3i.ONE)
	old_marker.set_process(false)
	new_marker.set_process(false)
	worker.set_physics_process(false)
	worker.reset_to(Vector3i(4, 0, 8))
	worker.set_selected(true)
	_check(worker.command_assign_marker(old_marker), "explicit command enables the marker cycle on a worker with autonomy disabled")
	_check(worker.autonomy_enabled and worker.assigned_marker() == old_marker and not worker.current_task.is_empty(), "assignment synchronously reserves the first reachable MINE")
	var old_task: int = worker.current_task.id
	worker.carried_material = C.BlockType.WOOD_LOG
	worker._show_carried_resource()
	var before := worker.global_position
	_check(worker.command_assign_marker(new_marker), "a new marker command overrides current mining and cargo")
	_check(worker.current_task.get("target_cell") == new_cell and not manager.owns_task(old_task, worker.get_instance_id()), "new marker releases the old task reservation and reserves the new coordinates")
	_check(old_marker.assigned_workers.is_empty() and new_marker.assigned_workers.size() == 1, "new command releases previous marker membership")
	_check(worker.global_position.is_equal_approx(before) and worker.is_selected, "manual reassignment preserves physical position and yellow selection ring")
	_check(worker.carried_material == C.BlockType.AIR and not worker._carry_visual.visible, "manual reassignment detaches carried model")
	await physics_frame
	await physics_frame
	_check(world.get_node("Debris").get_child_count() == 1, "reassignment creates exactly one pooled physical cargo drop")
	var dropped := world.get_node("Debris").get_child(0) as DebrisBlock
	_check(dropped.material_id == C.BlockType.WOOD_LOG and not dropped.stored and not dropped.freeze, "dropped cargo preserves wood type and resumes Jolt physics")
	var foreign_marker := Fixture.marker(world, Vector3i(14, 0, 14), Vector3i.ONE)
	foreign_marker._world = Node3D.new()
	var task_id: int = worker.current_task.id
	_check(not worker.command_assign_marker(foreign_marker) and worker.current_task.id == task_id and worker.assigned_marker() == new_marker, "invalid foreign marker cannot erase an existing command")
	foreign_marker._world.free()
	foreign_marker._world = world
	new_marker.remove_marker()
	_check(worker.assigned_marker() == null and worker.current_task.is_empty(), "deleting the assigned flag cancels ownership and its active mining")
	_check(worker.command_direct_move(Vector3i(5, 0, 14)), "direct move remains available after task-marker deletion")
	scene.free()


func _test_unassigned_logistics() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0]
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	var station := Vector3i(10, 1, 12)
	world._register_block(station, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	marker.set_process(false)
	var body := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(6.5, 1.3, 6.5)))
	body.sleeping = true
	body.set_physics_process(false)
	body._physics_process(0.3)
	worker.autonomy_enabled = true
	worker._claim_task()
	_check(worker.assigned_marker() == null and marker.assigned_workers.is_empty(), "global task claim leaves the nearby unlimited marker unallocated")
	_check(worker.current_task.get("type", -1) == TaskManager.TaskType.HAUL, "unassigned civilian still claims a settled public HAUL")
	worker.abort_task("craft independence test")
	world.get_debris_pool().release(body, body.pool_generation)
	var stored := world.deposit_resource(C.BlockType.WOOD_LOG)
	_check(stored != null, "craft fixture deposits one actual wood log")
	var craft := manager.add_craft_task(station)
	worker._skipped_tasks.clear()
	worker._claim_task()
	_check(craft >= 0 and worker.current_task.get("id", -1) == craft and worker.current_task.get("type", -1) == TaskManager.TaskType.CRAFT_PLANKS, "unassigned civilian still reserves specific ingredients for CRAFT")
	_check(worker.state == WorkerAI.State.FETCHING_RESOURCE and worker.assigned_marker() == null, "global crafting starts its pickup route without capturing a quarry")
	scene.free()
