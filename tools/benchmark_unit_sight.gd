extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Vision = preload("res://scripts/combat/unit_line_of_sight.gd")
const Previous = preload("res://scripts/system/contact_visibility.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	var sight_range := 8.0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--sight-range="): sight_range = argument.trim_prefix("--sight-range=").to_float()
	if sight_range not in [8.0,32.0]:
		printerr("Expected explicit benchmark range 8 or 32")
		quit(1)
		return
	var arena := 16 if sight_range == 8.0 else 64
	var middle := arena/2
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	if arena > 16:
		for z in range(1,arena+1):
			for x in range(1,arena+1): Fixture.set_cell(world,Vector3i(x,0,z),C.BlockType.DIRT)
	for z in range(3,arena-2):
		if z in [middle-1,middle]: continue
		for y in range(1,4): Fixture.set_cell(world,Vector3i(middle,y,z),C.BlockType.STONE)
	world._register_block(Vector3i(middle,1,middle-1),C.BlockType.GATE_OPEN,1,C.BlockType.WOOD_PLANK,[6,6,6])
	Fixture.sync(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 602616
	var rays: Array = []
	var expected: Array[bool] = []
	var bounding_volume := 0
	var metrics := {"cells":0,"anchors":0}
	for index in range(1200):
		var start := Vector3(rng.randf_range(2.1,float(arena)-2.1),rng.randf_range(1.25,3.75),rng.randf_range(2.1,float(arena)-2.1))
		var direction := Vector3(rng.randf_range(-1,1),rng.randf_range(-0.2,0.2),rng.randf_range(-1,1)).normalized()
		var finish := start+direction*rng.randf_range(0.5,sight_range)
		finish = finish.clamp(Vector3(0.1,1.05,0.1),Vector3(float(arena)-0.1,4.95,float(arena)-0.1))
		rays.append([start,finish])
		var answer := Previous.clear_segment(world,start,finish)
		expected.append(answer)
		if Vision.clear_segment(world,start,finish,metrics) != answer: failures += 1
		var low := Vector3i(start.min(finish).floor())
		var high := Vector3i(start.max(finish).floor())
		var size := high-low+Vector3i.ONE
		bounding_volume += size.x*size.y*size.z
	for index in range(50):
		Vision.clear_segment(world,rays[index][0],rays[index][1])
		Previous.clear_segment(world,rays[index][0],rays[index][1])
	var passes: Array = []
	for mode: String in ["bounding_grid","supercover","supercover","bounding_grid"]:
		var begin := Time.get_ticks_usec()
		var visible := 0
		for index in range(rays.size()):
			var answer := Previous.clear_segment(world,rays[index][0],rays[index][1]) if mode == "bounding_grid" else Vision.clear_segment(world,rays[index][0],rays[index][1])
			if answer: visible += 1
			if answer != expected[index]: failures += 1
		passes.append({"mode":mode,"microseconds":Time.get_ticks_usec()-begin,"queries":rays.size(),"visible":visible})
	var fingerprints: Dictionary = {}
	for path: String in ["res://tools/benchmark_unit_sight.gd","res://scripts/combat/unit_line_of_sight.gd","res://scripts/system/contact_visibility.gd","res://scripts/world/voxel_world_manager.gd","res://scripts/economy/block_catalog.gd","res://tests/task_marker_fixture.gd"]: fingerprints[path] = FileAccess.get_sha256(path)
	var report := {"stage":"bounded logical sight query benchmark","renderer":DisplayServer.get_name(),"query_count":rays.size(),"maximum_sampled_range":sight_range,"arena_cells":arena,"seed":602616,"order":"ABBA","passes":passes,"answer_mismatches":failures,"sampled_supercover_cell_visits":metrics.cells,"sampled_supercover_unique_anchor_tests":metrics.anchors,"old_bounding_grid_candidate_volume_upper_bound":bounding_volume,"source_sha256":fingerprints,"notes":["Actual logical world boxes, open gate and terrain wall; no physics mesh raycasts or pathfinding.","The old bounding-grid volume is an upper bound; its early-exit visited-cell count was not instrumented.","Isolated query timings during concurrent CPU/GPU regression; not full-game FPS, AI throughput or a hardware-independent guarantee.","Both algorithms must agree for every sampled finite non-grid-boundary ray; separate oracle tests cover exact grid contacts."]}
	var file := FileAccess.open("res://output/unit-sight-query-metrics%s.json" % ("" if sight_range == 8.0 else "-32"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	scene.free()
	print("%s: unit sight query benchmark (%d rays, %d answer mismatches, %s)."%["PASS" if failures == 0 else "FAIL",rays.size(),failures,passes])
	quit(0 if failures == 0 else 1)
