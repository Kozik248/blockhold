extends RefCounted
const C = preload("res://scripts/economy/block_catalog.gd")
static func is_gate(id: int) -> bool: return id in [C.BlockType.GATE, C.BlockType.GATE_OPEN]
static func _body_bounds(world: VoxelWorldManager, body: Node3D) -> AABB:
	var collider := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collider == null: return AABB(world.to_local(body.global_position), Vector3.ONE * 0.01)
	var size := Vector3.ONE * 0.4
	if collider.shape is CapsuleShape3D:
		size = Vector3(collider.shape.radius * 2, collider.shape.height, collider.shape.radius * 2)
	elif collider.shape is BoxShape3D: size = collider.shape.size
	return (world.global_transform.affine_inverse() * collider.global_transform) * AABB(-size * 0.5, size).grow(-0.001)
static func set_open(world: VoxelWorldManager, cell: Vector3i, opened: bool) -> Dictionary:
	var state := world.get_block_state(cell)
	if not is_gate(int(state.id)) or not world.block_states.has(state.anchor): return {"accepted": 0, "reason": "target"}
	var id: C.BlockType = C.BlockType.GATE_OPEN if opened else C.BlockType.GATE
	if int(state.id) == id: return {"accepted": 1, "reason": "executed"}
	if not opened:
		var actors: Array = world.get_workers() + world.get_loose_resources()
		for enemy: Node3D in world.get_tree().get_nodes_in_group("voxel_enemies"):
			if enemy.get("_world") == world and enemy.is_alive(): actors.append(enemy)
		var placement := C.placement_transform(C.BlockType.GATE, state.rotation, state.anchor)
		for box: AABB in C.geometry_boxes(C.BlockType.GATE):
			var future: AABB = placement * box
			for actor: Node3D in actors:
				if _body_bounds(world, actor).intersects(future): return {"accepted": 0, "reason": "occupied"}
				if (actor is WorkerAI or actor is EnemyAI) and actor.is_moving and not actor._at_anchor:
					# Preserve a committed crossing, including its source support
					# until the motor has reached the next anchor outside the gate.
					for support: Vector3i in [actor.current_cell, actor._segment_to]:
						var feet: Vector3 = world.get_node("VoxelPathfinder").surface_position(support)
						var reserved_body := AABB(feet + Vector3(-0.28, 0.001, -0.28), Vector3(0.56, 1.698, 0.56))
						if reserved_body.intersects(future): return {"accepted": 0, "reason": "occupied"}
	var anchor: Vector3i = state.anchor
	var changed: Array[Vector3i] = world.get_block_cells(anchor)
	world.block_states[anchor].id = id
	for occupied: Vector3i in changed: world.voxels[world.Integrity.index_of(occupied)] = id
	world._next_block_generation += 1
	world._block_generations[anchor] = world._next_block_generation
	# This is the same paid construction, not a replacement at this cell.
	# Preserve an existing demolition intent across a state-only change.
	var demolition := world.get_deconstruction_state(anchor)
	for task: Dictionary in world.get_task_manager().tasks:
		if task.type == TaskManager.TaskType.DECONSTRUCT and task.target_cell == anchor \
			and int(task.get("intent_target_id", -1)) == world.get_construction_id(anchor):
			task.deconstruction_token = demolition.token
			task.block_id = id
	world._rebuild_static(changed)
	world._notify_grid_changed(changed)
	world._queue_deconstruction_highlights()
	world.get_task_manager().tasks_changed.emit()
	return {"accepted": 1, "reason": "executed"}
