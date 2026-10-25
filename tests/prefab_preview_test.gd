extends SceneTree
## Scene-authored build previews, material isolation and registry-driven HUD.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Definition = preload("res://scripts/economy/block_definition.gd")
const Controller = preload("res://scripts/system/player_controller.gd")
const Hud = preload("res://scripts/ui/main_hud.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const UNKNOWN_BLOCK: Catalog.BlockType = 255 as Catalog.BlockType
const CUSTOM_ID: Catalog.BlockType = 42 as Catalog.BlockType
const ANCHOR := Vector3i(12, 5, 12)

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


func _run() -> void:
	root.size = Vector2i(1280, 800)
	_check(Catalog.reload_defaults(), "default prefab registry loads before the HUD")
	await _test_preview_selection()
	await _test_custom_prefab()
	_check(_completed, "preview integration completes without script errors")
	_check(Catalog.reload_defaults(), "custom test registration leaves the normal catalogue restored")
	print("%s: prefab preview (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 6
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	for worker: Node in get_nodes_in_group("workers"):
		worker.set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	return scene


func _test_preview_selection() -> void:
	var scene := _fixture()
	var player: PlayerController = scene.get_node("PlayerController")
	var world: Node = scene.get_node("VoxelWorldManager")
	var hud: MainHUD = scene.get_node("MainHUD")
	await process_frame
	_check(not player._preview.visible, "Mine starts with a hidden scene preview")
	for block_id: Catalog.BlockType in Catalog.buildable_ids():
		player.select_block(block_id)
		var instance_id := player._preview.get_instance_id()
		_check(player._preview is Node3D and not player._preview_meshes.is_empty(),
			"ID %d previews its authored scene with visible meshes" % block_id)
		_check(_safe_preview(player._preview), "ID %d contains no live behavior or physics" % block_id)
		for rotation in range(4):
			var contacts:Array[Vector3i] = []
			for offset:Vector3i in Catalog.required_support_cells(block_id,rotation):
				var contact := ANCHOR+offset
				_check(world.get_voxel_material(contact) == Catalog.BlockType.AIR and world.get_voxel_material(contact+Vector3i.DOWN) != Catalog.BlockType.AIR,"preview receives separate grounded explicit contact")
				world._register_block(contact,Catalog.BlockType.STONE,0,Catalog.BlockType.STONE)
				contacts.append(contact)
			player.block_rotation = rotation
			player._show_build_preview(ANCHOR)
			_check(player._preview.visible and player._preview_valid,
				"ID %d/%d receives the valid blue hologram" % [block_id, rotation])
			_check(player._preview.transform.is_equal_approx(Catalog.placement_transform(block_id, rotation, ANCHOR)),
				"ID %d/%d keeps the voxel placement transform" % [block_id, rotation])
			_check(player._preview.get_instance_id() == instance_id,
				"cursor motion and rotation do not instantiate ID %d again" % block_id)
			for visual: MeshInstance3D in player._preview_meshes:
				_check(visual.material_override == player._valid_material
					and visual.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
					"all authored submeshes use a non-shadowing hologram")
			if not contacts.is_empty():
				for contact:Vector3i in contacts:world.request_remove_voxel(contact)
				world._physics_process(0.0)
				world._clear_debris()
		player.select_block(block_id)
		_check(player._preview.get_instance_id() == instance_id, "selecting the same prefab retains its preview")
		player._show_build_preview(ANCHOR + Vector3i.DOWN)
		_check(not player._preview_valid, "overlapping terrain switches the prefab to its red material")
		for visual: MeshInstance3D in player._preview_meshes:
			_check(visual.material_override == player._invalid_material, "invalid tint overrides every submesh")
		player.set_mode(Controller.Mode.MINE)
		_check(not player._preview.visible, "switching tools hides the instantiated prefab")
	player.select_block(Catalog.BlockType.LARGE_BLOCK)
	# An overhang is valid when only one bottom cell retains solid support.
	world.voxels[Integrity.index_of(ANCHOR + Vector3i.RIGHT + Vector3i.DOWN)] = Catalog.BlockType.AIR
	player.block_rotation = 0
	player._show_build_preview(ANCHOR)
	_check(player._preview_valid, "large-block hologram accepts one supported half")
	world.voxels[Integrity.index_of(ANCHOR + Vector3i.DOWN)] = Catalog.BlockType.AIR
	player._show_build_preview(ANCHOR)
	_check(not player._preview_valid, "large-block hologram rejects zero supported halves")
	player.select_block(UNKNOWN_BLOCK)
	_check(player.selected_block == Catalog.BlockType.LARGE_BLOCK, "unknown scene IDs cannot replace the selected preview")
	player.suspend_player_input()
	_check(not player._preview.visible, "game flow suspension hides the prefab")
	var visible_ids: Array[Catalog.BlockType] = []
	for category: String in Catalog.build_categories():
		hud.open_category(category)
		for block_id: Catalog.BlockType in hud._block_buttons:
			_check(not visible_ids.has(block_id), "each default prefab appears in exactly one category")
			visible_ids.append(block_id)
	visible_ids.sort()
	var registered_ids := Catalog.buildable_ids()
	registered_ids.sort()
	_check(visible_ids == registered_ids, "category browsing exposes all registered default scenes")
	if "--render-preview" in OS.get_cmdline_user_args():
		await _capture_preview(scene, player)
	scene.free()


func _custom_scene() -> PackedScene:
	var definition := Definition.new()
	definition.name = "EditedBridge"
	definition.block_id = CUSTOM_ID
	definition.block_name = "Most edytowany w scenie"
	definition.is_functional_entity = false
	definition.build_cost = {0: 2}
	definition.build_category = "Kamień"
	definition.build_subcategory = "Mosty"
	var body := StaticBody3D.new()
	body.name = "Body"
	body.position = Vector3(4, 0, 0)
	definition.add_child(body)
	body.owner = definition
	var footprint := CollisionShape3D.new()
	footprint.name = "CollisionShape3D"
	footprint.position = Vector3(1, 0.5, 0.5)
	footprint.shape = BoxShape3D.new()
	(footprint.shape as BoxShape3D).size = Vector3(2, 1, 1)
	footprint.disabled = true
	footprint.set_meta("footprint", true)
	body.add_child(footprint)
	footprint.owner = definition
	var physical := CollisionShape3D.new()
	physical.name = "PhysicalCollision"
	physical.position = footprint.position
	physical.shape = footprint.shape
	body.add_child(physical)
	physical.owner = definition
	var nested := SideEffect.new()
	nested.name = "NestedVisual"
	nested.position = Vector3(4, 0, 0)
	nested.process_mode = Node.PROCESS_MODE_ALWAYS
	nested.add_to_group("live_test_workstation", true)
	definition.add_child(nested)
	nested.owner = definition
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.8, 0.25, 0.1)
	material.metallic = 0.4
	var mesh := MeshInstance3D.new()
	mesh.name = "MeshInstance3D"
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = Vector3(0.8, 0.7, 0.6)
	mesh.mesh.surface_set_material(0, material)
	mesh.position = Vector3(0.5, 0.5, 0.5)
	nested.add_child(mesh)
	mesh.owner = definition
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	detail.position = Vector3(1.5, 0.5, 0.5)
	detail.rotation.y = PI / 2
	var primitive := BoxMesh.new()
	primitive.size = Vector3(0.6, 0.6, 0.6)
	var arrays := primitive.get_mesh_arrays()
	var detail_mesh := ArrayMesh.new()
	detail_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	detail_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	detail_mesh.surface_set_material(0, material)
	detail_mesh.surface_set_material(1, material)
	detail.mesh = detail_mesh
	nested.add_child(detail)
	detail.owner = definition
	var timer := Timer.new()
	timer.name = "BehaviorTimer"
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.wait_time = 0.001
	timer.autostart = true
	nested.add_child(timer)
	timer.owner = definition
	timer.timeout.connect(nested.on_timeout)
	var particles := CPUParticles3D.new()
	particles.name = "LiveSparks"
	particles.emitting = true
	nested.add_child(particles)
	particles.owner = definition
	var audio := AudioStreamPlayer3D.new()
	audio.name = "LiveAudio"
	audio.autoplay = true
	nested.add_child(audio)
	audio.owner = definition
	var light := OmniLight3D.new()
	light.name = "LiveLight"
	nested.add_child(light)
	light.owner = definition
	var packed := PackedScene.new()
	_check(packed.pack(definition) == OK, "custom authored subtree packs successfully")
	definition.free()
	return packed


func _test_custom_prefab() -> void:
	var packed := _custom_scene()
	_check(Catalog.register_scene(packed), "custom scene ID registers without a hardcoded UI entry")
	var scene := _fixture()
	var player: PlayerController = scene.get_node("PlayerController")
	var hud: MainHUD = scene.get_node("MainHUD")
	await process_frame
	hud.open_category(Catalog.build_category(CUSTOM_ID))
	_check(hud._block_buttons.has(CUSTOM_ID), "new prefab appears in the build menu automatically")
	var button := hud._block_buttons[CUSTOM_ID]
	_check(button.text.is_empty() and button.tooltip_text.contains("Most edytowany w scenie")
		and button.tooltip_text.contains("2 × kamień"),
		"custom scene name and ResourceType recipe appear in the icon tooltip")
	_check(Catalog.build_category(CUSTOM_ID) == "Kamień" and Catalog.build_subcategory(CUSTOM_ID) == "Mosty"
		and button.get_parent() is GridContainer, "structural prefab appears under its authored category and subsection")
	button.pressed.emit()
	_check(player.selected_block == CUSTOM_ID, "custom prefab button routes its ID to the controller")
	var original: Node3D = packed.instantiate()
	var authored: MeshInstance3D = original.get_node("NestedVisual/MeshInstance3D")
	var source_material: StandardMaterial3D = authored.mesh.surface_get_material(0)
	var source_color := source_material.albedo_color
	var source_metallic := source_material.metallic
	_check(player._preview_meshes.size() == 2, "all nested meshes from the authored scene are present")
	_check(_safe_preview(player._preview), "custom nested script, timer and physical collision are disabled")
	player._show_build_preview(ANCHOR)
	_check(player._preview_valid, "custom two-cell scene accepts available support")
	var first := player._preview_meshes[0]
	_check(first.mesh == authored.mesh, "hologram shares geometry without modifying the source mesh")
	_check(first.global_position.is_equal_approx(player._world.to_global(Vector3(ANCHOR) + Vector3(0.5, 0.5, 0.5))),
		"offset authored footprint is normalized without losing nested transforms")
	var detail := player._preview_meshes[1]
	_check(detail.mesh.get_surface_count() == 2 and detail.material_override == player._valid_material,
		"a multi-surface nested detail receives the whole hologram override")
	for frame in range(5):
		await physics_frame
		await process_frame
	_check(SideEffect.entered == 0 and SideEffect.readied == 0 and SideEffect.ticks == 0,
		"no scene behavior enters, readies, ticks or timer callbacks execute in a preview")
	_check(source_material.albedo_color == source_color and source_material.metallic == source_metallic
		and authored.material_override == null, "shared authored materials remain intact after hologram tinting")
	var instance_id := player._preview.get_instance_id()
	for rotation in range(4):
		player.block_rotation = rotation
		player._show_build_preview(ANCHOR + Vector3i.BACK * rotation)
	_check(player._preview.get_instance_id() == instance_id, "custom hover and rotation reuse the same scene")
	player.select_block(Catalog.BlockType.FORGE)
	_check(player._preview.get_instance_id() != instance_id and player._preview_block_id == Catalog.BlockType.FORGE,
		"selecting another prefab replaces the previous scene exactly once")
	original.free()
	scene.free()
	_completed = true


func _safe_preview(node: Node) -> bool:
	if node.get_script() != null or node.process_mode != Node.PROCESS_MODE_DISABLED:
		return false
	if not node.get_groups().is_empty():
		return false
	if node is CollisionShape3D and not (node as CollisionShape3D).disabled:
		return false
	if node is CollisionObject3D and ((node as CollisionObject3D).collision_layer != 0
		or (node as CollisionObject3D).collision_mask != 0):
		return false
	if node is Timer and ((node as Timer).autostart or not (node as Timer).is_stopped()):
		return false
	if node is CPUParticles3D and (node as CPUParticles3D).emitting:
		return false
	if node is AudioStreamPlayer3D and ((node as AudioStreamPlayer3D).autoplay
		or (node as AudioStreamPlayer3D).playing):
		return false
	if node is Light3D and (node as Light3D).visible:
		return false
	for child: Node in node.get_children():
		if not _safe_preview(child):
			return false
	return true


## Optional Forward+ run: --script res://tests/prefab_preview_test.gd -- --render-preview
func _capture_preview(scene: Node, player: PlayerController) -> void:
	player._world.voxels[Integrity.index_of(ANCHOR + Vector3i.DOWN)] = Catalog.BlockType.STONE
	player._hud.open_category(Catalog.build_category(Catalog.BlockType.FORGE))
	player._hud._block_buttons[Catalog.BlockType.FORGE].pressed.emit()
	player._show_build_preview(ANCHOR)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	scene.add_child(camera)
	var target: Vector3 = player._world.to_global(Vector3(ANCHOR) + Vector3.ONE * 0.5)
	camera.global_position = target + Vector3(3, 4, 5)
	camera.look_at(target + Vector3.DOWN * 1.8)
	camera.current = true
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	_check(not picture.is_empty(), "Forward+ renders the authored forge hologram and catalogue menu")
	if not picture.is_empty():
		_check(picture.save_png("res://output/prefab-preview.png") == OK, "prefab preview image exports successfully")
