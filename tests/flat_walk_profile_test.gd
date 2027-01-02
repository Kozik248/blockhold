extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Definition = preload("res://scripts/economy/block_definition.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const CUSTOM: C.BlockType = 42 as C.BlockType
var checks := 0
var failures := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _deck() -> BlockDefinition:
	var block := BlockDefinition.new()
	block.name = "AuthoredDeck"
	block.block_name = "Niski pomost testowy"
	block.block_id = CUSTOM
	block.nav_obstacle = false
	block.walk_surface_height = 0.15
	block.build_cost = {3:1}
	var body := StaticBody3D.new()
	body.name = "StaticBody3D"
	block.add_child(body)
	var footprint := CollisionShape3D.new()
	footprint.name = "CollisionShape3D"
	footprint.shape = BoxShape3D.new()
	footprint.shape.size = Vector3(3,1,1)
	footprint.position = Vector3(1.5,0.5,0.5)
	footprint.disabled = true
	footprint.set_meta("footprint",true)
	body.add_child(footprint)
	var deck := CollisionShape3D.new()
	deck.name = "DeckCollider"
	deck.shape = BoxShape3D.new()
	deck.shape.size = Vector3(3,0.15,1)
	deck.position = Vector3(1.5,0.075,0.5)
	body.add_child(deck)
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	visual.mesh = BoxMesh.new()
	visual.mesh.size = deck.shape.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.65,0.42,0.22)
	visual.mesh.material = material
	visual.position = deck.position
	block.add_child(visual)
	return block
func _pack(block: BlockDefinition) -> PackedScene:
	for child: Node in block.find_children("*","",true,false): child.owner = block
	var packed := PackedScene.new()
	_check(packed.pack(block) == OK,"authored flat deck packs as an ordinary prefab")
	return packed
func _validation() -> void:
	var block := _deck()
	var good := _pack(block)
	_check(not Definition.read_scene(good).has("error"),"validated collider supplies declared flat height")
	block.walk_surface_height = NAN
	_check(Definition.read_scene(_pack(block)).has("error"),"invalid walking height is rejected")
	block.walk_surface_height = 0.3
	_check(Definition.read_scene(_pack(block)).has("error"),"metadata cannot claim a floor above its actual collider")
	block.walk_surface_height = 0.15
	var obstacle := CollisionShape3D.new()
	obstacle.shape = BoxShape3D.new()
	obstacle.shape.size = Vector3(0.6,0.6,0.6)
	obstacle.position = Vector3(0.5,0.5,0.5)
	block.get_node("StaticBody3D").add_child(obstacle)
	_check(Definition.read_scene(_pack(block)).has("error"),"flat walking profile rejects obstruction inside the capsule corridor")
	obstacle.shape.size = Vector3(0.1,0.6,0.6)
	obstacle.position = Vector3(1.0,0.5,0.5)
	_check(Definition.read_scene(_pack(block)).has("error"),"thin obstruction between two valid anchors still blocks the swept walking corridor")
	obstacle.position = Vector3(1.5,0.5,0.05)
	obstacle.shape.size = Vector3(3,0.6,0.1)
	_check(not Definition.read_scene(_pack(block)).has("error"),"side rail outside the swept corridor remains a valid flat profile")
	block.free()
func _until(condition: Callable) -> bool:
	# Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
	var last_tick := Engine.get_physics_frames() + 10 * Engine.physics_ticks_per_second
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())
func _rotation(rotation: int) -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var ground := scene.get_node("Ground") as StaticBody3D
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	var block := _deck()
	var packed := _pack(block)
	block.free()
	var registry: Node = load(C.DEFAULT_CATALOG).instantiate()
	var scenes: Array[PackedScene] = registry.block_scenes.duplicate()
	registry.free()
	scenes.append(packed)
	_check(C.rebuild_registry(scenes),"custom flat profile joins legacy catalogue without ID renumbering")
	_check(is_equal_approx(C.walk_surface_height(C.BlockType.STOCKPILE),0.15) and is_equal_approx(C.walk_surface_height(C.BlockType.STONE),1.0),"stockpile and cube profiles keep legacy heights")
	world.voxels.fill(C.BlockType.AIR)
	world.block_states.clear()
	var anchor := Vector3i(8,1,8)
	world._register_block(anchor,CUSTOM,rotation,C.BlockType.WOOD_PLANK)
	var cells := world._footprint(anchor,CUSTOM,rotation)
	var axis := Vector3i.RIGHT if rotation % 2 == 0 else Vector3i.BACK
	cells.sort_custom(func(a: Vector3i,b: Vector3i): return Vector3(a).dot(Vector3(axis)) < Vector3(b).dot(Vector3(axis)))
	var first := cells[0] - axis
	var last: Vector3i = cells.back() + axis
	for cell: Vector3i in [first,last]:
		world._register_block(cell,C.BlockType.STONE,0,C.BlockType.STONE)
		world._register_block(cell-Vector3i.UP,C.BlockType.STONE,0,C.BlockType.STONE)
	Fixture.sync(world)
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var route := nav.find_path(first,last)
	_check(route.size() == 5 and cells.all(func(cell: Vector3i): return cell in route),"ordinary navigation crosses all deck cells over the unsupported gap")
	_check(cells.all(func(cell: Vector3i): return is_equal_approx(nav.surface_position(cell).y,1.15)),"every rotated deck cell uses physical top rather than reserved-cell ceiling")
	_check(not nav.find_siege_path(first,last).is_empty(),"siege navigation uses the same flat crossing")
	var solid_ids: Dictionary = {}
	for cell: Vector3i in cells: solid_ids[Integrity.index_of(cell)] = true
	for cell: Vector3i in [first,last,first-Vector3i.UP,last-Vector3i.UP]: solid_ids[Integrity.index_of(cell)] = true
	var walkable_ids := PackedInt32Array()
	for cell: Vector3i in route: walkable_ids.append(Integrity.index_of(cell))
	nav.begin_generated_rebuild(world.voxels,solid_ids,walkable_ids,{})
	nav.flush_updates()
	_check(is_equal_approx(nav.astar.get_point_position(Integrity.index_of(cells[1])).y,1.15),"time-sliced generated graph records authored deck height too")
	_check(nav.find_path(first,last).size() == 5,"generated graph preserves the complete flat crossing")
	var ceiling: Vector3i = cells[1] + Vector3i.UP
	world._register_block(ceiling,C.BlockType.STONE,0,C.BlockType.STONE)
	var edited: Array[Vector3i] = [ceiling]
	nav.update_cells(world.voxels,edited)
	nav.flush_updates()
	_check(nav.find_path(first,last).is_empty(),"low deck does not grant walking through a newly built ceiling")
	world.block_states.erase(ceiling)
	Fixture.set_cell(world,ceiling,C.BlockType.AIR)
	nav.update_cells(world.voxels,edited)
	nav.flush_updates()
	_check(nav.find_path(first,last).size() == 5,"local graph repair restores the same authored floor heights")
	Fixture.sync(world)
	var worker := world.get_workers()[0] as WorkerAI
	worker.reset_to(first)
	worker.move_speed = 3.0
	_check(worker.command_direct_move(last),"native mover accepts the entire custom crossing")
	_check(await _until(func(): return worker.current_cell in cells),"native mover reaches a real intermediate deck cell")
	_check(absf(world.to_local(worker.global_position).y - 1.15) < 0.05 and ground.collision_layer == 0,"native feet follow actual deck with the demonstrator floor disabled")
	var id := world.get_entity_id(worker)
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK,"flat deck and in-flight original move restore through normal Save/Load")
	ground.collision_layer = 0
	ground.get_node("CollisionShape3D").disabled = true
	worker = world.resolve_entity(id) as WorkerAI
	_check(await _until(func(): return worker.current_cell == last and not worker.is_moving),"restored native capsule completes original crossing without falling")
	_check(worker.command_direct_move(first) and await _until(func(): return worker.current_cell == first and not worker.is_moving),"native capsule crosses the same deck in the opposite direction")
	if DisplayServer.get_name() != "headless" and rotation == 0:
		root.size = Vector2i(1280,720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(9.5,1.0,8.5)),-45.0,-40.0,14.0,true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/flat-deck.png") == OK,"GPU captures deck geometry and real mover")
	scene.free()
	C.reload_defaults()
func _run() -> void:
	_validation()
	for rotation in range(4): await _rotation(rotation)
	print("%s: flat walking profiles (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
