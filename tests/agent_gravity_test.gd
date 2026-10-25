extends SceneTree
## Real Jolt integration. No direct _physics_process calls or synthetic floor
## contacts: the capsule must be moved by CharacterBody3D.move_and_slide().
## --headless --path . --script res://tests/agent_gravity_test.gd

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Enemy = preload("res://scripts/ai/enemy_ai.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const PILLAR := Vector3i(5, 6, 5)
const BASE := Vector3i(5, 1, 5)
const LANDING := Vector3i(5, 0, 5)
const MINE := Vector3i(7, 1, 5)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	# 4 / 240 is still a normal 1/60-second simulation step.
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _run() -> void:
	await _test_worker_collapse_and_recovery()
	await _test_enemy_collapse_and_recovery()
	await _test_stairs()
	await _test_authored_stair_walks()
	await _test_authored_lower_surfaces()
	await _test_async_chunk_collapse()
	await _test_worker_void_and_population()
	await _test_enemy_void()
	await _test_falling_round_trip()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	print("%s: agent gravity Jolt suite (%d checks, %d failures)." % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)
	return ok


func _until(predicate: Callable, label: String, frames := 600) -> bool:
	for _frame in range(frames):
		await physics_frame
		if predicate.call():
			return true
	printerr("TIMEOUT: " + label)
	return false


func _frames(count: int) -> void:
	for _frame in range(count):
		await physics_frame


func _disable_ground(scene: Node) -> void:
	# The historical demo's infinite floor deliberately must not catch a void
	# fall. These tests model the floating island using actual voxel colliders.
	var ground: StaticBody3D = scene.get_node("Ground")
	ground.collision_layer = 0
	ground.collision_mask = 0
	ground.get_node("CollisionShape3D").disabled = true


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.preset = 0
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.threaded_chunk_updates = false
	_disable_ground(scene)
	root.add_child(scene)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	world.get_enemy_spawner().spawning_enabled = false
	# Dirt drops no ore/stone, so a single dropped cargo stays countable.
	for z in range(3, 13):
		for x in range(3, 13):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.DIRT
	for y in range(1, PILLAR.y + 1):
		world.voxels[Integrity.index_of(Vector3i(PILLAR.x, y, PILLAR.z))] = Catalog.BlockType.DIRT
	world.voxels[Integrity.index_of(MINE)] = Catalog.BlockType.DIRT
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var crystal: Node = world.get_home_crystal()
	crystal.cell = Vector3i(10, 0, 10)
	crystal.configure(world)
	crystal.reset_crystal(true)
	crystal.set_physics_process(false)
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	_check(worker.reset_to(PILLAR), "fixture initializes a civilian on the actual high pillar")
	return scene


func _debris_count(world: Node, material: Catalog.BlockType) -> int:
	var count := 0
	for body: Node in world.get_node("Debris").get_children():
		if not body.picked_up and body.material_id == material:
			count += 1
	return count


func _test_worker_collapse_and_recovery() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	if not _check(await _until(func(): return worker.is_on_floor(), "worker floor contact"),
		"idle capsule establishes a real Jolt floor contact"):
		scene.free()
		return
	var stable: Vector3 = worker.global_position
	await _frames(20)
	_check(worker.global_position.distance_to(stable) < 0.03,
		"gravity does not sink a stationary capsule into its support")
	var task_id: int = manager.add_mine_task(MINE)
	worker.current_task = manager.get_next_task(PILLAR, worker.get_instance_id())
	_check(worker.current_task.get("id", -1) == task_id and manager.owns_task(task_id, worker.get_instance_id()),
		"test begins with a genuine exclusive global task reservation")
	worker.state = Worker.State.WORKING
	worker.carried_material = Catalog.BlockType.WOOD_LOG
	worker._show_carried_resource()
	var fall_origin: Vector3 = worker.global_position
	world.request_remove_voxel(BASE)
	if not _check(await _until(func(): return worker.state == Worker.State.FALLING,
		"worker falling after BFS collapse"), "BFS removal of the pillar puts a working civilian into FALLING"):
		scene.free()
		return
	_check(world.get_voxel_material(PILLAR) == Catalog.BlockType.AIR, "BFS actually removes the unsupported upper pillar")
	_check(worker.current_task.is_empty() and not manager.owns_task(task_id, worker.get_instance_id()),
		"falling immediately releases the work task reservation")
	_check(worker.carried_material == Catalog.BlockType.AIR and not worker._carry_visual.visible,
		"falling immediately detaches the carried material and hides its visual")
	_check(not worker.is_moving and absf(worker.velocity.x) + absf(worker.velocity.z) < 0.001,
		"FALLING blocks all voluntary horizontal movement")
	_check(await _until(func(): return _debris_count(world, Catalog.BlockType.WOOD_LOG) == 1,
		"cargo returned to Jolt", 30), "exactly one physical log is returned to the debris pool")
	var fallen: Node
	for body: Node in world.get_node("Debris").get_children():
		if body.material_id == Catalog.BlockType.WOOD_LOG:
			fallen = body
	_check(fallen != null and not fallen.freeze and not fallen.stored,
		"dropped cargo has active rigid-body physics")
	await _frames(12)
	_check(worker.global_position.y < fall_origin.y - 0.05 and worker.velocity.y < 0.0,
		"standard project gravity causes a measurable downward fall")
	_check(Vector2(worker.global_position.x, worker.global_position.z).distance_to(
		Vector2(fall_origin.x, fall_origin.z)) < 0.025, "unsupported capsule falls vertically")
	if _check(await _until(func(): return worker.is_on_floor() and worker.state != Worker.State.FALLING,
		"worker lower landing"), "real lower voxel floor ends the free fall"):
		_check(worker.current_cell == LANDING, "landing updates support coordinates from the new physical position")
		_check(worker.state == Worker.State.IDLE and not worker.is_moving, "civilian landing resumes IDLE")
		_check(absf(world.to_local(worker.global_position).y - 1.0) < 0.06,
			"feet rest at the lower block top rather than the stale AStar height")
		world._clear_debris()
		manager._prune_stale_tasks()
		worker.autonomy_enabled = true
		worker._poll_time = 0.0
		if _check(await _until(func(): return worker.current_task.get("id", -1) == task_id,
			"autonomous worker task after landing", 180), "civilian autonomously takes work from its recovered lower cell"):
			_check(worker.state != Worker.State.FALLING, "new work cannot leave the civilian stuck in FALLING")
	scene.free()
	await process_frame


func _spawn_enemy(world: Node, start: Vector3i) -> Node:
	var spawner: Node = world.get_enemy_spawner()
	spawner.spawn_cell = start
	var enemy: Node = spawner.spawn_enemy()
	_check(enemy != null, "fixture spawns a fully configured enemy")
	return enemy


func _test_enemy_collapse_and_recovery() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_node("WorkerAI").hide()
	var enemy := _spawn_enemy(world, PILLAR)
	if enemy == null:
		scene.free()
		return
	_check(await _until(func(): return enemy.is_on_floor(), "enemy pillar contact"),
		"enemy establishes a real physics floor contact")
	var origin: Vector3 = enemy.global_position
	world.request_remove_voxel(BASE)
	if _check(await _until(func(): return enemy.state == Enemy.State.FALLING,
		"enemy falling after BFS"), "enemy enters FALLING when its pillar collapses"):
		_check(not enemy.is_moving and absf(enemy.velocity.x) + absf(enemy.velocity.z) < 0.001,
			"enemy suspends siege movement while falling")
		await _frames(10)
		_check(enemy.global_position.y < origin.y - 0.04,
			"enemy also falls through actual physics rather than hovering")
		if _check(await _until(func(): return enemy.is_on_floor() and enemy.state != Enemy.State.FALLING,
			"enemy lower landing"), "enemy lands on a lower floor"):
			_check(enemy.current_cell == LANDING, "enemy recovers the lower support cell")
			_check(enemy.state == Enemy.State.MOVING_TO_CRYSTAL,
				"enemy returns to siege planning after landing")
			_check(await _until(func(): return enemy.is_moving, "enemy replanning after landing", 180),
				"enemy autonomously resumes movement from the new floor")
	scene.free()
	await process_frame


func _test_stairs() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 2
	world.enable_controls = false
	world.visual_feedback_enabled = false
	root.add_child(scene)
	_disable_ground(scene)
	scene.get_node("PlayerController").set_physics_process(false)
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = false
	worker.move_speed = 4.0
	_check(await _until(func(): return worker.is_on_floor(), "stair start floor contact"),
		"stair fixture obtains real floor contact")
	_check(worker.move_to(Vector3i(12, 4, 8)), "AStar accepts four consecutive one-block ascents")
	var bad_state := [false]
	var observer := func():
		if worker.state == Worker.State.FALLING:
			bad_state[0] = true
		return not worker.is_moving
	_check(await _until(observer, "physics stair ascent", 1200)
		and worker.current_cell == Vector3i(12, 4, 8), "physics locomotion reaches the top of block stairs")
	if worker.current_cell != Vector3i(12, 4, 8):
		printerr("ASCENT: pos=", world.to_local(worker.global_position), " cell=", worker.current_cell,
			" state=", worker.state, " velocity=", worker.velocity, " points=", worker._waypoints,
			" index=", worker._waypoint_index, " floor=", worker.is_on_floor())
	_check(not bad_state[0], "legal one-block ascents do not cause false FALLING interrupts")
	_check(absf(world.to_local(worker.global_position).y - 5.0) < 0.08,
		"ascent feet end at the actual upper surface")
	_check(worker.move_to(Vector3i(2, 0, 8)), "AStar accepts the reverse stair descent")
	bad_state[0] = false
	_check(await _until(observer, "physics stair descent", 1200)
		and worker.current_cell == Vector3i(2, 0, 8), "physics locomotion reaches the bottom of block stairs")
	if worker.current_cell != Vector3i(2, 0, 8):
		printerr("DESCENT: pos=", world.to_local(worker.global_position), " cell=", worker.current_cell,
			" state=", worker.state, " velocity=", worker.velocity, " points=", worker._waypoints,
			" index=", worker._waypoint_index, " floor=", worker.is_on_floor())
	_check(not bad_state[0], "legal one-block descents preserve the current route")
	_check(absf(world.to_local(worker.global_position).y - 1.0) < 0.08,
		"descent leaves feet on the true lower surface")
	scene.free()
	await process_frame


func _test_worker_void_and_population() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var crystal: Node = world.get_home_crystal()
	await _until(func(): return worker.is_on_floor(), "void worker starting contact")
	var deaths := [0]
	worker.died.connect(func(): deaths[0] += 1)
	crystal.emergency_seconds = 0.5
	crystal.set_physics_process(true)
	world.request_remove_voxel(BASE)
	world.request_remove_voxel(LANDING)
	_check(await _until(func(): return not worker.is_alive(), "worker Kill-Z", 900),
		"civilian falling through the island dies below Kill-Z")
	_check(worker.global_position.y < -30.0 and worker.health == 0 and not worker.visible,
		"Kill-Z routes through worker death and removes the visual")
	_check(deaths[0] == 1, "Kill-Z emits the worker death signal exactly once")
	_check(crystal.civilian_count() == 0, "dead civilian immediately leaves the live population")
	_check(await _until(func(): return crystal.civilian_count() == 1, "emergency worker rescue", 180),
		"existing crystal anti-softlock timer summons a replacement after void death")
	_check(world.get_workers().size() == 1 and world.get_workers()[0] != worker,
		"the replacement is one new configured living civilian")
	await _frames(30)
	_check(deaths[0] == 1 and crystal.civilian_count() == 1,
		"dead placeholder neither dies twice nor repeats emergency summons")
	scene.free()
	await process_frame


func _test_authored_stair_walks() -> void:
	# Both stair treads and their collision shapes come from stairs.tscn.
	# Test every quarter-turn, with a rising pair and opposing low-to-low pair.
	for rotation in range(4):
		for valley: bool in [false, true]:
			var scene := _fixture()
			var world: Node = scene.get_node("VoxelWorldManager")
			var worker: Node = world.get_node("WorkerAI")
			var nav: Node = world.get_node("VoxelPathfinder")
			worker.move_speed = 4.0
			for y in range(1, PILLAR.y + 1):
				world.voxels[Integrity.index_of(Vector3i(PILLAR.x, y, PILLAR.z))] = Catalog.BlockType.AIR
			world.voxels[Integrity.index_of(MINE)] = Catalog.BlockType.AIR
			var first := Vector3i(7, 1, 7)
			var transform: Transform3D = Catalog.placement_transform(Catalog.BlockType.STAIRS, rotation, first)
			var low_direction := Vector3i(transform.basis * Vector3.BACK)
			var second := first + low_direction if valley else first - low_direction + Vector3i.UP
			var second_rotation := (rotation + 2) % 4 if valley else rotation
			if not valley:
				world.voxels[Integrity.index_of(second + Vector3i.DOWN)] = Catalog.BlockType.DIRT
			world._register_block(first, Catalog.BlockType.STAIRS, rotation, Catalog.BlockType.WOOD_PLANK)
			world._register_block(second, Catalog.BlockType.STAIRS, second_rotation, Catalog.BlockType.WOOD_PLANK)
			world._rebuild_static()
			nav.rebuild(world.voxels)
			_check(nav.can_step(first, second) and nav.can_step(second, first),
				"authored stair %d %s pair connects in both directions" % [rotation, "valley" if valley else "rising"])
			var points: Array[Vector3] = nav.transition_waypoints(first, second)
			if valley:
				var minimum := INF
				for point in points:
					minimum = minf(minimum, point.y)
				_check(minimum < minf(nav.surface_position(first).y, nav.surface_position(second).y) - 0.4,
					"opposing low-to-low waypoints descend below both endpoint anchor heights")
			_check(worker.reset_to(first), "worker spawns on the high tread of the authored stair")
			await _until(func(): return worker.is_on_floor(), "authored stair contact")
			for destination: Vector3i in [second, first]:
				_check(worker.move_to(destination), "worker accepts a route over rotated authored stair geometry")
				var false_fall := [false]
				var observer := func():
					if worker.state == Worker.State.FALLING:
						false_fall[0] = true
					return not worker.is_moving
				var completed := await _until(observer, "rotated authored stair walking", 480)
				_check(completed and worker.current_cell == destination,
					"rotated authored stair route finishes at the requested support")
				_check(not false_fall[0], "half-height treads and low valley do not falsely interrupt the route")
				_check(worker.global_position.distance_to(world.to_global(nav.surface_position(destination))) < 0.07,
					"Jolt feet finish on the authored high tread")
				if not completed or worker.current_cell != destination:
					printerr("AUTHORED STAIR: rotation=", rotation, " valley=", valley, " cell=", worker.current_cell,
						" destination=", destination, " position=", world.to_local(worker.global_position),
						" floor=", worker.is_on_floor(), " state=", worker.state, " waypoints=", worker._waypoints,
						" waypoint_index=", worker._waypoint_index)
			# Enemy AI must follow the same physical treads via its own siege
			# state machine, not merely via the shared motor's worker caller.
			var crystal: Node = world.get_home_crystal()
			crystal.cell = second
			crystal.configure(world)
			var enemy := _spawn_enemy(world, first)
			if enemy != null:
				enemy.move_speed = 4.0
				var enemy_false_fall := [false]
				var enemy_observer := func():
					if enemy.state == Enemy.State.FALLING:
						enemy_false_fall[0] = true
					return enemy.current_cell == second and enemy._at_anchor and not enemy.is_moving
				var enemy_completed := await _until(enemy_observer, "enemy rotated authored stairs", 480)
				_check(enemy_completed, "enemy siege AI traverses the rotated physical stair pair")
				_check(not enemy_false_fall[0], "enemy keeps its siege route through half-treads and opposing valleys")
				_check(enemy.global_position.distance_to(world.to_global(nav.surface_position(second))) < 0.07,
					"enemy feet arrive on the target stair's actual high tread")
				if not enemy_completed:
					printerr("ENEMY AUTHORED STAIR: rotation=", rotation, " valley=", valley,
						" cell=", enemy.current_cell, " position=", world.to_local(enemy.global_position),
						" state=", enemy.state, " waypoints=", enemy._waypoints, " index=", enemy._waypoint_index)
			scene.free()
			await process_frame


func _test_async_chunk_collapse() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var nav: Node = world.get_node("VoxelPathfinder")
	world.preset = 7
	world.threaded_chunk_updates = true
	world.max_chunk_jobs = 1
	world._rebuild_static() # Initial-load barrier creates actual chunk RIDs.
	_check(world._render_chunks.has(Vector3i.ZERO), "async fixture uses a server-owned chunk collider")
	_check(await _until(func(): return worker.is_on_floor(), "async worker initial contact"),
		"worker establishes contact with the chunk RID collider")
	var enemy := _spawn_enemy(world, PILLAR)
	if enemy == null:
		scene.free()
		return
	await _until(func(): return enemy.is_on_floor(), "async enemy initial contact")
	worker.carried_material = Catalog.BlockType.WOOD_PLANK
	worker._show_carried_resource()
	var origin: Vector3 = worker.global_position
	var held := [false]
	# Hold only the upload/polling stage after the real background BFS commits.
	# Physics continues against the OLD collider for several deliberate ticks.
	# This models a slow mesh job without modifying engine or production code.
	nav.graph_changed.connect(func():
		if not held[0] and world.get_voxel_material(PILLAR) == Catalog.BlockType.AIR:
			held[0] = true
			world.set_process(false))
	world.request_remove_voxel(BASE)
	if not _check(await _until(func(): return held[0], "async BFS commit", 300),
		"background BFS commits unsupported voxels before delayed collision upload"):
		scene.free()
		return
	var upload_count: int = world.collision_upload_count
	var stale_shape: RID = world._render_chunks[Vector3i.ZERO].shape_rid
	await _frames(8)
	_check(world.is_chunk_update_pending(false) and world._render_chunks[Vector3i.ZERO].shape_rid == stale_shape
		and world.collision_upload_count == upload_count,
		"old physical chunk shape really remains active while uploads are delayed")
	_check(worker.is_on_floor() and absf(worker.global_position.y - origin.y) < 0.04,
		"stale collider still produces a real floor contact at the old height")
	_check(worker.state == Worker.State.FALLING and enemy.state == Enemy.State.FALLING,
		"live voxel support loss keeps both agents FALLING despite stale floor contacts")
	_check(worker.carried_material == Catalog.BlockType.AIR and _debris_count(world, Catalog.BlockType.WOOD_PLANK) == 1,
		"worker drops cargo before the delayed collision rebuild completes")
	_check(not worker.is_moving and not enemy.is_moving,
		"stale colliders cannot restart tasks or siege movement in mid-fall")
	world.set_process(true)
	_check(await _until(func(): return world.collision_upload_count > upload_count,
		"async fresh collision upload", 300), "resuming uploads installs the new server shape")
	_check(await _until(func(): return worker.global_position.y < origin.y - 0.2 \
		and enemy.global_position.y < origin.y - 0.2, "async physical fall", 180),
		"both agents physically descend once the obsolete support collider is replaced")
	_check(await _until(func(): return worker.is_on_floor() and worker.state != Worker.State.FALLING \
		and enemy.is_on_floor() and enemy.state != Enemy.State.FALLING, "async lower landing", 300),
		"asynchronous destruction still lets both agents recover on the real lower floor")
	_check(worker.current_cell == LANDING and enemy.current_cell == LANDING,
		"async recovery uses the new lower support rather than the removed upper cell")
	scene.free()
	await process_frame


func _test_authored_lower_surfaces() -> void:
	for block_id: Catalog.BlockType in [Catalog.BlockType.STOCKPILE, Catalog.BlockType.STAIRS]:
		var scene := _fixture()
		var world: Node = scene.get_node("VoxelWorldManager")
		var worker: Node = world.get_node("WorkerAI")
		world._register_block(LANDING, block_id, 0, Catalog.BlockType.WOOD_PLANK)
		if block_id == Catalog.BlockType.STAIRS:
			# The low tread is half a cell deep. Leave the capsule's small
			# overhang beyond the voxel in air, not in the neighboring high floor.
			world.voxels[Integrity.index_of(LANDING + Vector3i.BACK)] = Catalog.BlockType.AIR
			worker.global_position = world.to_global(Vector3(5.5, 7.0, 5.82))
		world._rebuild_static()
		world.get_node("VoxelPathfinder").rebuild(world.voxels)
		_check(await _until(func(): return worker.is_on_floor(), "authored surface starting contact"),
			"capsule starts above an authored lower surface")
		world.request_remove_voxel(BASE)
		_check(await _until(func(): return worker.state == Worker.State.FALLING,
			"authored surface fall"), "removing pillar initiates fall above authored geometry")
		if _check(await _until(func(): return worker.is_on_floor() and worker.state != Worker.State.FALLING,
			"authored surface recovery"), "capsule lands and recovers on a non-cubic block top"):
			var expected_height := Catalog.STOCKPILE_HEIGHT if block_id == Catalog.BlockType.STOCKPILE else 0.5
			_check(worker.current_cell == LANDING, "non-integer surface height still resolves to its correct support voxel")
			_check(absf(world.to_local(worker.global_position).y - expected_height) < 0.06,
				"physical landing height matches the authored stockpile/stair collider")
		scene.free()
		await process_frame


func _test_enemy_void() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_node("WorkerAI").hide()
	var enemy := _spawn_enemy(world, PILLAR)
	if enemy == null:
		scene.free()
		return
	await _until(func(): return enemy.is_on_floor(), "void enemy starting contact")
	var handle: WeakRef = weakref(enemy)
	var deaths := [0]
	enemy.died.connect(func(): deaths[0] += 1)
	world.request_remove_voxel(BASE)
	world.request_remove_voxel(LANDING)
	_check(await _until(func(): return handle.get_ref() == null or not handle.get_ref().is_alive(),
		"enemy Kill-Z", 900), "enemy dies when falling below Kill-Z")
	await _frames(5)
	_check(handle.get_ref() == null and deaths[0] == 1,
		"void death emits one enemy death signal and frees the capsule")
	_check(world.get_enemy_spawner().alive_count() == 0,
		"enemy void death immediately leaves the live threat list")
	_check(world.get_node("Debris").get_child_count() == 0
		and world.get_debris_pool().pending_count() == 0,
		"enemy void death creates no loot, including deferred pool requests")
	scene.free()
	await process_frame


func _test_falling_round_trip() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	world.get_home_crystal().set_physics_process(false)
	await _until(func(): return worker.is_on_floor(), "save falling worker starting contact")
	var enemy := _spawn_enemy(world, PILLAR)
	if enemy == null:
		scene.free()
		return
	await _until(func(): return enemy.is_on_floor(), "save falling enemy starting contact")
	world.request_remove_voxel(BASE)
	if not _check(await _until(func(): return worker.state == Worker.State.FALLING \
		and enemy.state == Enemy.State.FALLING, "falling actors for snapshot"),
		"save fixture reaches simultaneous real free fall"):
		scene.free()
		return
	await _frames(8)
	var snapshot: Dictionary = world.serialize()
	var worker_position: Vector3 = worker.global_position
	var worker_velocity: Vector3 = worker.velocity
	var enemy_position: Vector3 = enemy.global_position
	var enemy_velocity: Vector3 = enemy.velocity
	_check(snapshot.workers[0].get("falling", false) and snapshot.enemies[0].get("falling", false),
		"save records distinguish both agents' airborne states")
	_check(snapshot.workers[0].get("velocity", Vector3.ZERO).y < 0.0
		and snapshot.enemies[0].get("velocity", Vector3.ZERO).y < 0.0,
		"snapshot includes downward velocities rather than resetting fall speed")
	if _check(world.deserialize(snapshot) == OK, "a complete falling world passes save validation and restores"):
		_disable_ground(scene)
		world.get_home_crystal().set_physics_process(false)
		worker = world.get_workers()[0]
		enemy = world.get_node("Enemies").get_child(0)
		_check(worker.state == Worker.State.FALLING and enemy.state == Enemy.State.FALLING,
			"restored capsules immediately resume FALLING")
		_check(worker.global_position.is_equal_approx(worker_position)
			and enemy.global_position.is_equal_approx(enemy_position),
			"load preserves the actual airborne positions without AStar teleporting")
		_check(worker.velocity.is_equal_approx(worker_velocity) and enemy.velocity.is_equal_approx(enemy_velocity),
			"load preserves both agents' instantaneous physical velocities")
		await _frames(10)
		_check(worker.global_position.y < worker_position.y - 0.1
			and enemy.global_position.y < enemy_position.y - 0.1,
			"loaded airborne agents continue descending under gravity")
		_check(await _until(func(): return worker.is_on_floor() and worker.state != Worker.State.FALLING \
			and enemy.is_on_floor() and enemy.state != Enemy.State.FALLING, "loaded fall landing"),
			"both restored agents can recover on the lower floor")
	scene.free()
	await process_frame
