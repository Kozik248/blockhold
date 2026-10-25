extends SceneTree
## Independent terrain, structural support and surface-entity regression checks.
## --headless --path . --script res://tests/floating_island_test.gd

const World = preload("res://scripts/world/voxel_world_manager.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const Debris = preload("res://scripts/economy/debris_block.gd")
const Catalog = preload("res://scripts/economy/block_catalog.gd")
const SIZE_X := Integrity.SIZE_X
const SIZE_Y := Integrity.SIZE_Y
const SIZE_Z := Integrity.SIZE_Z
const SEEDS := [1, 2, 7, 17, 42, 100, 999, 12345, 16384, 65535,
	987654, 20260928, 2147483, 314159, 456789, 777777]
const NONE := Vector3i(-1, -1, -1)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Targeted scene verification is useful after a camera or input-fixture
	# correction; the default run retains every deterministic terrain seed.
	if not "--scene-only" in OS.get_cmdline_user_args():
		_test_generation()
		_test_surface_ore_controls()
	await _test_scene_integration()
	await _test_fallback_and_void()
	if _failures == 0:
		print("PASS: floating island regression suite (%d checks)." % _checks)
	else:
		printerr("FAIL: floating island regression suite: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _count(data: PackedByteArray, material: int = -1) -> int:
	var total := 0
	for value in data:
		if (material == -1 and value > Catalog.BlockType.AIR) or value == material:
			total += 1
	return total


func _sample(data: PackedByteArray, cell: Vector3i) -> int:
	return data[Integrity.index_of(cell)] if Integrity.contains(cell) else Catalog.BlockType.AIR


func _top(data: PackedByteArray, x: int, z: int) -> Vector3i:
	for y in range(SIZE_Y - 1, -1, -1):
		var cell := Vector3i(x, y, z)
		if _sample(data, cell) > Catalog.BlockType.AIR:
			return cell
	return NONE


func _connected_count(data: PackedByteArray) -> int:
	var first := NONE
	for y in range(SIZE_Y):
		for z in range(SIZE_Z):
			for x in range(SIZE_X):
				var cell := Vector3i(x, y, z)
				if first == NONE and _sample(data, cell) > Catalog.BlockType.AIR:
					first = cell
	if first == NONE:
		return 0
	var queue: Array[Vector3i] = [first]
	var visited := {first: true}
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for direction: Vector3i in Integrity.NEIGHBORS:
			var next := cell + direction
			if _sample(data, next) > Catalog.BlockType.AIR and not visited.has(next):
				visited[next] = true
				queue.append(next)
	return queue.size()


func _test_generation() -> void:
	var world: Node = World.new()
	world.generate_on_ready = false
	world.preset = 7
	var previous := PackedByteArray()
	for seed_value: int in SEEDS:
		print("SEED: %d" % seed_value)
		world.generate_island(seed_value)
		var data: PackedByteArray = world.voxels.duplicate()
		var anchors: Array[Vector3i] = world.island_anchors.duplicate()
		_check(data.size() == Integrity.VOLUME, "seed %d: complete 128 x 64 x 128 voxel data" % seed_value)
		if data.size() != Integrity.VOLUME:
			continue
		_check(world.last_island_seed == seed_value, "seed %d: actual seed recorded" % seed_value)
		_check(_count(data) > Integrity.VOLUME / 40 and _count(data) < (SIZE_X - 2) * (SIZE_Y - 2) * (SIZE_Z - 2),
			"seed %d: nontrivial floating body with exterior air" % seed_value)
		_check(_count(data, Catalog.BlockType.DIRT) > 0 and _count(data, Catalog.BlockType.STONE) > 0 and _count(data, Catalog.BlockType.ORE) > 0,
			"seed %d: soil, stone and ore all present" % seed_value)
		var margins_air := true
		var valid_materials := true
		var embedded_ore := 0
		var lowest := SIZE_Y
		var highest := -1
		var slices := PackedInt32Array()
		slices.resize(SIZE_Y)
		for y in range(SIZE_Y):
			for z in range(SIZE_Z):
				for x in range(SIZE_X):
					var cell := Vector3i(x, y, z)
					var value := _sample(data, cell)
					if x == 0 or x == SIZE_X - 1 or y == 0 or y == SIZE_Y - 1 or z == 0 or z == SIZE_Z - 1:
						margins_air = margins_air and value == Catalog.BlockType.AIR
					valid_materials = valid_materials and value >= Catalog.BlockType.AIR and value <= Catalog.BlockType.ORE
					if value > Catalog.BlockType.AIR:
						lowest = mini(lowest, y)
						highest = maxi(highest, y)
						slices[y] += 1
					if value == Catalog.BlockType.ORE:
						var surrounded := true
						for direction: Vector3i in Integrity.NEIGHBORS:
							surrounded = surrounded and _sample(data, cell + direction) > Catalog.BlockType.AIR
						embedded_ore += int(surrounded)
		_check(margins_air, "seed %d: all six outer margins stay air" % seed_value)
		_check(valid_materials, "seed %d: generator writes only natural material IDs 0..3" % seed_value)
		_check(embedded_ore > 0, "seed %d: deep veins remain embedded inside the island" % seed_value)
		_check(_connected_count(data) == _count(data), "seed %d: island is one face-connected component" % seed_value)
		var natural_roofs := true
		var surface_ore := 0
		for z in range(1, SIZE_Z - 1):
			for x in range(1, SIZE_X - 1):
				var top := _top(data, x, z)
				if top != NONE:
					natural_roofs = natural_roofs and _sample(data, top) in [Catalog.BlockType.DIRT, Catalog.BlockType.ORE]
					surface_ore += int(_sample(data, top) == Catalog.BlockType.ORE)
		_check(natural_roofs, "seed %d: surface columns end in soil or visible ore" % seed_value)
		_check(surface_ore > 0, "seed %d: surface outcroppings supplement the deep ore veins" % seed_value)
		_test_plateaus(world, seed_value)
		var upper_width := 0
		for y in range(floori(float(lowest + highest) / 2.0), highest + 1):
			upper_width = maxi(upper_width, slices[y])
		_check(highest - lowest >= SIZE_Y / 4 and slices[lowest] < upper_width,
			"seed %d: volumetric island tapers toward the lower tip" % seed_value)
		var anchors_valid := not anchors.is_empty() and anchors.size() < 16
		for anchor in anchors:
			anchors_valid = anchors_valid and _sample(data, anchor) > Catalog.BlockType.AIR and anchor.y > 0
		_check(anchors_valid, "seed %d: small internal anchor set exists above empty y=0" % seed_value)
		world.generate_island(seed_value)
		_check(world.voxels == data and world.island_anchors == anchors,
			"seed %d: repeated seed reproduces terrain and anchors exactly" % seed_value)
		if not previous.is_empty():
			_check(previous != data, "seed %d: distinct seed changes voxel terrain" % seed_value)
		previous = data
	world.free()


func _test_plateaus(world: Node, seed_value: int) -> void:
	var heights := PackedInt32Array()
	heights.resize(SIZE_X * SIZE_Z)
	heights.fill(-1)
	var levels: Dictionary = {}
	for z in range(1, SIZE_Z - 1):
		for x in range(1, SIZE_X - 1):
			var top: Vector3i = world._top_cell(x, z)
			if top.y >= SIZE_Y / 2 and world.get_voxel_material(top) == Catalog.BlockType.DIRT:
				heights[x + SIZE_X * z] = top.y
				levels[top.y] = true
	var flat_patches := 0
	var cliffs := 0
	for z in range(4, SIZE_Z - 4):
		for x in range(4, SIZE_X - 4):
			var height := heights[x + SIZE_X * z]
			if height < 0:
				continue
			var flat := true
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					if heights[x + dx + SIZE_X * (z + dz)] != height:
						flat = false
			for offset in [1, SIZE_X]:
				var neighbor := heights[x + SIZE_X * z + offset]
				cliffs += int(neighbor >= 0 and absi(neighbor - height) >= 3)
			flat_patches += int(flat)
	_check(flat_patches >= 20, "seed %d: broad upper plateaus contain many clear 7x7 building patches (%d)" % [seed_value, flat_patches])
	_check(levels.size() >= 3 and cliffs > 20, "seed %d: several plateau levels meet at multi-block cliffs" % seed_value)
	var base: Vector3i = world._find_base_site()
	_check(base.y >= SIZE_Y / 2, "seed %d: natural terraces provide an upper base without sculpting a fallback" % seed_value)


func _test_surface_ore_controls() -> void:
	# Synthetic columns force the top-boundary case that normal island noise
	# seldom reaches. No scene, collision or random natural relief is required.
	var world: Node = World.new()
	world.voxels.resize(Integrity.VOLUME)
	world.voxels.fill(Catalog.BlockType.AIR)
	world.last_island_seed = 12345
	var soil := Vector3i(10, 5, 10)
	var highest_soil := Vector3i(20, SIZE_Y - 2, 20)
	var stone := Vector3i(30, 5, 30)
	world.voxels[Integrity.index_of(soil)] = Catalog.BlockType.DIRT
	world.voxels[Integrity.index_of(highest_soil)] = Catalog.BlockType.DIRT
	world.voxels[Integrity.index_of(stone)] = Catalog.BlockType.STONE
	var before: PackedByteArray = world.voxels.duplicate()
	world.surface_ore_probability = 0.0
	world._generate_surface_ore()
	_check(world.voxels == before, "zero surface probability preserves all original terrain")
	world.surface_ore_probability = 1.0
	world._generate_surface_ore()
	_check(world.get_voxel_material(soil) == Catalog.BlockType.ORE and world.get_voxel_material(soil + Vector3i.UP) == Catalog.BlockType.ORE,
		"successful soil roll creates a supported two-voxel ore outcropping")
	_check(world.get_voxel_material(highest_soil) == Catalog.BlockType.ORE
		and world.get_voxel_material(highest_soil + Vector3i.UP) == Catalog.BlockType.AIR,
		"ore at y=SIZE_Y-2 never fills the absolute-air upper margin")
	_check(world.get_voxel_material(stone) == Catalog.BlockType.STONE and world.get_voxel_material(stone + Vector3i.UP) == Catalog.BlockType.AIR,
		"surface pass only replaces soil and does not decorate bare stone")
	before = world.voxels.duplicate()
	world._generate_surface_ore()
	_check(world.voxels == before, "rerunning the surface pass cannot grow existing ore columns")
	# A level ore tile would pass an equal-height check: base selection must
	# reject its material too, including ore under a neighboring worker spawn.
	world.voxels.fill(Catalog.BlockType.AIR)
	var center := Vector3i(SIZE_X / 2, 5, SIZE_Z / 2)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			world.voxels[Integrity.index_of(center + Vector3i(dx, 0, dz))] = Catalog.BlockType.DIRT
	_check(world._find_base_site() == center, "base scanner accepts a clear flat soil patch")
	world.voxels[Integrity.index_of(center + Vector3i.RIGHT)] = Catalog.BlockType.ORE
	_check(world._find_base_site() == NONE, "base scanner rejects level ore anywhere within its 3x3 patch")
	world.free()


func _fixture(seed_value: int = 12345, tree_chance: float = 0.05) -> Node:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 7
	world.island_seed = seed_value
	world.tree_probability = tree_chance
	world.enable_controls = false
	# Ten zestaw ręcznie krokuje integrację generatora bez pętli renderowania.
	# Asynchroniczne bariery i rzeczywiste ticki bada async_chunks_test.gd.
	world.threaded_chunk_updates = false
	root.add_child(scene)
	world.set_physics_process(false)
	for worker in world.get_workers():
		worker.set_physics_process(false)
	world.get_node("EnemySpawner").set_physics_process(false)
	scene.get_node("CameraBase").controls_enabled = false
	return scene


func _test_scene_integration() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var nav: Node = world.get_node("VoxelPathfinder")
	var integrity: Node = world.get_node("StructuralIntegrityManager")
	var worker: Node = world.get_node("WorkerAI")
	var crystal: Node = world.get_node("HomeCrystal")
	await physics_frame
	await physics_frame
	var base: Vector3i = world.base_cell
	_check(base.y > 0 and base.y < SIZE_Y - 2, "base lives above the air boundary and below the sky with headroom")
	var base_flat := true
	var base_clear := true
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell := base + Vector3i(dx, 0, dz)
			base_flat = base_flat and world.get_voxel_material(cell) == Catalog.BlockType.DIRT \
				and world.get_voxel_material(cell + Vector3i.UP) == Catalog.BlockType.AIR \
				and world.get_voxel_material(cell + Vector3i.UP * 2) == Catalog.BlockType.AIR
			base_clear = base_clear and world.tree_at(cell) == null
	_check(base_flat, "base scans a flat ore-free soil 3x3 patch with full actor headroom")
	_check(base_clear, "crystal and starting workers have a tree-free base patch")
	var trees_on_soil := true
	for tree in world.get_node("Environment").get_children():
		if tree is TreeEntity and tree.is_available():
			trees_on_soil = trees_on_soil and world.get_voxel_material(tree.cell) == Catalog.BlockType.DIRT \
				and _top(world.voxels, tree.cell.x, tree.cell.z) == tree.cell
	_check(trees_on_soil, "automatic trees stand only on soil and never on ore outcroppings")
	_check(crystal.cell == base and crystal.is_alive(), "HomeCrystal uses the computed surface support")
	_check(world.get_workers().size() == 4 and crystal.civilian_count() == 4,
		"real floating-island start provides four civilians")
	_check(world.get_node("Debris").get_child_count() == 0,
		"starting resources remain in natural terrain and trees instead of debug loot")
	_check(worker.is_alive() and nav.is_walkable(worker.current_cell)
		and worker.current_cell != base, "worker starts on a reachable independent surface cell")
	_check(not nav.find_path(worker.current_cell, base).is_empty(), "worker can walk from its spawn to the crystal")
	var camera: Node = scene.get_node("CameraBase")
	_check(camera._target_position.y >= base.y
		and scene.get_node("CameraBase/CameraElevation/Camera3D").global_position.y > base.y + 3,
		"camera orbit center follows the island surface and camera starts above it")
	var ground: StaticBody3D = scene.get_node("Ground")
	_check(not ground.visible and (ground.collision_layer == 0
		or ground.get_node("CollisionShape3D").disabled), "floating demo hides and disables the old infinite ground")
	_check(integrity.find_detached(world.voxels).is_empty(), "initial island is structurally connected to floating anchors")
	_test_detached_branch(world, integrity)
	_test_core_mining(world, integrity)
	await _test_tree_entity(world)
	scene.free()


func _test_detached_branch(world: Node, integrity: Node) -> void:
	var anchors: Array[Vector3i] = world.island_anchors
	if anchors.is_empty():
		_check(false, "detachment fixture requires an anchor")
		return
	var anchor := anchors[0]
	var bridge := anchor + Vector3i.UP
	var tip := anchor + Vector3i.UP * 2
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	data[Integrity.index_of(anchor)] = Catalog.BlockType.STONE
	data[Integrity.index_of(bridge)] = Catalog.BlockType.STONE
	data[Integrity.index_of(tip)] = Catalog.BlockType.STONE
	_check(integrity.find_detached(data).is_empty(), "floating anchor supports a face-connected artificial branch")
	data[Integrity.index_of(bridge)] = Catalog.BlockType.AIR
	var detached: Array[Vector3i] = integrity.find_detached(data)
	_check(detached.size() == 1 and detached[0] == tip,
		"severed branch detaches while the central floating anchor remains")
	data[Integrity.index_of(anchor)] = Catalog.BlockType.AIR
	_check(integrity.find_detached(data).has(tip), "floating support does not make arbitrary natural cells indestructible")


func _test_core_mining(world: Node, integrity: Node) -> void:
	var candidate := NONE
	for y in range(2, SIZE_Y - 2):
		for z in range(2, SIZE_Z - 2):
			for x in range(2, SIZE_X - 2):
				var cell := Vector3i(x, y, z)
				if candidate != NONE or world.island_anchors.has(cell) or world.get_voxel_material(cell) != Catalog.BlockType.STONE:
					continue
				var surrounded := true
				for direction: Vector3i in Integrity.NEIGHBORS:
					surrounded = surrounded and world.get_voxel_material(cell + direction) > Catalog.BlockType.AIR
				if surrounded:
					candidate = cell
	_check(candidate != NONE, "island has an ordinary interior stone voxel to mine")
	if candidate == NONE:
		return
	var before := _count(world.voxels)
	var loot_before: int = world.get_node("Debris").get_child_count()
	world.request_remove_voxel(candidate)
	world._physics_process(1.0 / 60.0)
	_check(world.get_voxel_material(candidate) == Catalog.BlockType.AIR and _count(world.voxels) == before - 1,
		"mining an interior block preserves the rest of the floating island")
	_check(integrity.find_detached(world.voxels).is_empty(), "mining retains BFS connectivity to the floating core")
	_check(world.get_node("Debris").get_child_count() == loot_before + 1,
		"mined stone creates exactly one physical resource")


func _test_fallback_and_void() -> void:
	# Las na każdym polu wymusza awaryjne wyznaczenie tarasu bazy.
	var scene := _fixture(42, 1.0)
	var world: Node = scene.get_node("VoxelWorldManager")
	var base: Vector3i = world.base_cell
	var clear := true
	for x in range(-1, 2):
		for z in range(-1, 2):
			var cell := base + Vector3i(x, 0, z)
			clear = clear and world.tree_at(cell) == null and world.get_voxel_material(cell) == Catalog.BlockType.DIRT
	_check(clear and world.get_node("WorkerAI").is_alive(), "base fallback clears only its flat terrace even in a dense forest")
	_check(not world.can_place_blueprint(Vector3i(4, 0, 4), Catalog.BlockType.STONE), "void y=0 cannot support a floating blueprint foundation")
	var ground: Node = scene.get_node("Ground")
	_check(ground.collision_mask == 0 and ground.get_node("CollisionShape3D").disabled,
		"old ground disables both broadphase filtering and its physical shape")
	var body: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(0.5, 3.0, 0.5)))
	var fell_below := false
	for frame in range(250):
		await physics_frame
		if not is_instance_valid(body):
			break
		fell_below = fell_below or body.global_position.y < -2.0
	_check(fell_below, "Jolt rubble falls through y=0 into the void outside the island")
	# Kill-Z returns the preallocated body to the pool instead of freeing it.
	_check(is_instance_valid(body) and not body.pool_active and body.freeze and body.collision_layer == 0,
		"void rubble reaches Kill-Z and returns its disabled body to the pool")
	world.preset = 6
	world._generate_demo()
	_check(ground.visible and not ground.get_node("CollisionShape3D").disabled,
		"returning to old sandbox restores its real ground")
	_check(world.get_node("Environment").get_child_count() == 0 and world._trees.is_empty(),
		"scenario reset clears trees, references and independent navigation masks")
	_check(world.get_node("VoxelPathfinder").is_walkable(Vector3i(8, 4, 8)),
		"old sandbox graph has no stale tree occupancy")
	scene.free()


func _test_tree_entity(world: Node) -> void:
	_check(world.has_node("Environment"), "surface trees have a separate Environment container")
	var candidate := NONE
	# Find a nearby free surface; the old 3..12 patch is now in the void.
	for z in range(world.base_cell.z + 5, world.base_cell.z - 6, -1):
		for x in range(world.base_cell.x + 5, world.base_cell.x - 6, -1):
			var cell := _top(world.voxels, x, z)
			if candidate == NONE and cell != NONE and world.tree_at(cell) == null \
					and world.get_voxel_material(cell) == Catalog.BlockType.DIRT \
					and Vector2(cell.x - world.base_cell.x, cell.z - world.base_cell.z).length() > 2.5:
				candidate = cell
	_check(candidate != NONE, "natural soil away from the base is available for an independent tree")
	if candidate == NONE:
		return
	var original: PackedByteArray = world.voxels.duplicate()
	var tree: Node3D = world.spawn_tree(candidate)
	_check(is_instance_valid(tree), "spawn_tree creates a real scene entity on soil")
	if tree == null:
		return
	_check(tree.get_parent() == world.get_node("Environment") and world.tree_at(candidate) == tree,
		"tree belongs to Environment and is indexed by its surface support")
	_check(world.voxels == original and world.get_voxel_material(candidate + Vector3i.UP) == Catalog.BlockType.AIR,
		"tree trunk and crown never become voxel materials")
	_check(not world.get_node("VoxelPathfinder").is_walkable(candidate),
		"tree trunk masks navigation without changing solid voxel data")
	_check(not world.can_place_blueprint(candidate + Vector3i.UP, Catalog.BlockType.STONE),
		"blueprints cannot materialize inside a standing tree")
	await physics_frame
	await physics_frame
	# The monumental overview includes cliffs and hundreds of other trees.
	# Frame the specific fixture from almost directly above so a ray cannot
	# legitimately hit a neighboring terrace/tree before this target.
	world.get_node("../CameraBase").set_view(tree.global_position + Vector3.UP * 1.7,
		45.0, -85.0, 8.0, true)
	world.get_node("../HUD").hide()
	world.get_node("../MainHUD").hide()
	var camera := root.get_camera_3d()
	var screen: Vector2 = camera.unproject_position(tree.global_position + Vector3.UP * 1.7)
	_check(world.pick_tree(screen) == tree, "real physics ray picks the tree scene instead of underlying soil")
	var player: Node = world.get_node("../PlayerController")
	var manager: Node = world.get_node("TaskManager")
	world.enable_controls = true
	player.set_mode(PlayerController.Mode.MINE)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen
	player._unhandled_input(click)
	player._physics_process(1.0 / 60.0)
	world.enable_controls = false
	var chop_count := 0
	var chop_id := -1
	var mine_count := 0
	for task: Dictionary in manager.tasks:
		if task.type == Tasks.TaskType.CHOP_TREE and task.target_cell == candidate:
			chop_count += 1
			chop_id = task.id
		if task.type == Tasks.TaskType.MINE and task.target_cell == candidate:
			mine_count += 1
	_check(chop_count == 1 and mine_count == 0, "Mine tool click creates CHOP_TREE and leaves support unmined")
	_check(manager.add_chop_task(tree) == chop_id, "duplicate tree requests reuse the one CHOP_TREE task")
	var debris_root: Node = world.get_node("Debris")
	var before := debris_root.get_child_count()
	_check(tree.chop(), "an available tree can complete one chop")
	_check(not tree.chop(), "repeated chop in the same frame cannot duplicate rewards")
	_check(debris_root.get_child_count() == before + 3, "one tree creates exactly three physical logs")
	var logs_valid := true
	for index in range(before, debris_root.get_child_count()):
		var body: Node = debris_root.get_child(index)
		logs_valid = logs_valid and body is RigidBody3D and body.material_id == Catalog.BlockType.WOOD_LOG \
			and body.resource_type == Debris.ResourceType.WOOD_LOG and not body.stored \
			and not body.sleeping and body.collision_layer != 0
	_check(logs_valid, "logs carry WOOD_LOG type and start as live dynamic bodies")
	_check(world.voxels == original and world.tree_at(candidate) == null,
		"chopping removes the entity while preserving the island")
	_check(world.get_node("VoxelPathfinder").is_walkable(candidate),
		"chopping immediately restores traversal of the old trunk cell")
	var stale := false
	for task: Dictionary in manager.tasks:
		stale = stale or task.type == Tasks.TaskType.CHOP_TREE and task.target_cell == candidate
	_check(not stale, "finished tree task is removed synchronously")
	await process_frame
	var replacement: Node3D = world.spawn_tree(candidate)
	_check(is_instance_valid(replacement), "tree can be placed again after the previous entity is freed")
	if replacement == null:
		return
	manager.add_chop_task(replacement)
	before = debris_root.get_child_count()
	world.request_remove_voxel(candidate)
	world._physics_process(1.0 / 60.0)
	_check(world.tree_at(candidate) == null and not replacement.is_available(),
		"mining the supporting soil invalidates the tree in the same transaction")
	_check(debris_root.get_child_count() == before,
		"removing soil under a tree produces neither fake stone nor free wood logs")
	stale = false
	for task: Dictionary in manager.tasks:
		stale = stale or task.type == Tasks.TaskType.CHOP_TREE and task.target_cell == candidate
	_check(not stale, "support loss removes the pending tree reservation")
