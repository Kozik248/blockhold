extends "res://tests/extended_build_salvage_physics_test.gd"
const Validator = preload("res://scripts/system/save_state_validator.gd")
const BULK := 49 as C.BlockType
const SCENE := "res://scenes/fixtures/test_bulk_construction.tscn"
func _packed_cost(named: Dictionary, legacy: Dictionary = {}, block_id: int = 52) -> PackedScene:
	var node := load(SCENE).instantiate() as Node3D
	node.build_resource_cost = named
	node.block_id = block_id as C.BlockType
	if not legacy.is_empty(): node.build_cost = legacy
	var packed := PackedScene.new()
	var error := packed.pack(node)
	node.free()
	if error != OK: return null
	return packed
func _run() -> void:
	_check(C.register_scene(load(SCENE)) and C.build_materials(BULK).size() == 52, "authored 52-input construction registers through normal prefab API")
	_check(C.register_scene(_packed_cost({"stone":64},{},50)) and C.build_materials(50 as C.BlockType).size() == 64, "64 named construction inputs fit bounded maximum")
	_check(C.register_scene(_packed_cost({}, {0:64},51)) and C.build_materials(51 as C.BlockType).size() == 64, "legacy resource-key construction also supports explicit bound")
	_check(C.build_materials(BULK).size() == 52, "bounds checks leave authored mixed fixture unchanged")
	var revision: int = C.registry_revision
	for cost: Dictionary in [{"stone":65},{"stone":64,"wood_plank":1},{"stone":true},{"unknown":1}]:
		_check(not C.register_scene(_packed_cost(cost)) and C.registry_revision == revision and C.build_materials(BULK).size() == 52, "invalid construction cost rejects without replacing active prefab")
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var target := Vector3i(14,1,14)
	var plates: Array[Vector3i] = []
	for z in [2,5,8,11]:
		for x in [2,5,8,11]:
			var point := Vector3i(x,0,z)
			plates.append(point)
			world._register_block(point,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for index in range(52):
		var material: C.BlockType = C.BlockType.STONE if index < 40 else C.BlockType.WOOD_PLANK
		var body := world.deposit_resource(material,plates[index/4])
		if body != null: original_ids.append(body.resource_id)
	_check(original_ids.size() == 52, "fifty-two distinct physical ingredients are stocked")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	var id := world.get_entity_id(worker)
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,target,{"block":int(BULK),"rotation":0})).accepted == 1, "ordinary command places the mixed high-cost blueprint")
	var construction_id: int = world.get_blueprint_state(target).construction_id
	var manager := world.get_task_manager()
	var partial := await _until(func(): return not worker.current_task.is_empty() and worker.current_task.get("delivered",[]).size() >= 17 and worker.carried_material == C.BlockType.AIR,120.0)
	_check(partial and world.get_voxel_material(target) == C.BlockType.AIR, "native builder delivers beyond sixteen without early commit")
	var checkpoint := world.serialize()
	var present: Array[int] = []
	for item: Dictionary in checkpoint.debris:
		if item.resource_id in original_ids: present.append(item.resource_id)
	for actor: Dictionary in checkpoint.workers:
		if actor.get("carried_resource_id",0) in original_ids: present.append(actor.carried_resource_id)
	_check(present.size() == 52 and original_ids.all(func(value: int): return present.count(value) == 1), "partial escrow snapshot owns every original ingredient exactly once")
	_check(world.deserialize(checkpoint) == OK, "partial high-cost construction restores")
	worker = world.resolve_entity(id) as WorkerAI
	worker.move_speed = 8.0
	_check(await _until(func(): return world.get_voxel_material(target) == BULK,180.0), "restored native builder commits one fully paid construction")
	var receipt: Array = world.get_block_state(target).materials
	_check(receipt.size() == 52 and receipt.count(C.BlockType.STONE) == 40 and receipt.count(C.BlockType.WOOD_PLANK) == 12 and world.get_block_state(target).construction_id == construction_id, "completed block pins its exact mixed receipt and construction identity")
	var built := world.serialize()
	_check(built.construction_materials_version == 1 and built.debris.all(func(item: Dictionary): return item.resource_id not in original_ids), "new receipt format consumes all original inputs without hidden copies")
	for version: Variant in [true,0,2,"1",null]:
		var corrupt := built.duplicate(true)
		corrupt.construction_materials_version = version
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.resolve_entity(id) == worker, "unsupported receipt version rejects before teardown")
	var legacy := built.duplicate(true)
	legacy.erase("construction_materials_version")
	_check(world.deserialize(legacy) == ERR_FILE_CORRUPT and world.resolve_entity(id) == worker, "unversioned historical snapshots keep sixteen-item bound")
	var excessive := built.duplicate(true)
	for record: Dictionary in excessive.block_states:
		if record.anchor == target:
			record.materials.resize(65)
			record.materials.fill(C.BlockType.STONE)
			record.material_keys.resize(65)
			record.material_keys.fill("stone")
	_check(world.deserialize(excessive) == ERR_FILE_CORRUPT, "modern receipts still reject over 64 items")
	_check(world.deserialize(built) == OK and world.get_block_state(target).materials == receipt, "complete high-cost receipt restores exactly")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(target)),30,-40,15,true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/large-construction-receipt.png") == OK, "GPU captures actual paid extension construction")
	world.get_debris_pool().activations_per_frame = 0
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.DECONSTRUCT,target)).accepted == 1, "normal deconstruction accepts high-cost construction")
	_check(await _until(func(): return world.get_voxel_material(target) == C.BlockType.AIR,90.0), "native deconstruction removes exactly the funded object")
	var salvaged := world.serialize()
	var refunds: Array = salvaged.debris.filter(func(item: Dictionary): return item.material_id in [C.BlockType.STONE,C.BlockType.WOOD_PLANK])
	_check(refunds.size() == 52 and refunds.filter(func(item: Dictionary): return item.material_id == C.BlockType.STONE).size() == 40 and refunds.filter(func(item: Dictionary): return item.material_id == C.BlockType.WOOD_PLANK).size() == 12, "exhausted activation budget queues all 52 paid materials once")
	var refund_center := world.to_global(Vector3(target)+Vector3.ONE*0.5)
	_check(refunds.all(func(item: Dictionary): return absf(item.position.x-refund_center.x) <= 0.23 and absf(item.position.z-refund_center.z) <= 0.23 and item.position.y >= refund_center.y), "large refunds spawn in compact columns over the original support instead of outside the island")
	_check(refunds.all(func(item: Dictionary): return item.resource_id not in original_ids) and world.deserialize(salvaged) == OK, "budget-delayed mixed salvage restores without resurrecting spent input IDs")
	world.get_debris_pool().activations_per_frame = world.get_debris_pool().DEFAULT_ACTIVATIONS_PER_FRAME
	_check(await _until(func(): return world.get_debris_pool().pending_count() == 0,30.0), "restored deferred refunds activate under normal pool budget")
	var final := world.serialize()
	var final_ids: Array = final.debris.map(func(item: Dictionary): return item.resource_id)
	for actor: Dictionary in final.workers:
		if actor.get("carried_resource_id",0) > 0: final_ids.append(actor.carried_resource_id)
	_check(final_ids.size() == 52 and final_ids.all(func(value: int): return final_ids.count(value) == 1), "restored refund quantity and identities remain exact including any current hauler")
	scene.free()
	C.reload_defaults()
	print("%s: large construction receipts (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
