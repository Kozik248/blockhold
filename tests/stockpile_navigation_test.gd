extends SceneTree
## Empty plates, resource occupancy snapshots and local path graph updates.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const PLATE := Vector3i(5, 1, 5)
const SECOND := Vector3i(5, 1, 4)
const START := Vector3i(3, 0, 5)
const FINISH := Vector3i(7, 0, 5)

var _checks := 0
var _failures := 0
var _signals := 0
var _observed_revision := 0
var _observed_blocked := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_flat_height_and_clearance()
	_test_actual_step_limit()
	_test_occupancy_updates()
	_test_cached_initial_occupancy()
	_test_escape_from_occupied_start()
	_test_siege_cannot_tunnel_under_resources()
	_test_stair_plate_connections()
	if _failures == 0:
		print("PASS: stockpile navigation (%d checks)." % _checks)
	else:
		printerr("FAIL: stockpile navigation: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _empty() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	return data


func _put(data: PackedByteArray, cell: Vector3i, block_id: Catalog.BlockType = Catalog.BlockType.STONE) -> void:
	data[Integrity.index_of(cell)] = block_id


func _floor(with_detour: bool = true) -> PackedByteArray:
	var data := _empty()
	for x in range(3, 8):
		for z in range(4, 7) if with_detour else [5]:
			_put(data, Vector3i(x, 0, z))
	_put(data, PLATE, Catalog.BlockType.STOCKPILE)
	if with_detour:
		_put(data, SECOND, Catalog.BlockType.STOCKPILE)
	return data


func _observe(nav: VoxelPathfinder) -> void:
	_signals += 1
	_observed_revision = nav.occupancy_revision
	_observed_blocked = nav.is_stockpile_blocked(PLATE) and not nav.is_walkable(PLATE) \
		and not nav.astar.has_point(Integrity.index_of(PLATE))


func _test_flat_height_and_clearance() -> void:
	var nav := Pathfinder.new()
	var data := _floor()
	# A ceiling at Y=3 leaves enough room above feet at Y=1.15, but not Y=2.
	var ceiling := PLATE + Vector3i.UP * 2
	_put(data, ceiling)
	nav.rebuild(data)
	_check(is_equal_approx(nav.surface_position(PLATE).y, 1.15),
		"empty stockpile feet use the real 15 cm plate height")
	_check(nav.is_walkable(PLATE) and nav.astar.has_point(Integrity.index_of(PLATE)),
		"a ceiling with sufficient real clearance does not block an empty low plate")
	_check(not nav.is_walkable(PLATE + Vector3i.DOWN),
		"the floor underneath a plate is not a second overlapping navigation surface")
	_check(nav.can_step(Vector3i(4, 0, 5), PLATE),
		"neighboring full floor connects through a 15 cm rise despite support Y changing")
	var waypoints := nav.transition_waypoints(Vector3i(4, 0, 5), PLATE)
	_check(not waypoints.is_empty() and waypoints[-1].is_equal_approx(nav.surface_position(PLATE)),
		"movement ends on the actual plate surface")
	_put(data, PLATE + Vector3i.UP)
	var changed: Array[Vector3i] = [PLATE + Vector3i.UP]
	nav.update_cells(data, changed)
	_check(not nav.is_walkable(PLATE), "a lower ceiling still blocks the actor's head above a plate")
	nav.free()


func _test_actual_step_limit() -> void:
	var nav := Pathfinder.new()
	var data := _empty()
	_put(data, PLATE, Catalog.BlockType.STOCKPILE)
	var cube := PLATE + Vector3i.RIGHT
	var too_high := PLATE + Vector3i.LEFT + Vector3i.UP
	_put(data, cube)
	_put(data, too_high)
	nav.rebuild(data)
	_check(nav.can_step(PLATE, cube) and nav.can_step(cube, PLATE),
		"a .85 m rise from a plate to a same-Y full cube remains valid")
	_check(not nav.can_step(PLATE, too_high) and not nav.can_step(too_high, PLATE),
		"a 1.85 m actual rise is rejected even when voxel supports differ by only one Y")
	_check(not nav.can_siege_step(PLATE, too_high),
		"siege routes cannot exceed the same real one-metre step height")
	var ceiling := PLATE + Vector3i.UP * 2
	_put(data, ceiling)
	var changed: Array[Vector3i] = [ceiling]
	nav.update_cells(data, changed)
	_check(nav.is_walkable(PLATE) and not nav.can_step(PLATE, cube),
		"a plate can have standing clearance while lacking clearance to climb the adjoining cube")
	_check(nav.siege_blockers(PLATE, cube) == [ceiling],
		"siege work identifies only the ceiling needed for the actual rise")
	nav.free()


func _test_occupancy_updates() -> void:
	var nav := Pathfinder.new()
	nav.rebuild(_floor())
	var original := nav.find_path(START, FINISH)
	var points := nav.astar.get_point_count()
	_check(PLATE in original, "shortest path initially crosses the empty plate")
	nav.find_siege_path(START, FINISH)
	var siege_rebuilds := nav.siege_rebuild_count
	_signals = 0
	nav.graph_changed.connect(_observe.bind(nav))
	var revision := nav.graph_revision
	var occupied: Array[Vector3i] = [PLATE]
	nav.set_stockpile_occupancy(occupied)
	_check(nav.occupancy_revision == 1 and nav.graph_revision == revision + 1 and _signals == 1,
		"one changed occupancy snapshot emits exactly one graph transaction")
	_check(_observed_revision == 1 and _observed_blocked,
		"callbacks observe the new occupancy revision and fully updated blocked graph")
	_check(nav.last_update_cell_count == 1 and nav.astar.get_point_count() == points - 1,
		"occupying one plate only updates its point and incident edges")
	_check(not nav.is_path_valid(original), "a route crossing newly stored resources becomes invalid")
	var detour := nav.find_path(START, FINISH)
	_check(not detour.is_empty() and PLATE not in detour,
		"workers find a live alternate path around the resource pile")
	var siege_detour := nav.find_siege_path(START, FINISH)
	_check(not siege_detour.is_empty() and PLATE not in siege_detour \
		and PLATE + Vector3i.DOWN not in siege_detour,
		"enemies also detour instead of planning through or underneath stored resources")
	_check(nav.siege_rebuild_count == siege_rebuilds + 1,
		"siege cache refreshes once on demand for the new occupancy graph version")
	nav.find_siege_path(START, FINISH)
	_check(nav.siege_rebuild_count == siege_rebuilds + 1,
		"unchanged enemy queries reuse the existing siege graph")
	occupied.append(SECOND)
	_check(not nav.is_stockpile_blocked(SECOND), "caller array mutation cannot alter the committed occupancy snapshot")
	nav.set_stockpile_occupancy(occupied)
	_check(nav.is_stockpile_blocked(SECOND) and nav.last_update_cell_count == 1 \
		and nav.astar.get_point_count() == points - 2,
		"adding a second occupied stockpile updates only the changed plate")
	revision = nav.occupancy_revision
	var signal_count := _signals
	occupied.append(PLATE)
	nav.set_stockpile_occupancy(occupied)
	_check(nav.occupancy_revision == revision and _signals == signal_count and nav.last_update_cell_count == 0,
		"duplicates and unchanged snapshots do not rebuild graphs or emit events")
	var second_only: Array[Vector3i] = [SECOND]
	nav.set_stockpile_occupancy(second_only)
	_check(nav.is_walkable(PLATE) and nav.is_stockpile_blocked(SECOND) \
		and nav.find_path(START, FINISH) == original,
		"emptying one stockpile restores its original route while leaving another blocked")
	var empty: Array[Vector3i] = []
	nav.set_stockpile_occupancy(empty)
	_check(nav.astar.get_point_count() == points and nav.is_walkable(SECOND),
		"removing all stored resources restores all original navigation points")
	nav.free()


func _test_cached_initial_occupancy() -> void:
	var nav := Pathfinder.new()
	_signals = 0
	nav.graph_changed.connect(_observe.bind(nav))
	var occupied: Array[Vector3i] = [PLATE, SECOND]
	nav.set_stockpile_occupancy(occupied)
	_check(nav.occupancy_revision == 1 and _signals == 0 and nav.graph_revision == 0,
		"occupancy can be cached before voxel initialization without a partial graph event")
	nav.rebuild(_floor())
	_check(nav.is_stockpile_blocked(PLATE) and nav.is_stockpile_blocked(SECOND) and _signals == 1,
		"first full graph rebuild applies the cached occupancy mask")
	var data := _floor()
	_put(data, PLATE, Catalog.BlockType.AIR)
	var changed: Array[Vector3i] = [PLATE]
	nav.update_cells(data, changed)
	_check(not nav.is_stockpile_blocked(PLATE) and nav.is_walkable(PLATE + Vector3i.DOWN),
		"removing a stockpile restores its ground despite a previous occupancy snapshot")
	_put(data, PLATE, Catalog.BlockType.STOCKPILE)
	nav.update_cells(data, changed)
	_check(nav.is_stockpile_blocked(PLATE) and not nav.is_walkable(PLATE),
		"a cell mutation cannot bypass the authoritative occupancy snapshot")
	nav.free()


func _test_escape_from_occupied_start() -> void:
	var nav := Pathfinder.new()
	nav.rebuild(_floor())
	var occupied: Array[Vector3i] = [PLATE]
	nav.set_stockpile_occupancy(occupied)
	var revision := nav.graph_revision
	var neighbor := Vector3i(6, 0, 5)
	_check(nav.find_path(PLATE, FINISH).is_empty() and not nav.can_step(PLATE, neighbor),
		"normal callers cannot traverse an occupied starting point")
	_check(nav.can_step(PLATE, neighbor, true) and not nav.can_step(neighbor, PLATE, true),
		"explicit escape ignores only starting occupancy, never destination occupancy")
	var route := nav.find_path_from_occupied_start(PLATE, FINISH)
	_check(not route.is_empty() and route[0] == PLATE and route[-1] == FINISH \
		and route.count(PLATE) == 1,
		"an actor caught on a newly occupied plate can leave through an accessible neighbor")
	var waypoints := nav.transition_waypoints(PLATE, neighbor, true)
	_check(not waypoints.is_empty() and waypoints[-1] == nav.surface_position(neighbor),
		"escape waypoints retain the same actual surface geometry")
	_check(nav.graph_revision == revision and not nav.astar.has_point(Integrity.index_of(PLATE)),
		"escape planning never temporarily reconnects the blocked node for other agents")
	_check(nav.find_path_from_occupied_start(START, PLATE).is_empty(),
		"escape helper cannot target someone else's occupied stockpile")
	nav.free()


func _test_siege_cannot_tunnel_under_resources() -> void:
	var nav := Pathfinder.new()
	nav.rebuild(_floor(false))
	_check(not nav.find_path(START, FINISH).is_empty() and not nav.find_siege_path(START, FINISH).is_empty(),
		"empty plate connects a single-lane passage for workers and enemies")
	var occupied: Array[Vector3i] = [PLATE]
	nav.set_stockpile_occupancy(occupied)
	_check(nav.find_path(START, FINISH).is_empty() and nav.find_siege_path(START, FINISH).is_empty(),
		"an occupied single-lane plate blocks both routes, including siege tunneling below it")
	_check(nav.find_siege_path(PLATE, FINISH).is_empty() and nav.find_siege_path(START, PLATE).is_empty(),
		"siege start and destination also reject an occupied plate")
	var empty: Array[Vector3i] = []
	nav.set_stockpile_occupancy(empty)
	_check(not nav.find_path(START, FINISH).is_empty() and not nav.find_siege_path(START, FINISH).is_empty(),
		"emptying the last resource reopens the passage for both navigation graphs")
	nav.free()


func _test_stair_plate_connections() -> void:
	var nav := Pathfinder.new()
	var data := _empty()
	var stair := Vector3i(8, 2, 8)
	var low_plate := stair + Vector3i.BACK
	var high_plate := stair + Vector3i.FORWARD + Vector3i.UP
	var side_plate := stair + Vector3i.RIGHT
	_put(data, stair, Catalog.BlockType.STAIRS)
	_put(data, low_plate, Catalog.BlockType.STOCKPILE)
	_put(data, high_plate, Catalog.BlockType.STOCKPILE)
	_put(data, side_plate, Catalog.BlockType.STOCKPILE)
	nav.rebuild(data)
	_check(nav.can_step(low_plate, stair) and nav.can_step(stair, low_plate),
		"15 cm plate connects safely to the staircase's low entrance")
	_check(nav.can_step(stair, high_plate) and nav.can_step(high_plate, stair),
		"15 cm plate connects to the staircase's high exit")
	_check(not nav.can_step(stair, side_plate),
		"a plate does not create a forbidden side entrance through stair geometry")
	_check(nav.find_path(low_plate, high_plate) == [low_plate, stair, high_plate],
		"plate-to-stair-to-plate path follows the same stair orientation")
	nav.free()

