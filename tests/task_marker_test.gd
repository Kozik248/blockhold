extends SceneTree
## Reservation and marker lifecycle tests; does not pretend claims are mining.

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const TOP := Vector3i(8, 3, 8)
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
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
		printerr("FAIL: task marker suite timed out")
		quit(1)


func _run() -> void:
	_watchdog()
	await _test_layers_and_slots()
	await _test_relocation_resize_delete()
	await _test_overlapping_whole_blocks()
	_test_pooled_resource_receipts()
	await _test_drop_wait_owner_cleanup()
	_test_queued_mine_move_guard()
	await _test_save_restore()
	completed = true
	print("%s: task markers (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _world(scene: Node) -> VoxelWorldManager:
	return scene.get_node("VoxelWorldManager") as VoxelWorldManager


func _make_workers(world: VoxelWorldManager) -> Array[WorkerAI]:
	var first := world.get_node("WorkerAI") as WorkerAI
	first.autonomy_enabled = true
	return [first, Fixture.extra_worker(world, Vector3i(4, 0, 3)),
		Fixture.extra_worker(world, Vector3i(5, 0, 3))]


func _populate(world: VoxelWorldManager, top: Vector3i, size: Vector3i) -> void:
	for x in range(size.x):
		for z in range(size.z):
			for depth in range(size.y):
				Fixture.set_cell(world, top + Vector3i(x, -depth, z), C.BlockType.STONE)


func _erase(world: VoxelWorldManager, cell: Vector3i) -> void:
	Fixture.set_cell(world, cell, C.BlockType.AIR)
	var changed: Array[Vector3i] = [cell]
	world.get_node("TaskManager").invalidate_mine_cells(changed)


func _test_layers_and_slots() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var workers := _make_workers(world)
	_populate(world, TOP, Vector3i(2, 3, 1))
	var marker := Fixture.marker(world, TOP, Vector3i(2, 3, 1))
	_check(marker.task_type == TaskMarker3D.TaskType.QUARRY, "the persistent flag represents a QUARRY order")
	_check(manager.assign_marker(workers[0], marker) and manager.assign_marker(workers[1], marker),
		"two civilians join the explicitly chosen flag")
	_check(manager.claim_marker(workers[2]) == null and marker.assigned_workers.size() == 2,
		"an unassigned civilian does not capture a flag automatically")
	var first := manager.get_marker_task(workers[0])
	var second := manager.get_marker_task(workers[1])
	if _check(not first.is_empty() and not second.is_empty(), "both workers reserve one top-layer subtask"):
		_check(first.target_cell.y == TOP.y and second.target_cell.y == TOP.y
			and first.target_cell != second.target_cell, "reservations share the highest actual layer and never the same block")
		_check(manager.get_next_task(Vector3i.ZERO, workers[2].get_instance_id()).is_empty(),
			"unassigned civilians cannot steal marker-generated MINE tasks from the global queue")
		_check(manager.get_marker_for_task(first) == marker and manager.owns_task(first.id, workers[0].get_instance_id()),
			"the subtask retains its marker and exclusive owner")
		var repeated := manager.get_marker_task(workers[0])
		_check(repeated.get("id", first.id) == first.id and manager.tasks.size() == 2,
			"repeated polling cannot give one owner several simultaneous mining claims")
		manager.release_task(first.id, workers[0].get_instance_id())
		var excluded: Array[Vector3i] = [first.target_cell]
		_check(manager.get_marker_task(workers[0], excluded).is_empty(),
			"an unreachable unclaimed top block prevents descent instead of falsely exhausting the volume")
		_check(not marker.is_queued_for_deletion(), "claims and failed paths cannot complete a quarry")
		first = manager.get_marker_task(workers[0])
		if _check(not first.is_empty(), "released reachable top block can be reserved again"):
			_erase(world, first.target_cell)
			_check(manager.get_marker_task(workers[0]).is_empty(),
				"one physically remaining claimed top block blocks the next lower layer")
			_erase(world, second.target_cell)
			first = manager.get_marker_task(workers[0])
			_check(not first.is_empty() and first.target_cell.y == TOP.y - 1,
				"the second layer opens only after every top-layer solid is gone")
			if not first.is_empty():
				manager.complete_task(first.id, workers[0].get_instance_id())
				_check(not marker.is_queued_for_deletion() and world.get_voxel_material(first.target_cell) == C.BlockType.STONE,
					"complete_task alone cannot claim a solid volume was excavated")
	for x in range(2):
		for y in range(1, 4):
			_erase(world, Vector3i(TOP.x + x, y, TOP.z))
	manager.get_marker_task(workers[0])
	await process_frame
	_check(manager.get_markers().is_empty(), "empty actual volume removes its persistent flag")
	_check(workers[0].assigned_marker() == null and workers[1].assigned_marker() == null,
		"completed flag releases both civilians")
	scene.free()


func _test_relocation_resize_delete() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var workers := _make_workers(world)
	_populate(world, TOP, Vector3i(2, 2, 2))
	var relocated := Vector3i(12, 3, 8)
	_populate(world, relocated, Vector3i(2, 2, 2))
	var marker := Fixture.marker(world, TOP, Vector3i(2, 2, 2))
	manager.assign_marker(workers[0], marker)
	manager.assign_marker(workers[1], marker)
	var original := manager.get_marker_task(workers[0])
	var other := manager.get_marker_task(workers[1])
	var old_bounds: AABB = marker.volume_bounds
	var old_position := marker.global_position
	var old_revision: int = marker.revision
	_check(marker.relocate(relocated), "a valid terrain relocation updates an existing marker")
	_check(marker.anchor == relocated and marker.global_position.is_equal_approx(old_position + Vector3(relocated - TOP)),
		"flag position follows its integer voxel translation")
	_check(marker.volume_bounds.position.is_equal_approx(old_bounds.position + Vector3(relocated - TOP))
		and marker.volume_bounds.size == old_bounds.size, "yellow box translates without resizing")
	_check(marker.revision > old_revision and not manager.owns_task(original.id, workers[0].get_instance_id())
		and not manager.owns_task(other.id, workers[1].get_instance_id()), "relocation invalidates both old reserved mining targets immediately")
	_check(marker.assigned_workers.size() == 2, "relocation retains explicit worker allocation")
	var renewed := manager.get_marker_task(workers[0])
	_check(not renewed.is_empty() and renewed.target_cell.x >= relocated.x,
		"the reset iterator reserves from the new volume rather than the old location")
	_check(marker.set_volume(Vector3i(1, 1, 1)), "changing editable bounds resets the quarry plan")
	_check(marker.volume == Vector3i.ONE and not manager.owns_task(renewed.id, workers[0].get_instance_id()),
		"resize changes bounds and cancels a stale active claim")
	manager.release_marker(workers[0])
	_check(marker.assigned_workers.size() == 1, "explicitly detaching one civilian preserves its teammate")
	manager.release_marker(workers[1])
	_check(marker.assigned_workers.is_empty() and manager.claim_marker(workers[2]) == null,
		"empty allocation waits for an explicit order without erasing the volume")
	manager.assign_marker(workers[2], marker)
	manager.get_marker_task(workers[2])
	marker.remove_marker()
	_check(workers[2].assigned_marker() == null, "explicit deletion releases allocated workers synchronously")
	_check(manager.tasks.is_empty(), "deletion clears outstanding marker subtask reservations")
	await process_frame
	_check(manager.get_markers().is_empty(), "deleted flag leaves the manager registry")
	scene.free()


func _test_overlapping_whole_blocks() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var workers := _make_workers(world)
	world._register_block(TOP, C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE)
	var left := Fixture.marker(world, TOP, Vector3i.ONE)
	var right := Fixture.marker(world, TOP + Vector3i.RIGHT, Vector3i.ONE)
	left.assign_worker(workers[0])
	right.assign_worker(workers[1])
	var first := manager.get_marker_task(workers[0])
	_check(not first.is_empty() and first.target_cell == TOP,
		"the first half of a multipiece brick resolves to its whole-object anchor")
	_check(manager.get_marker_task(workers[1]).is_empty(),
		"an overlapping marker cannot reserve the other half of the same physical block")
	_check(not right.is_queued_for_deletion(), "shared occupied brick cannot falsely exhaust the second flag")
	if not first.is_empty():
		manager.release_task(first.id, workers[0].get_instance_id())
		var retry := manager.get_marker_task(workers[1])
		_check(not retry.is_empty() and retry.target_cell == TOP, "released whole-object work becomes available across overlapping flags")
	scene.free()


func _value_only(value: Variant) -> bool:
	if value is Object:
		return false
	if value is Dictionary:
		for key: Variant in value:
			if not _value_only(key) or not _value_only(value[key]):
				return false
	elif value is Array:
		for entry: Variant in value:
			if not _value_only(entry):
				return false
	return true


func _test_pooled_resource_receipts() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.autonomy_enabled = true
	Fixture.set_cell(world, TOP, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var marker := Fixture.marker(world, TOP, Vector3i.ONE)
	manager.assign_marker(worker, marker)
	var other := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	manager.assign_marker(other, marker)
	var resource := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(5.5, 1.5, 5.5)))
	resource.sleeping = true
	resource.set_physics_process(false)
	var generation: int = resource.pool_generation
	_check(manager.register_marker_drop(worker, marker, resource), "the worker receives a private receipt for its exact pooled mining drop")
	_check(not manager.register_marker_drop(other, marker, resource),
		"a second miner cannot register somebody else's physical drop before it settles")
	_check(manager.get_next_task(worker.current_cell, 999).is_empty(), "unassigned hauling cannot steal a privately claimed quarry drop")
	world.get_debris_pool().release(resource, generation)
	var reused := world.spawn_debris(C.BlockType.SWORD, world.to_global(Vector3(5.5, 1.5, 5.5)))
	reused.sleeping = true
	reused.set_physics_process(false)
	_check(reused == resource and reused.pool_generation != generation, "the test truly reuses the same pool instance for another material")
	_check(manager.register_marker_drop(other, marker, reused), "the recycled body's new lifetime can belong to a different miner")
	_check(not manager.has_marker_resources(worker) and manager.get_marker_haul(worker).is_empty(),
		"an obsolete mining receipt cannot pick up the reincarnated pooled sword")
	manager.release_marker_wait(worker)
	_check(manager._marker_resource_owners.get(reused.get_instance_id(), {}).get("worker_id", -1) == other.get_instance_id()
		and manager.has_marker_resources(other),
		"polling and releasing an obsolete receipt cannot erase the new owner's generation-specific claim")
	var hauling := manager.get_marker_haul(other)
	_check(not hauling.is_empty() and manager.get_resource(hauling) == reused,
		"the second miner alone receives the recycled resource's new HAUL")
	scene.free()


func _test_drop_wait_owner_cleanup() -> void:
	for interruption: String in ["death", "queue_free"]:
		var scene := Fixture.create(self)
		var world := _world(scene)
		var manager := world.get_node("TaskManager") as TaskManager
		var worker := world.get_node("WorkerAI") as WorkerAI
		worker.autonomy_enabled = true
		Fixture.set_cell(world, TOP, C.BlockType.STONE)
		world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
		Fixture.sync(world)
		var marker := Fixture.marker(world, TOP, Vector3i.ONE)
		manager.assign_marker(worker, marker)
		worker._attach_marker(marker)
		var allocation_updates: Array[int] = [0]
		marker.allocation_changed.connect(func(_updated: TaskMarker3D) -> void: allocation_updates[0] += 1)
		var resource := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(5.5, 4.5, 5.5)))
		manager.register_marker_drop(worker, marker, resource)
		worker.state = WorkerAI.State.MARKER_WAITING
		_check(worker.current_task.is_empty() and manager.has_marker_resources(worker),
			"drop-wait cleanup setup has a private airborne resource without a current task")
		if interruption == "death":
			worker.take_damage(1000)
		else:
			worker.queue_free()
			await process_frame
		_check(manager._marker_resource_owners.is_empty() and manager._marker_drops.is_empty(),
			"%s releases private drop receipts even when liveness pruning already removed the worker" % interruption)
		_check(marker.assigned_workers.is_empty() and marker._busy_workers.is_empty(),
			"%s removes both its slot and asynchronous completion hold" % interruption)
		_check(allocation_updates[0] > 0, "%s refreshes allocation observers even when the dead worker was pruned" % interruption)
		scene.free()


func _test_queued_mine_move_guard() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.autonomy_enabled = true
	var old_target := Vector3i(8, 1, 8)
	var new_target := Vector3i(12, 1, 8)
	Fixture.set_cell(world, old_target, C.BlockType.STONE)
	Fixture.set_cell(world, new_target, C.BlockType.STONE)
	Fixture.sync(world)
	worker.reset_to(Vector3i(7, 0, 8))
	var marker := Fixture.marker(world, old_target, Vector3i.ONE)
	manager.assign_marker(worker, marker)
	worker._attach_marker(marker)
	worker.current_task = manager.get_marker_task(worker)
	worker.state = WorkerAI.State.WORKING
	worker._finish_marker_mine()
	_check(worker.state == WorkerAI.State.MARKER_WAITING and world._marker_mine_orders.size() == 1
		and world._marker_mine_orders[0].cell == old_target,
		"completed work creates an owned removal ticket awaiting the next world physics tick")
	marker.relocate(new_target)
	world._physics_process(0.0)
	_check(world.get_voxel_material(old_target) == C.BlockType.STONE
		and world.get_node("Debris").get_child_count() == 0,
		"moving a flag before its queued removal commits prevents mining the old cell or creating phantom loot")
	_check(manager._marker_resource_owners.is_empty() and manager._marker_drops.is_empty(),
		"an invalidated removal ticket leaves no asynchronous private-resource hold")
	scene.free()


func _test_save_restore() -> void:
	var scene := Fixture.create(self)
	var world := _world(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_node("WorkerAI") as WorkerAI
	worker.autonomy_enabled = true
	_populate(world, TOP, Vector3i(2, 3, 1))
	Fixture.sync(world)
	var marker := Fixture.marker(world, TOP, Vector3i(2, 3, 1))
	manager.assign_marker(worker, marker)
	worker.current_task = manager.get_marker_task(worker)
	worker.state = WorkerAI.State.MOVING_TO_TASK
	var snapshot := world.serialize()
	_check(snapshot.get("task_markers", []).size() == 1, "world checkpoint preserves flag definitions")
	_check(_value_only(snapshot), "snapshot stores no marker Nodes, worker references or active task objects")
	_check(Validator.validate(snapshot) == OK, "extended save validator accepts a well-formed marker definition")
	_check(world.deserialize(snapshot) == OK, "world restores its marker checkpoint in the existing Save/Load pipeline")
	worker = world.get_node("WorkerAI") as WorkerAI
	manager = world.get_node("TaskManager") as TaskManager
	_check(manager.get_markers().size() == 1 and manager.tasks.is_empty(),
		"load reconstructs the flag but does not resurrect a reserved mining subtask")
	var restored: TaskMarker3D = manager.get_markers()[0] if not manager.get_markers().is_empty() else null
	if restored != null:
		_check(restored.anchor == TOP and restored.volume == Vector3i(2, 3, 1) and not restored.serialize().has("max_workers"),
			"restored marker retains edited position and volume without a capacity field")
		_check(restored.assigned_workers == [worker] and worker.assigned_marker() == restored
			and worker.current_task.is_empty() and worker.state == WorkerAI.State.IDLE,
			"loaded civilians retain explicit crew intent without resurrecting a mine reservation")
		_check(manager.assign_marker(worker, restored) and not manager.get_marker_task(worker).is_empty(),
			"reconstructed marker immediately provides valid new mining work")
	var legacy := snapshot.duplicate(true)
	legacy.erase("task_markers")
	_check(Validator.validate(legacy) == OK, "older saves without flags remain valid")
	var invalid := snapshot.duplicate(true)
	if not invalid.get("task_markers", []).is_empty():
		invalid.task_markers[0].volume = Vector3i(0, 3, 1)
		_check(Validator.validate(invalid) != OK, "zero-sized malicious marker volume is rejected before world mutation")
	scene.free()
