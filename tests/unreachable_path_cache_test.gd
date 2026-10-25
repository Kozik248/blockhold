extends SceneTree
const P = preload("res://scripts/world/voxel_pathfinder.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	var data := PackedByteArray()
	data.resize(I.VOLUME)
	for x in range(1,65):
		for z in range(1,49): data[I.index_of(Vector3i(x,3,z))] = C.BlockType.STONE
	for x in range(120,124):
		for z in range(1,5): data[I.index_of(Vector3i(x,3,z))] = C.BlockType.STONE
	var nav := P.new()
	root.add_child(nav)
	nav.set_process(false)
	nav.rebuild(data)
	var source := Vector3i(2,3,2)
	var target := Vector3i(122,3,2)
	_check(nav.is_walkable(source) and nav.is_walkable(target),"both endpoints exist on real disconnected surfaces")
	var started := Time.get_ticks_usec()
	var unchanged := true
	for repeat in range(64): unchanged = unchanged and nav.find_path(source,target).is_empty()
	var repeated_usec := Time.get_ticks_usec()-started
	_check(unchanged,"all repeated unreachable requests preserve the empty-route contract")
	print("BENCH UNREACHABLE: 64 requests over %d supports took %.3f ms." % [nav.astar.get_point_count(),repeated_usec/1000.0])
	var metrics := {"supports":nav.astar.get_point_count(),"repeated_requests":64,"repeated_usec":repeated_usec,
		"actual_astar_searches":nav.get("ordinary_path_search_count"),"negative_hits":nav.get("unreachable_path_hit_count")}
	_check(nav.get("ordinary_path_search_count") == 1 and nav.get("unreachable_path_hit_count") == 63,"stable unreachable requests execute one real search instead of 64")
	var edits: Array[Vector3i] = []
	for x in range(65,120):
		var cell := Vector3i(x,3,2)
		data[I.index_of(cell)] = C.BlockType.STOCKPILE if x == 90 else C.BlockType.STONE
		edits.append(cell)
	nav.synchronous_update_limit = 1
	nav.update_cells(data,edits)
	_check(nav.is_update_pending() and nav.find_path(source,target).is_empty(),"partial graph remains unavailable even with an older cached miss")
	nav.flush_updates()
	var route := nav.find_path(source,target)
	_check(not route.is_empty() and nav.is_path_valid(route),"completed bridge immediately invalidates the old unreachable result")
	var plate := Vector3i(90,3,2)
	nav.set_stockpile_occupancy([plate])
	nav.flush_updates()
	_check(nav.find_path(source,target).is_empty(),"a physical stockpile occupancy change closes the only real route")
	nav.set_stockpile_occupancy([])
	nav.flush_updates()
	_check(not nav.find_path(source,target).is_empty(),"clearing stockpile invalidates its negative result without manual reset")
	var blocked: Array[Vector3i] = [Vector3i(91,3,2)]
	_check(nav.find_path_avoiding_cells(source,target,blocked).is_empty(),"temporary traffic avoidance can independently fail")
	_check(not nav.find_path(source,target).is_empty(),"temporary avoidance never contaminates the ordinary route query")
	data[I.index_of(Vector3i(91,3,2))] = C.BlockType.AIR
	nav.update_cells(data,[Vector3i(91,3,2)])
	nav.flush_updates()
	_check(nav.find_path(source,target).is_empty(),"a later destroyed span gives a new negative result")
	if nav.get("ordinary_path_search_count") != null:
		for x in range(1,33):
			for z in range(1,11): nav.find_path(Vector3i(x,3,z),target)
		_check(nav.get("_unreachable_paths").size() <= 256,"many disconnected actors keep the negative-cache memory bounded")
		var previous: int = nav.get("ordinary_path_search_count")
		nav.find_path(Vector3i(1,3,1),target)
		_check(nav.get("ordinary_path_search_count") == previous+1,"evicted actor result is recomputed correctly")
	data[I.index_of(Vector3i(91,3,2))] = C.BlockType.STONE
	nav.rebuild(data)
	_check(not nav.find_path(source,target).is_empty(),"cold rebuild after load discards all previous misses")
	metrics.checks = checks
	metrics.failures = failures
	var file := FileAccess.open("res://output/unreachable-path-metrics.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics,"\t"))
	file.close()
	nav.free()
	print("%s: unreachable path cache (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)