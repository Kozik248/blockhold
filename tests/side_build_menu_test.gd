extends SceneTree
## --headless --path . --script res://tests/side_build_menu_test.gd
## Sidebar browsing, registered prefabs, responsive layout and real GUI input.

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Definition = preload("res://scripts/economy/block_definition.gd")
const Hud = preload("res://scripts/ui/main_hud.gd")
const CUSTOM_FIRST: Catalog.BlockType = 42 as Catalog.BlockType
const CUSTOM_COUNT := 36
const CATEGORIES := ["Kamień", "Drewno", "Funkcjonalne"]

class WorldInputProbe extends Node:
	var mouse_events := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			mouse_events += 1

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
	_check(Catalog.reload_defaults(), "default registry loads before sidebar tests")
	await _test_browsing_and_registration()
	await _test_world_input_guard()
	_check(_completed, "sidebar integration completes without a script error")
	_check(Catalog.reload_defaults(), "temporary menu entries leave the default registry restored")
	print("%s: side build menu (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _layout_frames() -> void:
	await process_frame
	await process_frame
	await process_frame


func _category_button(hud: MainHUD, node_name: String) -> Button:
	return hud.get_node("Root/BuildSidebar/CategoryBar").find_child(node_name, true, false) as Button


func _selected_count(hud: MainHUD) -> int:
	var count := 0
	for button: Button in hud._block_buttons.values():
		if button.button_pressed:
			count += 1
	return count


func _test_browsing_and_registration() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	await _layout_frames()
	var bar := hud.get_node("Root/BuildSidebar/CategoryBar") as Control
	var bottom := hud.get_node("Root/BottomBar") as Control
	var tools := bottom.find_child("Tools", true, false)
	_check(bar.is_visible_in_tree() and not hud._build_panel.visible,
		"category rail stays visible while the initial catalog is closed")
	_check(tools.get_child_count() == 5 and tools.get_node_or_null("Build") == null,
		"bottom toolbar exposes Select, Quarry, Craft, Summon and explicit Mine")
	for name: String in ["Select", "Quarry", "Craft", "Summon", "Mine"]:
		_check(tools.get_node_or_null(name) is Button, "%s stays available in the bottom toolbar" % name)
	for name: String in ["Stone", "Wood", "Functional"]:
		var button := _category_button(hud, name)
		_check(button != null and button.focus_mode == Control.FOCUS_NONE,
			"%s category can be clicked without stealing movement-key focus" % name)
	_check(hud.is_pointer_over_ui(bar.get_global_rect().get_center()), "closed category rail reserves its screen area")
	_check(not hud.is_pointer_over_ui(Vector2(1100, 300)), "world area beside the rail accepts world input")
	var tools_emitted: Array[int] = []
	var blocks_emitted: Array[Catalog.BlockType] = []
	hud.tool_selected.connect(func(mode: int) -> void: tools_emitted.append(mode))
	hud.block_selected.connect(func(block: Catalog.BlockType) -> void: blocks_emitted.append(block))
	var discovered: Array[Catalog.BlockType] = []
	for category: String in CATEGORIES:
		hud.open_category(category)
		await _layout_frames()
		_check(hud._build_panel.visible and hud._mode == Hud.SELECT and tools_emitted.is_empty() and blocks_emitted.is_empty(),
			"browsing %s preserves Select and emits no placement selection" % category)
		var title := hud._build_panel.find_child("CategoryTitle", true, false) as Label
		_check(title != null and title.text.to_lower().contains(category.to_lower()), "catalog header identifies %s" % category)
		var actual: Array = hud._block_buttons.keys()
		actual.sort()
		var expected := Catalog.build_ids_in_category(category)
		expected.sort()
		_check(actual == expected, "%s exposes exactly its registered prefab choices" % category)
		for block_type: Catalog.BlockType in hud._block_buttons:
			_check(not discovered.has(block_type), "prefab %d is not duplicated across categories" % block_type)
			discovered.append(block_type)
			var button := hud._block_buttons[block_type]
			_check(button.text.is_empty() and button.tooltip_text.contains(Catalog.display_name(block_type))
				and button.tooltip_text.contains(Catalog.cost_text(block_type)),
				"prefab %d uses an icon tile with its authored name and exact construction cost in the tooltip" % block_type)
			_check(button.get_parent() is GridContainer and (button.get_parent() as GridContainer).columns == 3,
				"prefab %d is presented in a three-column subsection" % block_type)
		_check_sections(hud, category)
	discovered.sort()
	var defaults := Catalog.buildable_ids()
	defaults.sort()
	_check(discovered == defaults, "all existing buildable prefabs remain reachable through category browsing")
	hud.open_category("Drewno")
	hud._block_buttons[Catalog.BlockType.STAIRS].pressed.emit()
	_check(hud._mode == Hud.BUILD and tools_emitted == [Hud.BUILD] and blocks_emitted == [Catalog.BlockType.STAIRS],
		"selecting a wooden prefab emits the typed block and enters Build exactly once")
	_check(_selected_count(hud) == 1 and hud._block_buttons[Catalog.BlockType.STAIRS].button_pressed,
		"chosen stairs receive the only active highlight")
	hud.open_category("Funkcjonalne")
	_check(hud._mode == Hud.BUILD and _selected_count(hud) == 0 and blocks_emitted.size() == 1,
		"switching categories preserves Build and does not highlight an unrelated prefab")
	hud._block_buttons[Catalog.BlockType.FORGE].pressed.emit()
	_check(_selected_count(hud) == 1 and hud._block_buttons[Catalog.BlockType.FORGE].button_pressed,
		"selecting a functional prefab updates the exclusive highlight")
	var close := hud._build_panel.find_child("Close", true, false) as Button
	close.pressed.emit()
	_check(not hud._build_panel.visible and bar.visible and hud._mode == Hud.BUILD,
		"catalog close keeps the category rail and current placement tool")
	hud.open_category("Funkcjonalne")
	_check(_selected_count(hud) == 1 and hud._block_buttons[Catalog.BlockType.FORGE].button_pressed
		and blocks_emitted.size() == 2, "reopening restores the selected prefab without repeating its selection signal")
	# Register after the HUD exists: opening a category must discover new scene definitions.
	var initial_wood_count := Catalog.build_ids_in_category("Drewno").size()
	for index in range(CUSTOM_COUNT):
		var id: Catalog.BlockType = (int(CUSTOM_FIRST) + index) as Catalog.BlockType
		_check(Catalog.register_scene(_custom_scene(id)), "custom prefab %d registers successfully" % id)
	hud.open_category("Drewno")
	await _layout_frames()
	_check(hud._block_buttons.size() == CUSTOM_COUNT + initial_wood_count and hud._block_buttons.has(CUSTOM_FIRST),
		"opening the category discovers every newly registered custom prefab")
	var custom := hud._block_buttons[CUSTOM_FIRST]
	_check(custom.text.is_empty() and custom.tooltip_text.contains("Belka testowa 42")
		and custom.tooltip_text.contains("2 × deska"),
		"custom authored name and recipe appear in the tooltip without a HUD code change")
	_check_sections(hud, "Drewno")
	await _test_responsive_layout(hud)
	hud.free()


func _check_sections(hud: MainHUD, category: String) -> void:
	var sections := hud._build_panel.find_child("Sections", true, false)
	var titles: Array[String] = []
	for section: Node in sections.get_children():
		var labels := section.find_children("*", "Label", true, false)
		_check(labels.size() == 1 and not (labels[0] as Label).text.is_empty(), "subsection has a visible heading")
		if labels.size() == 1:
			titles.append((labels[0] as Label).text)
		_check(section.find_children("*", "HSeparator", true, false).size() == 1, "subsection has its divider")
		_check(section.find_children("*", "GridContainer", false, false).size() == 1, "subsection contains one prefab grid")
	var expected_titles: Array[String] = []
	for title: String in Catalog.build_subcategories(category):
		expected_titles.append(title.to_upper())
	_check(titles == expected_titles, "%s subsection headings follow authored metadata" % category)


func _custom_scene(id: Catalog.BlockType) -> PackedScene:
	var definition := Definition.new()
	definition.name = "CustomBeam%d" % id
	definition.block_id = id
	definition.block_name = "Belka testowa %d" % id
	definition.build_cost = {DebrisBlock.ResourceType.WOOD_PLANK: 2}
	definition.build_category = "Drewno"
	definition.build_subcategory = "Elementy testowe"
	var body := StaticBody3D.new()
	body.name = "Body"
	definition.add_child(body)
	body.owner = definition
	var footprint := CollisionShape3D.new()
	footprint.name = "CollisionShape3D"
	footprint.shape = BoxShape3D.new()
	footprint.position = Vector3.ONE * 0.5
	footprint.disabled = true
	footprint.set_meta("footprint", true)
	body.add_child(footprint)
	footprint.owner = definition
	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	visual.mesh = BoxMesh.new()
	visual.position = Vector3.ONE * 0.5
	definition.add_child(visual)
	visual.owner = definition
	var packed := PackedScene.new()
	_check(packed.pack(definition) == OK, "custom menu fixture packs successfully")
	definition.free()
	return packed


func _test_responsive_layout(hud: MainHUD) -> void:
	for viewport_size: Vector2i in [Vector2i(1280, 800), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(960, 640)]:
		root.size = viewport_size
		await _layout_frames()
		var bounds := root.get_visible_rect()
		var bar := hud.get_node("Root/BuildSidebar/CategoryBar") as Control
		var bottom := hud.get_node("Root/BottomBar") as Control
		for control: Control in [bar, hud._build_panel, bottom]:
			_check(bounds.encloses(control.get_global_rect()), "%s stays within the %s viewport" % [control.name, viewport_size])
			if not bounds.encloses(control.get_global_rect()):
				printerr("LAYOUT: window=%s visible=%s control=%s rect=%s" % [viewport_size, bounds, control.name, control.get_global_rect()])
		_check(not hud._build_panel.get_global_rect().intersects(bottom.get_global_rect()),
			"catalog does not cover the bottom tools at %s" % viewport_size)
		var scroll := hud._build_panel.find_child("Scroll", true, false) as ScrollContainer
		_check(scroll.get_global_rect().size.y > 100, "catalog retains useful scrolling room at %s" % viewport_size)
		var last_id: Catalog.BlockType = (int(CUSTOM_FIRST) + CUSTOM_COUNT - 1) as Catalog.BlockType
		var last := hud._block_buttons[last_id]
		scroll.ensure_control_visible(last)
		await _layout_frames()
		_check(scroll.get_global_rect().encloses(last.get_global_rect()),
			"last registered prefab can be scrolled fully into view at %s" % viewport_size)
		for button: Button in hud._tool_buttons:
			if button != null:
				_check(bounds.encloses(button.get_global_rect()), "bottom tool %s fits at %s" % [button.name, viewport_size])
	root.size = Vector2i(1280, 720)


func _mouse(button: MouseButton, point: Vector2, pressed: bool = true, shift: bool = false, ctrl: bool = false) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.global_position = point
	event.pressed = pressed
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.factor = 1.0
	return event


func _click(point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, shift: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	root.push_input(_mouse(button, point, true, shift), true)
	await process_frame
	root.push_input(_mouse(button, point, false, shift), true)
	await _layout_frames()


func _test_world_input_guard() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	world.preset = 6
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("EnemySpawner").set_physics_process(false)
	for worker: Node in get_nodes_in_group("workers"):
		worker.set_physics_process(false)
	var player: PlayerController = scene.get_node("PlayerController")
	player.set_physics_process(false)
	var hud: MainHUD = scene.get_node("MainHUD")
	var camera: RTSCameraController = scene.get_node("CameraBase")
	camera.set_process(false)
	var tasks: TaskManager = world.get_node("TaskManager")
	tasks.clear_tasks()
	var probe := WorldInputProbe.new()
	root.add_child(probe)
	await _layout_frames()
	var original_voxels := world.voxels.duplicate()
	var original_plans := world.blueprint_states.duplicate(true)
	var original_camera_position := camera._target_position
	var original_camera_zoom := camera._target_zoom
	await _click(_category_button(hud, "Wood").get_global_rect().get_center())
	_check(player.mode == PlayerController.Mode.SELECT and hud._build_panel.visible,
		"real category click opens browsing while Select remains active")
	await _click(hud._block_buttons[CUSTOM_FIRST].get_global_rect().get_center())
	_check(player.mode == PlayerController.Mode.BUILD and player.selected_block == CUSTOM_FIRST,
		"real custom-prefab click routes its typed ID into placement")
	var rotation := player.block_rotation
	var scroll := hud._build_panel.find_child("Scroll", true, false) as ScrollContainer
	scroll.scroll_vertical = 0
	await _layout_frames()
	var scroll_point := scroll.get_global_rect().get_center()
	for modifiers: Array in [[false, false], [true, false], [false, true]]:
		root.push_input(_mouse(MOUSE_BUTTON_WHEEL_DOWN, scroll_point, true, modifiers[0], modifiers[1]), true)
		root.push_input(_mouse(MOUSE_BUTTON_WHEEL_DOWN, scroll_point, false, modifiers[0], modifiers[1]), true)
		await _layout_frames()
	_check(scroll.scroll_vertical > 0, "actual mouse wheel scrolls a catalog larger than the viewport")
	_check(player.block_rotation == rotation, "catalog wheel input never rotates the world blueprint")
	var rail_point := _category_button(hud, "Wood").get_global_rect().get_center()
	root.push_input(_mouse(MOUSE_BUTTON_WHEEL_DOWN, rail_point), true)
	root.push_input(_mouse(MOUSE_BUTTON_WHEEL_DOWN, rail_point, false), true)
	await _click(scroll_point, MOUSE_BUTTON_MIDDLE)
	await _click(scroll_point, MOUSE_BUTTON_RIGHT)
	await _click(scroll_point, MOUSE_BUTTON_LEFT, true)
	_check(player.mode == PlayerController.Mode.BUILD, "right-click inside the catalog does not cancel world placement")
	_check(not camera._orbiting and camera._target_zoom == original_camera_zoom
		and camera._target_position == original_camera_position,
		"catalog and rail input leave camera orbit, zoom and elevation unchanged")
	_check(probe.mouse_events == 0, "GUI clicks and wheel events never reach world or camera unhandled-input receivers")
	_check(player._clicks.is_empty() and world._clicks.is_empty() and world._mine_clicks.is_empty()
		and world._build_clicks.is_empty() and world._move_clicks.is_empty(),
		"catalog interaction leaves no queued world or debug orders")
	_check(world.voxels == original_voxels and world.blueprint_states == original_plans and tasks.tasks.is_empty(),
		"catalog clicks and scrolling do not mutate voxels, blueprints or worker tasks")
	var selected_before_close := player.selected_block
	var close := hud._build_panel.find_child("Close", true, false) as Button
	await _click(close.get_global_rect().get_center())
	_check(not hud._build_panel.visible and player.mode == PlayerController.Mode.BUILD
		and player.selected_block == selected_before_close, "actual close click preserves the chosen placement prefab")
	await _click(_category_button(hud, "Wood").get_global_rect().get_center())
	_check(hud._block_buttons[selected_before_close].button_pressed, "actual reopen restores the current prefab highlight")
	await _click(_category_button(hud, "Stone").get_global_rect().get_center())
	_check(player.mode == PlayerController.Mode.BUILD and player.selected_block == selected_before_close
		and _selected_count(hud) == 0, "actual category switch preserves placement intent without highlighting another prefab")
	# A separate point confirms that the probe would observe input outside the sidebar.
	root.push_input(_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(1100, 300), true, true), true)
	root.push_input(_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(1100, 300), false, true), true)
	_check(probe.mouse_events == 1, "unhandled-input probe observes a wheel event over the world")
	probe.free()
	scene.free()
	_completed = true
