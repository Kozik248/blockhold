extends SceneTree
## Integration of editor-defined prefabs with build occupancy, A*, recipes and saves.
## --headless --path . --script res://tests/prefab_world_test.gd

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Definition = preload("res://scripts/economy/block_definition.gd")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Mesher = preload("res://scripts/world/voxel_chunk_mesher.gd")
const CUSTOM_STATION: Catalog.BlockType = Catalog.BlockType.CUSTOM
const CUSTOM_BRICK: Catalog.BlockType = 16 as Catalog.BlockType
const ALTERNATIVE_STATION: Catalog.BlockType = 17 as Catalog.BlockType
const CUSTOM_SHAPED_BRICK: Catalog.BlockType = 18 as Catalog.BlockType
const CUSTOM_WIDE_STATION: Catalog.BlockType = 19 as Catalog.BlockType
const UNKNOWN_BLOCK: Catalog.BlockType = 254 as Catalog.BlockType
const STATION := Vector3i(5, 1, 5)
const PROJECT := Vector3i(10, 1, 5)
var _checks := 0
var _failures := 0
var _station_scene: PackedScene
var _brick_scene: PackedScene
var _alternative_scene: PackedScene
var _shaped_scene: PackedScene
var _wide_scene: PackedScene


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	_station_scene = _make_prefab(CUSTOM_STATION, Vector3i.ONE, true)
	_brick_scene = _make_prefab(CUSTOM_BRICK, Vector3i(2, 1, 1), false)
	_check(Catalog.register_scene(_station_scene), "custom workstation registered from a PackedScene")
	_check(Catalog.register_scene(_brick_scene), "custom structural cuboid registered from a PackedScene")
	var alternative: Node = _station_scene.instantiate()
	alternative.block_id = ALTERNATIVE_STATION
	alternative.craft_inputs = {1: 1} # Another plank recipe requires ORE_CHUNK.
	_alternative_scene = PackedScene.new()
	_check(_alternative_scene.pack(alternative) == OK, "alternate editor-defined recipe packs")
	alternative.free()
	_check(Catalog.register_scene(_alternative_scene), "same output can have a different prefab recipe")
	_shaped_scene = _make_prefab(CUSTOM_SHAPED_BRICK, Vector3i(2, 1, 1), false, false)
	_check(Catalog.register_scene(_shaped_scene), "multi-cell baked structural prefab registers from scene geometry")
	_wide_scene = _make_prefab(CUSTOM_WIDE_STATION, Vector3i(3, 1, 1), true)
	_check(Catalog.register_scene(_wide_scene), "wide custom workstation registers without a fixed-ID footprint")
	await _test_preview_safety()
	await _test_build_and_persistence()
	_test_custom_dependencies()
	_test_alternative_recipes()
	_test_custom_production()
	_test_structural_overhang()
	_test_structural_chunk_seam()
	_test_structural_surface_batching()
	_test_pending_fragment_bounds()
	_test_wide_station_access()
	_test_natural_rock_independence()
	Catalog.reload_defaults()
	print("%s: prefab world (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _make_prefab(id: Catalog.BlockType, size: Vector3i, functional: bool, greedy: bool = true) -> PackedScene:
	var definition := Definition.new()
	definition.name = "EditorDefinedStation" if functional else "EditorDefinedBrick"
	definition.block_id = id
	definition.block_name = "Testowa stacja" if functional else "Testowa cegła"
	definition.is_functional_entity = functional
	definition.greedy_cube = not functional and greedy
	definition.nav_obstacle = functional
	definition.build_cost = {0: 2} if functional else {0: 1}
	if functional:
		definition.craft_inputs = {2: 1} # WOOD_LOG ResourceType -> one input.
		definition.craft_output = 3 # WOOD_PLANK ResourceType.
		definition.craft_output_count = 3
		definition.craft_seconds = 0.75
	var body := StaticBody3D.new()
	body.name = "Body"
	definition.add_child(body)
	body.owner = definition
	var footprint := CollisionShape3D.new()
	footprint.name = "CollisionShape3D"
	footprint.set_meta("footprint", true)
	footprint.disabled = true
	var shape := BoxShape3D.new()
	shape.size = Vector3(size)
	footprint.shape = shape
	footprint.position = Vector3(size) * 0.5
	body.add_child(footprint)
	footprint.owner = definition
	var collision := CollisionShape3D.new()
	collision.name = "PhysicalCollision"
	collision.shape = shape
	collision.position = footprint.position
	body.add_child(collision)
	collision.owner = definition
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.31, 0.17, 0.8)
	material.roughness = 0.9
	mesh.material = material
	visual.mesh = mesh
	visual.position = Vector3(size) * 0.5
	definition.add_child(visual)
	visual.owner = definition
	if functional:
		var probe := Node.new()
		probe.name = "BehaviorProbe"
		var behavior := GDScript.new()
		behavior.source_code = "extends Node\nfunc _ready() -> void:\n\tset_meta(\"ready_calls\", 1)\nfunc _process(_delta: float) -> void:\n\tset_meta(\"ticks\", int(get_meta(\"ticks\", 0)) + 1)\n"
		_check(behavior.reload() == OK, "prefab custom behavior compiles")
		probe.set_script(behavior)
		definition.add_child(probe)
		probe.owner = definition
	var scene := PackedScene.new()
	_check(scene.pack(definition) == OK, "editable prefab can be packed without entering SceneTree")
	definition.free()
	return scene


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	# The catalogue is optional in old scene fixtures. New authored scenes own
	# their exported scene list, so include custom definitions before _ready().
	var catalogue := scene.get_node_or_null("BlockCatalog")
	if catalogue != null:
		catalogue.block_scenes.append(_station_scene)
		catalogue.block_scenes.append(_brick_scene)
		catalogue.block_scenes.append(_alternative_scene)
		catalogue.block_scenes.append(_shaped_scene)
		catalogue.block_scenes.append(_wide_scene)
	var world: Node = scene.get_node("VoxelWorldManager")
	world.generate_on_ready = false
	world.enable_controls = false
	world.visual_feedback_enabled = false
	world.preset = 3
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	world.get_enemy_spawner().set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	for worker: Node in world.get_workers(false):
		worker.set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	for z in range(1, 15):
		for x in range(1, 15):
			world.voxels[I.index_of(Vector3i(x, 0, z))] = Catalog.BlockType.STONE
	world.base_cell = Vector3i(8, 0, 8)
	world.get_home_crystal().cell = world.base_cell
	world.get_home_crystal().reset_crystal(true)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world.get_node("WorkerAI").reset_to(Vector3i(3, 0, 5))
	return scene


func _test_preview_safety() -> void:
	var preview := Catalog.instantiate_preview(CUSTOM_STATION)
	_check(preview != null, "custom station has a scene-based preview")
	if preview == null:
		return
	root.add_child(preview)
	await process_frame
	var probe: Node = preview.find_child("BehaviorProbe", true, false)
	_check(probe != null and not probe.has_meta("ready_calls") and not probe.has_meta("ticks"),
		"preview custom behavior does not execute _ready or processing")
	var physics_disabled := true
	for node: Node in _descendants(preview):
		if node is CollisionObject3D:
			physics_disabled = physics_disabled and node.collision_layer == 0 and node.collision_mask == 0
		if node is CollisionShape3D:
			physics_disabled = physics_disabled and node.disabled
	_check(physics_disabled, "preview retains editable geometry but has no active collision")
	preview.free()


func _descendants(parent: Node) -> Array[Node]:
	var result: Array[Node] = []
	for node: Node in parent.get_children():
		result.append(node)
		result.append_array(_descendants(node))
	return result


func _test_build_and_persistence() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_check(world.place_blueprint(STATION, CUSTOM_STATION), "custom station blueprint validates scene footprint")
	await physics_frame
	var hit := _ray(world, STATION)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, 1.0),
		"planned prefab has no physical collision before commit")
	_check(not world.commit_build(STATION, [Catalog.BlockType.STONE]), "scene cost of two stones is enforced atomically")
	_check(world.commit_build(STATION, [Catalog.BlockType.STONE, Catalog.BlockType.STONE]), "custom station commits with exact declared cost")
	await physics_frame
	hit = _ray(world, STATION)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, 2.0),
		"live custom prefab supplies its own real Jolt collision")
	var entity: Node = world.get_functional_entity(STATION)
	_check(entity != null, "functional commit instantiates its PackedScene in the world")
	if entity != null:
		_check(entity.find_child("BehaviorProbe", true, false).get_meta("ready_calls", 0) == 1,
			"live functional prefab runs its authored behavior once")
	_check(world.get_voxel_material(STATION) == CUSTOM_STATION, "functional occupancy remains in voxel data")
	_check(not world.get_node("VoxelPathfinder").is_walkable(STATION), "custom workstation blocks A* surface walking")
	world.get_node("VoxelPathfinder").flush_updates(true)
	_check(not world.get_node("VoxelPathfinder").siege_astar.has_point(I.index_of(STATION)),
		"custom workstation also blocks siege support surfaces")
	_check(world.is_crafting_station(STATION), "custom recipe enables workstation behavior")
	_check(world.get_node("TaskManager").active_workstations.get(STATION, 0) == CUSTOM_STATION,
		"custom station participates in global registry")
	var baked: ArrayMesh = world._build_mesh(world.voxels)
	var no_duplicate_geometry := true
	for surface in range(baked.get_surface_count()):
		for vertex: Vector3 in baked.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			no_duplicate_geometry = no_duplicate_geometry and vertex.y <= 1.00001
	_check(no_duplicate_geometry, "functional prefab is excluded from chunk visual geometry")
	_check(world.place_blueprint(PROJECT, CUSTOM_BRICK), "saved structural blueprint retains its authored footprint")
	var saved: Dictionary = world.serialize()
	_check(preload("res://scripts/system/save_state_validator.gd").validate(saved) == OK,
		"custom scene IDs and workstation data are accepted by save validation")
	_check(saved.block_states[0].get("footprint_dimensions") == Vector3i.ONE \
			and saved.blueprint_states[0].get("footprint_dimensions") == Vector3i(2, 1, 1),
		"save pins both completed and planned prefab footprints to their block IDs")
	var changed_footprint: Dictionary = saved.duplicate(true)
	changed_footprint.block_states[0].footprint_dimensions = Vector3i(2, 1, 1)
	_check(preload("res://scripts/system/save_state_validator.gd").validate(changed_footprint) == ERR_FILE_CORRUPT,
		"save rejects a changed completed-prefab footprint before checking voxel coverage")
	var unchanged_entity_id := entity.get_instance_id() if entity != null else 0
	_check(world.deserialize(changed_footprint) == ERR_FILE_CORRUPT \
			and world.get_functional_entity(STATION).get_instance_id() == unchanged_entity_id \
			and world.voxels == saved.voxels and world.blueprints_voxels == saved.blueprints_voxels,
		"rejected footprint mismatch preserves current entities and voxel buffers")
	changed_footprint = saved.duplicate(true)
	changed_footprint.blueprint_states[0].footprint_dimensions = Vector3i.ONE
	_check(preload("res://scripts/system/save_state_validator.gd").validate(changed_footprint) == ERR_FILE_CORRUPT,
		"save also rejects a changed planned-prefab footprint")
	changed_footprint.blueprint_states[0].footprint_dimensions = Vector3(2, 1, 1)
	_check(preload("res://scripts/system/save_state_validator.gd").validate(changed_footprint) == ERR_FILE_CORRUPT,
		"footprint metadata must use the integer grid dimensions type")
	var legacy: Dictionary = saved.duplicate(true)
	for record: Dictionary in legacy.block_states + legacy.blueprint_states:
		record.erase("footprint_dimensions")
	_check(preload("res://scripts/system/save_state_validator.gd").validate(legacy) == OK,
		"legacy save records without footprint metadata remain accepted")
	var invalid: Dictionary = saved.duplicate(true)
	invalid.voxels[I.index_of(Vector3i(13, 1, 13))] = UNKNOWN_BLOCK
	_check(preload("res://scripts/system/save_state_validator.gd").validate(invalid) != OK,
		"unknown prefab ID fails validation before mutating the live world")
	var old_entity_id := entity.get_instance_id() if entity != null else 0
	_check(world.deserialize(saved) == OK, "custom functional prefab world survives load")
	for worker: Node in world.get_workers(false):
		worker.set_physics_process(false)
	world.get_home_crystal().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	entity = world.get_functional_entity(STATION)
	_check(entity != null and entity.get_instance_id() != old_entity_id,
		"load recreates functional scene instead of retaining stale handles")
	_check(world.get_node("FunctionalEntities").get_child_count() == 1,
		"load leaves exactly one functional instance, without duplication")
	await physics_frame
	hit = _ray(world, STATION)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, 2.0),
		"loaded functional scene restores physical collision before gameplay resumes")
	world.request_remove_voxel(STATION)
	world._physics_process(0.0)
	await physics_frame
	hit = _ray(world, STATION)
	_check(not hit.is_empty() and is_equal_approx(world.to_local(hit.position).y, 1.0),
		"mined prefab removes Jolt collision, exposing the floor")
	_check(world.get_functional_entity(STATION) == null, "mining retires functional scene")
	_check(not world.get_node("TaskManager").active_workstations.has(STATION),
		"mining removes custom workstation registration")
	_check(world.get_node("FunctionalEntities").get_child_count() == 0,
		"mining leaves no orphan visual/collision body")
	scene.free()


func _ray(world: Node3D, cell: Vector3i) -> Dictionary:
	var center := Vector3(cell) + Vector3.ONE * 0.5
	var query := PhysicsRayQueryParameters3D.create(world.to_global(center + Vector3.UP * 5.0),
		world.to_global(center + Vector3.DOWN * 5.0), 3)
	return world.get_world_3d().direct_space_state.intersect_ray(query)


func _test_custom_dependencies() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var paid: Array[int] = [Catalog.BlockType.STONE, Catalog.BlockType.STONE]
	world._register_block(STATION, CUSTOM_STATION, 0, Catalog.BlockType.STONE, paid)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	_check(world.place_blueprint(PROJECT, Catalog.BlockType.STAIRS), "plank blueprint can wait on a custom recipe")
	var log: Node = world.spawn_debris(Catalog.BlockType.WOOD_LOG, world.to_global(Vector3(3.5, 1.25, 5.5)))
	log.freeze = true
	log.sleeping = true
	var manager: Node = world.get_node("TaskManager")
	manager.get_next_task(Vector3i(3, 0, 5), 1001)
	var craft_jobs: Array[Dictionary] = []
	for task: Dictionary in manager.tasks:
		if task.type == Tasks.TaskType.CRAFT_PLANKS:
			craft_jobs.append(task)
	_check(craft_jobs.size() == 1 and craft_jobs[0].station_id == CUSTOM_STATION,
		"auto-crafting picks registered output recipe instead of fixed chopping ID")
	_check(Catalog.craft_output_count(CUSTOM_STATION) == 3
		and is_equal_approx(Catalog.craft_seconds(CUSTOM_STATION), 0.75),
		"custom production quantity and duration remain scene-authored")
	for poll in range(10):
		manager.get_next_task(Vector3i(3, 0, 5), 1100 + poll)
	var craft_count := 0
	for task: Dictionary in manager.tasks:
		if task.type == Tasks.TaskType.CRAFT_PLANKS:
			craft_count += 1
	_check(craft_count == 1, "custom recipe dependencies retain anti-spam accounting")
	scene.free()


func _test_structural_overhang() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var anchor := Vector3i(14, 1, 6) # x=14 supported; x=15 beyond the floor.
	_check(world.place_blueprint(anchor, CUSTOM_BRICK), "scene-defined two-cell block preserves ANY support")
	_check(world.commit_build(anchor, Catalog.BlockType.STONE), "scene-defined overhang commits without a node per brick")
	_check(world.get_voxel_material(anchor) == CUSTOM_BRICK
		and world.get_voxel_material(anchor + Vector3i.RIGHT) == CUSTOM_BRICK,
		"structural prefab occupies its complete collision-derived footprint")
	_check(world.get_functional_entity(anchor) == null, "structural prefab is baked and has no live entity")
	var detached: Array[Vector3i] = world.get_node("StructuralIntegrityManager").find_detached(world.voxels)
	_check(anchor not in detached and anchor + Vector3i.RIGHT not in detached,
		"six-neighbor integrity connects the unsupported half through the supported half")
	scene.free()


func _test_alternative_recipes() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var paid: Array[int] = [Catalog.BlockType.STONE, Catalog.BlockType.STONE]
	world._register_block(STATION, CUSTOM_STATION, 0, Catalog.BlockType.STONE, paid)
	world._register_block(Vector3i(9, 1, 5), ALTERNATIVE_STATION, 0, Catalog.BlockType.STONE, paid)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	_check(world.place_blueprint(PROJECT, Catalog.BlockType.STAIRS), "alternate production scenario accepts a plank blueprint")
	var log: Node = world.spawn_debris(Catalog.BlockType.WOOD_LOG, world.to_global(Vector3(3.5, 1.25, 5.5)))
	log.freeze = true
	log.sleeping = true
	var manager: Node = world.get_node("TaskManager")
	manager.get_next_task(Vector3i(3, 0, 5), 1001)
	var craft_jobs: Array[Dictionary] = []
	for task: Dictionary in manager.tasks:
		if task.type == Tasks.TaskType.CRAFT_PLANKS:
			craft_jobs.append(task)
	_check(craft_jobs.size() == 1 and craft_jobs[0].station_id == CUSTOM_STATION,
		"available farther recipe is selected when a nearer recipe lacks its input")
	scene.free()


func _test_custom_production() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var paid: Array[int] = [Catalog.BlockType.STONE, Catalog.BlockType.STONE]
	world._register_block(STATION, CUSTOM_STATION, 0, Catalog.BlockType.STONE, paid)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var log: Node = world.spawn_debris(Catalog.BlockType.WOOD_LOG, world.to_global(Vector3(3.5, 1.25, 5.5)))
	log.freeze = true
	log.sleeping = true
	var manager: Node = world.get_node("TaskManager")
	var id: int = manager.add_craft_task(STATION)
	_check(id >= 0, "manual production accepts a custom scene-defined recipe")
	var worker: Node = world.get_node("WorkerAI")
	worker.autonomy_enabled = true
	worker.move_speed = 12.0
	var working := false
	var work_ticks := 0
	var finished := false
	for frame in range(900):
		world._physics_process(0.0)
		worker._physics_process(1.0 / 60.0)
		if worker.state == WorkerAI.State.WORKING:
			working = true
		if working:
			work_ticks += 1
		if manager.tasks.all(func(task: Dictionary) -> bool: return task.id != id):
			finished = true
			break
	_check(working and finished, "worker autonomously fetches the input and completes custom production")
	_check(work_ticks >= 45 and work_ticks <= 48,
		"custom 0.75 second work duration controls the worker state machine")
	var planks := 0
	var logs := 0
	for body: Node in world.get_node("Debris").get_children():
		if not body.picked_up and not body.is_queued_for_deletion():
			planks += 1 if body.material_id == Catalog.BlockType.WOOD_PLANK else 0
			logs += 1 if body.material_id == Catalog.BlockType.WOOD_LOG else 0
	_check(planks == 3 and logs == 0, "custom recipe consumes one log and produces exactly three pooled planks")
	scene.free()


func _test_structural_chunk_seam() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var anchor := Vector3i(15, 1, 6)
	world.voxels[I.index_of(anchor + Vector3i.DOWN)] = Catalog.BlockType.STONE
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	_check(world.place_blueprint(anchor, CUSTOM_SHAPED_BRICK), "baked two-cell structural prefab can straddle chunk boundary")
	_check(world.commit_build(anchor, Catalog.BlockType.STONE), "baked structural prefab spanning chunks commits normally")
	var snapshot: PackedByteArray = world.voxels.duplicate()
	var rotations: Dictionary = world._snapshot_rotations(false)
	var definitions: Dictionary = world._snapshot_special_arrays()
	var first := Mesher.build(snapshot, rotations, definitions, Vector3i.ZERO, Vector3i(16, 16, 16))
	var second := Mesher.build(snapshot, rotations, definitions, Vector3i(16, 0, 0), Vector3i(32, 16, 16))
	var authored_first: Array[Dictionary] = []
	var authored_second: Array[Dictionary] = []
	for surface: Dictionary in first.surfaces:
		if surface.get("block_id", -1) == CUSTOM_SHAPED_BRICK:
			authored_first.append(surface)
	for surface: Dictionary in second.surfaces:
		if surface.get("block_id", -1) == CUSTOM_SHAPED_BRICK:
			authored_second.append(surface)
	var render_faces := Mesher._collision_faces(authored_first)
	_check(render_faces.size() == 36 and is_equal_approx(_area(render_faces), 10.0),
		"baked two-cell visual emits exactly one complete cuboid at its anchor")
	_check(authored_second.is_empty(), "neighbor chunk does not duplicate a baked prefab's second occupied cell")
	var baseline := snapshot.duplicate()
	baseline[I.index_of(anchor)] = Catalog.BlockType.AIR
	baseline[I.index_of(anchor + Vector3i.RIGHT)] = Catalog.BlockType.AIR
	var base_first := Mesher.build(baseline, rotations, definitions, Vector3i.ZERO, Vector3i(16, 16, 16))
	var base_second := Mesher.build(baseline, rotations, definitions, Vector3i(16, 0, 0), Vector3i(32, 16, 16))
	_check(first.faces.size() == base_first.faces.size() + 36
		and is_equal_approx(_area(first.faces) - _area(base_first.faces), 10.0),
		"anchor chunk emits the complete authored collision once, including across the seam")
	_check(second.faces == base_second.faces, "neighbor chunk does not duplicate authored collision")
	_check(world.get_functional_entity(anchor) == null, "baked structural geometry has no per-block SceneTree node")
	scene.free()


func _area(faces: PackedVector3Array) -> float:
	var area := 0.0
	for index in range(0, faces.size(), 3):
		area += (faces[index + 1] - faces[index]).cross(faces[index + 2] - faces[index]).length() * 0.5
	return area


func _test_pending_fragment_bounds() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var anchor := Vector3i(15, 1, 6)
	world.pending_voxels[I.index_of(anchor)] = CUSTOM_SHAPED_BRICK
	world.pending_voxels[I.index_of(anchor + Vector3i.RIGHT)] = CUSTOM_SHAPED_BRICK
	world._pending_rotations = {anchor: 0, anchor + Vector3i.RIGHT: 0}
	world._pending_salvage = {anchor: [Catalog.BlockType.STONE], anchor + Vector3i.RIGHT: []}
	var mesh: ArrayMesh = world._build_mesh(world.pending_voxels)
	_check(mesh.get_aabb().position.is_equal_approx(Vector3(anchor))
		and mesh.get_aabb().size.is_equal_approx(Vector3(2, 1, 1)),
		"detached baked prefab preview stays inside its two occupied voxel fragments")
	world.pending_voxels[I.index_of(anchor)] = Catalog.BlockType.AIR
	mesh = world._build_mesh(world.pending_voxels)
	_check(mesh.get_aabb().position.is_equal_approx(Vector3(anchor + Vector3i.RIGHT))
		and mesh.get_aabb().size.is_equal_approx(Vector3.ONE),
		"partially drained collapse preview does not repeat the full prefab beyond its last voxel")
	scene.free()


func _test_structural_surface_batching() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var anchors: Array[Vector3i] = [Vector3i(4, 1, 6), Vector3i(8, 1, 6)]
	for anchor: Vector3i in anchors:
		_check(world.place_blueprint(anchor, CUSTOM_SHAPED_BRICK) and world.commit_build(anchor, Catalog.BlockType.STONE),
			"same-material structural batching fixture commits a whole prefab")
	var rotations: Dictionary = world._snapshot_rotations(false)
	var definitions: Dictionary = world._snapshot_special_arrays()
	var result := Mesher.build(world.voxels, rotations, definitions, Vector3i.ZERO, Vector3i(16, 16, 16))
	var authored: Array[Dictionary] = []
	for surface: Dictionary in result.surfaces:
		if surface.get("block_id", -1) == CUSTOM_SHAPED_BRICK:
			authored.append(surface)
	_check(authored.size() == 1, "two baked prefabs sharing a material produce one authored chunk surface")
	var rendered := Mesher._collision_faces(authored)
	_check(rendered.size() == 72 and is_equal_approx(_area(rendered), 20.0),
		"batched source surface retains both complete non-greedy block geometries")
	var baseline: PackedByteArray = world.voxels.duplicate()
	for anchor: Vector3i in anchors:
		baseline[I.index_of(anchor)] = Catalog.BlockType.AIR
		baseline[I.index_of(anchor + Vector3i.RIGHT)] = Catalog.BlockType.AIR
	var reference := Mesher.build(baseline, rotations, definitions, Vector3i.ZERO, Vector3i(16, 16, 16))
	_check(result.faces.size() == reference.faces.size() + 72
		and is_equal_approx(_area(result.faces) - _area(reference.faces), 20.0),
		"render batching preserves exact physical collision for both blocks")
	scene.free()


func _test_wide_station_access() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var paid: Array[int] = [Catalog.BlockType.STONE, Catalog.BlockType.STONE]
	world._register_block(STATION, CUSTOM_WIDE_STATION, 0, Catalog.BlockType.STONE, paid)
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var stand := STATION + Vector3i(3, -1, 0)
	var worker: Node = world.get_node("WorkerAI")
	_check(worker.reset_to(stand), "worker can stand at the far end of a three-cell workstation")
	var manager: Node = world.get_node("TaskManager")
	var task_id: int = manager.add_craft_task(STATION + Vector3i.RIGHT * 2)
	_check(task_id >= 0, "clicking an interior workstation cell adds a production order")
	var task: Dictionary = {}
	for candidate: Dictionary in manager.tasks:
		if candidate.id == task_id:
			task = candidate
	_check(not task.is_empty() and task.target_cell == STATION,
		"multi-cell production resolves to the owning prefab anchor")
	_check(worker._in_reach(task, stand), "worker can service a wide workstation from its far end")
	_check(worker._find_approach(task, stand) == stand,
		"approach search includes the whole prefab perimeter instead of only its anchor")
	var mine := {"type": Tasks.TaskType.MINE, "target_cell": STATION}
	_check(worker._in_reach(mine, stand), "mining a multi-cell prefab also uses its reachable far end")
	scene.free()


func _test_natural_rock_independence() -> void:
	# ID2 predates prefabs and denotes both natural rock and the editable Small
	# Block. Replacing its definition must change only owned placed instances.
	var replacement := _make_prefab(Catalog.BlockType.STONE, Vector3i(2, 1, 1), false)
	var definition: Node = replacement.instantiate()
	definition.build_cost = {0: 2}
	replacement = PackedScene.new()
	_check(replacement.pack(definition) == OK, "modified ID2 scene packs with a larger footprint and two-stone cost")
	definition.free()
	var scenes: Array[PackedScene] = []
	for id: Catalog.BlockType in Catalog.buildable_ids():
		scenes.append(replacement if id == Catalog.BlockType.STONE else Catalog.get_scene(id))
	_check(Catalog.rebuild_registry(scenes), "catalogue atomically accepts an edited historical Small Block")
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var natural := Vector3i(6, 0, 6)
	var neighbor := natural + Vector3i.RIGHT
	var boxes: Array[AABB] = world.get_cell_collision_boxes(natural)
	_check(boxes.size() == 1 and boxes[0] == AABB(Vector3(natural), Vector3.ONE),
		"unowned natural ID2 rock keeps unit collision despite edited build geometry")
	_check(world.get_block_cells(natural) == [natural],
		"unowned natural ID2 rock keeps a one-cell removal footprint")
	var changed: Array[Vector3i] = []
	var mined: Array[Dictionary] = []
	world._remove_block(natural, changed, mined)
	_check(changed == [natural] and world.get_voxel_material(natural) == Catalog.BlockType.AIR
		and world.get_voxel_material(neighbor) == Catalog.BlockType.STONE,
		"mining natural rock removes only the requested voxel and preserves its neighbor")
	_check(mined.size() == 1 and mined[0].material == Catalog.BlockType.STONE,
		"natural rock salvages one stone instead of the edited two-stone construction recipe")
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	var second_natural := Vector3i(8, 0, 6)
	world.request_remove_voxel(second_natural)
	world._physics_process(0.0)
	_check(world.get_voxel_material(second_natural) == Catalog.BlockType.AIR
		and world.get_voxel_material(second_natural + Vector3i.RIGHT) == Catalog.BlockType.STONE,
		"public mining request also preserves adjacent natural ID2 voxels")
	var stones := 0
	for body: Node in world.get_node("Debris").get_children():
		if not body.picked_up and body.material_id == Catalog.BlockType.STONE:
			stones += 1
	_check(stones == 1, "public mining spawns exactly one pooled stone for natural rock")
	var anchor := Vector3i(10, 1, 10)
	_check(world.place_blueprint(anchor, Catalog.BlockType.STONE), "edited ID2 build definition remains placeable")
	_check(world.commit_build(anchor, [Catalog.BlockType.STONE, Catalog.BlockType.STONE]), "owned ID2 construction enforces its edited two-stone cost")
	boxes = world.get_cell_collision_boxes(anchor)
	_check(boxes.size() == 1 and boxes[0] == AABB(Vector3(anchor), Vector3(2, 1, 1)),
		"owned built ID2 instance uses the new larger collision geometry")
	_check(world.get_block_cells(anchor).size() == 2
		and world.get_block_state(anchor + Vector3i.RIGHT).anchor == anchor,
		"owned built ID2 instance retains the complete new footprint and ownership")
	scene.free()
	Catalog.reload_defaults()
