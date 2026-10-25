extends RefCounted
## Owns immutable data snapshots and publishes a single result under a mutex.
## WorkerThreadPool bookkeeping/waits belong to the caller, on the main thread.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
var elapsed_usec := 0
var _voxels := PackedByteArray()
var _support_cells: Array[Vector3i] = []
var _ground_support := true
var _required_objects: Array = []
var _result: Array[Vector3i] = []
var _complete := false
var _mutex := Mutex.new()


func _init(voxels: PackedByteArray, support_cells: Array[Vector3i], ground_support: bool, required_objects: Array = []) -> void:
	_voxels = voxels.duplicate()
	_support_cells.assign(support_cells)
	_ground_support = ground_support
	_required_objects = required_objects.duplicate(true)


func run() -> void:
	var started := Time.get_ticks_usec()
	var detached := Integrity.compute_detached(_voxels, _support_cells, _ground_support, _required_objects)
	_mutex.lock()
	_result = detached
	elapsed_usec = Time.get_ticks_usec() - started
	_complete = true
	_mutex.unlock()


func is_completed() -> bool:
	_mutex.lock()
	var completed := _complete
	_mutex.unlock()
	return completed


func matches_snapshot(voxels: PackedByteArray, support_cells: Array[Vector3i],
		ground_support: bool, required_objects: Array = []) -> bool:
	# Inputs never change after construction; no mutex is needed for these
	# reads. The caller joins the completed task before accepting its result.
	return _voxels == voxels and _support_cells == support_cells \
		and _ground_support == ground_support and _required_objects == required_objects


func take_result() -> Array[Vector3i]:
	_mutex.lock()
	var detached := _result
	# Transfer ownership; never clear() the same array received by the caller.
	_result = []
	_mutex.unlock()
	return detached
