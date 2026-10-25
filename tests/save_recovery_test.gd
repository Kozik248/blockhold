extends SceneTree
## Recovery after no-civilian save, queued world commands, safe file replacement.
const PATH := "res://.godot/save-recovery-test.sav"
const Catalog = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
var manager: Node


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)


func _run() -> void:
	manager = root.get_node("SaveManager")
	var old_path: String = manager.save_path
	manager.save_path = PATH
	_cleanup()
	_test_population_rescue()
	_test_accepted_removal()
	_test_backup_and_failed_save()
	await _test_resumed_dependency()
	manager.save_path = old_path
	_cleanup()
	print("%s: save recovery (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _cleanup() -> void:
	for suffix: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_home_crystal().reset_crystal(true)
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	return scene


func _test_population_rescue() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var crystal: Node = world.get_home_crystal()
	world.get_node("WorkerAI").health = 0
	world.get_node("WorkerAI").hide()
	crystal._emergency_elapsed = 8.0
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "zero-civilian save loads successfully")
	_check(world.get_workers().is_empty() and not world.get_node("WorkerAI").is_alive(), "compatibility placeholder is not a living population member")
	_check(is_equal_approx(crystal.emergency_remaining, 7.0), "load preserves partially elapsed emergency timer")
	crystal._physics_process(6.5)
	_check(world.get_workers().is_empty(), "load cannot prematurely grant a free worker")
	crystal._physics_process(0.6)
	_check(world.get_workers().size() == 1 and world.get_workers()[0].role == WorkerAI.Role.CIVILIAN, "emergency rescue still grants exactly one configured civilian")
	_check(world.get_workers()[0]._tasks == world.get_node("TaskManager") and world.get_workers()[0]._pathfinder == world.get_node("VoxelPathfinder"), "rescued worker connects to restored logistics and navigation")
	world.get_workers()[0].health = 0
	crystal._emergency_elapsed = 300.0 # Ratunek mógł długo czekać na wolny teren.
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "overdue blocked emergency rescue remains a valid save")
	_check(is_zero_approx(crystal.emergency_remaining), "overdue rescue loads as ready, without granting another fifteen-second delay")
	world._generate_demo()
	_check(world.get_workers().size() == 1 and world.get_node("WorkerAI").is_alive(), "legacy reset works after loading no workers and emergency spawn")
	scene.free()


func _test_resumed_dependency() -> void:
	# Odczyt nie odtwarza zadania CRAFT ani starej rezerwacji kłody.
	# Blueprint sam ponownie zamawia recepturę, a Jolt fizycznie odkłada wynik.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.preset = 3
	root.add_child(scene)
	var integrity = preload("res://scripts/world/structural_integrity_manager.gd")
	for z in range(1, 15):
		for x in range(1, 15):
			world.voxels[integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.STONE
	var plate := Vector3i(2, 0, 2)
	var station := Vector3i(7, 1, 8)
	var target := Vector3i(9, 1, 10)
	world._register_block(plate, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	world._register_block(station, Catalog.BlockType.CHOPPING_BLOCK, 0, Catalog.BlockType.STONE)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.get_home_crystal().reset_crystal(true)
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_node("WorkerAI").reset_to(Vector3i(3, 0, 5))
	world.get_node("WorkerAI").autonomy_enabled = true
	world.deposit_resource(Catalog.BlockType.WOOD_LOG, plate)
	_check(world.place_blueprint(target, Catalog.BlockType.STAIRS), "resumption fixture creates a blueprint with a missing plank")
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "dependency fixture survives a compressed round trip")
	var tasks: Node = world.get_node("TaskManager")
	_check(tasks.active_workstations.get(station, 0) == Catalog.BlockType.CHOPPING_BLOCK, "load discovers the actual built chopping station")
	var plank_outputs := [0]
	world.get_node("Debris").child_entered_tree.connect(func(body: Node) -> void:
		if not body.stored and body.material_id == Catalog.BlockType.WOOD_PLANK:
			plank_outputs[0] += 1)
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	world.set_physics_process(true)
	for worker in world.get_workers():
		worker.move_speed = 8.0
		worker.set_physics_process(true)
	var finished := false
	for _frame in range(14400):
		await physics_frame
		if world.get_voxel_material(target) == Catalog.BlockType.STAIRS \
				and world.get_warehouse().material_count(Catalog.BlockType.WOOD_PLANK) == 1 \
				and tasks.tasks.is_empty():
			finished = true
			break
	_check(finished, "fresh IDLE worker autonomously crafts, builds and stacks the unused output after load")
	_check(plank_outputs[0] == 2 and world.get_warehouse().material_count(Catalog.BlockType.WOOD_LOG) == 0,
		"resumed recipe consumes one physical log and creates exactly two physical planks")
	_check(world.get_workers()[0].carried_material == Catalog.BlockType.AIR and world.get_workers()[0].current_task.is_empty(),
		"completed resumption leaves no duplicate cargo or stale assignment")
	if not finished:
		printerr("RESUMED QUEUE: ", tasks.tasks)
		for worker in world.get_workers():
			printerr("RESUMED WORKER: ", worker.current_cell, " state=", worker.state, " cargo=", worker.carried_material)
	scene.free()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60


func _test_accepted_removal() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var target := Vector3i(9, 1, 5)
	_check(world.get_voxel_material(target) == Catalog.BlockType.ORE, "queued removal test has a real ore voxel")
	world.request_remove_voxel(target)
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "snapshot retains accepted but not yet processed world command")
	_check(world.get_voxel_material(target) == Catalog.BlockType.ORE and target in world._removals, "restored removal remains queued before the next world transaction")
	world._physics_process(1.0 / 60.0)
	_check(world.get_voxel_material(target) == Catalog.BlockType.AIR and world.get_node("Debris").get_child_count() == 1, "first resumed tick executes the accepted removal once")
	world._physics_process(1.0 / 60.0)
	_check(world.get_node("Debris").get_child_count() == 1 and world._removals.is_empty(), "later ticks cannot duplicate mined loot")
	scene.free()


func _test_backup_and_failed_save() -> void:
	_cleanup()
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.get_home_crystal().health = 61
	_check(manager.save_game(world) == OK, "first known-good save is installed")
	world.get_home_crystal().health = 37
	_check(manager.save_game(world) == OK and FileAccess.file_exists(PATH + ".bak"), "replacement preserves previous save as backup")
	DirAccess.remove_absolute(PATH)
	_check(manager.has_save() and manager.load_game(world) == OK, "missing primary save can recover previous verified backup")
	_check(world.get_home_crystal().health == 61, "recovery loads the previous complete state")
	_check(manager.save_game(world) == OK, "valid primary can be created again after recovery")
	var original := FileAccess.get_file_as_bytes(PATH)
	manager.save_path = "res://.godot/missing-save-parent-01/no-dir.sav"
	_check(manager.save_game(world) != OK and world.get_home_crystal().health == 61, "failed filesystem save does not alter world")
	manager.save_path = PATH
	_check(FileAccess.get_file_as_bytes(PATH) == original, "failed save elsewhere cannot replace known-good file")
	var current: Node = world.get_workers()[0]
	var snapshot: Dictionary = world.serialize()
	snapshot.warehouses[0].current_count = 5
	_check(world.deserialize(snapshot) != OK and is_instance_valid(current), "invalid stack capacity is rejected before entity teardown")
	snapshot = world.serialize()
	snapshot.workers[0].segment.waypoint_index = -4
	_check(world.deserialize(snapshot) != OK and is_instance_valid(current), "invalid movement checkpoint is rejected before actor deletion")
	scene.free()
