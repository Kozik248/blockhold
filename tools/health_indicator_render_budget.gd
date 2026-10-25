extends SceneTree
const Indicator = preload("res://scripts/ui/unit_health_indicator.gd")
const Rig = preload("res://scripts/system/humanoid_visual_rig.gd")
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	root.size = Vector2i(1280,800)
	var scene := Node3D.new()
	root.add_child(scene)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.12,0.16,0.21)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.6
	scene.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50,-25,0)
	light.light_energy = 1.3
	light.shadow_enabled = true
	scene.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24.0
	camera.position = Vector3(12,18,26)
	scene.add_child(camera)
	camera.look_at(Vector3(0,0.85,0))
	camera.current = true
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20,20)
	ground.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.32,0.38,0.37)
	ground.material_override = floor_material
	scene.add_child(ground)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var cases: Array[Dictionary] = []
	for kind: String in ["hidden","visible","visible","hidden"]:
		var holder := Node3D.new()
		scene.add_child(holder)
		var bodies: Array[MeshInstance3D] = []
		var rigs: Array[Node3D] = []
		var indicators: Array[MeshInstance3D] = []
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.28
		capsule.height = 1.7
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.12,0.7,0.4)
		for i in range(128):
			var body := MeshInstance3D.new()
			body.mesh = capsule
			body.material_override = material
			body.position = Vector3((i % 16 - 7.5)*1.2,0.85,(i / 16 - 3.5)*1.4)
			holder.add_child(body)
			bodies.append(body)
			if true:
				var rig := Rig.new()
				rig.configure(body,false)
				rigs.append(rig)
			var indicator := Indicator.new()
			body.add_child(indicator)
			indicator.configure(false)
			indicator.position.y = 1.20
			indicator.update_health(75,100)
			indicator.set_selected(kind == "visible")
			indicators.append(indicator)
		var cpu: Array[float] = []
		var gpu: Array[float] = []
		var animation: Array[float] = []
		for frame in range(150):
			var start := Time.get_ticks_usec()
			for i in range(128):
				var phase := (frame + i) * 0.10
				bodies[i].position.y = 0.85 + 0.065 * (0.5+0.5*sin(phase))
				rigs[i].pose(phase,false,0.0,false,false)
				indicators[i].update_health(75,100)
			var animation_ms := (Time.get_ticks_usec() - start) / 1000.0
			await process_frame
			await RenderingServer.frame_post_draw
			if frame >= 30:
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				animation.append(animation_ms)
		cpu.sort()
		gpu.sort()
		animation.sort()
		var result := {"health_indicators":kind,"instances":128,"samples":120,"warmup_frames":30,"cpu_render_ms_median":cpu[60],"gpu_render_ms_median":gpu[60],"animation_script_ms_median":animation[60],"gpu_timestamps_available":gpu[60]>0.0,
			"visible_primitives":RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			"visible_draw_calls":RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)}
		var uploads := 0
		for indicator in indicators: uploads += indicator.texture_changes
		result.health_texture_changes = uploads
		result.health_texture_payload_bytes = Indicator.cached_texture_bytes()
		result.cached_texture_count = Indicator.cached_texture_count()
		if uploads != 128:
			printerr("FAIL: unchanged health reassigned texture during the benchmark")
			quit(1)
			return
		cases.append(result)
		print(JSON.stringify(result))
		holder.free()
		await process_frame
	var report := {"godot":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"viewport":[root.size.x,root.size.y],"cpu":OS.get_processor_name(),"materials":"Shared body palette; shared immutable 64x8 texture/material/quad for equal bar pixels. Hidden/visible comparison with identical articulated units","order":"hidden,visible,visible,hidden","cases":cases,
		"measurement_docs":"https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-method-viewport-get-measured-render-time-gpu",
		"scope":"Standalone rendering/animation,128 unchanged health API calls per frame as a stress check; other CPU checks may run concurrently. Excludes navigation,Jolt,AI,world meshes and saves. No full-game FPS claim."}
	report.source_sha256 = {"res://scripts/system/humanoid_visual_rig.gd":FileAccess.get_sha256("res://scripts/system/humanoid_visual_rig.gd"),"res://scripts/ui/unit_health_indicator.gd":FileAccess.get_sha256("res://scripts/ui/unit_health_indicator.gd"),"res://tools/health_indicator_render_budget.gd":FileAccess.get_sha256("res://tools/health_indicator_render_budget.gd"),"res://project.godot":FileAccess.get_sha256("res://project.godot")}
	var file := FileAccess.open("res://output/health-indicator-render-metrics.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	scene.free()
	print("PASS: comparative health indicator render probe")
	quit()
