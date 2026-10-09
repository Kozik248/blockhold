extends RefCounted
## Shared value-only fixture. Production actors still move through real Jolt.

const Catalog = preload("res://scripts/block_catalog.gd")
const Integrity = preload("res://scripts/structural_integrity_manager.gd")


static func create(tree: SceneTree, physical: bool = false) -> Node3D:
	var scene := load("res://scenes/main.tscn").instantiate() as Node3D
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.threaded_chunk_updates = false
	world.preset = 3
	tree.root.add_child(scene)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	world.get_enemy_spawner().spawning_enabled = false
	world.get_home_crystal().set_physics_process(false)
	world.get_warehouse().set_physics_process(physical)
	world.set_physics_process(physical)
	for z in range(1, 17):
		for x in range(1, 17):
			world.voxels[Integrity.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.DIRT
	world.base_cell = Vector3i(12, 0, 12)
	world.get_home_crystal().cell = world.base_cell
	world.get_home_crystal().reset_crystal(true)
	sync(world)
	for worker: WorkerAI in world.get_workers(false):
		worker.set_physics_process(physical)
		worker.autonomy_enabled = false
		worker.reset_to(Vector3i(3, 0, 3))
	return scene


static func sync(world: VoxelWorldManager) -> void:
	world._rebuild_static()
	world.flush_chunk_updates()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


static func extra_worker(world: VoxelWorldManager, cell: Vector3i, physical: bool = false) -> WorkerAI:
	var worker := load("res://scenes/worker.tscn").instantiate() as WorkerAI
	if not world.initialize_worker(worker, cell):
		worker.free()
		return null
	worker.set_physics_process(physical)
	worker.autonomy_enabled = true
	return worker


static func marker(world: VoxelWorldManager, anchor: Vector3i, volume: Vector3i,
		capacity: int = 1, stairs: bool = false) -> TaskMarker3D:
	var instance := load("res://scenes/task_marker.tscn").instantiate() as TaskMarker3D
	world.add_child(instance)
	# Historical lifecycle tests intentionally use a single-cell Mine flag.
	# The dedicated spiral suite opts into a real >= 3x3 quarry explicitly.
	instance.configure(world, world.get_node("TaskManager"), anchor, volume, capacity, stairs)
	return instance


static func set_cell(world: VoxelWorldManager, cell: Vector3i, material: Catalog.BlockType) -> void:
	world.voxels[Integrity.index_of(cell)] = material
