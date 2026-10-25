extends RefCounted
## Exact logical collision geometry for short melee segments. The caller has
## already checked reach and ordinary navigation. No physics-space/A* query.
const C = preload("res://scripts/economy/block_catalog.gd")

static func clear_segment(world: Node3D, start: Vector3, finish: Vector3) -> bool:
	if not is_instance_valid(world) or not start.is_finite() or not finish.is_finite(): return false
	var low := Vector3i(start.min(finish).floor())
	var high := Vector3i(start.max(finish).floor())
	var seen: Dictionary = {}
	# Reach is at most 1.6 m. Enumerating its small bounding grid catches thin
	# posts and corner crossings that a fixed 10 cm sample can skip.
	for y in range(low.y,high.y+1):
		for z in range(low.z,high.z+1):
			for x in range(low.x,high.x+1):
				var cell := Vector3i(x,y,z)
				if world.get_voxel_material(cell) == C.BlockType.AIR: continue
				var state: Dictionary = world.get_block_state(cell)
				var anchor: Vector3i = state.anchor
				if seen.has(anchor): continue
				seen[anchor] = true
				for box: AABB in world.get_cell_collision_boxes(cell):
					if box.has_point(start) or box.has_point(finish) or box.intersects_segment(start,finish) != null:
						return false
	return true
