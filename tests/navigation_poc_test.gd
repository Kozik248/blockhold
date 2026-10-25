extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Headless checks of topology, local updates and movement interruption.
## Run: --headless --path . --script res://tests/navigation_poc_test.gd

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const VOLUME := Integrity.VOLUME
const MAX_CELL := Integrity.DIMENSIONS - Vector3i.ONE

var _checks := 0
var _failures := 0


func _initialize() -> void:
	# Four times as many real ticks with a matching time scale keeps the motor's
	# simulation delta at 1/60 s while shortening the integration test's wait.
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _run() -> void:
	_test_walkability()
	_test_step_rules()
	_test_local_updates()
	_test_incremental_equivalence()
	await _test_worker()
	await _test_world_collapse()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	if _failures == 0:
		print("PASS: navigation PoC regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: navigation PoC regression suite: %d failed / %d checks." % [_failures, _checks])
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


func _test_walkability() -> void:
	var nav = Pathfinder.new()
	var data := _data_for([
		Vector3i(1, 0, 1), Vector3i(2, 0, 1), Vector3i(2, 1, 1),
		Vector3i(4, 0, 1), Vector3i(4, 2, 1), MAX_CELL])
	nav.rebuild(data)
	_check(nav.is_walkable(Vector3i(1, 0, 1)), "solid support with two air cells is walkable")
	_check(not nav.is_walkable(Vector3i(2, 0, 1)), "occupied first headroom cell blocks walking")
	_check(not nav.is_walkable(Vector3i(4, 0, 1)), "occupied second headroom cell blocks walking")
	_check(not nav.is_walkable(Vector3i(9, 0, 9)), "air cannot support a worker")
	_check(nav.is_walkable(MAX_CELL), "top world boundary has air above it")
	for cell in [Vector3i(-1, 0, 0), Vector3i(Integrity.SIZE_X, 0, 0), Vector3i(0, Integrity.SIZE_Y, 0), Vector3i(0, 0, Integrity.SIZE_Z), Vector3i(0, -1, 0)]:
		_check(not nav.is_walkable(cell), "outside chunk is never a support node: %s" % cell)
	var expected: Array[int] = [Integrity.index_of(Vector3i(1, 0, 1)), Integrity.index_of(Vector3i(2, 1, 1)), Integrity.index_of(Vector3i(4, 2, 1)), VOLUME - 1]
	var actual: Array[int] = []
	for id in nav.astar.get_point_ids():
		actual.append(id)
	actual.sort()
	_check(actual == expected, "graph IDs are stable voxel indices")
	_check(nav.surface_position(Vector3i(3, 4, 5)).is_equal_approx(Vector3(3.5, 5.0, 5.5)), "path positions represent feet at block top centers")
	_check(nav.find_path(Vector3i(9, 0, 9), Vector3i(1, 0, 1)).is_empty(), "path does not snap an invalid start to another component")
	_check(nav.find_path(Vector3i(1, 0, 1), Vector3i(9, 0, 9)).is_empty(), "path does not snap an invalid destination")
	var same: Array[Vector3i] = nav.find_path(Vector3i(1, 0, 1), Vector3i(1, 0, 1))
	_check(same == [Vector3i(1, 0, 1)], "path to current cell contains one point")
	nav.free()


func _test_step_rules() -> void:
	var nav = Pathfinder.new()
	var cells: Array[Vector3i] = [Vector3i(1, 0, 1), Vector3i(2, 0, 1), Vector3i(3, 1, 1), Vector3i(4, 3, 1), Vector3i(5, 0, 2), Vector3i(6, 0, 3), Vector3i(8, 0, 3)]
	nav.rebuild(_data_for(cells))
	_check(nav.can_step(cells[0], cells[1]), "one horizontal step is connected")
	_check(nav.can_step(cells[1], cells[2]), "one block ascent is connected")
	_check(nav.can_step(cells[2], cells[1]), "one block descent is connected")
	_check(not nav.can_step(cells[2], cells[3]), "two block ascent is rejected")
	_check(not nav.can_step(cells[3], cells[2]), "two block descent is rejected")
	_check(not nav.can_step(cells[4], cells[5]), "diagonal contact does not permit movement")
	_check(not nav.can_step(cells[5], cells[6]), "one-cell gap cannot be jumped")
	_check(not nav.can_step(cells[0], cells[0]), "standing still is not a graph edge")
	var path: Array[Vector3i] = nav.find_path(cells[0], cells[2])
	_check(path == [cells[0], cells[1], cells[2]], "AStar follows horizontal then upward step")
	_check(nav.is_path_valid(path), "complete connected path is valid")
	_check(nav.find_path(cells[0], cells[3]).is_empty(), "unreachable endpoint returns no partial route")
	var bad_path: Array[Vector3i] = [cells[0], cells[3]]
	_check(not nav.is_path_valid(bad_path), "valid endpoints alone do not make a valid path")
	# The last x-column and first x-column must not wrap through linear IDs.
	nav.rebuild(_data_for([Vector3i(Integrity.SIZE_X - 1, 0, 0), Vector3i(0, 0, 1)]))
	_check(not nav.can_step(Vector3i(Integrity.SIZE_X - 1, 0, 0), Vector3i(0, 0, 1)), "world edge does not wrap across rows")
	nav.free()


func _test_local_updates() -> void:
	var nav = Pathfinder.new()
	var low := Vector3i(2, 0, 2)
	var high := Vector3i(3, 1, 2)
	var ceiling := Vector3i(2, 3, 2)
	var data := _data_for([low, high, ceiling])
	nav.rebuild(data)
	_check(nav.is_walkable(low) and nav.is_walkable(high), "both step endpoints have standing headroom")
	_check(not nav.can_step(low, high), "ceiling blocks the worker while lifted during a step")
	data[Integrity.index_of(ceiling)] = Catalog.BlockType.AIR
	nav.update_cells(data, [ceiling])
	_check(nav.can_step(low, high) and nav.can_step(high, low), "ceiling-only removal refreshes an existing edge in both directions")
	_check(nav.last_update_cell_count <= 4, "single edit evaluates at most four support candidates")
	_check(nav.astar.has_point(Integrity.index_of(low)) and nav.astar.has_point(Integrity.index_of(high)), "local edge update preserves surviving point IDs")
	data[Integrity.index_of(ceiling)] = Catalog.BlockType.DIRT
	nav.update_cells(data, [ceiling])
	_check(not nav.can_step(low, high), "adding overhead obstruction removes old step edge")
	var bottom := Vector3i(7, 0, 7)
	var top := Vector3i(7, 1, 7)
	data = _data_for([bottom, top])
	nav.rebuild(data)
	data[Integrity.index_of(top)] = Catalog.BlockType.AIR
	_check(nav.is_walkable(top) and not nav.is_walkable(bottom), "uncommitted PackedByteArray edit does not mutate navigation snapshot")
	nav.update_cells(data, [top, top])
	_check(nav.is_walkable(bottom) and not nav.is_walkable(top), "removal exposes and adds a previously buried support node")
	_check(nav.last_update_cell_count <= 4, "duplicate changed cells are coalesced")
	var connected: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(2, 0, 0)]
	data = _data_for(connected)
	nav.rebuild(data)
	var path: Array[Vector3i] = nav.find_path(connected[0], connected[2])
	data[Integrity.index_of(connected[1])] = Catalog.BlockType.AIR
	nav.update_cells(data, [connected[1]])
	_check(not nav.is_path_valid(path), "removing future path support invalidates cached route")
	_check(nav.is_path_valid(path, 2), "already traversed missing cells do not invalidate remaining suffix")
	_check(nav.find_path(connected[0], connected[2]).is_empty(), "removed middle support disconnects route")
	nav.free()


func _graph_matches(a: AStar3D, b: AStar3D) -> bool:
	var ids := a.get_point_ids()
	var other_ids := b.get_point_ids()
	ids.sort()
	other_ids.sort()
	if ids != other_ids:
		return false
	for id in ids:
		if not a.get_point_position(id).is_equal_approx(b.get_point_position(id)):
			return false
		var connections := a.get_point_connections(id)
		var other_connections := b.get_point_connections(id)
		connections.sort()
		other_connections.sort()
		if connections != other_connections:
			return false
	return true


func _path_cost(path: Array[Vector3i]) -> float:
	var cost := 0.0
	for i in range(1, path.size()):
		cost += Vector3(path[i] - path[i - 1]).length()
	return cost


func _cell_for_id(id: int) -> Vector3i:
	return Integrity.cell_of(id)


func _test_incremental_equivalence() -> void:
	var incremental = Pathfinder.new()
	var rebuilt = Pathfinder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23092026
	var data := _empty_data()
	# Varied, fully grounded heightfield makes hundreds of useful local edges.
	for z in range(16):
		for x in range(16):
			var height := rng.randi_range(1, 6)
			for y in range(height):
				data[Integrity.index_of(Vector3i(x, y, z))] = rng.randi_range(1, 3)
	incremental.rebuild(data)
	for batch in range(36):
		var changed: Array[Vector3i] = []
		for edit in range(rng.randi_range(1, 8)):
			var cell := Vector3i(rng.randi_range(0, 15), rng.randi_range(0, 8), rng.randi_range(0, 15))
			var index: int = Integrity.index_of(cell)
			data[index] = Catalog.BlockType.AIR if data[index] > Catalog.BlockType.AIR else Catalog.BlockType.DIRT
			changed.append(cell)
		incremental.update_cells(data, changed)
		rebuilt.rebuild(data)
		_check(_graph_matches(incremental.astar, rebuilt.astar), "random batch %d: local graph equals full rebuild" % batch)
		_check(incremental.last_update_cell_count <= changed.size() * 4, "random batch %d: update scope is bounded by changed cells" % batch)
		var ids: PackedInt64Array = rebuilt.astar.get_point_ids()
		for sample in range(3):
			var start := _cell_for_id(ids[rng.randi_range(0, ids.size() - 1)])
			var finish := _cell_for_id(ids[rng.randi_range(0, ids.size() - 1)])
			var local_path: Array[Vector3i] = incremental.find_path(start, finish)
			var rebuilt_path: Array[Vector3i] = rebuilt.find_path(start, finish)
			_check(local_path.is_empty() == rebuilt_path.is_empty() and is_equal_approx(_path_cost(local_path), _path_cost(rebuilt_path)), "random batch %d route %d: local update preserves reachability and optimal cost" % [batch, sample])
	incremental.free()
	rebuilt.free()


func _test_worker() -> void:
	# The previous bare Node3D + Worker.new() fixture had no capsule, physics
	# colliders or live voxel API. It cannot exercise CharacterBody gravity.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node3D = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.preset = 0
	world.transform = Transform3D(Basis(Vector3.UP, 0.37), Vector3(4.0, 2.0, -3.0))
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
	var stairs: Array[Vector3i] = [Vector3i(2, 0, 4), Vector3i(3, 1, 4), Vector3i(4, 2, 4), Vector3i(5, 3, 4), Vector3i(6, 3, 4)]
	var data := _data_for(stairs)
	world.voxels = data
	world._rebuild_static()
	nav.rebuild(data)
	var worker: WorkerAI = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	_check(worker.reset_to(stairs[0]), "worker can be placed on a walkable support")
	_check(worker.global_position.is_equal_approx(world.to_global(nav.surface_position(stairs[0]))), "worker feet use transformed voxel world coordinates")
	_check(await _await_floor(worker), "authored worker capsule establishes actual Jolt floor contact")
	_check(worker.move_to(stairs[-1]), "worker accepts reachable stair destination")
	var avoids_solids := true
	for frame in range(1000):
		if not worker.is_moving:
			break
		await physics_frame
		var feet: Vector3 = world.to_local(worker.global_position)
		var inside := Vector3i((feet + Vector3.UP * 0.01).floor())
		if Integrity.contains(inside) and data[Integrity.index_of(inside)] > Catalog.BlockType.AIR:
			avoids_solids = false
	_check(not worker.is_moving and worker.current_cell == stairs[-1], "worker reaches top of three one-block stairs")
	_check(avoids_solids, "ascending route lifts feet over each stair face")
	_check(worker.global_position.distance_to(world.to_global(nav.surface_position(stairs[-1]))) <= 0.03,
		"worker arrives at destination top center within motor and floor-contact tolerance")
	_check(worker.is_on_floor() and worker.state != Worker.State.FALLING,
		"ascending route finishes on a real floor rather than hovering at an AStar point")
	_check(worker.move_to(stairs[0]), "worker accepts descending stair route")
	await _advance_worker(worker)
	_check(not worker.is_moving and worker.current_cell == stairs[0], "worker returns down all stairs")
	_check(worker.global_position.distance_to(world.to_global(nav.surface_position(stairs[0]))) <= 0.03,
		"descending route ends at initial feet position within motor and floor-contact tolerance")
	_check(worker.is_on_floor() and worker.state != Worker.State.FALLING,
		"descending route finishes on the actual lower support")

	var line: Array[Vector3i] = []
	for x in range(1, 7):
		line.append(Vector3i(x, 0, 2))
	var unrelated := Vector3i(10, 0, 10)
	data = _data_for(line)
	data[Integrity.index_of(unrelated)] = Catalog.BlockType.DIRT
	world.voxels = data
	world._rebuild_static()
	nav.rebuild(data)
	worker.reset_to(line[0])
	_check(await _await_floor(worker), "redirect fixture establishes its changed physical floor")
	worker.move_to(line[-1])
	await _advance_frames(6)
	var before: Vector3 = worker.global_position
	_check(worker.move_to(line[0]), "worker can redirect toward origin during an active segment")
	_check(worker.global_position.is_equal_approx(before), "new destination never teleports the worker to an anchor")
	await _advance_worker(worker)
	_check(worker.current_cell == line[0] and not worker.is_moving, "redirected route finishes at the new target")

	worker.reset_to(line[0])
	await _await_floor(worker)
	worker.move_to(line[-1])
	await _advance_frames(6)
	before = worker.global_position
	data[Integrity.index_of(unrelated)] = Catalog.BlockType.AIR
	world.voxels = data
	world._rebuild_static()
	nav.update_cells(data, [unrelated])
	_check(worker.is_moving, "unrelated graph edit does not cancel an intact route")
	_check(worker.global_position.is_equal_approx(before), "unrelated update does not move the worker")
	data[Integrity.index_of(line[3])] = Catalog.BlockType.AIR
	world.voxels = data
	world._rebuild_static()
	nav.update_cells(data, [line[3]])
	_check(not worker.is_moving, "future support deletion cancels movement synchronously")
	_check(not worker.last_interrupt_reason.is_empty(), "interruption exposes a reason for task management")
	_check(worker.global_position.is_equal_approx(before), "cancelled worker stays exactly at interruption position")
	await _advance_frames(10)
	_check(Vector2(worker.global_position.x, worker.global_position.z).distance_to(
		Vector2(before.x, before.z)) < 0.001 and absf(worker.global_position.y - before.y) < 0.01,
		"cancelled route cannot continue while real physics keeps the standing worker grounded")

	# Both endpoints still exist when a low ceiling invalidates their edge.
	var low := Vector3i(2, 0, 2)
	var high := Vector3i(3, 1, 2)
	var ceiling := Vector3i(2, 3, 2)
	data = _data_for([low, high])
	world.voxels = data
	world._rebuild_static()
	nav.rebuild(data)
	worker.reset_to(low)
	await _await_floor(worker)
	worker.move_to(high)
	await _advance_frames(6)
	before = worker.global_position
	data[Integrity.index_of(ceiling)] = Catalog.BlockType.DIRT
	world.voxels = data
	world._rebuild_static()
	nav.update_cells(data, [ceiling])
	_check(nav.is_walkable(low) and nav.is_walkable(high), "ceiling interruption retains both support nodes")
	_check(not worker.is_moving and worker.global_position.is_equal_approx(before), "worker also cancels when only a future edge disappears")
	scene.free()
	await process_frame


func _advance_worker(worker: Node) -> void:
	for frame in range(1000):
		if not worker.is_moving:
			return
		await physics_frame


func _advance_frames(count: int) -> void:
	for _frame in range(count):
		await physics_frame


func _await_floor(worker: WorkerAI) -> bool:
	for _frame in range(120):
		await physics_frame
		if worker.is_on_floor() and worker.state != Worker.State.FALLING:
			return true
	return false


func _test_world_collapse() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene: Node = packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 0
	world.enable_controls = false
	world.set_physics_process(false)
	root.add_child(scene)
	var nav: VoxelPathfinder = world.get_node("VoxelPathfinder")
	var worker: Node = world.get_node("WorkerAI")
	worker.set_physics_process(false)
	_check(nav.astar.get_point_count() > 0, "tower top is present in initial navigation graph")
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world._physics_process(0.0)
	_check(nav.astar.get_point_count() == 0, "collapse removes every detached support from navigation in the same transaction")
	_check(world.get_node("Debris").get_child_count() > 0, "navigation removal accompanies actual collapse physics")
	scene.free()

	scene = packed.instantiate()
	world = scene.get_node("VoxelWorldManager")
	world.preset = 2
	world.enable_controls = false
	world.set_physics_process(false)
	root.add_child(scene)
	nav = world.get_node("VoxelPathfinder")
	worker = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	_check(await _await_floor(worker), "world stair demo establishes actual floor contact")
	_check(worker.move_to(Vector3i(12, 4, 8)), "demonstration scene connects spawn to upper platform")
	await _advance_frames(6)
	var before: Vector3 = worker.global_position
	world.request_remove_voxel(Vector3i(7, 3, 8))
	world._physics_process(0.0)
	_check(not worker.is_moving and worker.global_position.is_equal_approx(before), "world removal propagates immediate interruption to its worker")
	_check(nav.is_walkable(Vector3i(7, 2, 8)), "stair removal exposes a lower navigation surface")
	_check(not nav.can_step(Vector3i(7, 2, 8), Vector3i(8, 4, 8)), "new two-block stair gap is impassable")
	var fresh = Pathfinder.new()
	fresh.rebuild(world.voxels)
	_check(_graph_matches(nav.astar, fresh.astar), "world batched removal graph equals full rebuild")
	fresh.free()
	scene.free()
