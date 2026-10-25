extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const VOLUME := Integrity.VOLUME

var _checks := 0
var _failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _run() -> void:
	_test_gap_jump_topology()
	_test_gap_jump_pathfinding()
	await _test_gap_jump_worker_physics()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	if _failures == 0:
		print("PASS: gap jump physics and navigation suite (%d checks)." % _checks)
	else:
		printerr("FAIL: gap jump physics and navigation suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _empty_data() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(VOLUME)
	data.fill(Catalog.BlockType.AIR)
	return data


func _data_for(cells: Array[Vector3i]) -> PackedByteArray:
	var data := _empty_data()
	for cell in cells:
		data[Integrity.index_of(cell)] = Catalog.BlockType.DIRT
	return data


func _test_gap_jump_topology() -> void:
	var nav := Pathfinder.new()
	var a := Vector3i(4, 5, 5)
	var b := Vector3i(6, 5, 5)
	var gap := Vector3i(5, 5, 5)
	var data := _data_for([a, b])
	nav.rebuild(data)

	# 1. By default on bare Pathfinder, allow_gap_jumps is false.
	_check(not nav.allow_gap_jumps, "bare Pathfinder defaults allow_gap_jumps to false")
	_check(not nav.can_step(a, b), "cannot jump gap when allow_gap_jumps is disabled")

	# 2. Enable allow_gap_jumps and verify step and waypoints.
	nav.allow_gap_jumps = true
	_check(nav.is_gap_jump(a, b), "cardinal distance 2 with flat y is recognized as gap jump")
	_check(nav.can_step(a, b), "can jump 1-block gap when allow_gap_jumps is enabled")

	var waypoints := nav.transition_waypoints(a, b)
	_check(waypoints.size() == 2, "gap jump transition produces 2 waypoints (midpoint arc and target)")
	var expected_mid := (nav.surface_position(a) + nav.surface_position(b)) * 0.5
	expected_mid.y += 0.25
	_check(waypoints[0].is_equal_approx(expected_mid), "gap jump midpoint waypoint is elevated by 0.25m arc")
	_check(waypoints[1].is_equal_approx(nav.surface_position(b)), "gap jump target waypoint matches destination surface")

	# 3. Blocked gap (solid block inside gap).
	var blocked_data := _data_for([a, gap, b])
	nav.rebuild(blocked_data)
	_check(not nav._can_jump_gap_snapshot(a, b), "solid block in gap prevents gap jump")

	# 4. Overhead ceiling obstruction.
	var overhead_obstacle := Vector3i(5, 6, 5)
	var ceiling_data := _data_for([a, b, overhead_obstacle])
	nav.rebuild(ceiling_data)
	_check(not nav._can_jump_gap_snapshot(a, b), "overhead obstruction at gap prevents jump arc")

	# 5. Stepped gap jump (delta y = 1).
	var stepped_b := Vector3i(6, 6, 5)
	var stepped_data := _data_for([a, stepped_b])
	nav.rebuild(stepped_data)
	_check(nav.is_gap_jump(a, stepped_b), "cardinal distance 2 with delta y = 1 is recognized as gap jump")
	_check(nav.can_step(a, stepped_b), "can jump 1-block stepped gap")
	var stepped_waypoints := nav.transition_waypoints(a, stepped_b)
	_check(stepped_waypoints.size() == 2, "stepped gap jump produces 2 waypoints")
	var expected_stepped_mid := (nav.surface_position(a) + nav.surface_position(stepped_b)) * 0.5
	expected_stepped_mid.y = nav.surface_position(stepped_b).y + 0.25
	_check(stepped_waypoints[0].is_equal_approx(expected_stepped_mid), "stepped gap jump arc peaks above higher ledge")

	nav.free()


func _test_gap_jump_pathfinding() -> void:
	var nav := Pathfinder.new()
	nav.allow_gap_jumps = true

	# Ground line from x=2 to x=8 at y=5, with a 1-block dip/hole at x=5 (floor at y=4).
	var cells: Array[Vector3i] = [
		Vector3i(2, 5, 10),
		Vector3i(3, 5, 10),
		Vector3i(4, 5, 10),
		Vector3i(5, 4, 10), # depression of 1 block
		Vector3i(6, 5, 10),
		Vector3i(7, 5, 10),
		Vector3i(8, 5, 10)
	]
	var data := _data_for(cells)
	nav.rebuild(data)

	var start := Vector3i(3, 5, 10)
	var finish := Vector3i(7, 5, 10)
	var path := nav.find_path(start, finish)

	_check(not path.is_empty(), "pathfinder finds path across terrain with 1-block dip")
	# Verify that the path jumps across (4,5,10) -> (6,5,10) rather than descending to (5,4,10)
	_check(not path.has(Vector3i(5, 4, 10)), "path jumps directly across gap instead of descending into 1-block dip")
	var expected_path: Array[Vector3i] = [
		Vector3i(3, 5, 10),
		Vector3i(4, 5, 10),
		Vector3i(6, 5, 10),
		Vector3i(7, 5, 10)
	]
	_check(path == expected_path, "path sequence matches direct gap jump route")

	nav.free()


func _test_gap_jump_worker_physics() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node3D = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.preset = 0
	root.add_child(scene)
	world.set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	var ground: StaticBody3D = scene.get_node("Ground")
	ground.collision_layer = 0
	ground.collision_mask = 0
	ground.get_node("CollisionShape3D").disabled = true

	var nav: VoxelPathfinder = world.get_node("VoxelPathfinder")
	# WorldManager sets allow_gap_jumps = true in _ready().
	_check(nav.allow_gap_jumps, "VoxelWorldManager pathfinder has allow_gap_jumps enabled")

	# Terrain: flat blocks from x=2 to x=8 at y=2, with hole at x=5 (floor at y=1).
	var cells: Array[Vector3i] = [
		Vector3i(2, 2, 4),
		Vector3i(3, 2, 4),
		Vector3i(4, 2, 4),
		Vector3i(5, 1, 4), # 1-block depression
		Vector3i(6, 2, 4),
		Vector3i(7, 2, 4),
		Vector3i(8, 2, 4)
	]
	var data := _data_for(cells)
	world.voxels = data
	world._rebuild_static()
	nav.rebuild(data)

	var worker: WorkerAI = world.get_node("WorkerAI")
	worker.autonomy_enabled = false

	var start_cell := Vector3i(3, 2, 4)
	var target_cell := Vector3i(7, 2, 4)
	_check(worker.reset_to(start_cell), "worker resets onto start cell")
	_check(await _await_floor(worker), "worker establishes initial floor contact")

	_check(worker.move_to(target_cell), "worker accepts path spanning across the 1-block gap")

	var airborne_over_gap := false
	var fell_down := false
	var peak_height := 0.0

	for _frame in range(1000):
		if not worker.is_moving:
			break
		await physics_frame
		var feet := world.to_local(worker.global_position)
		if feet.y > peak_height:
			peak_height = feet.y
		# Check position when traversing over the gap at x in (4.3, 5.7)
		if feet.x >= 4.3 and feet.x <= 5.7:
			if not worker.is_on_floor():
				airborne_over_gap = true
			if feet.y < 2.0:
				fell_down = true
			if worker.state == Worker.State.FALLING:
				_check(false, "worker entered FALLING state during legal gap jump")

	_check(airborne_over_gap, "worker became airborne while hopping across the gap")
	_check(not fell_down, "worker did not fall down into the single-block ditch")
	_check(peak_height >= 2.15, "worker hopped with positive trajectory arc above walking surface")
	_check(not worker.is_moving and worker.current_cell == target_cell, "worker arrived safely at target cell across gap")
	_check(worker.is_on_floor() and worker.state != Worker.State.FALLING, "worker firmly on floor after gap jump")

	scene.free()


func _await_floor(worker: WorkerAI) -> bool:
	for _frame in range(120):
		await physics_frame
		if worker.is_on_floor() and worker.state != Worker.State.FALLING:
			return true
	return false
