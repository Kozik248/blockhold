class_name AgentLocomotion
extends RefCounted
const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Shared CharacterBody motor. Terrain data is authoritative while chunk RIDs
## are replaced asynchronously. No live path graph is needed to find a floor.
const INVALID := Vector3i(-1, -1, -1)
const ARRIVAL_EPSILON := 0.025
const SUPPORT_EPSILON := 0.10


static func configure(body: CharacterBody3D) -> void:
	body.collision_layer = 0 # Worker traffic coordinates peers; hostile movement has its own rules.
	body.collision_mask = 3 # Ground + static voxels; loose pooled debris is ignored.
	body.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	body.up_direction = Vector3.UP
	body.floor_snap_length = 0.08
	body.floor_stop_on_slope = true
	body.safe_margin = 0.001


static func support_cell(body: CharacterBody3D, world: Node3D) -> Vector3i:
	if not is_instance_valid(world) or not world.is_inside_tree() or not body.is_inside_tree():
		return INVALID
	var feet: Vector3 = world.to_local(body.global_position)
	# Central sample first, then the capsule's contact area at a ledge. Checking
	# actual box tops also handles 0.15 m stockpiles and either stair tread.
	for offset: Vector2 in [Vector2.ZERO, Vector2(0.20, 0), Vector2(-0.20, 0),
		Vector2(0, 0.20), Vector2(0, -0.20)]:
		var point := feet + Vector3(offset.x, 0, offset.y)
		var highest := floori(point.y + SUPPORT_EPSILON)
		for y in range(highest, highest - 3, -1):
			var cell := Vector3i(floori(point.x), y, floori(point.z))
			if world.get_voxel_material(cell) == Catalog.BlockType.AIR:
				continue
			for box: AABB in world.get_cell_collision_boxes(cell):
				if point.x >= box.position.x - 0.002 and point.x <= box.end.x + 0.002 \
						and point.z >= box.position.z - 0.002 and point.z <= box.end.z + 0.002 \
						and absf(feet.y - box.end.y) <= SUPPORT_EPSILON:
					return cell
	return INVALID


static func can_transition(world: Node3D, nav: VoxelPathfinder,
		from_cell: Vector3i, to_cell: Vector3i) -> bool:
	if not is_instance_valid(world) or not is_instance_valid(nav) \
			or world.get_voxel_material(from_cell) == Catalog.BlockType.AIR or world.get_voxel_material(to_cell) == Catalog.BlockType.AIR:
		return false
	# This is the immediate voxel snapshot check, not A*'s partially rebuilt graph.
	return nav._can_step_snapshot(from_cell, to_cell, true)


static func allows_air_transition(body: CharacterBody3D, world: Node3D,
		nav: VoxelPathfinder, from_cell: Vector3i, to_cell: Vector3i, at_anchor: bool) -> bool:
	if at_anchor:
		return false
	var points: Array = body.get("_waypoints")
	var index := int(body.get("_waypoint_index"))
	if points.is_empty() or index < 0 or index >= points.size():
		return false
	var returning: bool = body.get("_returning_to_anchor") == true
	var original_to := to_cell
	if returning:
		# An occupied pallet can force a short retrace of the started riser.
		# The old destination is still a physical support, although A* blocks
		# it for transit. Removing either support must cancel this motor too.
		original_to = body.get("_return_support")
		if not is_instance_valid(world) or not is_instance_valid(nav) \
				or world.get_voxel_material(from_cell) == Catalog.BlockType.AIR or world.get_voxel_material(original_to) == Catalog.BlockType.AIR \
				or not nav._is_walkable_support(from_cell) or not nav._is_walkable_support(original_to):
			return false
		if from_cell != original_to and not nav._stair_connection_allowed(from_cell, original_to) and not nav.is_gap_jump(from_cell, original_to):
			return false
	elif not can_transition(world, nav, from_cell, to_cell):
		return false
	var start := nav.surface_position(from_cell)
	var finish := nav.surface_position(original_to)
	if not returning and not nav.is_stair(from_cell) and not nav.is_stair(original_to) \
			and not nav.is_gap_jump(from_cell, original_to) \
			and absf(start.y - finish.y) <= 0.01:
		return false
	var feet := world.to_local(body.global_position)
	var low := start.min(finish)
	var high := start.max(finish)
	for point: Vector3 in points:
		var local_point := world.to_local(point)
		low = low.min(local_point)
		high = high.max(local_point)
	var margin := Vector3(0.45, 0.20, 0.45) if nav.is_gap_jump(from_cell, original_to) else Vector3(0.35, 0.12, 0.35)
	low -= margin
	high += margin
	return AABB(low, high - low).has_point(feet)


static func tick_idle(body: CharacterBody3D, delta: float) -> void:
	body.velocity.x = 0.0
	body.velocity.z = 0.0
	body.velocity.y = minf(body.velocity.y, 0.0) + body.get_gravity().y * delta
	body.move_and_slide()


static func tick_falling(body: CharacterBody3D, delta: float) -> void:
	# No horizontal input, path query or upward motor while falling.
	tick_idle(body, delta)


static func advance_waypoints(body: CharacterBody3D, world: Node3D,
		nav: VoxelPathfinder, from_cell: Vector3i, to_cell: Vector3i,
		points: Array[Vector3], index: int, speed: float, delta: float) -> Dictionary:
	if points.is_empty() or index >= points.size():
		tick_idle(body, delta)
		return {"index": points.size(), "moving": false, "falling": false}
	var controlled_step := allows_air_transition(body, world, nav, from_cell, to_cell, false)
	if support_cell(body, world) == INVALID and not controlled_step:
		tick_falling(body, delta)
		return {"index": index, "moving": false, "falling": true}
	while index < points.size() - 1 and body.global_position.distance_to(points[index]) <= ARRIVAL_EPSILON:
		index += 1
	var difference := points[index] - body.global_position
	var desired := difference.limit_length(speed * delta) / maxf(delta, 0.000001)
	body.velocity.x = desired.x
	body.velocity.z = desired.z
	body.velocity.y += body.get_gravity().y * delta
	if controlled_step:
		# Existing A* riser waypoints are a bounded stair motor, never a generic
		# flight mode. Both supports/clearance are revalidated EVERY tick and the
		# capsule is still swept by Jolt; removing either support cancels the motor.
		body.velocity.y = desired.y
		if desired.y <= 0.0 and (body.is_on_floor() or support_cell(body, world) != INVALID):
			body.velocity.y = minf(desired.y, body.get_gravity().y * delta)
	body.move_and_slide()
	if body.global_position.distance_to(points[index]) <= ARRIVAL_EPSILON:
		# An elevated intermediate point can be airborne during a legal riser.
		# Finishing a segment always requires actual physical floor contact.
		if index < points.size() - 1 or body.is_on_floor():
			index += 1
	var unsupported := support_cell(body, world) == INVALID and not controlled_step
	return {"index": index, "moving": index < points.size(), "falling": unsupported}
