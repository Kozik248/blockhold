extends SceneTree
## --headless --path . --script res://tests/line_building_test.gd
## Six-face line topology, footprint spacing and mutation-free chained planning.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Line = preload("res://scripts/system/voxel_build_line.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const ANCHOR := Vector3i(20, 4, 20)
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("FAIL: line building test timed out before completing")
		quit(1)


func _run() -> void:
	_watchdog()
	_check(Catalog.reload_defaults(), "default block definitions load before line planning")
	_test_voxel_lines()
	_test_footprint_spacing()
	_test_chained_bridge()
	_test_invalid_gaps_and_overlap()
	_test_rotated_batches()
	_test_grounded_pruning()
	await _test_autonomous_horizontal_span()
	completed = true
	print("%s: line building (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_voxel_lines() -> void:
	var origin := Vector3i(9, 7, 11)
	for displacement: Vector3i in [Vector3i.ZERO, Vector3i(7, 0, 0), Vector3i(-7, 0, 0),
			Vector3i(0, 5, 0), Vector3i(0, -5, 0), Vector3i(0, 0, 8),
			Vector3i(5, 0, 5), Vector3i(5, 3, 2), Vector3i(-4, 3, -7), Vector3i(1, 1, 1)]:
		var endpoint := origin + displacement
		var cells: Array[Vector3i] = Line.get_voxel_line(origin, endpoint)
		_check(not cells.is_empty() and cells.front() == origin and cells.back() == endpoint,
			"line %s includes its start and end" % displacement)
		_check(cells.size() == absi(displacement.x) + absi(displacement.y) + absi(displacement.z) + 1,
			"line %s is a minimal six-face-connected grid traversal" % displacement)
		var seen: Dictionary = {}
		for index in range(cells.size()):
			var cell := cells[index]
			_check(not seen.has(cell), "line %s does not repeat %s" % [displacement, cell])
			seen[cell] = true
			_check(cell.x >= mini(origin.x, endpoint.x) and cell.x <= maxi(origin.x, endpoint.x)
				and cell.y >= mini(origin.y, endpoint.y) and cell.y <= maxi(origin.y, endpoint.y)
				and cell.z >= mini(origin.z, endpoint.z) and cell.z <= maxi(origin.z, endpoint.z),
				"line %s remains inside its endpoint bounds" % displacement)
			if index > 0:
				var step := cell - cells[index - 1]
				_check(absi(step.x) + absi(step.y) + absi(step.z) == 1,
					"line %s transmits support through a shared face" % displacement)
		var reverse: Array[Vector3i] = Line.get_voxel_line(endpoint, origin)
		reverse.reverse()
		_check(reverse == cells, "line %s is stable when dragged in reverse" % displacement)


func _dimensions(block_type: Catalog.BlockType, rotation: int) -> Vector3i:
	var offsets: Array[Vector3i] = Catalog.footprint(block_type, rotation)
	var smallest := offsets[0]
	var largest := offsets[0]
	for offset: Vector3i in offsets:
		smallest = smallest.min(offset)
		largest = largest.max(offset)
	return largest - smallest + Vector3i.ONE


func _test_footprint_spacing() -> void:
	for rotation in range(4):
		var dimensions := _dimensions(Catalog.BlockType.LARGE_BLOCK, rotation)
		for displacement: Vector3i in [Vector3i(8, 0, 0), Vector3i(-8, 0, 0),
				Vector3i(0, 0, 8), Vector3i(6, 0, 6)]:
			var cells: Array[Vector3i] = Line.get_block_line(ANCHOR, ANCHOR + displacement, dimensions)
			_check(not cells.is_empty() and cells.front() == ANCHOR,
				"rotated brick %d/%s starts at the clicked anchor" % [rotation, displacement])
			var occupied: Dictionary = {}
			for index in range(cells.size()):
				var footprint: Array[Vector3i] = Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation)
				var touches_previous := index == 0
				for offset: Vector3i in footprint:
					var cell := cells[index] + offset
					_check(not occupied.has(cell), "rotated brick %d/%s avoids overlapping footprints" % [rotation, displacement])
					for neighbor: Vector3i in Integrity.NEIGHBORS:
						touches_previous = touches_previous or occupied.has(cell + neighbor)
				_check(touches_previous, "rotated brick %d/%s is face-connected to the preceding line" % [rotation, displacement])
				for offset: Vector3i in footprint:
					occupied[cells[index] + offset] = true
		_check(Line.get_block_line(ANCHOR, ANCHOR, Vector3i(2, 1, 1)) == [ANCHOR],
			"a stationary brick click generates one full block")


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.preset = 3
	world.visual_feedback_enabled = false
	root.add_child(scene)
	world.set_physics_process(false)
	for worker: Node in get_nodes_in_group("voxel_workers"):
		if worker.get("_world") != world:
			continue
		worker.set_physics_process(false)
		worker.autonomy_enabled = false
		worker.hide()
	world.get_enemy_spawner().spawning_enabled = false
	world.get_enemy_spawner().set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	world.get_node("TaskManager").clear_tasks()
	return scene


func _column(world: VoxelWorldManager, cell: Vector3i) -> void:
	for y in range(cell.y + 1):
		world.voxels[Integrity.index_of(Vector3i(cell.x, y, cell.z))] = Catalog.BlockType.STONE


func _build_count(world: VoxelWorldManager) -> int:
	var count := 0
	for task: Dictionary in world.get_node("TaskManager").tasks:
		count += int(task.type == Tasks.TaskType.BUILD)
	return count


func _snapshot(world: VoxelWorldManager) -> Dictionary:
	return {"voxels": world.voxels.duplicate(), "pending": world.pending_voxels.duplicate(),
		"plans": world.blueprints_voxels.duplicate(), "states": world.blueprint_states.duplicate(true),
		"owners": world._blueprint_owners.duplicate(), "tasks": world.get_node("TaskManager").tasks.duplicate(true)}


func _test_chained_bridge() -> void:
	var scene := _fixture()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	_column(world, ANCHOR + Vector3i.DOWN)
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var cells: Array[Vector3i] = Line.get_voxel_line(ANCHOR, ANCHOR + Vector3i.RIGHT * 6)
	var original := _snapshot(world)
	var signals: Array[int] = []
	world.blueprints_changed.connect(func() -> void: signals.append(1))
	var validity: Array[bool] = world.preview_bulk_blueprints(cells, Catalog.BlockType.STONE, 0)
	_check(validity.size() == cells.size() and not validity.has(false), "one real foundation validates the complete horizontal ghost bridge")
	_check(_snapshot(world) == original and signals.is_empty(), "line preview neither mutates voxels, owners, jobs nor emits construction signals")
	_check(world.place_bulk_blueprints(cells, Catalog.BlockType.STONE, 0) == cells.size(), "batch accepts the same seven anchors as its preview")
	_check(signals.size() == 1, "one accepted line emits a single blueprint redraw notification")
	_check(_build_count(world) == cells.size(), "line advertises exactly one BUILD task per accepted block")
	_check(world.is_build_ready(cells[0]) and not world.is_build_ready(cells[1]), "only the grounded first segment is initially buildable")
	for index in range(cells.size()):
		_check(world.is_build_ready(cells[index]), "segment %d becomes ready after the preceding physical block" % index)
		_check(world.commit_build(cells[index], Catalog.BlockType.STONE), "segment %d materializes in physical dependency order" % index)
	_check(world.blueprint_states.is_empty() and _build_count(world) == 0, "completed bridge leaves no ghost or BUILD jobs")
	_check(world.get_node("StructuralIntegrityManager").find_detached(world.voxels).is_empty(), "six-neighbor BFS keeps the completed cantilever connected to ground")
	scene.free()


func _test_invalid_gaps_and_overlap() -> void:
	var scene := _fixture()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	_column(world, ANCHOR + Vector3i.DOWN)
	_column(world, ANCHOR + Vector3i.RIGHT * 4 + Vector3i.DOWN)
	var cells: Array[Vector3i] = [ANCHOR, ANCHOR + Vector3i.RIGHT * 2, ANCHOR + Vector3i.RIGHT * 3, ANCHOR + Vector3i.RIGHT * 4]
	var expected: Array[bool] = [true, false, false, true]
	_check(world.preview_bulk_blueprints(cells, Catalog.BlockType.STONE) == expected,
		"unsupported skipped anchors never support later segments; a later real foundation restarts a valid chain")
	_check(world.place_bulk_blueprints(cells, Catalog.BlockType.STONE) == 2 and _build_count(world) == 2,
		"mixed line places only the two independently valid anchors")
	_check(not world.has_blueprint(cells[1]) and not world.has_blueprint(cells[2]), "invalid gap creates neither partial ghosts nor tasks")
	var duplicates: Array[Vector3i] = [ANCHOR + Vector3i.UP, ANCHOR + Vector3i.UP, ANCHOR + Vector3i.UP + Vector3i.RIGHT]
	_check(world.preview_bulk_blueprints(duplicates, Catalog.BlockType.STONE) == [true, false, true],
		"a duplicate anchor is rejected without breaking the next valid segment")
	_check(world.place_bulk_blueprints(duplicates, Catalog.BlockType.STONE) == 2 and _build_count(world) == 4,
		"duplicate input cannot allocate duplicate BUILD jobs")
	var outside: Array[Vector3i] = [Vector3i(-1, 4, 20), Vector3i(Integrity.SIZE_X, 4, 20), Vector3i(20, Integrity.SIZE_Y, 20)]
	var before := _snapshot(world)
	_check(world.preview_bulk_blueprints(outside, Catalog.BlockType.STONE) == [false, false, false], "bounds are checked independently for every batch anchor")
	_check(world.place_bulk_blueprints(outside, Catalog.BlockType.STONE) == 0 and _snapshot(world) == before,
		"a fully invalid batch is mutation-free")
	# Functional stations still need actual bottom support, never a lateral wall.
	var functional: Array[Vector3i] = [ANCHOR + Vector3i.RIGHT]
	_check(world.preview_bulk_blueprints(functional, Catalog.BlockType.FORGE) == [false],
		"a forge cannot float beside a structural blueprint")
	scene.free()


func _test_rotated_batches() -> void:
	for rotation in range(4):
		var scene := _fixture()
		var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
		_column(world, ANCHOR + Vector3i.DOWN)
		var dimensions := _dimensions(Catalog.BlockType.LARGE_BLOCK, rotation)
		var cells: Array[Vector3i] = Line.get_block_line(ANCHOR, ANCHOR + Vector3i.RIGHT * 8, dimensions)
		var validity: Array[bool] = world.preview_bulk_blueprints(cells, Catalog.BlockType.LARGE_BLOCK, rotation)
		_check(validity.size() == cells.size() and not validity.has(false), "rotated brick line %d chains across the void without overlap" % rotation)
		_check(world.place_bulk_blueprints(cells, Catalog.BlockType.LARGE_BLOCK, rotation) == cells.size(), "rotated brick line %d matches its preview" % rotation)
		_check(_build_count(world) == cells.size() and world.blueprint_states.size() == cells.size(), "rotated brick line %d creates one task per full object" % rotation)
		for anchor: Vector3i in cells:
			var state := world.get_blueprint_state(anchor)
			_check(state.id == Catalog.BlockType.LARGE_BLOCK and state.rotation == rotation, "rotated line keeps authored type and quarter turn")
			for offset: Vector3i in Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation):
				_check(world._blueprint_owners.get(anchor + offset) == anchor, "every rotated footprint cell belongs to its complete blueprint")
		scene.free()


func _test_grounded_pruning() -> void:
	var scene := _fixture()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	_column(world, ANCHOR + Vector3i.DOWN)
	var cells: Array[Vector3i] = Line.get_voxel_line(ANCHOR, ANCHOR + Vector3i.RIGHT * 5)
	_check(world.place_bulk_blueprints(cells, Catalog.BlockType.STONE) == cells.size(), "pruning fixture begins with a grounded connected line")
	var original := world.blueprint_states.duplicate(true)
	var reversed: Dictionary = {}
	var keys: Array = world.blueprint_states.keys()
	keys.reverse()
	for cell: Vector3i in keys:
		reversed[cell] = world.blueprint_states[cell]
	world.blueprint_states = reversed
	world._prune_blueprints()
	_check(world.blueprint_states == original, "grounded line survives pruning regardless of dictionary order")
	world.voxels[Integrity.index_of(ANCHOR + Vector3i.DOWN)] = Catalog.BlockType.AIR
	world._prune_blueprints()
	_check(world.blueprint_states.is_empty() and world._blueprint_owners.is_empty()
		and world.blueprints_voxels.count(Catalog.BlockType.AIR) == Integrity.VOLUME,
		"last foundation loss removes the whole ungrounded lateral chain rather than self-supporting ghosts")
	_check(_build_count(world) == 0, "foundation loss invalidates every dependent BUILD task")
	scene.free()


func _test_autonomous_horizontal_span() -> void:
	var scene := _fixture()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	var worker := world.get_node("WorkerAI") as WorkerAI
	var anchor := Vector3i(8, 1, 8)
	var start := Vector3i(6, 0, 8)
	for x in range(6, 9):
		for z in range(7, 10):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.STONE
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.flush_chunk_updates()
	_check(worker.reset_to(start), "autonomous span: the civilian starts on a safe platform")
	worker.autonomy_enabled = true
	worker.move_speed = 6.0
	var resources: Array[Node3D] = []
	for index in range(4):
		var body := world.spawn_debris(Catalog.BlockType.STONE,
			world.to_global(Vector3(start) + Vector3(0.5, 1.25, 0.5))) as Node3D
		_check(body != null, "autonomous span: one physical stone exists for each planned segment")
		if body != null:
			body.freeze = true
			body.sleeping = true
			body.set_physics_process(false)
			resources.append(body)
	var cells: Array[Vector3i] = Line.get_voxel_line(anchor, anchor + Vector3i.RIGHT * 3)
	_check(world.place_bulk_blueprints(cells, Catalog.BlockType.STONE) == 4,
		"autonomous span: one click-drag can plan four segments above a void")
	for index in range(1, cells.size()):
		_check(not world.is_build_ready(cells[index]), "autonomous span: each unbuilt horizontal successor initially waits for real support")
	var reached_work: Dictionary = {}
	world.set_physics_process(true)
	worker.set_physics_process(true)
	for frame in range(900):
		await physics_frame
		if worker.state == WorkerAI.State.WORKING and worker.current_task.get("type", -1) == Tasks.TaskType.BUILD:
			reached_work[worker.current_task.target_cell] = worker.current_cell
		if world.blueprint_states.is_empty():
			break
	world.set_physics_process(false)
	worker.set_physics_process(false)
	_check(world.blueprint_states.is_empty() and reached_work.size() == 4,
		"autonomous span: the real physics-driven worker fetches and constructs all four successive segments")
	for cell: Vector3i in cells:
		_check(world.get_voxel_material(cell) == Catalog.BlockType.STONE,
			"autonomous span: the complete bridge exists as physical voxels")
		var stand: Vector3i = reached_work.get(cell, Vector3i(-1, -1, -1))
		_check(stand.x >= 0 and stand != cell and absi(stand.x - cell.x) + absi(stand.z - cell.z) == 1,
			"autonomous span: work occurs from an adjacent safe surface instead of inside the future block")
	_check(worker.carried_material == Catalog.BlockType.AIR and _build_count(world) == 0,
		"autonomous span: final completion clears cargo and build reservations")
	_check(world.get_node("Debris").get_child_count() == 0,
		"autonomous span: construction consumes exactly its four physical stones")
	_check(world.get_node("StructuralIntegrityManager").find_detached(world.voxels).is_empty(),
		"autonomous span: the completed bridge remains grounded through its lateral connections")
	scene.free()
