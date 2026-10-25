extends RefCounted

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Setup for tests of combat/interrupts: supply a real sword through ownership APIs.
## Only movement is positioned explicitly; production still validates receipt and cost.


static func supply(world: Node, rack: Node) -> bool:
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var start: Vector3i = worker.current_cell
	var sword: Node = world.spawn_debris(BlockCatalog.BlockType.SWORD,
		world.to_global(world.get_node("VoxelPathfinder").surface_position(start) + Vector3.UP * 0.22))
	if sword == null:
		return false
	sword.sleeping = true
	sword.set_physics_process(false)
	var supply_id: int = manager.add_supply_rack_task(rack)
	var excluded: Array[int] = []
	for job: Dictionary in manager.tasks:
		if job.id != supply_id:
			excluded.append(job.id)
	var task: Dictionary = manager.get_next_task(start, worker.get_instance_id(), excluded)
	if task.get("id", -1) != supply_id or supply_id < 0:
		return false
	var access: Vector3i = rack.get_access_cell(start)
	if not worker.reset_to(access):
		return false
	worker.current_task = task
	worker.carried_material = manager.take_build_resource(task.id, worker.get_instance_id())
	worker.state = WorkerAI.State.MOVING_TO_TASK
	var accepted: bool = rack.accept_delivery(worker, task.id)
	worker.reset_to(start)
	return accepted and rack.charges == 1 and sword.picked_up
