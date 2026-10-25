extends SceneTree
## GPU smoke: --path . --audio-driver Dummy --script res://tests/art_render_test.gd
## Stały seed zapewnia porównywalne kadry; headless sprawdza ustawienia bez PNG.

const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _settle() -> void:
	# Pierwsze klatki rozgrzewają SSAO, cienie, sky i reprojekcję wolumetryczną.
	for frame in range(32):
		await process_frame


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(not image.is_empty(), "GPU viewport contains a rendered frame")
	var destination := "res://output/art-%s.png" % name
	_check(image.save_png(destination) == OK, "exported " + destination)
	# Kilka punktów sprawdza, że GPU nie zwróciło jednolitej pustej klatki.
	var background := image.get_pixel(8, 8)
	var center := image.get_pixel(image.get_width() / 2, image.get_height() / 2)
	_check(center != background, "island geometry differs from the sky background")
	print("GPU %s: objects=%d, draw_calls=%d, primitives=%d" % [name,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node3D = scene.get_node("VoxelWorldManager")
	world.set("preset", 7)
	world.set("island_seed", 12345)
	world.set("enable_controls", false)
	root.add_child(scene)
	while world.is_world_loading():
		await process_frame
	current_scene = scene
	scene.get_node("PlayerController").set_process_input(false)
	scene.get_node("PlayerController").set_physics_process(false)
	world.call("get_enemy_spawner").set("spawning_enabled", false)
	world.get_node("WorkerAI").set("autonomy_enabled", false)
	scene.get_node("HUD").hide()
	scene.get_node("MainHUD").hide()
	var environment: Environment = scene.get_node("WorldEnvironment").environment
	var sun: DirectionalLight3D = scene.get_node("Sun")
	var fog: FogVolume = scene.get_node("IslandLighting/VoidFog")
	_check(environment.ssao_enabled, "SSAO enabled for block corners")
	_check(environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "ACES tone mapper selected")
	_check(sun.shadow_enabled and sun.shadow_blur > 1.0 and sun.light_angular_distance > 0.0,
		"directional sunlight casts soft PCSS shadows")
	_check(environment.background_mode == Environment.BG_SKY
		and environment.sky.sky_material is ProceduralSkyMaterial, "procedural daytime sky configured")
	_check(environment.volumetric_fog_enabled and environment.volumetric_fog_density == 0.0,
		"local volume works without a global fog curtain")
	_check(fog.visible and fog.shape == RenderingServer.FOG_VOLUME_SHAPE_BOX,
		"floating island has one local box fog volume")
	var local_fog_center := world.to_local(fog.global_position)
	_check(is_equal_approx(local_fog_center.y + fog.size.y * 0.5, Integrity.SIZE_Y * 0.5),
		"fog upper boundary stops halfway up the voxel world")
	_check(fog.material is ShaderMaterial and fog.material.shader.get_mode() == Shader.MODE_FOG,
		"local fog uses its altitude falloff shader")
	_check(world.get("last_island_seed") == 12345, "render fixture uses reproducible procedural seed")
	var green_vertices := 0
	var palette_materials_use_srgb := true
	for record: Dictionary in world.get("_render_chunks").values():
		var terrain_mesh: ArrayMesh = record.mesh.mesh
		if terrain_mesh == null:
			continue
		for surface in range(terrain_mesh.get_surface_count()):
			var material := terrain_mesh.surface_get_material(surface) as StandardMaterial3D
			palette_materials_use_srgb = palette_materials_use_srgb and material.vertex_color_use_as_albedo \
				and material.vertex_color_is_srgb
			var arrays := terrain_mesh.surface_get_arrays(surface)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for color in colors:
				if absf(color.r - BlockCatalog.GREEN_LIGHT.r) < 0.01 \
					and absf(color.g - BlockCatalog.GREEN_LIGHT.g) < 0.01 \
					and absf(color.b - BlockCatalog.GREEN_LIGHT.b) < 0.01:
					green_vertices += 1
	_check(green_vertices > 100, "terrain mesh retains green grass colors")
	_check(palette_materials_use_srgb, "sRGB palette vertex colors are converted correctly by terrain materials")
	var rig: RTSCameraController = scene.get_node("CameraBase")
	rig.controls_enabled = false
	rig.max_zoom = 160.0
	rig.set_view(world.to_global(Vector3(Integrity.SIZE_X * 0.5,
		Integrity.SIZE_Y * 0.47, Integrity.SIZE_Z * 0.5)), 40.0, -30.0, 98.0, true)
	await _settle()
	await _capture("overview")
	# Widok spod wyspy pokazuje lokalną mgłę i przestrzeń pod masywną bryłą.
	rig.max_pitch_degrees = 60.0
	rig.set_view(world.to_global(Vector3(Integrity.SIZE_X * 0.5,
		Integrity.SIZE_Y * 0.30, Integrity.SIZE_Z * 0.5)), 225.0, 16.0, 88.0, true)
	await _settle()
	await _capture("underside")
	print("%s: island art render (%d checks, %d failures)." % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	scene.queue_free()
	current_scene = null
	await process_frame
	quit(0 if _failures == 0 else 1)
