extends SceneTree
## GPU regression: run WITHOUT --headless, with --audio-driver Dummy.
## Renders authored prefab geometry, then checks the asynchronous HUD lifecycle.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Hud = preload("res://scripts/ui/main_hud.gd")
const STUDIO_SCENE := "res://scenes/block_icon_studio.tscn"
const CATEGORIES := ["Kamień", "Drewno", "Funkcjonalne"]

class SideEffect extends Node3D:
	static var entered := 0
	static var readied := 0
	static var ticks := 0

	func _enter_tree() -> void:
		entered += 1

	func _ready() -> void:
		readied += 1

	func _physics_process(_delta: float) -> void:
		ticks += 1

	func on_timeout() -> void:
		ticks += 1

var _checks := 0
var _failures := 0
var _completed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _watchdog() -> void:
	await create_timer(40.0).timeout
	if not _completed:
		printerr("FAIL: block icon test timed out before completing (likely an unresolved render/cancellation await)")
		quit(1)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("FAIL: block_icon_render_test requires actual GPU rendering; omit --headless")
		quit(1)
		return
	_watchdog()
	root.size = Vector2i(1280, 800)
	_check(Catalog.reload_defaults(), "authored prefabs load before icon tests")
	_check(Catalog.buildable_ids().size() == 15, "GPU regression covers fifteen exposed buildable prefabs including Loom, Workbench, Furnace and Anvil")
	var packed := load(STUDIO_SCENE) as PackedScene
	_check(packed != null, "the reusable icon studio scene loads")
	if packed == null:
		quit(1)
		return
	var studio := packed.instantiate()
	root.add_child(studio)
	await _test_authored_icons(studio)
	await _test_concurrent_requests_and_sanitization(studio)
	studio.free()
	await _test_cancellation(packed)
	await _test_hud_icons()
	_completed = true
	print("%s: GPU block icons (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _viewport(studio: Node) -> SubViewport:
	if studio is SubViewport:
		return studio as SubViewport
	var matches := studio.find_children("*", "SubViewport", true, false)
	return matches[0] as SubViewport if not matches.is_empty() else null


func _icon_stats(image: Image) -> Dictionary:
	var minimum := Vector2i(image.get_width(), image.get_height())
	var maximum := Vector2i(-1, -1)
	var opaque := 0
	var colors: Dictionary = {}
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.05:
				opaque += 1
				minimum = minimum.min(Vector2i(x, y))
				maximum = maximum.max(Vector2i(x, y))
				colors[pixel.to_rgba32()] = true
	var size := maximum - minimum + Vector2i.ONE if opaque > 0 else Vector2i.ZERO
	return {"minimum": minimum, "maximum": maximum, "size": size, "opaque": opaque, "colors": colors.size()}


func _check_image(texture: Texture2D, label: String) -> Dictionary:
	_check(texture is ImageTexture, label + " is an independent image snapshot")
	if texture == null:
		_check(false, label + " produced a texture")
		return {}
	var image := texture.get_image()
	_check(image != null and not image.is_empty(), label + " contains GPU pixels")
	if image == null or image.is_empty():
		return {}
	_check(image.get_size() == Vector2i(256, 256), label + " uses the requested 256-pixel icon size")
	var corners_transparent := true
	for corner: Vector2i in [Vector2i.ZERO, Vector2i(255, 0), Vector2i(0, 255), Vector2i(255, 255)]:
		corners_transparent = corners_transparent and image.get_pixelv(corner).a == 0.0
	_check(corners_transparent, label + " retains a transparent background in all four corners")
	var stats := _icon_stats(image)
	_check(stats.opaque > 800 and stats.colors > 8, label + " has substantial visible shaded geometry")
	_check(stats.minimum.x >= 8 and stats.minimum.y >= 8 and stats.maximum.x <= 247 and stats.maximum.y <= 247,
		label + " fits wholly inside the icon with breathing room")
	var center: Vector2 = Vector2(stats.minimum + stats.maximum) * 0.5
	_check(center.distance_to(Vector2(127.5, 127.5)) < 30.0, label + " frames the visible meshes near the icon center")
	return stats


func _test_authored_icons(studio: Node) -> void:
	var viewport := _viewport(studio)
	_check(viewport != null, "studio owns a dedicated render viewport")
	if viewport == null:
		return
	_check(viewport.size == Vector2i(256, 256) and viewport.transparent_bg and viewport.own_world_3d,
		"studio isolates a 256-pixel transparent World3D")
	_check(viewport.find_world_3d() != root.find_world_3d(), "the icon viewport does not share the game's World3D")
	var textures: Dictionary = {}
	var images: Dictionary = {}
	var stats_by_id: Dictionary = {}
	DirAccess.make_dir_recursive_absolute("res://.godot/icon-test")
	for block_type: Catalog.BlockType in Catalog.buildable_ids():
		var texture: Texture2D = await studio.call("generate_icon", Catalog.get_scene(block_type))
		textures[block_type] = texture
		stats_by_id[block_type] = _check_image(texture, "prefab %d (%s)" % [block_type, Catalog.display_name(block_type)])
		if texture != null:
			images[block_type] = texture.get_image().get_data()
			_check(texture.get_image().save_png("res://.godot/icon-test/prefab-%d.png" % block_type) == OK,
				"prefab %d snapshot exports for visual review" % block_type)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "prefab %d disables rendering after capture" % block_type)
	for block_type: Catalog.BlockType in textures:
		var texture: Texture2D = textures[block_type]
		if texture != null:
			_check(texture.get_image().get_data() == images[block_type],
				"prefab %d pixels remain unchanged after subsequent prefabs render" % block_type)
		var cached: Texture2D = await studio.call("generate_icon", Catalog.get_scene(block_type))
		_check(cached == texture, "prefab %d requests reuse the exact cached texture" % block_type)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"prefab %d cache hit schedules no viewport render" % block_type)
	var small: Dictionary = stats_by_id[Catalog.BlockType.STONE]
	var brick: Dictionary = stats_by_id[Catalog.BlockType.LARGE_BLOCK]
	var stockpile: Dictionary = stats_by_id[Catalog.BlockType.STOCKPILE]
	if not small.is_empty() and not brick.is_empty() and not stockpile.is_empty():
		var small_ratio := float(small.size.x) / float(small.size.y)
		var brick_ratio := float(brick.size.x) / float(brick.size.y)
		var stockpile_ratio := float(stockpile.size.x) / float(stockpile.size.y)
		_check(brick_ratio > small_ratio + 0.08, "long brick retains an elongated silhouette relative to the small cube")
		_check(stockpile_ratio > small_ratio + 0.15, "flat stockpile retains its shallow silhouette rather than becoming a cube")
		_check(images[Catalog.BlockType.STONE] != images[Catalog.BlockType.LARGE_BLOCK]
			and images[Catalog.BlockType.STOCKPILE] != images[Catalog.BlockType.LARGE_BLOCK],
			"distinct authored models have distinct rendered icons")
		print("GPU silhouettes: cube=%s brick=%s stockpile=%s" % [small.size, brick.size, stockpile.size])


func _capture_request(studio: Node, scene: PackedScene, results: Dictionary, key: String) -> void:
	var texture: Texture2D = await studio.call("generate_icon", scene)
	results[key] = texture


func _wait_results(results: Dictionary, count: int, label: String) -> void:
	var started := Time.get_ticks_msec()
	while results.size() < count and Time.get_ticks_msec() - started < 60000:
		await process_frame
	_check(results.size() == count, label + " completes every queued request")


func _test_concurrent_requests_and_sanitization(studio: Node) -> void:
	var source := _behavior_scene()
	var alternate := _simple_scene()
	var results: Dictionary = {}
	_capture_request(studio, source, results, "first")
	_capture_request(studio, source, results, "duplicate")
	_capture_request(studio, alternate, results, "different")
	var viewport := _viewport(studio)
	var container := viewport.get_node_or_null("BlockContainer")
	_check(container != null and container.get_child_count() > 0, "the first asynchronous request installs visual geometry before awaiting drawing")
	if container != null:
		_check(_safe_visual_tree(container), "studio excludes prefab scripts, groups, physics, timers, particles, audio and lights")
		var cameras := viewport.find_children("*", "Camera3D", true, false)
		if not cameras.is_empty():
			_check(_projected_meshes_fit(container, cameras[0] as Camera3D), "nested offset, rotated and scaled visual bounds fit the camera")
	await _wait_results(results, 3, "concurrent distinct and duplicate generation")
	if results.size() != 3:
		return
	_check(results.first == results["duplicate"], "concurrent requests for one PackedScene share the same cached snapshot")
	_check(results.first != results.different, "concurrent different sources receive their own texture")
	_check_image(results.first, "nested behavior fixture")
	_check_image(results.different, "alternate concurrent fixture")
	_check(SideEffect.entered == 0 and SideEffect.readied == 0 and SideEffect.ticks == 0,
		"source behavior never enters, readies, ticks or handles timer callbacks")
	_check(get_nodes_in_group("live_icon_fixture").is_empty(), "source gameplay groups never register in the scene tree")
	var original := source.instantiate()
	var authored := original.get_node("NestedVisual/Detail") as MeshInstance3D
	var material := authored.mesh.surface_get_material(0) as StandardMaterial3D
	_check(material.albedo_color.is_equal_approx(Color(0.8, 0.25, 0.1)) and is_equal_approx(material.metallic, 0.4)
		and authored.material_override == null, "rendering retains shared authored materials and source node settings")
	original.free()
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "concurrent queue leaves the studio idle after capture")


func _safe_visual_tree(node: Node) -> bool:
	if node.get_script() != null or not node.get_groups().is_empty():
		return false
	if node is CollisionObject3D or node is CollisionShape3D or node is Timer or node is AnimationPlayer \
		or node is CPUParticles3D or node is GPUParticles3D or node is AudioStreamPlayer3D or node is Light3D:
		return false
	for child: Node in node.get_children():
		if not _safe_visual_tree(child):
			return false
	return true


func _projected_meshes_fit(node: Node, camera: Camera3D) -> bool:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh := node as MeshInstance3D
		var bounds := mesh.mesh.get_aabb()
		for x in range(2):
			for y in range(2):
				for z in range(2):
					var point := mesh.global_transform * (bounds.position + bounds.size * Vector3(x, y, z))
					var projected := camera.unproject_position(point)
					if camera.is_position_behind(point) or not Rect2(8, 8, 240, 240).has_point(projected):
						return false
	for child: Node in node.get_children():
		if not _projected_meshes_fit(child, camera):
			return false
	return true


func _behavior_scene() -> PackedScene:
	var source := Node3D.new()
	source.name = "OffsetBehaviorPrefab"
	source.position = Vector3(30, 15, -25)
	var nested := SideEffect.new()
	nested.name = "NestedVisual"
	nested.position = Vector3(-8, 3, 5)
	nested.rotation = Vector3(0.2, 0.6, 0.0)
	nested.scale = Vector3(1.1, 0.8, 1.3)
	nested.process_mode = Node.PROCESS_MODE_ALWAYS
	nested.add_to_group("live_icon_fixture", true)
	_add_owned(source, nested, source)
	var mesh := MeshInstance3D.new()
	mesh.name = "Detail"
	mesh.position = Vector3(2, 1, -1)
	var primitive := BoxMesh.new()
	primitive.size = Vector3(3.5, 0.7, 1.4)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.8, 0.25, 0.1)
	material.metallic = 0.4
	primitive.material = material
	mesh.mesh = primitive
	_add_owned(nested, mesh, source)
	var second := MeshInstance3D.new()
	second.name = "UpperDetail"
	second.position = Vector3(0.7, 2.6, 0.4)
	second.mesh = BoxMesh.new()
	(second.mesh as BoxMesh).size = Vector3(0.6, 1.5, 0.8)
	(second.mesh as BoxMesh).material = material
	_add_owned(nested, second, source)
	var body := RigidBody3D.new()
	body.name = "LiveBody"
	_add_owned(nested, body, source)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	_add_owned(body, shape, source)
	var area := Area3D.new()
	area.name = "LiveArea"
	_add_owned(nested, area, source)
	var timer := Timer.new()
	timer.name = "BehaviorTimer"
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.wait_time = 0.001
	timer.autostart = true
	_add_owned(nested, timer, source)
	timer.timeout.connect(nested.on_timeout)
	var particles := CPUParticles3D.new()
	particles.name = "LiveParticles"
	particles.emitting = true
	_add_owned(nested, particles, source)
	var audio := AudioStreamPlayer3D.new()
	audio.autoplay = true
	_add_owned(nested, audio, source)
	_add_owned(nested, OmniLight3D.new(), source)
	return _pack(source)


func _simple_scene() -> PackedScene:
	var source := Node3D.new()
	var mesh := MeshInstance3D.new()
	var primitive := CylinderMesh.new()
	primitive.top_radius = 0.4
	primitive.bottom_radius = 0.7
	primitive.height = 2.0
	mesh.mesh = primitive
	_add_owned(source, mesh, source)
	return _pack(source)


func _add_owned(parent: Node, child: Node, owner_node: Node) -> void:
	parent.add_child(child)
	child.owner = owner_node


func _pack(source: Node) -> PackedScene:
	var packed := PackedScene.new()
	_check(packed.pack(source) == OK, "GPU fixture packs successfully")
	source.free()
	return packed


func _test_cancellation(packed: PackedScene) -> void:
	var studio := packed.instantiate()
	root.add_child(studio)
	var results: Dictionary = {}
	_capture_request(studio, _simple_scene(), results, "deleted")
	studio.queue_free()
	await _wait_results(results, 1, "freeing a studio during rendering")
	_check(results.get("deleted") == null, "a cancelled generation returns no partially rendered snapshot")


func _hud_studio(hud: Node) -> Node:
	for child: Node in hud.get_children():
		if child.has_method("generate_icon"):
			return child
		var nested := _hud_studio(child)
		if nested != null:
			return nested
	return null


func _wait_hud_icons(hud: MainHUD) -> void:
	var started := Time.get_ticks_msec()
	var ready := false
	while not ready and Time.get_ticks_msec() - started < 60000:
		ready = not hud._block_buttons.is_empty()
		for button: Button in hud._block_buttons.values():
			ready = ready and button.icon is ImageTexture
		if not ready:
			await process_frame
	_check(ready, "current category completes its real GPU icons")


func _wait_hud_busy(hud: MainHUD, label: String) -> void:
	var studio := _hud_studio(hud)
	var started := Time.get_ticks_msec()
	while studio != null and not studio.call("is_busy") and Time.get_ticks_msec() - started < 30000:
		await process_frame
	_check(studio != null and studio.call("is_busy"), label + " starts while a cold GPU request is actually in flight")


func _check_hud_icons(hud: MainHUD) -> void:
	var studio := _hud_studio(hud)
	_check(studio != null, "HUD keeps one reusable icon studio")
	if studio == null:
		return
	for block_type: Catalog.BlockType in hud._block_buttons:
		var button: Button = hud._block_buttons[block_type]
		var expected: Texture2D = await studio.call("generate_icon", Catalog.get_scene(block_type))
		_check(button.icon == expected, "button %d receives the cached texture for its own BlockType" % block_type)
		_check(button.text.is_empty() and button.tooltip_text.contains(Catalog.display_name(block_type))
			and button.tooltip_text.contains(Catalog.cost_text(block_type)), "button %d keeps name and cost in its tooltip" % block_type)
		_check(button.expand_icon and button.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER,
			"button %d expands its icon at the tile center" % block_type)
		_check(button.custom_minimum_size.x >= 64 and button.custom_minimum_size.y >= 84
			and button.get_theme_constant("icon_max_width") == 80, "button %d bounds its icon width and useful tile size" % block_type)


func _test_hud_icons() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	var old_buttons: Array[WeakRef] = []
	hud.open_category("Kamień")
	for button: Button in hud._block_buttons.values():
		old_buttons.append(weakref(button))
	await _wait_hud_busy(hud, "rapid category replacement")
	# Structural updates remain synchronous even though cold renders are pending.
	for category: String in ["Drewno", "Funkcjonalne", "Kamień", "Drewno", "Funkcjonalne"]:
		hud.open_category(category)
		var actual: Array = hud._block_buttons.keys()
		actual.sort()
		var expected := Catalog.build_ids_in_category(category)
		expected.sort()
		_check(actual == expected,
			"rapid category change immediately rebuilds the correct tile tree")
	await _wait_hud_icons(hud)
	await _check_hud_icons(hud)
	for old: WeakRef in old_buttons:
		_check(old.get_ref() == null, "outdated icon callbacks do not retain replaced category buttons")
	for category: String in CATEGORIES:
		hud.open_category(category)
		await _wait_hud_icons(hud)
		await _check_hud_icons(hud)
	var studio := _hud_studio(hud)
	var viewport := _viewport(studio)
	var retained: Dictionary = {}
	for block_type: Catalog.BlockType in hud._block_buttons:
		retained[block_type] = hud._block_buttons[block_type].icon
	hud.close_category()
	hud.open_category("Funkcjonalne")
	var remained_idle := viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
	for frame in range(6):
		await process_frame
		remained_idle = remained_idle and viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
	_check(remained_idle, "closing and reopening a cached category schedules no actual new render")
	for block_type: Catalog.BlockType in retained:
		_check(hud._block_buttons[block_type].icon == retained[block_type], "reopened button %d keeps the exact cached icon" % block_type)
	hud.free()
	# Loading the game replaces the HUD while cold generation is still awaiting draw.
	var loading_hud := Hud.new()
	root.add_child(loading_hud)
	loading_hud.open_category("Kamień")
	await _wait_hud_busy(loading_hud, "closing/loading HUD replacement")
	loading_hud.open_category("Funkcjonalne")
	loading_hud.close_category()
	loading_hud.queue_free()
	for frame in range(8):
		await process_frame
	_check(not is_instance_valid(loading_hud), "closing/loading frees the HUD safely while icon jobs are pending")
