extends RefCounted
## Existing economy regressions require several material categories. Explicitly
## add real test pallets when their previous shared pallet cannot accept a type.
## This never changes production deposit semantics or the assertions under test.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const EXTRA_CELLS := [Vector3i(4, 0, 2), Vector3i(2, 0, 4),
	Vector3i(4, 0, 4), Vector3i(6, 0, 2), Vector3i(6, 0, 4), Vector3i(2, 0, 6)]


static func deposit(world: Node, material: Catalog.BlockType) -> Node:
	var body: Node = world.deposit_resource(material)
	if body != null:
		return body
	if not world.get_warehouse().is_active():
		return null
	for cell: Vector3i in EXTRA_CELLS:
		if world.get_voxel_material(cell) != Catalog.BlockType.STONE:
			continue
		if world.get_voxel_material(cell + Vector3i.UP) != Catalog.BlockType.AIR \
				or world.get_voxel_material(cell + Vector3i.UP * 2) != Catalog.BlockType.AIR:
			continue
		world._register_block(cell, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
		world._rebuild_static()
		var dirty: Array[Vector3i] = [cell]
		world.get_node("VoxelPathfinder").update_cells(world.voxels, dirty)
		body = world.deposit_resource(material, cell)
		if body != null:
			return body
	return null
