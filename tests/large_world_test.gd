extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Asymmetric world, real generation/edits and Forward+ visual captures.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const World = preload("res://scripts/world/voxel_world_manager.gd")
var _checks := 0
var _failures := 0
var _capture := false
var _metrics: Dictionary = {}


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _save(name: String) -> void:
	if _capture:
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/large-island-%s.png" % name) == OK,
			"rendered %s capture" % name)


func _area_and_exposure(mesh: ArrayMesh, data: PackedByteArray) -> Dictionary:
	var area := 0.0
	var exposed := true
	if mesh == null:
		return {"area": area, "exposed": exposed}
	for surface in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			area += (b - a).cross(c - a).length() * 0.5
			var normal := normals[indices[i]]
			var center := (a + b + c) / 3.0
			var inside := Vector3i((center - normal * 0.01).floor())
			var outside := Vector3i((center + normal * 0.01).floor())
			exposed = exposed and Integrity.contains(inside) and data[Integrity.index_of(inside)] != Catalog.BlockType.AIR \
				and (not Integrity.contains(outside) or data[Integrity.index_of(outside)] == Catalog.BlockType.AIR)
	return {"area": area, "exposed": exposed}


func _test_chunk_geometry() -> void:
	var world := World.new()
	var data := PackedByteArray()
	data.resize(Integrity.VOLUME)
	# Kostka przekracza granice chunków X16/Y16/Z32 jednocześnie.
	for x in range(15, 18):
		for y in range(15, 17):
			for z in range(31, 33):
				data[Integrity.index_of(Vector3i(x, y, z))] = Catalog.BlockType.STONE
	for cut in [false, true]:
		if cut:
			data[Integrity.index_of(Vector3i(16, 15, 31))] = Catalog.BlockType.AIR
		var expected_area := 34.0 if cut else 32.0
		var full := _area_and_exposure(world._build_mesh(data), data)
		_check(is_equal_approx(full.area, expected_area) and full.exposed, "full reference surface is correct after boundary cut=%s" % cut)
		var chunk_area := 0.0
		var all_exposed := true
		for x in [0, 16]:
			for y in [0, 16]:
				for z in [16, 32]:
					var from := Vector3i(x, y, z)
					var mesh := world._build_mesh(data, false, from, from + Vector3i(16, 16, 16))
					var result := _area_and_exposure(mesh, data)
					chunk_area += result.area
					all_exposed = all_exposed and result.exposed
		_check(is_equal_approx(chunk_area, expected_area), "chunk surfaces have no duplicate or missing boundary faces after cut=%s" % cut)
		_check(all_exposed, "each chunk face separates real solid and air after cut=%s" % cut)
	world.free()


func _run() -> void:
	root.size = Vector2i(1600, 1000)
	_check(Integrity.DIMENSIONS == Vector3i(128, 64, 128) and Integrity.VOLUME == 1048576,
		"world stores 128x64x128 cells (256 times the original 16cubed volume)")
	var unique := PackedByteArray()
	unique.resize(Integrity.VOLUME)
	var bijective := true
	for y in range(Integrity.SIZE_Y):
		for z in range(Integrity.SIZE_Z):
			for x in range(Integrity.SIZE_X):
				var cell := Vector3i(x, y, z)
				var id := Integrity.index_of(cell)
				bijective = bijective and unique[id] == 0 and Integrity.cell_of(id) == cell
				unique[id] = 1
	_check(bijective and not unique.has(0), "every cell has a unique reversible ID including the noncubic Y boundary")
	_test_chunk_geometry()
	for cell in [Vector3i(128, 0, 0), Vector3i(0, 64, 0), Vector3i(0, 0, 128), Vector3i(-1, 0, 0)]:
		_check(not Integrity.contains(cell), "independent axis bounds reject %s" % cell)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.island_seed = 12345
	world.enable_controls = false
	var start := Time.get_ticks_usec()
	root.add_child(scene)
	# A normal new game now amortizes its initial collider uploads. The test
	# verifies the fully playable world, not the temporary loading shell.
	while world.is_world_loading():
		await process_frame
	_metrics["scene_generation_ms"] = (Time.get_ticks_usec() - start) / 1000.0
	world.set_physics_process(false)
	for worker in world.get_workers():
		worker.autonomy_enabled = false
	_check(world.get_workers().size() == 4 and world.get_node("Debris").get_child_count() == 0,
		"normal new game starts with four civilians and no gifted physical resources")
	world.get_node("EnemySpawner").spawning_enabled = false
	scene.get_node("CameraBase").controls_enabled = false
	var solid := 0
	var ore := 0
	var low := Integrity.DIMENSIONS
	var high := Vector3i.ZERO
	var air_margins := true
	for id in range(Integrity.VOLUME):
		var cell := Integrity.cell_of(id)
		var material: Catalog.BlockType = world.voxels[id] as Catalog.BlockType
		if cell.x in [0, Integrity.SIZE_X - 1] or cell.y in [0, Integrity.SIZE_Y - 1] or cell.z in [0, Integrity.SIZE_Z - 1]:
			air_margins = air_margins and material == Catalog.BlockType.AIR
		if material == Catalog.BlockType.AIR:
			continue
		solid += 1
		ore += int(material == Catalog.BlockType.ORE)
		low = Vector3i(mini(low.x, cell.x), mini(low.y, cell.y), mini(low.z, cell.z))
		high = Vector3i(maxi(high.x, cell.x), maxi(high.y, cell.y), maxi(high.z, cell.z))
	_metrics["solid_voxels"] = solid
	_metrics["ore_voxels"] = ore
	_metrics["trees"] = world.get_node("Environment").get_child_count()
	_metrics["terrain_extent"] = str(high - low + Vector3i.ONE)
	_check(air_margins, "six outside layers remain absolute air")
	_check(solid > 40000 and high.x - low.x >= 90 and high.z - low.z >= 90 and high.y - low.y >= 32,
		"noise creates a large three-dimensional island rather than stretching the old model")
	_check(ore > 2000 and _metrics.trees > 200, "veins and independent trees scale with rock volume and surface area")
	_check(world.get_node("StructuralIntegrityManager").find_detached(world.voxels).is_empty(),
		"whole island remains face-connected to its explicit floating anchors")
	var base: Vector3i = world.base_cell
	_check(Vector2(base.x - Integrity.SIZE_X / 2, base.z - Integrity.SIZE_Z / 2).length() < 16 and base.y > 32,
		"base is placed near the monumental world's center on its upper surface")
	var nav: Node = world.get_node("VoxelPathfinder")
	var spawn: Vector3i = world.get_node("EnemySpawner").spawn_cell
	_check(spawn.distance_to(base) > 18 and not nav.find_path(spawn, base).is_empty(),
		"enemy spawn is far away and belongs to the reachable surface component")
	_metrics["navigation_points"] = nav.astar.get_point_count()
	_check(world._render_chunks.size() > 48 and world._render_chunks.size() <= 256
		and world.get_node("Chunk/MeshInstance3D").mesh == null, "island geometry uses bounded 16cubed meshes instead of a global rebuild")
	_metrics["nonempty_render_chunks"] = world._render_chunks.size()
	var camera: Node = scene.get_node("CameraBase")
	_check(camera._target_zoom >= Integrity.SIZE_X * 1.28 and camera._target_position.y >= base.y,
		"overview camera uses the larger island and starts above the terrain")
	# Verify the authored Forward+ environment profile as resource properties.
	# Headless display capability gating is tested separately by settings suites.
	scene.get_node("IslandLighting").apply_graphics_settings(
		{"ssao": true, "volumetric_fog": true}, {"ssao": true, "volumetric_fog": true})
	var environment: Environment = scene.get_node("WorldEnvironment").environment
	var sun: DirectionalLight3D = scene.get_node("Sun")
	var fog: FogVolume = scene.get_node("IslandLighting/VoidFog")
	_check(environment.ssao_enabled and environment.tonemap_mode == Environment.TONE_MAPPER_ACES and environment.sky != null,
		"environment has SSAO, ACES and procedural sky")
	_check(sun.shadow_enabled and sun.shadow_blur > 1 and sun.light_angular_distance > 0,
		"sun casts soft directional shadows")
	_check(environment.volumetric_fog_enabled and is_zero_approx(environment.volumetric_fog_density)
		and fog.visible and fog.size == Vector3(192, 64, 192), "fog occupies a local volume rather than hiding the upper island")
	_check(world.to_local(fog.global_position).y + fog.size.y * 0.5 == Integrity.SIZE_Y * 0.5,
		"local fog ends halfway up the world")
	scene.get_node("HUD").hide()
	scene.get_node("MainHUD").hide()
	await _save("overview")
	camera.set_view(world.to_global(Vector3(base) + Vector3(0.5, 0.0, 0.5)), 40, -57.5, 22, true)
	await _save("detail")
	camera.set_view(world.to_global(Vector3(Integrity.SIZE_X / 2, Integrity.SIZE_Y / 4, Integrity.SIZE_Z / 2)), 70, -12, 88, true)
	await _save("underside")
	# Real edit well beyond the old x/z16 boundary, measured before rebuilding.
	# The new noise has intentionally different relief; select real unanchored
	# core stone below the saved base instead of relying on the former seed's
	# hardcoded (38,22,32) material. Keep the edit beyond the old 64-wide map.
	var candidate := Vector3i(-1, -1, -1)
	for dz in range(-8, 9):
		for dx in range(-8, 9):
			for depth in range(4, 16):
				var cell := base + Vector3i(dx, -depth, dz)
				if candidate.x < 0 and (cell.x >= 64 or cell.z >= 64) \
						and world.get_voxel_material(cell) == Catalog.BlockType.STONE \
						and not world.island_anchors.has(cell):
					candidate = cell
	_check(world.get_voxel_material(candidate) > Catalog.BlockType.AIR and not world.island_anchors.has(candidate), "interior mine fixture exists beyond the old bounds")
	start = Time.get_ticks_usec()
	world.request_remove_voxel(candidate)
	world._physics_process(1.0 / 60.0)
	_metrics["single_mine_ms"] = (Time.get_ticks_usec() - start) / 1000.0
	_metrics["mine_updated_chunks"] = world.last_updated_render_chunks
	_check(world.get_voxel_material(candidate) == Catalog.BlockType.AIR and nav.last_update_cell_count <= 4,
		"large-world mining commits and keeps navigation updates local")
	_check(world.last_updated_render_chunks <= 4, "single-block edit rebuilds only its chunk and relevant face neighbors")
	# Cardinal neighbors now hold the four starting capsules; use the free
	# corner of the guaranteed flat3x3 so construction still checks occupancy.
	var cell := base + Vector3i.RIGHT + Vector3i.BACK + Vector3i.UP
	_check(world.place_blueprint(cell, Catalog.BlockType.STONE) and world.commit_build(cell), "blueprint can be built near the large-world base")
	_check(world.get_voxel_material(cell) == Catalog.BlockType.STONE and not world.has_blueprint(cell), "build commits solid geometry and retires its blueprint")
	world.preset = 2
	world._generate_demo()
	_check(not fog.visible and not environment.volumetric_fog_enabled and world.get_node("Environment").get_child_count() == 0,
		"historical demo disables island fog and clears its forest")
	scene.free()
	print("METRICS: " + JSON.stringify(_metrics))
	var output := FileAccess.open("res://output/large-world-metrics.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(_metrics, "\t"))
	output.close()
	print("%s: large world (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
