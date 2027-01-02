extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable) -> bool:
	var last_tick := Engine.get_physics_frames() + 15 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _run() -> void:
	for rotation in range(4):
		var scene := Fixture.create(self, true)
		var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
		var first := Vector3i(8,1,8)
		var low := Vector3i(C.placement_transform(C.BlockType.STAIRS, rotation, first).basis * Vector3.BACK)
		for step in range(3):
			var anchor := first - low * step + Vector3i.UP * step
			for y in range(1, anchor.y): world._register_block(Vector3i(anchor.x,y,anchor.z), C.BlockType.STONE,0,C.BlockType.STONE)
			world._register_block(anchor,C.BlockType.STAIRS,rotation,C.BlockType.WOOD_PLANK)
		var goal := first - low * 3 + Vector3i.UP * 2
		for y in range(1,4): world._register_block(Vector3i(goal.x,y,goal.z),C.BlockType.STONE,0,C.BlockType.STONE)
		var start := first + low * 3 + Vector3i.DOWN
		world._register_block(start - low + Vector3i.UP,C.BlockType.GATE_OPEN,rotation,C.BlockType.WOOD_PLANK,[6,6,6])
		Fixture.sync(world)
		var worker := world.get_workers()[0] as WorkerAI
		worker.reset_to(start)
		_check(worker.command_direct_move(goal), "rotation %d accepts actual gate and three-stair route" % rotation)
		var climbed := await _until(func(): return worker.current_cell == goal and not worker.is_moving)
		_check(climbed and worker.is_on_floor(), "rotation %d capsule physically climbs all three stairs" % rotation)
		if not climbed: print("STUCK rotation=",rotation," pos=",world.to_local(worker.global_position)," cell=",worker.current_cell," to=",worker._segment_to," waypoints=",worker._waypoints," index=",worker._waypoint_index)
		_check(worker.command_direct_move(start) and await _until(func(): return worker.current_cell == start and not worker.is_moving), "rotation %d capsule descends through gate to original floor" % rotation)
		_check(worker.is_alive() and worker.health == 100, "stair travel retains living worker")
		var changed: Array[Vector3i] = []
		var salvage: Array[Dictionary] = []
		for y in range(1,4): world._remove_block(Vector3i(goal.x,y,goal.z),changed,salvage)
		Fixture.sync(world)
		var top := first - low * 2 + Vector3i.UP * 2
		_check(worker.command_direct_move(top) and await _until(func(): return worker.current_cell == top and not worker.is_moving), "rotation %d finishes on last stair before landing is constructed" % rotation)
		_check(worker.command_direct_move(start) and await _until(func(): return worker.current_cell == start and not worker.is_moving), "rotation %d returns from unfinished stair access" % rotation)
		scene.free()
	print("%s: stair chain native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
