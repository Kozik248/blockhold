extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	for kind: TaskMarker3D.TaskType in [TaskMarker3D.TaskType.QUARRY, TaskMarker3D.TaskType.FORESTRY, TaskMarker3D.TaskType.CLEANUP, TaskMarker3D.TaskType.TUNNEL]:
		var scene := Fixture.create(self)
		var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
		var target := Vector3i(8, 1, 8)
		if kind in [TaskMarker3D.TaskType.QUARRY, TaskMarker3D.TaskType.TUNNEL]: Fixture.set_cell(world, target, C.BlockType.STONE)
		elif kind == TaskMarker3D.TaskType.FORESTRY: world.spawn_tree(Vector3i(8, 0, 8))
		else:
			world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
			var body := world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(8.5, 1.4, 8.5))) as DebrisBlock
			body.freeze = true
			body.sleeping = true
		Fixture.sync(world)
		var anchor := target if kind == TaskMarker3D.TaskType.QUARRY else Vector3i(7, 0, 7)
		var size := Vector3i.ONE if kind == TaskMarker3D.TaskType.QUARRY else Vector3i(3, 1, 3)
		if kind == TaskMarker3D.TaskType.TUNNEL:
			anchor = target + Vector3i.UP
			size = Vector3i(1, 2, 1)
		var marker := world._spawn_quarry_marker(anchor, size, false, kind)
		var worker := world.get_workers()[0] as WorkerAI
		var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
		nav._ordinary_pending = true
		_check(worker.command_assign_marker(marker) and worker.assigned_marker() == marker and marker.get_assigned_worker_count() == 1,
			"pending graph accepts and retains assigned crew for kind %d" % kind)
		_check(worker.current_task.is_empty() and worker.state == WorkerAI.State.MARKER_WAITING and marker._claims.is_empty(), "pending graph creates no doomed new subtask")
		_check(Help.worker_reason(worker).contains("Przejścia"), "read-only guidance identifies navigation wait")
		nav._ordinary_pending = false
		worker._claim_marker_work()
		var task_id: int = worker.current_task.get("id", -1)
		_check(task_id > 0 and worker.is_moving, "coherent graph starts same crew without reassignment")
		var position := worker.global_position
		nav._ordinary_pending = true
		worker._on_graph_changed()
		_check(worker.assigned_marker() == marker and worker.current_task.get("id", -1) == task_id
			and world.get_task_manager().owns_task(task_id, worker.get_instance_id()), "mid-route graph transaction preserves exact reserved subtask")
		_check(worker._marker_navigation_waiting and not worker.is_moving and worker.global_position == position, "graph hold stops native motor without teleport")
		nav._ordinary_pending = false
		worker._resume_marker_navigation()
		_check(worker.is_moving and worker.current_task.get("id", -1) == task_id and worker.assigned_marker() == marker, "held route replans same live target after coherent graph")
		nav._ordinary_pending = true
		worker._on_graph_changed()
		worker.command_stop()
		nav._ordinary_pending = false
		worker._on_graph_changed()
		_check(worker.assigned_marker() == null and not worker._marker_navigation_waiting and worker.current_task.is_empty(), "explicit Stop cancels held intent and cannot resurrect assignment")
		scene.free()
	print("%s: marker navigation wait (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
