extends SceneTree
## Multi-cell bridges: planning, bottom-up work, atomic invalidation and six-face BFS.
## --headless --path . --script res://tests/overhang_building_test.gd

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const ANCHOR := Vector3i(8, 2, 8)
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	_test_either_end_and_rotations()
	_test_bottom_up_ghost_support()
	_test_grouped_support_loss()
	_test_every_cell_is_still_checked()
	_test_work_access_avoids_own_footprint()
	_test_six_neighbor_integrity()
	await _test_autonomous_far_half_build()
	print("%s: overhang building (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.preset = 3
	world.visual_feedback_enabled = false
	root.add_child(scene)
	world.set_physics_process(false)
	var worker: Node = world.get_node("WorkerAI")
	worker.set_physics_process(false)
	worker.autonomy_enabled = false
	worker.hide()
	world.get_enemy_spawner().spawning_enabled = false
	world.get_enemy_spawner().set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	return scene


func _sync(world: Node) -> void:
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


func _column(world: Node, cell: Vector3i) -> void:
	for y in range(cell.y + 1):
		world.voxels[Integrity.index_of(Vector3i(cell.x, y, cell.z))] = Catalog.BlockType.STONE


func _build_count(world: Node) -> int:
	var count := 0
	for task: Dictionary in world.get_node("TaskManager").tasks:
		count += int(task.type == Tasks.TaskType.BUILD)
	return count


func _test_either_end_and_rotations() -> void:
	for rotation in range(4):
		var offsets: Array[Vector3i] = Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation)
		for supported_end in range(offsets.size()):
			var scene := _fixture()
			var world: Node = scene.get_node("VoxelWorldManager")
			var supported := ANCHOR + offsets[supported_end]
			_column(world, supported + Vector3i.DOWN)
			_sync(world)
			var label := "rotation %d, end %d" % [rotation, supported_end]
			_check(world.can_place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK, rotation), label + ": one supported half validates preview")
			_check(world.place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK, rotation), label + ": overhang places one complete ghost")
			_check(world.is_build_ready(ANCHOR), label + ": unsupported other half does not block physical completion")
			_check(world.get_blueprint_support_cells(ANCHOR) == [supported], label + ": work support resolves the exact real half")
			_check(_build_count(world) == 1, label + ": two-cell ghost advertises exactly one BUILD")
			_check(world.commit_build(ANCHOR, Catalog.BlockType.STONE), label + ": correct payment commits both halves atomically")
			for offset: Vector3i in offsets:
				var occupied := ANCHOR + offset
				_check(world.get_voxel_material(occupied) == Catalog.BlockType.LARGE_BLOCK and world.get_block_state(occupied).anchor == ANCHOR,
					label + ": every half retains one common structural owner")
				var covered := false
				for box: AABB in world.get_cell_collision_boxes(occupied):
					covered = covered or box.has_point(Vector3(occupied) + Vector3.ONE * 0.5)
				_check(covered, label + ": the floating half has real full-height collision")
			_check(world.get_node("StructuralIntegrityManager").find_detached(world.voxels).is_empty(),
				label + ": six-neighbor BFS transmits support sideways across the bridge")
			world.request_remove_voxel(supported + Vector3i.DOWN)
			world._physics_process(0.0)
			_check(world.get_voxel_material(ANCHOR) == Catalog.BlockType.AIR and world.get_voxel_material(ANCHOR + offsets[1 - supported_end]) == Catalog.BlockType.AIR
				and world.block_states.is_empty(), label + ": losing the sole real support detaches the entire built object")
			scene.free()


func _test_bottom_up_ghost_support() -> void:
	for rotation in range(4):
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var offsets: Array[Vector3i] = Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation)
		var far := ANCHOR + offsets[0]
		if far == ANCHOR:
			far = ANCHOR + offsets[1]
		var foundation := far + Vector3i.DOWN
		_column(world, foundation + Vector3i.DOWN)
		_sync(world)
		_check(world.place_blueprint(foundation, Catalog.BlockType.STONE), "bottom-up: a real lower column supports its next ghost")
		_check(world.place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK, rotation), "bottom-up: one lower ghost permits a whole rotated overhang plan")
		_check(world.get_blueprint_support_cells(ANCHOR).is_empty() and world.get_blueprint_support_cells(ANCHOR, true) == [far],
			"bottom-up: ghost support is accepted only by the explicit planning mode")
		_check(not world.is_build_ready(ANCHOR) and not world.commit_build(ANCHOR, Catalog.BlockType.STONE),
			"bottom-up: builder cannot materialize the bridge before its ghost foundation")
		_check(world.commit_build(foundation, Catalog.BlockType.STONE) and world.is_build_ready(ANCHOR),
			"bottom-up: completion of the far foundation unlocks the bridge")
		_check(world.commit_build(ANCHOR, Catalog.BlockType.STONE), "bottom-up: bridge commits once a single actual foundation exists")
		scene.free()


func _test_grouped_support_loss() -> void:
	for rotation in range(4):
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var offsets: Array[Vector3i] = Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation)
		var first := ANCHOR + offsets[0]
		var last := ANCHOR + offsets[1]
		_column(world, first + Vector3i.DOWN)
		_column(world, last + Vector3i.DOWN)
		_sync(world)
		_check(world.place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK, rotation), "support loss: bridge begins with two independent supports")
		_check(world.place_blueprint(first + Vector3i.UP) and world.place_blueprint(first + Vector3i.UP * 2),
			"support loss: upper chain can stand on either occupied bridge half")
		var resource: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(4.5, 1.25, 4.5)))
		resource.freeze = true
		resource.sleeping = true
		resource.set_physics_process(false)
		var claimed: Dictionary = world.get_node("TaskManager").get_next_task(ANCHOR, 1000)
		var task_id: int = claimed.get("id", -1)
		_check(claimed.get("target_cell", Vector3i(-1, -1, -1)) == ANCHOR
			and world.get_node("TaskManager").owns_task(task_id, 1000), "support loss: a worker can reserve this whole bridge and one real resource")
		world.request_remove_voxel(first + Vector3i.DOWN)
		world._physics_process(0.0)
		_check(world.has_blueprint(first) and world.has_blueprint(last) and world.has_blueprint(first + Vector3i.UP * 2)
			and _build_count(world) == 3, "support loss: removing one of two foundations keeps both bridge halves, upper chain and jobs")
		_check(world.get_blueprint_support_cells(ANCHOR) == [last] and world.is_build_ready(ANCHOR),
			"support loss: remaining far support is enough for completion")
		_check(world.get_node("TaskManager").owns_task(task_id, 1000), "support loss: a surviving bridge retains its task reservation")
		# Reverse dictionary order to ensure pruning is not insertion-order dependent.
		var reversed: Dictionary = {}
		var keys: Array = world.blueprint_states.keys()
		keys.reverse()
		for cell: Vector3i in keys:
			reversed[cell] = world.blueprint_states[cell]
		world.blueprint_states = reversed
		world.request_remove_voxel(last + Vector3i.DOWN)
		world._physics_process(0.0)
		_check(world.blueprint_states.is_empty() and world.blueprints_voxels.count(Catalog.BlockType.AIR) == Integrity.VOLUME,
			"support loss: last foundation invalidates every half and the entire upper dependency chain")
		_check(_build_count(world) == 0, "support loss: invalid ghosts leave no pending or reserved BUILD jobs")
		_check(not world.get_node("TaskManager").owns_task(task_id, 1000) and resource.is_available(),
			"support loss: final invalidation releases unpicked physical material instead of consuming it")
		scene.free()


func _test_every_cell_is_still_checked() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_column(world, ANCHOR + Vector3i.DOWN)
	_check(not world.can_place_blueprint(ANCHOR + Vector3i.UP, Catalog.BlockType.LARGE_BLOCK), "pure air rejects a two-cell blueprint")
	world.voxels[Integrity.index_of(ANCHOR + Vector3i.LEFT)] = Catalog.BlockType.STONE
	_check(not world.can_place_blueprint(ANCHOR + Vector3i.UP, Catalog.BlockType.LARGE_BLOCK), "horizontal attachment alone cannot replace bottom-up foundation")
	var far := ANCHOR + Vector3i.RIGHT
	world.voxels[Integrity.index_of(far)] = Catalog.BlockType.STONE
	_check(not world.can_place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK), "solid occupancy of the floating half still rejects the whole object")
	world.voxels[Integrity.index_of(far)] = Catalog.BlockType.AIR
	world.pending_voxels[Integrity.index_of(far)] = Catalog.BlockType.STONE
	_check(not world.can_place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK), "pending collapse occupancy of the floating half still rejects the whole object")
	world.pending_voxels[Integrity.index_of(far)] = Catalog.BlockType.AIR
	_column(world, far + Vector3i.DOWN)
	_check(world.place_blueprint(far), "fixture places a supported one-cell ghost in the intended floating half")
	_check(not world.can_place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK), "ghost occupancy of a secondary half still rejects the whole object")
	world._erase_blueprint(far)
	world.get_node("TaskManager").clear_tasks()
	var boundary := Vector3i(Integrity.SIZE_X - 1, 2, 8)
	_column(world, boundary + Vector3i.DOWN)
	_check(not world.can_place_blueprint(boundary, Catalog.BlockType.LARGE_BLOCK), "ANY support never bypasses every-cell world bounds")
	_check(world.can_place_blueprint(ANCHOR, Catalog.BlockType.STONE), "single-cell real support remains valid")
	_check(not world.can_place_blueprint(ANCHOR + Vector3i.UP, Catalog.BlockType.STONE), "single-cell floating ghost remains invalid")
	_check(world.can_place_blueprint(Vector3i(3, 0, 3), Catalog.BlockType.LARGE_BLOCK), "legacy flat ground counts as a bottom foundation")
	world.preset = 7
	_check(not world.can_place_blueprint(Vector3i(3, 0, 3), Catalog.BlockType.LARGE_BLOCK), "island mode still forbids construction on imaginary y=0 ground")
	# Make the actor overlap only the secondary half without hiding its mesh.
	var worker: Node = world.get_node("WorkerAI")
	worker.global_position = world.to_global(Vector3(far) + Vector3(0.5, 0.01, 0.5))
	worker.show()
	_check(not world.can_place_blueprint(ANCHOR, Catalog.BlockType.LARGE_BLOCK), "living capsule in the floating half prevents blueprint placement")
	scene.free()


func _test_work_access_avoids_own_footprint() -> void:
	for rotation in range(4):
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var worker: Node = world.get_node("WorkerAI")
		var anchor := Vector3i(8, 1, 8)
		var far := anchor
		for offset: Vector3i in Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation):
			if offset != Vector3i.ZERO:
				far = anchor + offset
		var direction := far - anchor
		var stand := far + direction + Vector3i.DOWN
		for floor_cell: Vector3i in [anchor + Vector3i.DOWN, far + Vector3i.DOWN, stand]:
			world.voxels[Integrity.index_of(floor_cell)] = Catalog.BlockType.STONE
		_sync(world)
		_check(world.place_blueprint(anchor, Catalog.BlockType.LARGE_BLOCK, rotation), "work access: full-support fixture accepts a two-cell project")
		var task := {"type": Tasks.TaskType.BUILD, "target_cell": anchor}
		_check(not worker._in_reach(task, anchor + Vector3i.DOWN) and not worker._in_reach(task, far + Vector3i.DOWN),
			"work access: neither half allows a builder to stand beneath its own future solid block")
		_check(worker._find_approach(task, anchor + Vector3i.DOWN) == stand,
			"work access: route selects a neighboring safe tile instead of a self-intersecting commit location")
		scene.free()


func _test_six_neighbor_integrity() -> void:
	var manager := Integrity.new()
	var voxels := PackedByteArray()
	voxels.resize(Integrity.VOLUME)
	for y in range(3):
		voxels[Integrity.index_of(Vector3i(8, y, 8))] = Catalog.BlockType.STONE
	for x in range(8, 15):
		voxels[Integrity.index_of(Vector3i(x, 3, 8))] = Catalog.BlockType.LARGE_BLOCK
	_check(manager.find_detached(voxels).is_empty(), "BFS: a seven-cell balcony remains attached through horizontal face neighbors")
	voxels[Integrity.index_of(Vector3i(8, 2, 8))] = Catalog.BlockType.AIR
	var detached: Array[Vector3i] = manager.find_detached(voxels)
	_check(detached.size() == 7 and detached.has(Vector3i(8, 3, 8)) and detached.has(Vector3i(14, 3, 8)),
		"BFS: cutting the last foundation detaches all seven connected balcony voxels")
	manager.free()


func _test_autonomous_far_half_build() -> void:
	for rotation in range(4):
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var worker: Node = world.get_node("WorkerAI")
		var anchor := Vector3i(8, 1, 8)
		var offsets: Array[Vector3i] = Catalog.footprint(Catalog.BlockType.LARGE_BLOCK, rotation)
		var far := anchor + offsets[0]
		if far == anchor:
			far = anchor + offsets[1]
		var direction := far - anchor
		var stand := far + direction + Vector3i.DOWN
		var start := stand + direction
		for floor_cell: Vector3i in [far + Vector3i.DOWN, stand, start]:
			world.voxels[Integrity.index_of(floor_cell)] = Catalog.BlockType.STONE
		_sync(world)
		_check(worker.reset_to(start), "worker %d: safe fixture starts on isolated far-side platform" % rotation)
		worker.autonomy_enabled = true
		worker.move_speed = 6.0
		var resource: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(start) + Vector3(0.5, 1.25, 0.5)))
		resource.freeze = true
		resource.sleeping = true
		resource.set_physics_process(false)
		_check(world.place_blueprint(anchor, Catalog.BlockType.LARGE_BLOCK, rotation), "worker %d: unsupported anchor and supported far half validate" % rotation)
		await physics_frame
		await physics_frame
		var reached_work := false
		var work_cell := Vector3i(-1, -1, -1)
		for frame in range(420):
			world._physics_process(DT)
			worker._physics_process(DT)
			if worker.state == Worker.State.WORKING:
				reached_work = true
				work_cell = worker.current_cell
			if not world.has_blueprint(anchor):
				break
		_check(reached_work and work_cell == stand, "worker %d: autonomous builder chooses adjacent access to supported far half" % rotation)
		_check(absi(stand.x - anchor.x) + absi(stand.z - anchor.z) == 2,
			"worker %d: the legal work stand is beyond old anchor-only reach" % rotation)
		_check(world.get_voxel_material(anchor) == Catalog.BlockType.LARGE_BLOCK and world.get_voxel_material(far) == Catalog.BlockType.LARGE_BLOCK
			and not world.has_blueprint(anchor), "worker %d: one-second physical work commits the complete overhang" % rotation)
		_check(worker.carried_material == Catalog.BlockType.AIR and world.get_node("Debris").get_children().filter(
			func(body: Node) -> bool: return not body.is_queued_for_deletion() and not body.picked_up).is_empty(),
			"worker %d: finished bridge consumes exactly one stone without duplication" % rotation)
		scene.free()
