extends SceneTree
## Asymetryczne indeksy, nawigacja poza dawnym 16³ i lokalny cache oblężenia.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _empty() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	return data


func _put(data: PackedByteArray, cell: Vector3i, block_id: Catalog.BlockType = Catalog.BlockType.STONE) -> void:
	data[Integrity.index_of(cell)] = block_id


func _run() -> void:
	_test_dimensions_and_routes()
	_test_local_siege()
	_test_enemy_fast_path()
	_test_incremental_equivalence()
	_test_occupancy_equivalence()
	if "--benchmark" in OS.get_cmdline_user_args():
		_benchmark()
	if "--world-benchmark" in OS.get_cmdline_user_args():
		_benchmark_world()
	if _failures == 0:
		print("PASS: large navigation (%d checks)." % _checks)
	else:
		printerr("FAIL: large navigation: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _test_dimensions_and_routes() -> void:
	_check(Integrity.DIMENSIONS == Vector3i(128, 64, 128) and Integrity.VOLUME == 1048576,
		"world has independent 128x64x128 dimensions")
	var round_trip := true
	for point_id in range(Integrity.VOLUME):
		var cell := Integrity.cell_of(point_id)
		if not Integrity.contains(cell) or Integrity.index_of(cell) != point_id:
			round_trip = false
			break
	_check(round_trip, "all 1048576 linear IDs map bijectively to asymmetric cells")
	var data := _empty()
	var start := Integrity.DIMENSIONS - Vector3i(4, 2, 6)
	var finish := start + Vector3i(1, 1, 0)
	_put(data, start)
	_put(data, finish)
	var nav := Pathfinder.new()
	nav.rebuild(data)
	_check(nav.find_path(start, finish) == [start, finish], "upper Y border can be reached by one-block ascent")
	_check(nav.find_siege_path(start, finish) == [start, finish], "siege IDs decode correctly at upper Y border")
	_check(nav.find_path(finish, start) == [finish, start], "one-block descent remains bidirectional")
	var outside := [Vector3i(Integrity.SIZE_X, 0, 0), Vector3i(0, Integrity.SIZE_Y, 0),
		Vector3i(0, 0, Integrity.SIZE_Z), Vector3i(-1, 0, 0)]
	for cell in outside:
		_check(not Integrity.contains(cell) and nav.find_path(start, cell).is_empty(),
			"a border coordinate cannot alias another valid row: %s" % cell)
	data = _empty()
	var edge := Vector3i(Integrity.SIZE_X - 1, 22, 49)
	var next_row := Vector3i(0, 22, 50)
	_put(data, edge)
	_put(data, next_row)
	nav.rebuild(data)
	_check(nav.find_path(edge, next_row).is_empty() and nav.find_siege_path(edge, next_row).is_empty(),
		"adjacent linear IDs across X edge never become connected cells")
	nav.free()


func _test_local_siege() -> void:
	var data := _empty()
	var start := Vector3i(12, 25, 51)
	var finish := Vector3i(24, 25, 51)
	for x in range(start.x, finish.x + 1):
		_put(data, Vector3i(x, start.y, start.z))
	var blocker := Vector3i(18, 27, 51)
	_put(data, blocker)
	var nav := Pathfinder.new()
	nav.rebuild(data)
	_check(nav.find_path(start, finish).is_empty(), "head obstruction above old chunk boundary blocks workers")
	var siege := nav.find_siege_path(start, finish)
	_check(not siege.is_empty() and siege.front() == start and siege.back() == finish,
		"enemy can plan breaking obstruction beyond old 16x16x16 boundary")
	_check(nav.siege_full_rebuild_count == 1 and nav.siege_rebuild_count == 1,
		"first siege query creates the full cache exactly once")
	_put(data, blocker, Catalog.BlockType.AIR)
	nav.update_cells(data, [blocker, blocker])
	_check(nav.last_update_cell_count <= 4 and nav.siege_rebuild_count == 1,
		"duplicate removal updates worker graph locally and defers enemy sync")
	_check(not nav.find_path(start, finish).is_empty(), "removing obstruction opens worker route")
	_check(not nav.find_siege_path(start, finish).is_empty() and nav.siege_full_rebuild_count == 1 \
		and nav.siege_rebuild_count == 2 and nav.last_siege_update_cell_count <= 4,
		"enemy cache updates only four support candidates without full island rebuild")
	var bridge := Vector3i(17, 25, 51)
	_put(data, bridge, Catalog.BlockType.AIR)
	nav.update_cells(data, [bridge])
	_check(nav.find_path(start, finish).is_empty() and not nav.is_path_valid(siege),
		"destroying the bridge invalidates the worker route immediately")
	_check(nav.find_siege_path(start, finish).is_empty() and nav.siege_full_rebuild_count == 1,
		"local enemy update cannot create a support over a gap")
	_put(data, bridge)
	nav.update_cells(data, [bridge])
	_check(not nav.find_siege_path(start, finish).is_empty() and nav.last_siege_update_cell_count <= 4,
		"new support reconnects locally after bridge rebuild")
	nav.rebuild(data)
	nav.find_siege_path(start, finish)
	_check(nav.siege_full_rebuild_count == 2, "explicit new-world rebuild discards old lazy siege cache")
	nav.free()


func _graphs_match(a: AStar3D, b: AStar3D) -> bool:
	var a_ids := a.get_point_ids()
	var b_ids := b.get_point_ids()
	a_ids.sort()
	b_ids.sort()
	if a_ids != b_ids:
		return false
	for point_id in a_ids:
		if not a.get_point_position(point_id).is_equal_approx(b.get_point_position(point_id)):
			return false
		var a_neighbors := a.get_point_connections(point_id)
		var b_neighbors := b.get_point_connections(point_id)
		a_neighbors.sort()
		b_neighbors.sort()
		if a_neighbors != b_neighbors:
			return false
	return true


func _costs_match_public_rules(nav: VoxelPathfinder) -> bool:
	var ids := nav.siege_astar.get_point_ids()
	for sample in range(mini(24, ids.size())):
		var from_id := ids[sample * (ids.size() - 1) / maxi(23, 1)]
		var from_cell := Integrity.cell_of(from_id)
		for to_id in nav.siege_astar.get_point_connections(from_id):
			var to_cell := Integrity.cell_of(to_id)
			var expected := nav.surface_position(from_cell).distance_to(nav.surface_position(to_cell)) \
				+ nav.SIEGE_DIG_COST * nav.siege_blockers(from_cell, to_cell).size()
			if not is_equal_approx(nav._siege_edge_cost(from_id, to_id), expected):
				return false
	return true


func _test_enemy_fast_path() -> void:
	var data := _empty()
	for x in range(20, 56):
		_put(data, Vector3i(x, 23, 42))
	var nav := Pathfinder.new()
	nav.rebuild(data)
	var start := Vector3i(20, 23, 42)
	var finish := Vector3i(55, 23, 42)
	_check(nav.find_enemy_path(start, finish) == nav.find_path(start, finish),
		"open straight enemy route uses the proven optimal ordinary path")
	_check(nav.siege_rebuild_count == 0 and nav.siege_full_rebuild_count == 0,
		"open route avoids allocating a full underground siege graph")
	_put(data, Vector3i(35, 24, 42))
	_put(data, Vector3i(35, 25, 42))
	nav.update_cells(data, [Vector3i(35, 24, 42), Vector3i(35, 25, 42)])
	_check(not nav.find_enemy_path(start, finish).is_empty() and nav.siege_full_rebuild_count == 1,
		"blocked ordinary route falls back to weighted siege path")
	nav.free()
	data = _empty()
	for x in range(29, 50):
		for z in range(8, 64):
			_put(data, Vector3i(x, 20, z))
	for z in range(9, 63):
		for y in range(21, 24):
			_put(data, Vector3i(39, y, z))
	# Stopnie po obu stronach pozwalają rozbić jeden blok szczytu, zamiast
	# podwójnie płacić koszt dwóch bloków tunelu na wejściu i wyjściu.
	_put(data, Vector3i(38, 21, 40))
	_put(data, Vector3i(40, 21, 40))
	start = Vector3i(32, 20, 40)
	finish = Vector3i(46, 20, 40)
	nav = Pathfinder.new()
	nav.rebuild(data)
	var ordinary := nav.find_path(start, finish)
	_check(not ordinary.is_empty(), "long wall fixture has a legal but expensive ordinary detour")
	var enemy := nav.find_enemy_path(start, finish)
	_check(not enemy.is_empty() and nav.siege_full_rebuild_count == 1,
		"ordinary route longer than proven cost bound invokes weighted graph")
	var walls := 0
	for index in range(1, enemy.size()):
		walls += nav.siege_blockers(enemy[index - 1], enemy[index]).size()
	_check(walls > 0 and enemy.size() < ordinary.size(),
		"enemy chooses the cheaper thin-wall breach instead of a very long open detour")
	nav.free()


func _test_incremental_equivalence() -> void:
	var data := _empty()
	for x in range(27, 38):
		for y in range(17, 23):
			for z in range(40, 46):
				_put(data, Vector3i(x, y, z))
	var incremental := Pathfinder.new()
	incremental.rebuild(data)
	incremental._ensure_siege_graph()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7745123
	for batch in range(24):
		var changed: Array[Vector3i] = []
		for edit in range(3):
			var cell := Vector3i(rng.randi_range(26, 38), rng.randi_range(15, 25), rng.randi_range(39, 46))
			_put(data, cell, Catalog.BlockType.AIR if data[Integrity.index_of(cell)] > Catalog.BlockType.AIR else Catalog.BlockType.STONE)
			changed.append(cell)
		incremental.update_cells(data, changed)
		incremental._ensure_siege_graph()
		var reference := Pathfinder.new()
		reference.rebuild(data)
		reference._ensure_siege_graph()
		_check(_graphs_match(incremental.astar, reference.astar),
			"batch %d: worker graph equals independent full rebuild" % batch)
		_check(_graphs_match(incremental.siege_astar, reference.siege_astar),
			"batch %d: lazy siege graph equals independent full rebuild" % batch)
		_check(_costs_match_public_rules(incremental),
			"batch %d: optimized edge weights match explicit standing and swept blockers" % batch)
		_check(incremental.siege_full_rebuild_count == 1 and incremental.last_siege_update_cell_count <= 12,
			"batch %d: three edits stay local regardless of million-cell world" % batch)
		reference.free()
	incremental.free()


func _test_occupancy_equivalence() -> void:
	var data := _empty()
	for x in range(41, 47):
		for z in range(39, 45):
			_put(data, Vector3i(x, 20, z))
	var plate := Vector3i(43, 21, 42)
	_put(data, plate, Catalog.BlockType.STOCKPILE)
	var incremental := Pathfinder.new()
	incremental.rebuild(data)
	incremental._ensure_siege_graph()
	var empty: Array[Vector3i] = []
	var occupied: Array[Vector3i] = [plate]
	var trees: Array[Vector3i] = [Vector3i(44, 21, 42), Vector3i(44, 22, 42)]
	for stage in range(4):
		var plate_mask := occupied if stage in [0, 1] else empty
		var tree_mask := trees if stage in [1, 2] else empty
		incremental.set_stockpile_occupancy(plate_mask)
		incremental.set_tree_occupancy(tree_mask)
		incremental._ensure_siege_graph()
		var reference := Pathfinder.new()
		reference.set_stockpile_occupancy(plate_mask)
		reference.set_tree_occupancy(tree_mask)
		reference.rebuild(data)
		reference._ensure_siege_graph()
		_check(_graphs_match(incremental.astar, reference.astar),
			"occupancy stage %d: worker mask equals full rebuild" % stage)
		_check(_graphs_match(incremental.siege_astar, reference.siege_astar),
			"occupancy stage %d: enemy mask updates plate, underlying support and trees" % stage)
		_check(_costs_match_public_rules(incremental),
			"occupancy stage %d: optimized costs preserve plate and tree rules" % stage)
		_check(incremental.siege_full_rebuild_count == 1 and incremental.last_siege_update_cell_count <= 12,
			"occupancy stage %d: masks stay local" % stage)
		reference.free()
	incremental.free()


func _benchmark() -> void:
	# Celowo gęsta skała: nie ograniczamy punktów do samej powierzchni.
	# Wnętrze musi pozostać osiągalne dla istniejącej logiki tunelowania.
	var data := _empty()
	for x in range(8, 56):
		for y in range(12, 36):
			for z in range(8, 56):
				_put(data, Vector3i(x, y, z))
	var nav := Pathfinder.new()
	var started := Time.get_ticks_usec()
	nav.rebuild(data)
	var worker_usec := Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	nav._ensure_siege_graph()
	var full_usec := Time.get_ticks_usec() - started
	var point_count := nav.siege_astar.get_point_count()
	var edit := Vector3i(32, 35, 32)
	_put(data, edit, Catalog.BlockType.AIR)
	started = Time.get_ticks_usec()
	nav.update_cells(data, [edit])
	nav._ensure_siege_graph()
	var local_usec := Time.get_ticks_usec() - started
	_check(point_count == 55296 and nav.siege_full_rebuild_count == 1 \
		and nav.last_siege_update_cell_count <= 4, "dense-island benchmark retains all tunnel support points and local sync")
	print("BENCH: worker %0.2f ms, initial siege %0.2f ms (%d nodes), local edit+siege %0.2f ms (%d candidates)." % [
		worker_usec / 1000.0, full_usec / 1000.0, point_count, local_usec / 1000.0, nav.last_siege_update_cell_count])
	nav.free()


func _benchmark_world() -> void:
	const World = preload("res://scripts/world/voxel_world_manager.gd")
	var world := World.new()
	world.generate_on_ready = false
	world.generate_island(12345)
	var nav := Pathfinder.new()
	var started := Time.get_ticks_usec()
	nav.rebuild(world.voxels)
	var ordinary_usec := Time.get_ticks_usec() - started
	var ids := nav.astar.get_point_ids()
	var start := Integrity.cell_of(ids[0])
	var finish := Integrity.cell_of(ids[-1])
	started = Time.get_ticks_usec()
	nav._ensure_siege_graph()
	var full_usec := Time.get_ticks_usec() - started
	started = Time.get_ticks_usec()
	var siege := nav.find_siege_path(start, finish)
	var search_usec := Time.get_ticks_usec() - started
	var cell := Integrity.cell_of(ids[ids.size() / 2])
	world.voxels[Integrity.index_of(cell)] = Catalog.BlockType.AIR
	started = Time.get_ticks_usec()
	nav.update_cells(world.voxels, [cell])
	nav._ensure_siege_graph()
	var local_usec := Time.get_ticks_usec() - started
	_check(nav.astar.get_point_count() > 1500 and nav.siege_astar.get_point_count() > 25000,
		"actual seed12345 exposes thousands of surface and internal tunnel nodes")
	_check(nav.siege_full_rebuild_count == 1 and nav.last_siege_update_cell_count <= 4,
		"actual terrain removal preserves incremental siege graph")
	print("BENCH WORLD seed12345: worker %0.2f ms (%d nodes), full siege %0.2f ms (%d nodes), query %0.2f ms (%d route cells), local edit+siege %0.2f ms." % [
		ordinary_usec / 1000.0, nav.astar.get_point_count(), full_usec / 1000.0, nav.siege_astar.get_point_count(),
		search_usec / 1000.0, siege.size(), local_usec / 1000.0])
	nav.free()
	world.free()
