extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Structural BFS extraction, snapshot isolation and background lifecycle.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Job = preload("res://scripts/world/voxel_integrity_job.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _empty() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	return data


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _check_cells(actual: Array[Vector3i], expected: Array[Vector3i], label: String) -> void:
	var matches := actual.size() == expected.size()
	for cell: Vector3i in expected:
		matches = matches and actual.has(cell)
	_check(matches, label)


func _run() -> void:
	var manager := Integrity.new()
	var data := _empty()
	_check(Integrity.compute_detached(data, [], true).is_empty(), "empty world has no detached blocks")
	# Multi-source floating island anchors connect independent components.
	var left := Vector3i(5, 6, 5)
	var right := Vector3i(20, 6, 20)
	var detached := Vector3i(42, 6, 42)
	for cell in [left, left + Vector3i.UP, right, right + Vector3i.RIGHT, detached]:
		data[Integrity.index_of(cell)] = Catalog.BlockType.STONE
	var supports: Array[Vector3i] = [left, right]
	manager.set_anchors(supports, false)
	var immutable := data.duplicate()
	var pure := Integrity.compute_detached(data, supports, false)
	_check_cells(pure, [detached], "both explicit sources support their components")
	_check(manager.find_detached(data) == pure, "instance method delegates with identical ordered result")
	_check(data == immutable and supports == [left, right], "pure BFS leaves voxel and anchor snapshots untouched")
	data[Integrity.index_of(left)] = Catalog.BlockType.AIR
	_check_cells(Integrity.compute_detached(data, supports, false), [left + Vector3i.UP, detached], "destroyed anchor cannot support its remaining tower")
	# Six directions include horizontal overhangs and downward hooks.
	data = _empty()
	var bridge: Array[Vector3i] = [Vector3i(4, 0, 7), Vector3i(4, 1, 7),
		Vector3i(4, 2, 7), Vector3i(5, 2, 7), Vector3i(6, 2, 7),
		Vector3i(7, 2, 7), Vector3i(7, 1, 7), Vector3i(7, 0, 7)]
	for cell: Vector3i in bridge:
		data[Integrity.index_of(cell)] = Catalog.BlockType.LARGE_BLOCK
	_check(Integrity.compute_detached(data, [], true).is_empty(), "intact bridge spans grounded supports")
	data[Integrity.index_of(bridge[0])] = Catalog.BlockType.AIR
	_check(Integrity.compute_detached(data, [], true).is_empty(), "one remaining bridge support is enough")
	data[Integrity.index_of(bridge.back())] = Catalog.BlockType.AIR
	bridge.pop_back()
	bridge.pop_front()
	_check_cells(Integrity.compute_detached(data, [], true), bridge, "both bridge cuts detach all remaining cells")
	var job := Job.new(data, [], true)
	_check(job.matches_snapshot(data, [], true), "unchanged world matches job snapshot")
	_check(not job.matches_snapshot(data, [], false), "support policy change invalidates job snapshot")
	_check(not job.is_completed() and job.take_result().is_empty(), "new job is incomplete and has no result")
	var task_id := WorkerThreadPool.add_task(job.run, false, "structural bridge test")
	var error := WorkerThreadPool.wait_for_task_completion(task_id)
	_check(error == OK and job.is_completed(), "finished pool task is joined and result published")
	_check(job.elapsed_usec > 0, "job reports computation time")
	var result: Array[Vector3i] = job.take_result()
	_check_cells(result, bridge, "background BFS matches bridge expectation")
	_check(job.take_result().is_empty() and result.size() == bridge.size(), "taking result twice cannot duplicate or clear first result")
	# Snapshot isolation: edits after construction must not affect the task.
	data = _empty()
	data[Integrity.index_of(left)] = Catalog.BlockType.STONE
	data[Integrity.index_of(left + Vector3i.UP)] = Catalog.BlockType.STONE
	data[Integrity.index_of(right)] = Catalog.BlockType.STONE
	supports = [left]
	job = Job.new(data, supports, false)
	data[Integrity.index_of(right)] = Catalog.BlockType.AIR
	supports.clear()
	supports.append(right)
	task_id = WorkerThreadPool.add_task(job.run, false, "structural snapshot test")
	error = WorkerThreadPool.wait_for_task_completion(task_id)
	_check(error == OK, "snapshot task was explicitly joined")
	_check_cells(job.take_result(), [right], "job owns both voxels and original anchor list")
	_check(data[Integrity.index_of(right)] == Catalog.BlockType.AIR and supports == [right], "worker does not undo subsequent main-thread mutations")
	# Opposite edges must not wrap across linear index strides.
	data = _empty()
	data[Integrity.index_of(Vector3i(Integrity.SIZE_X - 1, 0, 0))] = Catalog.BlockType.STONE
	data[Integrity.index_of(Vector3i(0, 1, 1))] = Catalog.BlockType.STONE
	data[Integrity.index_of(Integrity.DIMENSIONS - Vector3i.ONE)] = Catalog.BlockType.STONE
	_check_cells(Integrity.compute_detached(data, [], true),
		[Vector3i(0, 1, 1), Integrity.DIMENSIONS - Vector3i.ONE], "asymmetric bounds never wrap at world edges")
	manager.free()
	if _failures == 0:
		print("PASS: structural integrity background job (%d checks)." % _checks)
	else:
		printerr("FAIL: structural integrity background job (%d/%d failed)." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)
