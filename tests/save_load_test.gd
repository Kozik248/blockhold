extends SceneTree
## Compressed persistence uses value DTOs, never live task/object references.
## Run: Godot --headless --path . --script res://tests/save_load_test.gd

const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const UNKNOWN_BLOCK: C.BlockType = 255 as C.BlockType
const W = preload("res://scripts/ai/worker_ai.gd")
const T = preload("res://scripts/ai/task_manager.gd")
const SAVE_PATH := "res://.godot/save-load-test.sav"
const PLATE := Vector3i(2, 0, 2)
const ORE_PLATE := Vector3i(4, 0, 2)
const PLANK_PLATE := Vector3i(2, 0, 4)
const FORGE := Vector3i(7, 1, 5)
const CHOPPER := Vector3i(7, 1, 8)
const RACK := Vector3i(4, 1, 9)
const BRICK := Vector3i(9, 1, 4)
const STAIRS := Vector3i(10, 1, 7)
const PROJECT := Vector3i(9, 1, 10)
const TREE_CELL := Vector3i(11, 0, 5)
var _checks := 0
var _failures := 0
var _manager: Node
var _old_save_path := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	_manager = root.get_node_or_null("SaveManager")
	_check(_manager != null and _manager.has_method("save_game") and _manager.has_method("load_game"),
		"SaveManager autoload exposes both persistence transactions")
	if _manager == null or not _manager.has_method("save_game"):
		quit(1)
		return
	_old_save_path = _manager.save_path
	_manager.save_path = SAVE_PATH
	_remove_test_files()
	_test_snapshot_and_compressed_roundtrip()
	await _test_partial_multi_input_refunds()
	_test_collapse_staging_survives_load()
	_test_collapsing_build_receipts()
	_test_invalid_state_does_not_destroy_world()
	_test_floating_anchors_and_population()
	await _test_loaded_stack_uses_real_jolt()
	_manager.clear_pending_load()
	_manager.save_path = _old_save_path
	_remove_test_files()
	paused = false
	print("%s: save/load persistence (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _remove_test_files() -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		var path := ProjectSettings.globalize_path(SAVE_PATH + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _fixture(preset: int = 3) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.preset = preset
	root.add_child(scene)
	_freeze_simulation(world)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	if preset == 7:
		world.island_seed = 93177
		world.tree_probability = 0.0
		world._generate_demo()
		_freeze_simulation(world)
		return scene
	for z in range(1, 15):
		for x in range(1, 15):
			world.voxels[I.index_of(Vector3i(x, 0, z))] = C.BlockType.STONE
	world.base_cell = Vector3i(8, 0, 8)
	world.island_seed = 93177
	world.last_island_seed = 93177
	world.get_home_crystal().cell = world.base_cell
	world.get_home_crystal().reset_crystal(true)
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	_sync(world)
	world.get_node("WorkerAI").reset_to(Vector3i(3, 0, 5))
	world.get_node("WorkerAI").autonomy_enabled = true
	return scene


func _freeze_simulation(world: Node) -> void:
	world.set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	world.get_warehouse().set_physics_process(false)
	for worker: Node in world.get_workers(false):
		worker.set_physics_process(false)
	for enemy: Node in world.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	for body: Node in world.get_node("Debris").get_children():
		body.set_physics_process(false)


func _sync(world: Node) -> void:
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


func _live(world: Node, material: C.BlockType = C.BlockType.AIR) -> Array[Node]:
	var result: Array[Node] = []
	for body: Node in world.get_node("Debris").get_children():
		if not body.picked_up and not body.is_queued_for_deletion() and (material == C.BlockType.AIR or body.material_id == material):
			result.append(body)
	return result


func _value_only(value: Variant) -> bool:
	if value is Object:
		return false
	if value is Dictionary:
		for key: Variant in value:
			if not _value_only(key) or not _value_only(value[key]):
				return false
	elif value is Array:
		for entry: Variant in value:
			if not _value_only(entry):
				return false
	return true


func _task_count(manager: Node, type: int) -> int:
	var count := 0
	for task: Dictionary in manager.tasks:
		if task.type == type:
			count += 1
	return count


func _test_snapshot_and_compressed_roundtrip() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var inv: Node = world.get_warehouse()
	var tasks: Node = world.get_node("TaskManager")
	for cell: Vector3i in [ORE_PLATE, PLANK_PLATE]:
		world._register_block(cell, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(FORGE, C.BlockType.FORGE, 2, C.BlockType.STONE, C.build_materials(C.BlockType.FORGE))
	world._register_block(CHOPPER, C.BlockType.CHOPPING_BLOCK, 1, C.BlockType.STONE)
	world._register_block(RACK, C.BlockType.WEAPON_RACK, 3, C.BlockType.WOOD_PLANK)
	world._register_block(BRICK, C.BlockType.LARGE_BLOCK, 1, C.BlockType.STONE)
	world._register_block(STAIRS, C.BlockType.STAIRS, 2, C.BlockType.WOOD_PLANK)
	world.voxels[I.index_of(TREE_CELL)] = C.BlockType.DIRT
	_sync(world)
	for index in range(4):
		_check(world.deposit_resource(C.BlockType.WOOD_LOG, PLATE) != null, "roundtrip fixture deposits one of four physical logs")
	world.deposit_resource(C.BlockType.ORE, ORE_PLATE)
	world.deposit_resource(C.BlockType.WOOD_PLANK, PLANK_PLATE)
	_check(world.place_blueprint(PROJECT, C.BlockType.LARGE_BLOCK, 2), "roundtrip fixture creates a rotated multi-cell blueprint")
	var tree: Node = world.spawn_tree(TREE_CELL)
	tree.rotation.y = 0.37
	var rack: Node = world.get_rack_at(RACK)
	rack.charges = 1
	rack._refresh_visuals()
	var civilian: Node = world.get_node("WorkerAI")
	civilian.health = 63
	civilian.carried_material = C.BlockType.WOOD_LOG
	civilian._show_carried_resource()
	var knight: Node = load("res://scenes/worker.tscn").instantiate()
	_check(world.initialize_worker(knight, Vector3i(5, 0, 8)), "second snapshot worker is configured through world initialization")
	knight.role = W.Role.KNIGHT
	knight.health = 47
	knight.state = W.State.GUARDING
	knight._apply_role_visual()
	knight.set_physics_process(false)
	var spawner: Node = world.get_enemy_spawner()
	spawner.spawn_cell = Vector3i(13, 0, 13)
	spawner.spawning_enabled = true
	spawner.seconds_remaining = 6.25
	var enemy: Node = spawner.spawn_enemy()
	_check(enemy != null, "snapshot fixture spawns a live siege agent")
	if enemy != null:
		enemy.health = 31
		enemy.set_physics_process(false)
	world.get_home_crystal().health = 72
	var loose: Node = world.spawn_debris(C.BlockType.WOOD_PLANK, world.to_global(Vector3(8.5, 1.6, 3.5)))
	loose.sleeping = true
	loose.set_physics_process(false)
	var falling: Node = world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(6.5, 6.0, 3.5)), false, true)
	falling.rotation = Vector3(0.25, 0.55, 0.1)
	falling.linear_velocity = Vector3(1.25, -2.0, 0.5)
	falling.angular_velocity = Vector3(0.2, 0.4, 0.3)
	falling.set_physics_process(false)
	tasks.add_mine_task(Vector3i(5, 0, 5))
	tasks.add_chop_task(tree)
	tasks.add_craft_task(FORGE)
	tasks.add_summon_task(world.get_home_crystal())
	var snapshot: Dictionary = world.serialize()
	var rack_equipment_id: int = rack.equipment_resource_id
	var knight_equipment_id: int = knight.equipment_resource_id
	_check(_value_only(snapshot), "world DTO contains no Node, WeakRef, Resource or live task references")
	_check(snapshot.voxels is PackedByteArray and snapshot.voxels.size() == I.VOLUME,
		"all million-cell-world voxels are serialized as 1048576 packed bytes")
	_check(snapshot.pending_voxels is PackedByteArray and snapshot.blueprints_voxels is PackedByteArray,
		"physical collapse staging and ghost blueprint grids remain separate")
	_check(not snapshot.has("tasks"), "active global task queue is deliberately absent from the save")
	var expected_voxels: PackedByteArray = world.voxels.duplicate()
	var expected_ghosts: PackedByteArray = world.blueprints_voxels.duplicate()
	var tree_position: Vector3 = tree.global_position
	var enemy_position: Vector3 = enemy.global_position if enemy != null else Vector3.ZERO
	var civilian_position: Vector3 = civilian.global_position
	var falling_position: Vector3 = falling.global_position
	var falling_basis: Basis = falling.global_basis
	paused = true
	_check(_manager.save_game(world) == OK and paused, "compressed save works from pause without changing pause state")
	_check(_manager.has_save(), "successfully written save is discoverable")
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	_check(file != null and file.get_length() < I.VOLUME,
		"compressed complete save is smaller than a single uncompressed voxel array")
	if file != null:
		file.close()
	var good_bytes := FileAccess.get_file_as_bytes(SAVE_PATH)
	world.voxels.fill(C.BlockType.AIR)
	world.blueprints_voxels.fill(C.BlockType.AIR)
	world.get_home_crystal().health = 1
	civilian.health = 1
	civilian.carried_material = C.BlockType.AIR
	rack.charges = 0
	spawner.seconds_remaining = 0.25
	_check(_manager.load_game(world) == OK and paused, "load applies a full snapshot atomically while remaining paused")
	_freeze_simulation(world)
	_check(world.voxels == expected_voxels and world.blueprints_voxels == expected_ghosts,
		"edited static and ghost voxel buffers restore byte-for-byte")
	_check(world.last_island_seed == 93177 and world.island_seed == 93177, "procedural seed survives load")
	_check(world.get_block_state(BRICK).rotation == 1 and world.get_block_state(BRICK).id == C.BlockType.LARGE_BLOCK,
		"multi-cell block ownership and rotation survive serialization")
	_check(world.get_block_state(FORGE).materials == [C.BlockType.STONE, C.BlockType.STONE], "forge preserves exact two-stone salvage payment")
	_check(world.get_block_state(STAIRS).rotation == 2 and world.get_block_state(STAIRS).material == C.BlockType.WOOD_PLANK,
		"functional block rotation and material receipt are restored")
	_check(world.get_blueprint_state(PROJECT).rotation == 2 and world.has_blueprint(PROJECT + Vector3i.RIGHT),
		"entire rotated blueprint footprint and owner records survive load")
	inv = world.get_warehouse()
	_check(inv.get_stack(PLATE).current_count == 4 and inv.get_stack(PLATE).stored_type == DebrisBlock.ResourceType.WOOD_LOG,
		"warehouse contents rebuild a typed four-item stack from new physical bodies")
	_check(inv.total_count() == 6 and inv.available_count() == 6 and inv._reservations.is_empty(),
		"stored resources retain physical totals and lose obsolete task reservations")
	for index in range(4):
		var body: Node = inv.get_stack(PLATE).items[index]
		var expected: Vector3 = world.to_global(Vector3(PLATE) + Vector3(0.5, C.STOCKPILE_HEIGHT + 0.12 + index * (0.24 + WarehouseInventory.STACK_GAP), 0.5))
		_check(body.freeze and body.sleeping and body.global_position.is_equal_approx(expected),
			"loaded log stack is immediately frozen at canonical height")
	_check(not world.get_node("VoxelPathfinder").is_walkable(PLATE), "loaded stock occupancy blocks navigation before agents resume")
	var loaded_tree: Node = world.tree_at(TREE_CELL)
	_check(loaded_tree != null and loaded_tree.global_position.is_equal_approx(tree_position)
		and is_equal_approx(loaded_tree.rotation.y, 0.37), "living tree transform survives without regrowing removed entities")
	_check(not world.get_node("VoxelPathfinder").is_walkable(TREE_CELL), "tree occupancy is reapplied to rebuilt navigation")
	var loaded_workers: Array = world.get_workers()
	_check(loaded_workers.size() == 2, "load reconstructs saved population without extra default workers")
	var loaded_civilian: Node
	var loaded_knight: Node
	for worker: Node in loaded_workers:
		_check(worker._world == world and worker._tasks == world.get_node("TaskManager")
			and worker._pathfinder == world.get_node("VoxelPathfinder") and worker.current_task.is_empty(),
			"loaded worker is connected to fresh world graph and task manager, with no stale assignment")
		if worker.role == W.Role.CIVILIAN:
			loaded_civilian = worker
		else:
			loaded_knight = worker
	_check(loaded_civilian != null and loaded_civilian.health == 63
		and loaded_civilian.carried_material == C.BlockType.WOOD_LOG and loaded_civilian.state == W.State.IDLE
		and loaded_civilian.global_position.is_equal_approx(civilian_position), "civilian HP, position and visible cargo survive reset to IDLE")
	_check(loaded_civilian != null and loaded_civilian._carry_visual.visible, "restored cargo is attached to worker visual")
	_check(loaded_knight != null and loaded_knight.health == 47 and loaded_knight.role == W.Role.KNIGHT
		and loaded_knight.equipment_resource_id == knight_equipment_id and knight_equipment_id > 0,
		"military class and damage survive load without consuming another rack sword")
	_check(world.get_enemy_spawner().alive_count() == 1, "snapshot restores exactly one enemy without death loot")
	var loaded_enemy: Node = world.get_node("Enemies").get_child(0)
	_check(loaded_enemy.health == 31 and loaded_enemy.global_position.is_equal_approx(enemy_position)
		and loaded_enemy._world == world and loaded_enemy._configured, "enemy HP, continuous position and siege configuration survive load")
	_check(world.get_home_crystal().health == 72 and world.get_home_crystal().is_alive(), "damaged living crystal is restored without a false defeat signal")
	_check(world.get_enemy_spawner().spawning_enabled and is_equal_approx(world.get_enemy_spawner().seconds_remaining, 6.25),
		"enabled wave clock resumes at its saved remaining time")
	_check(world.get_rack_at(RACK).charges == 1 and world.get_rack_at(RACK).get_node("Sword").visible
		and world.get_rack_at(RACK).equipment_resource_id == rack_equipment_id and rack_equipment_id > 0
		and rack_equipment_id != knight_equipment_id,
		"rack equipment charge and visual survive load")
	_check(world.get_node("TaskManager").active_workstations.get(FORGE) == C.BlockType.FORGE
		and world.get_node("TaskManager").active_workstations.get(CHOPPER) == C.BlockType.CHOPPING_BLOCK,
		"workstation registry is reconstructed only from committed buildings")
	_check(_live(world).size() == 8, "load neither duplicates physical stock nor emits reset/death salvage")
	var loaded_falling: Node
	for body: Node in _live(world, C.BlockType.STONE):
		if not body.stored:
			loaded_falling = body
	_check(loaded_falling != null and loaded_falling.global_position.is_equal_approx(falling_position)
		and loaded_falling.global_basis.is_equal_approx(falling_basis), "falling debris retains continuous transform and rotation")
	_check(loaded_falling != null and loaded_falling.linear_velocity.is_equal_approx(Vector3(1.25, -2, 0.5))
		and loaded_falling.angular_velocity.is_equal_approx(Vector3(0.2, 0.4, 0.3))
		and not loaded_falling.freeze and not loaded_falling.sleeping, "falling debris retains physics velocities and remains awake")
	_check(loaded_falling != null and (loaded_falling.get_node("CollisionShape3D").shape as BoxShape3D).size == Vector3.ONE,
		"full-sized collapsed voxel keeps its original collision dimensions")
	tasks = world.get_node("TaskManager")
	_check(_task_count(tasks, T.TaskType.BUILD) == 1 and _task_count(tasks, T.TaskType.HAUL) == 1,
		"one blueprint and one sleeping loose item rebuild automatic BUILD and HAUL tasks")
	for type: int in [T.TaskType.MINE, T.TaskType.CHOP_TREE, T.TaskType.CRAFT_SWORD, T.TaskType.SUMMON_WORKER]:
		_check(_task_count(tasks, type) == 1, "manual intention survives while its transient ownership is replaced: %d" % type)
	_check(_task_count(tasks, T.TaskType.SUPPLY_RACK) == 0, "charged rack does not resurrect an unnecessary delivery")
	for task: Dictionary in tasks.tasks:
		_check(task.state == T.TaskState.PENDING and task.owner_id == 0, "rebuilt task has no stale actor owner")
	var before_corrupt: PackedByteArray = world.voxels.duplicate()
	var before_workers: int = world.get_workers().size()
	var corrupt := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	corrupt.store_buffer(good_bytes.slice(0, mini(23, good_bytes.size())))
	corrupt.close()
	_check(_manager.load_game(world) != OK, "truncated compressed save is rejected")
	_check(world.voxels == before_corrupt and world.get_workers().size() == before_workers
		and inv.total_count() == 6 and world.get_home_crystal().health == 72 and paused,
		"corrupt load preserves running scene, resources, actors, crystal and pause state")
	var restore_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	restore_file.store_buffer(good_bytes)
	restore_file.close()
	_check(_manager.has_save() and _manager.load_game(world) == OK, "same good save can be loaded repeatedly without stale reservations")
	_freeze_simulation(world)
	_check(world.get_workers().size() == 2 and _live(world).size() == 8,
		"repeated load cannot multiply saved population or resources")
	paused = false
	scene.free()


func _test_partial_multi_input_refunds() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world._register_block(ORE_PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(PLANK_PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE, C.build_materials(C.BlockType.FORGE))
	_sync(world)
	world.deposit_resource(C.BlockType.ORE, ORE_PLATE)
	world.deposit_resource(C.BlockType.WOOD_PLANK, PLANK_PLATE)
	var tasks: Node = world.get_node("TaskManager")
	var worker: Node = world.get_node("WorkerAI")
	var craft_id: int = tasks.add_craft_task(FORGE)
	var excluded: Array[int] = []
	for job: Dictionary in tasks.tasks:
		if job.id != craft_id:
			excluded.append(job.id)
	var task: Dictionary = tasks.get_next_task(worker.current_cell, worker.get_instance_id(), excluded)
	_check(task.get("id", -1) == craft_id, "refund fixture reserves whole ore/plank recipe atomically")
	if task.is_empty():
		scene.free()
		return
	worker.current_task = task
	_check(tasks.take_build_resource(craft_id, worker.get_instance_id()) == C.BlockType.ORE, "recipe withdraws physical ore")
	_check(tasks.deliver_task_resource(craft_id, worker.get_instance_id(), C.BlockType.ORE, world.to_global(Vector3(FORGE) + Vector3(1.3, 0.6, 0.5))),
		"first ingredient exists in the task's delivered receipt")
	worker.carried_material = tasks.take_build_resource(craft_id, worker.get_instance_id())
	worker.state = W.State.MOVING_TO_TASK
	worker._show_carried_resource()
	_check(worker.carried_material == C.BlockType.WOOD_PLANK and _live(world, C.BlockType.ORE).is_empty() and _live(world, C.BlockType.WOOD_PLANK).is_empty(),
		"before save both ingredients have left physical warehouse bodies")
	var task_receipt: Dictionary = worker.current_task
	_check(_manager.save_game(world) == OK, "partly delivered craft can be saved")
	_check(worker.current_task == task_receipt and task_receipt.delivered == [C.BlockType.ORE]
		and worker.carried_material == C.BlockType.WOOD_PLANK and _live(world).is_empty(),
		"saving does not abort live work, refund live inputs or mutate receipts")
	_check(_manager.load_game(world) == OK, "partly delivered craft snapshot reloads")
	_freeze_simulation(world)
	var restored: Node = world.get_workers()[0]
	_check(_live(world, C.BlockType.ORE).size() == 1 and _live(world, C.BlockType.WOOD_PLANK).is_empty()
		and restored.carried_material == C.BlockType.WOOD_PLANK, "omitted task queue refunds delivered ore once and preserves carried plank once")
	_check(restored.current_task.is_empty() and _task_count(world.get_node("TaskManager"), T.TaskType.CRAFT_SWORD) == 1,
		"unfinished manual craft remains pending without resurrecting its former ownership receipts")
	_check(_manager.load_game(world) == OK, "partial-recipe save supports a second load")
	_freeze_simulation(world)
	_check(_live(world, C.BlockType.ORE).size() == 1 and world.get_workers()[0].carried_material == C.BlockType.WOOD_PLANK,
		"repeated partial-recipe load cannot duplicate delivered ingredients or cargo")
	var loaded_worker: Node = world.get_workers()[0]
	# CharacterBody movement uses the engine's physics delta and space sync;
	# recovery must run in real ticks, never a synthetic body callback.
	loaded_worker.set_physics_process(true)
	await physics_frame
	await physics_frame
	loaded_worker.set_physics_process(false)
	_check(loaded_worker.carried_material == C.BlockType.WOOD_PLANK or _live(world, C.BlockType.WOOD_PLANK).size() == 1,
		"fresh IDLE brain conserves carried resource while recovering autonomous logistics")
	scene.free()


func _test_collapse_staging_survives_load() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.debris_per_wave = 1
	world.wave_interval = 0.5
	var base := Vector3i(6, 1, 10)
	for y in range(1, 5):
		world.voxels[I.index_of(Vector3i(base.x, y, base.z))] = C.BlockType.STONE
	_sync(world)
	world.request_remove_voxel(base)
	world._physics_process(1.0 / 60.0)
	var pending_before: PackedByteArray = world.pending_voxels.duplicate()
	var staged := 0
	for byte in pending_before:
		staged += 1 if byte != C.BlockType.AIR else 0
	_check(staged == 2 and world.blueprint_states.is_empty(), "fixture retains two collapsed voxels waiting for physics-wave conversion")
	_check(_manager.save_game(world) == OK and _manager.load_game(world) == OK,
		"save/load handles an in-progress structural collapse")
	_freeze_simulation(world)
	_check(world.pending_voxels == pending_before and world.blueprints_voxels.count(C.BlockType.AIR) == I.VOLUME,
		"waiting debris is restored as collapse state, never converted into build blueprints")
	for step in range(5):
		world._physics_process(0.6)
	_check(world.pending_voxels.count(C.BlockType.AIR) == I.VOLUME and _live(world, C.BlockType.STONE).size() == 4,
		"resumed collapse creates exactly three detached blocks plus one mined block")
	_check(world.get_node("TaskManager").tasks.is_empty(), "collapse staging creates no phantom blueprint BUILD task")
	scene.free()


func _test_collapsing_build_receipts() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.debris_per_wave = 1
	world.wave_interval = 0.5
	var column := Vector3i(6, 1, 10)
	world.voxels[I.index_of(column)] = C.BlockType.STONE
	world.voxels[I.index_of(column + Vector3i.UP)] = C.BlockType.STONE
	world._register_block(column + Vector3i.UP * 2, C.BlockType.FORGE, 3, C.BlockType.STONE, C.build_materials(C.BlockType.FORGE))
	world._register_block(column + Vector3i.UP * 3, C.BlockType.LARGE_BLOCK, 0, C.BlockType.STONE, C.build_materials(C.BlockType.LARGE_BLOCK))
	_sync(world)
	world.request_remove_voxel(column)
	world._physics_process(1.0 / 60.0)
	_check(world.pending_voxels[I.index_of(column + Vector3i.UP * 2)] == C.BlockType.FORGE
		and world.pending_voxels[I.index_of(column + Vector3i.UP * 3)] == C.BlockType.LARGE_BLOCK,
		"expensive and multi-cell constructed objects remain in collapse staging")
	_check(_manager.save_game(world) == OK and _manager.load_game(world) == OK,
		"in-progress collapse saves per-object payment receipts")
	_freeze_simulation(world)
	for step in range(8):
		world._physics_process(0.6)
	_check(_live(world, C.BlockType.STONE).size() == 5 and world.pending_voxels.count(C.BlockType.AIR) == I.VOLUME,
		"resumed collapse refunds forge twice and multi-cell brick once, preserving exactly five stones")
	_check(world.get_node("TaskManager").active_workstations.is_empty(),
		"collapsed forge is not restored as an active workstation")
	scene.free()


func _test_invalid_state_does_not_destroy_world() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.deposit_resource(C.BlockType.WOOD_LOG, PLATE)
	var good: Dictionary = world.serialize()
	var expected_voxels: PackedByteArray = world.voxels.duplicate()
	var old_worker: Node = world.get_workers()[0]
	var old_body: Node = _live(world)[0]
	var broken: Dictionary = good.duplicate(true)
	broken.voxels.resize(17)
	_check(world.deserialize(broken) != OK, "wrong voxel array length is rejected before entity teardown")
	_check(world.voxels == expected_voxels and is_instance_valid(old_worker) and is_instance_valid(old_body)
		and world.get_warehouse().total_count() == 1, "invalid in-memory snapshot leaves original scene and physical stock untouched")
	broken = good.duplicate(true)
	broken.voxels[I.index_of(Vector3i(3, 0, 3))] = UNKNOWN_BLOCK
	_check(world.deserialize(broken) != OK and world.voxels == expected_voxels,
		"unknown material ID cannot silently corrupt the restored world")
	broken = good.duplicate(true)
	broken.workers[0].position = Vector3(INF, 0, 0)
	_check(world.deserialize(broken) != OK and is_instance_valid(old_worker),
		"nonfinite entity position is rejected without deleting live actors")
	_check(_manager.save_game(world) == OK, "known-good scene can still save after rejected state")
	var encoded := FileAccess.open_compressed(SAVE_PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	_check(encoded != null, "save uses Godot FileAccess's native compressed container")
	if encoded != null:
		_check(encoded.get_32() == _manager.MAGIC and encoded.get_32() == _manager.FORMAT_VERSION,
			"compressed payload has a versioned Blockhold header")
		var byte_count := encoded.get_32()
		var expected_hash := encoded.get_buffer(32)
		var bytes := encoded.get_buffer(byte_count)
		encoded.close()
		bytes[bytes.size() - 1] ^= 1
		var tampered := FileAccess.open_compressed(SAVE_PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		tampered.store_32(_manager.MAGIC)
		tampered.store_32(_manager.FORMAT_VERSION)
		tampered.store_32(byte_count)
		tampered.store_buffer(expected_hash)
		tampered.store_buffer(bytes)
		tampered.close()
		_check(_manager.load_game(world) != OK and world.voxels == expected_voxels and is_instance_valid(old_worker),
			"valid compressed container with a tampered payload fails its checksum before world mutation")
	scene.free()


func _test_floating_anchors_and_population() -> void:
	var scene := _fixture(7)
	var world: Node = scene.get_node("VoxelWorldManager")
	var expected_voxels: PackedByteArray = world.voxels.duplicate()
	var expected_anchors: Array = world.island_anchors.duplicate()
	var positions: Array[Vector3] = []
	for worker: Node in world.get_workers():
		positions.append(worker.global_position)
	_check(positions.size() == 4 and not expected_anchors.is_empty(), "floating save fixture uses four civilians and explicit levitation anchors")
	_check(_manager.save_game(world) == OK and _manager.load_game(world) == OK,
		"procedural floating world survives compressed persistence")
	print("SAVE_METRICS: floating seed=%d raw=%d compressed=%d bytes." % [world.last_island_seed,
		_manager.last_raw_bytes, _manager.last_file_bytes])
	_freeze_simulation(world)
	_check(world.voxels == expected_voxels and world.island_anchors == expected_anchors,
		"load preserves all terrain and island anchoring without regenerating a different island")
	_check(not world.get_node("StructuralIntegrityManager").use_ground
		and world.get_node("StructuralIntegrityManager").find_detached(world.voxels).is_empty(),
		"post-load BFS respects floating anchors rather than ground y=0")
	_check(world.get_workers().size() == 4 and _live(world).is_empty(), "floating load does not add starter population or free debug resources")
	for worker: Node in world.get_workers():
		_check(worker.global_position in positions and worker._world == world, "each floating civilian retains its safe initialized position")
	_check(scene.get_node("Ground").collision_layer == 0, "floating load leaves legacy ground disabled")
	scene.free()


func _test_loaded_stack_uses_real_jolt() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	for index in range(4):
		world.deposit_resource(C.BlockType.WOOD_LOG, PLATE)
	_check(_manager.save_game(world) == OK and _manager.load_game(world) == OK,
		"Jolt stack fixture loads four physical logs")
	_freeze_simulation(world)
	var bodies: Array = world.get_warehouse().get_stack(PLATE).items
	var positions: Array[Vector3] = []
	for body: Node in bodies:
		positions.append(body.global_position)
	var falling: Node = world.spawn_debris(C.BlockType.STONE, world.to_global(Vector3(6.5, 5.0, 4.5)))
	var initial_y: float = falling.global_position.y
	for frame in range(45):
		await physics_frame
	_check(falling.global_position.y < initial_y - 1.0, "restored scene executes actual Jolt gravity rather than disabled physics")
	for index in range(bodies.size()):
		_check(bodies[index].freeze and bodies[index].sleeping
			and bodies[index].global_position.is_equal_approx(positions[index]),
			"loaded resource stays stable through live physics frames")
	world.request_remove_voxel(PLATE)
	world._physics_process(1.0 / 60.0)
	for index in range(bodies.size()):
		var rematerialized := false
		for body: Node in world.get_node("Debris").get_children():
			if body is DebrisBlock and body.material_id == C.BlockType.WOOD_LOG and not body.freeze \
					and body.global_position.is_equal_approx(positions[index]):
				rematerialized = true
		_check(bodies[index].picked_up and rematerialized,
			"destroying a loaded pallet rematerializes each stored log through the physical pool")
	scene.free()
