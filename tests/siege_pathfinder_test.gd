extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Regresje oddzielnego grafu oblężniczego; zwykła nawigacja musi pozostać bez zmian.

const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_thin_wall_and_cache()
	_test_open_detour()
	_test_support_and_clearance()
	if _failures == 0:
		print("PASS: siege pathfinder regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: siege pathfinder: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _empty() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	data.fill(Catalog.BlockType.AIR)
	return data


func _put(data: PackedByteArray, cell: Vector3i, value: Catalog.BlockType = Catalog.BlockType.DIRT) -> void:
	data[Integrity.index_of(cell)] = value


func _test_thin_wall_and_cache() -> void:
	var data := _empty()
	for x in range(1, 10):
		for z in range(1, 8):
			_put(data, Vector3i(x, 0, z))
	for x in range(4, 7):
		for z in range(1, 8):
			if z >= 6 and x != 5:
				continue
			for y in range(1, 4):
				_put(data, Vector3i(x, y, z))
	var nav = Pathfinder.new()
	nav.rebuild(data)
	var start := Vector3i(1, 0, 2)
	var end := Vector3i(9, 0, 2)
	var normal_points: PackedInt64Array = nav.astar.get_point_ids()
	_check(nav.find_path(start, end).is_empty(), "closed three-high wall blocks worker route")
	_check(nav.siege_rebuild_count == 0, "siege graph is not eagerly rebuilt")
	var path: Array[Vector3i] = nav.find_siege_path(start, end)
	_check(not path.is_empty() and path.front() == start and path.back() == end, "siege graph reaches enclosed goal")
	var crossings: Array[Vector3i] = []
	for cell in path:
		if cell.x == 5:
			crossings.append(cell)
	_check(not crossings.is_empty(), "route crosses partition wall")
	for cell in crossings:
		_check(cell.z >= 6, "cost chooses thin wall despite longer walking distance")
	for i in range(1, path.size()):
		_check(nav.can_siege_step(path[i - 1], path[i]), "every siege edge has real support and legal step size")
	_check(nav.astar.get_point_ids() == normal_points, "siege query preserves worker graph points")
	_check(nav.find_path(start, end).is_empty(), "siege query does not make worker tunnel through wall")
	_check(nav.siege_rebuild_count == 1, "first query builds one graph")
	nav.find_siege_path(end, start)
	_check(nav.siege_rebuild_count == 1, "unchanged query reuses siege cache")
	var changed: Array[Vector3i] = [Vector3i(5, 1, 6), Vector3i(5, 2, 6)]
	for cell in changed:
		_put(data, cell, Catalog.BlockType.AIR)
	nav.update_cells(data, changed)
	_check(nav.siege_rebuild_count == 1, "world edit only invalidates siege cache")
	_check(not nav.find_path(start, end).is_empty(), "local worker update opens destroyed wall")
	nav.find_siege_path(start, end)
	_check(nav.siege_rebuild_count == 2, "next query rebuilds cache after edit")
	nav.free()


func _test_open_detour() -> void:
	var data := _empty()
	for x in range(1, 8):
		for z in range(1, 6):
			_put(data, Vector3i(x, 0, z))
	for z in range(2, 5):
		for y in range(1, 4):
			_put(data, Vector3i(4, y, z))
	var nav = Pathfinder.new()
	nav.rebuild(data)
	var path: Array[Vector3i] = nav.find_siege_path(Vector3i(1, 0, 3), Vector3i(7, 0, 3))
	_check(not path.is_empty(), "open detour is found")
	for i in range(1, path.size()):
		_check(nav.siege_blockers(path[i - 1], path[i]).is_empty(), "open detour avoids needless digging")
		_check(nav.can_step(path[i - 1], path[i]), "open siege route can use ordinary movement")
	nav.free()


func _test_support_and_clearance() -> void:
	var data := _empty()
	var low := Vector3i(1, 0, 1)
	var high := Vector3i(2, 1, 1)
	var ceiling := low + Vector3i.UP * 3
	for cell in [low, high, ceiling, Vector3i(3, 3, 1), Vector3i(4, 0, 1)]:
		_put(data, cell)
	var nav = Pathfinder.new()
	nav.rebuild(data)
	_check(not nav.can_step(low, high), "ordinary stair refuses swept head collision")
	_check(nav.can_siege_step(low, high), "siege stair can plan removing swept ceiling")
	_check(nav.siege_blockers(low, high) == [ceiling], "swept stair clearance is explicit blocker")
	_check(nav.siege_blockers(high, low) == [ceiling], "descending stair needs same swept clearance")
	_check(nav.find_siege_path(low, high) == [low, high], "siege planner uses blocked stair")
	_check(not nav.can_siege_step(high, Vector3i(3, 3, 1)), "siege cannot climb two blocks")
	_check(nav.find_siege_path(low, Vector3i(4, 0, 1)).is_empty(), "siege cannot cross unsupported gap")
	_check(nav.find_siege_path(Vector3i(-1, 0, 1), low).is_empty(), "out-of-bounds source is rejected")
	_check(nav.find_siege_path(low, Vector3i(Integrity.SIZE_X, 0, 1)).is_empty(), "out-of-bounds target is rejected")
	_check(nav.find_siege_path(low, Vector3i(0, 0, 0)).is_empty(), "empty target is rejected")
	_check(nav.find_siege_path(low, low) == [low], "same support returns singleton route")
	_put(data, ceiling, Catalog.BlockType.AIR)
	nav.update_cells(data, [ceiling])
	_check(nav.can_step(low, high), "removing swept ceiling opens ordinary movement")
	_check(nav.siege_blockers(low, high).is_empty(), "removed ceiling is absent from blockers")
	# Nawet pełne wnętrze bryły zachowuje podporę; blokady to przestrzeń NAD nią.
	_put(data, high + Vector3i.UP)
	_put(data, high + Vector3i.UP * 2)
	nav.update_cells(data, [high + Vector3i.UP, high + Vector3i.UP * 2])
	var blockers: Array[Vector3i] = nav.siege_blockers(low, high)
	_check(blockers == [high + Vector3i.UP, high + Vector3i.UP * 2], "body and head blockages are ordered bottom first")
	_check(not blockers.has(low) and not blockers.has(high), "blocker list never destroys either step support")
	nav.free()
