extends SceneTree
## Rotated stair topology, committed metadata and capsule-safe movement phases.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Pathfinder = preload("res://scripts/world/voxel_pathfinder.gd")
const STAIR := Vector3i(8, 2, 8)
const RADIUS := 0.28
const HEIGHT := 1.7

class TestWorld extends Node:
	var rotations: Dictionary = {}

	func get_block_state(cell: Vector3i) -> Dictionary:
		return {"rotation": rotations.get(cell, 0)}

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_rotated_connections()
	_test_stair_chains()
	_test_metadata_updates()
	_test_standalone_fallback()
	if _failures == 0:
		print("PASS: stair navigation (%d checks)." % _checks)
	else:
		printerr("FAIL: stair navigation: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _data(blocks: Dictionary) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	for cell: Vector3i in blocks:
		data[Integrity.index_of(cell)] = blocks[cell]
	return data


func _test_rotated_connections() -> void:
	for rotation in range(4):
		var world := TestWorld.new()
		var nav := Pathfinder.new()
		world.add_child(nav)
		world.rotations[STAIR] = rotation
		var transform := Catalog.placement_transform(Catalog.BlockType.STAIRS, rotation, STAIR)
		var low := Vector3i(transform.basis * Vector3.BACK)
		var low_cell := STAIR + low + Vector3i.DOWN
		var high_cell := STAIR - low
		var blocks: Dictionary = {STAIR: Catalog.BlockType.STAIRS, low_cell: Catalog.BlockType.STONE, high_cell: Catalog.BlockType.STONE}
		nav.rebuild(_data(blocks))
		_check(nav.find_path(low_cell, high_cell) == [low_cell, STAIR, high_cell],
			"rotation %d climbs from lower floor through oriented stairs" % rotation)
		_check(nav.find_path(high_cell, low_cell) == [high_cell, STAIR, low_cell],
			"rotation %d descends the same staircase" % rotation)
		_check(nav.surface_position(STAIR).is_equal_approx(transform * Pathfinder.STAIR_HIGH_TREAD),
			"stair anchor stands on real high tread after rotation")
		_check(_safe_movement(nav, low_cell, STAIR, blocks, world.rotations),
			"capsule climbs both half-steps without intersecting stair solids")
		_check(_safe_movement(nav, STAIR, low_cell, blocks, world.rotations),
			"capsule descends both half-steps without intersecting stair solids")
		_check(_safe_movement(nav, STAIR, high_cell, blocks, world.rotations)
			and _safe_movement(nav, high_cell, STAIR, blocks, world.rotations),
			"capsule crosses the high tread and upper landing in both directions")
		for direction: Vector3i in Pathfinder.CARDINAL:
			for delta_y in range(-1, 2):
				var neighbor := STAIR + direction + Vector3i.UP * delta_y
				var expected := (direction == low and delta_y == -1) or (direction == -low and delta_y == 0)
				nav.rebuild(_data({STAIR: Catalog.BlockType.STAIRS, neighbor: Catalog.BlockType.STONE}))
				_check(nav.can_step(STAIR, neighbor) == expected and nav.can_step(neighbor, STAIR) == expected,
					"stair only accepts correctly elevated low/high connections, symmetrically")
				_check(nav.can_siege_step(STAIR, neighbor) == expected,
					"siege planner cannot choose an impossible stair-side route")
		world.free()


func _test_stair_chains() -> void:
	for rotation in range(4):
		var world := TestWorld.new()
		var nav := Pathfinder.new()
		world.add_child(nav)
		var transform := Catalog.placement_transform(Catalog.BlockType.STAIRS, rotation, STAIR)
		var low := Vector3i(transform.basis * Vector3.BACK)
		var next_stair := STAIR - low + Vector3i.UP
		var start := STAIR + low + Vector3i.DOWN
		var finish := next_stair - low
		world.rotations = {STAIR: rotation, next_stair: rotation}
		var blocks: Dictionary = {STAIR: Catalog.BlockType.STAIRS, next_stair: Catalog.BlockType.STAIRS, start: Catalog.BlockType.STONE, finish: Catalog.BlockType.STONE}
		nav.rebuild(_data(blocks))
		_check(nav.find_path(start, finish) == [start, STAIR, next_stair, finish],
			"consecutive rotated stairs connect into a two-level staircase")
		_check(nav.can_step(next_stair, STAIR), "stair-to-stair descent is symmetric")
		_check(_safe_movement(nav, STAIR, next_stair, blocks, world.rotations)
			and _safe_movement(nav, next_stair, STAIR, blocks, world.rotations),
			"capsule remains outside geometry on consecutive stairs in both directions")
		world.free()


func _test_metadata_updates() -> void:
	var world := TestWorld.new()
	var nav := Pathfinder.new()
	world.add_child(nav)
	var blocks: Dictionary = {STAIR: Catalog.BlockType.STAIRS}
	for direction: Vector3i in Pathfinder.CARDINAL:
		blocks[STAIR + direction + Vector3i.DOWN] = Catalog.BlockType.STONE
	var data := _data(blocks)
	nav.rebuild(data)
	var old_position := nav.surface_position(STAIR)
	var old_neighbor := STAIR + Vector3i.BACK + Vector3i.DOWN
	var new_neighbor := STAIR + Vector3i.RIGHT + Vector3i.DOWN
	_check(nav.can_step(STAIR, old_neighbor) and not nav.can_step(STAIR, new_neighbor),
		"initial orientation has only its matching low entrance")
	_check(nav.find_siege_path(STAIR, old_neighbor) == [STAIR, old_neighbor],
		"initial siege graph includes the valid stair entrance")
	var previous_siege_rebuilds: int = nav.siege_rebuild_count
	world.rotations[STAIR] = 1
	_check(nav.surface_position(STAIR).is_equal_approx(old_position) and nav.can_step(STAIR, old_neighbor),
		"uncommitted rotation edit does not mutate the graph snapshot")
	nav.update_cells(data, [STAIR])
	_check(not nav.can_step(STAIR, old_neighbor) and nav.can_step(STAIR, new_neighbor),
		"rotation-only commit disconnects old entrance and connects the new entrance")
	_check(nav.find_path(STAIR, old_neighbor).is_empty()
		and nav.find_path(STAIR, new_neighbor) == [STAIR, new_neighbor],
		"rotation-only update changes actual AStar edges, not just validation")
	_check(nav.find_siege_path(STAIR, old_neighbor).is_empty()
		and nav.find_siege_path(STAIR, new_neighbor) == [STAIR, new_neighbor]
		and nav.siege_rebuild_count == previous_siege_rebuilds + 1,
		"rotation invalidates and lazily rebuilds the siege graph once")
	_check(nav.astar.get_point_position(Integrity.index_of(STAIR)).is_equal_approx(nav.surface_position(STAIR))
		and not nav.surface_position(STAIR).is_equal_approx(old_position),
		"rotation refreshes the position of the existing AStar point")
	_check(nav.last_update_cell_count <= 4, "stair update preserves bounded local rebuild")
	data[Integrity.index_of(STAIR)] = Catalog.BlockType.STONE
	nav.update_cells(data, [STAIR])
	_check(nav.surface_position(STAIR).is_equal_approx(Vector3(STAIR) + Vector3(0.5, 1.0, 0.5)),
		"replacing stairs with a cube resets the standing anchor")
	_check(nav.can_step(STAIR, old_neighbor) and nav.can_step(STAIR, new_neighbor),
		"replacing stairs restores ordinary cube step behavior")
	world.free()


func _test_standalone_fallback() -> void:
	var nav := Pathfinder.new()
	var low := STAIR + Vector3i.BACK + Vector3i.DOWN
	nav.rebuild(_data({STAIR: Catalog.BlockType.STAIRS, low: Catalog.BlockType.STONE}))
	_check(nav.can_step(low, STAIR), "standalone pathfinder defaults safely to rotation zero")
	var waypoints: Array[Vector3] = nav.transition_waypoints(low, STAIR)
	var has_lower_tread := false
	for waypoint: Vector3 in waypoints:
		has_lower_tread = has_lower_tread or is_equal_approx(waypoint.y, STAIR.y + 0.5)
	_check(has_lower_tread and waypoints[-1].is_equal_approx(nav.surface_position(STAIR)),
		"stair movement visits the half-height tread and finishes at a real surface")
	_check(nav.transition_waypoints(STAIR, STAIR + Vector3i.RIGHT).is_empty(),
		"invalid edges cannot produce unsafe movement waypoints")
	nav.free()


func _safe_movement(nav: Node, a: Vector3i, b: Vector3i, blocks: Dictionary, rotations: Dictionary) -> bool:
	var points: Array[Vector3] = [nav.surface_position(a)]
	points.append_array(nav.transition_waypoints(a, b))
	if points.size() < 2:
		return false
	for index in range(1, points.size()):
		for sample in range(41):
			var feet := points[index - 1].lerp(points[index], float(sample) / 40.0)
			for cell: Vector3i in blocks:
				var transform := Catalog.placement_transform(blocks[cell], int(rotations.get(cell, 0)), cell)
				for box: AABB in Catalog.geometry_boxes(blocks[cell]):
					if _capsule_intersects(feet, transform * box):
						return false
	return true


func _capsule_intersects(feet: Vector3, box: AABB) -> bool:
	var dx := maxf(maxf(box.position.x - feet.x, feet.x - box.end.x), 0.0)
	var dz := maxf(maxf(box.position.z - feet.z, feet.z - box.end.z), 0.0)
	var low_y := feet.y + RADIUS
	var high_y := feet.y + HEIGHT - RADIUS
	var dy := maxf(maxf(box.position.y - high_y, low_y - box.end.y), 0.0)
	return dx * dx + dy * dy + dz * dz < RADIUS * RADIUS - 0.00001
