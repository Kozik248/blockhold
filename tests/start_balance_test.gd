extends SceneTree
## Real default-scene population/reset checks, not a separate mock generator.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _fixture(seed_value: int, chance: float = 0.05, preset_value: int = 7) -> Node:
	print("MAP: seed=%d trees=%.2f preset=%d" % [seed_value, chance, preset_value])
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	_check(world.preset == 7, "the actual main scene selects floating-island gameplay")
	world.preset = preset_value
	world.island_seed = seed_value
	world.tree_probability = chance
	world.enable_controls = false
	world.visual_feedback_enabled = false
	root.add_child(scene)
	while world.is_world_loading():
		await process_frame
	world.set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	for worker in world.get_workers():
		worker.set_physics_process(false)
	return scene


func _population_checks(world: Node, label: String) -> void:
	var workers: Array[WorkerAI] = world.get_workers()
	var crystal: Node = world.get_home_crystal()
	var nav: Node = world.get_node("VoxelPathfinder")
	var tasks: Node = world.get_node("TaskManager")
	_check(workers.size() == 4 and world.get_workers(false).size() == 4,
		label + ": exactly four living capsules, without hidden extra units")
	_check(crystal.civilian_count() == 4, label + ": all four contribute to the civilian count")
	_check(world.get_node("Debris").get_child_count() == 0 and world.get_warehouse().total_count() == 0,
		label + ": no free physical stone, ore, logs, planks or swords")
	_check(tasks.tasks.is_empty() and tasks.active_workstations.is_empty(),
		label + ": no tasks or prebuilt workstations are gifted")
	var distinct: Dictionary = {}
	for worker: WorkerAI in workers:
		var cell: Vector3i = worker.current_cell
		_check(not distinct.has(cell), label + ": each capsule has a distinct support cell")
		distinct[cell] = true
		_check(worker.role == Worker.Role.CIVILIAN and worker.health == worker.max_health
			and worker.autonomy_enabled and worker.visible,
			label + ": starting unit is a healthy autonomous civilian")
		_check(worker._world == world and worker._pathfinder == nav and worker._tasks == tasks
			and worker._home_crystal == crystal,
			label + ": starting unit receives world, graph, task queue and crystal references")
		_check(nav.is_walkable(cell) and not nav.find_path(cell, crystal.cell).is_empty()
			and crystal.can_access_from(cell),
			label + ": spawn support is safely reachable beside the crystal")
		_check(world.tree_at(cell) == null and not world.has_blueprint(cell + Vector3i.UP)
			and not world.has_blueprint(cell + Vector3i.UP * 2),
			label + ": spawn has no tree or ghost occupying the capsule")
		_check(worker.global_position.is_equal_approx(world.to_global(nav.surface_position(cell))),
			label + ": capsule feet match the walkable surface exactly")
	_check(crystal.spawn_initial_workers(4) == 4 and world.get_workers().size() == 4,
		label + ": repeating initial-population setup does not duplicate workers")


func _run() -> void:
	var scene := await _fixture(12345)
	var world: Node = scene.get_node("VoxelWorldManager")
	_population_checks(world, "new game")
	for _frame in range(4):
		await physics_frame
	_check(world.get_node("Debris").get_child_count() == 0, "settling the new world does not create debug loot")
	var original := world.get_node("WorkerAI")
	var old_extras: Array[int] = []
	for worker in world.get_workers():
		if worker != original:
			old_extras.append(worker.get_instance_id())
		worker.role = Worker.Role.KNIGHT
		worker.health = 1
	world.spawn_debris(Catalog.BlockType.SWORD, world.to_global(Vector3(world.base_cell) + Vector3.UP * 2.0))
	print("MAP: reset")
	world._generate_demo()
	for worker in world.get_workers():
		worker.set_physics_process(false)
	_population_checks(world, "reset")
	_check(world.get_node("WorkerAI") == original, "reset reuses the initial scene capsule")
	for instance_id in old_extras:
		_check(not is_instance_id_valid(instance_id), "reset destroys each previous extra capsule")
	scene.free()

	# A dense forest forces the existing tiny terrain fallback. It must still
	# provide four adjacent, tree-free cells rather than fewer or overlapping units.
	scene = await _fixture(98765, 1.0)
	world = scene.get_node("VoxelWorldManager")
	_population_checks(world, "dense-forest fallback")
	scene.free()

	# Historical presets are explicit diagnostics, not normal new-game balance.
	scene = await _fixture(1, 0.0, 3)
	world = scene.get_node("VoxelWorldManager")
	_check(world.get_workers().size() == 1, "legacy logistics demo retains its single-worker fixture")
	var manager: Node = world.get_node("TaskManager")
	var station := Vector3i(5, 1, 5)
	_check(world.place_blueprint(station, Catalog.BlockType.CHOPPING_BLOCK), "place a workstation blueprint")
	_check(not manager.active_workstations.has(station), "a blueprint is not an active workstation")
	_check(world.commit_build(station, Catalog.BlockType.STONE), "commit a real chopping block")
	_check(manager.active_workstations.get(station, 0) == Catalog.BlockType.CHOPPING_BLOCK,
		"commit_build registers the completed workstation")
	world.request_remove_voxel(station)
	world._physics_process(0.0)
	_check(not manager.active_workstations.has(station), "mining removes the workstation registry entry")
	station = Vector3i(6, 1, 5)
	_check(world.place_blueprint(station, Catalog.BlockType.FORGE) and world.commit_build(station, [Catalog.BlockType.STONE, Catalog.BlockType.STONE]),
		"commit a real forge")
	_check(manager.active_workstations.get(station, 0) == Catalog.BlockType.FORGE, "forge registers too")
	world.request_remove_voxel(station + Vector3i.DOWN)
	world._physics_process(0.0)
	_check(not manager.active_workstations.has(station) and world.get_voxel_material(station) == Catalog.BlockType.AIR,
		"structural collapse removes a detached workstation from the registry")
	scene.free()
	print("%s: start balance (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
