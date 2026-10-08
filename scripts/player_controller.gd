class_name PlayerController
extends Node
## Intencje kliknięć są kolejkowane, a raycasty wykonywane wyłącznie w fizyce.

enum Mode { MINE, QUARRY, BUILD, CRAFT, SUMMON }

const Catalog = preload("res://scripts/block_catalog.gd")
const Integrity = preload("res://scripts/structural_integrity_manager.gd")

@export var world_path: NodePath = ^"../VoxelWorldManager"
@export var hud_path: NodePath = ^"../MainHUD"
@export var quarry_marker_path: NodePath = ^"../QuarryMarker"

var mode := Mode.MINE
var selected_block: Catalog.BlockType = Catalog.BlockType.STONE
var block_rotation := 0 # Ćwierćobroty wokół Y, 0..3.
var _world: VoxelWorldManager
var _hud: MainHUD
var _marker: QuarryMarker
var _preview: Node3D
var _preview_meshes: Array[MeshInstance3D] = []
var _preview_block_id: Catalog.BlockType = Catalog.BlockType.AIR
var _preview_valid := true
var _valid_material: StandardMaterial3D
var _invalid_material: StandardMaterial3D
var _clicks: Array[Dictionary] = []
var _quarry_anchor := Vector3i.ZERO
var _quarry_active := false
var _quarry_commit := false
var _confirmed_anchor := Vector3i.ZERO
var _confirmed_size := Vector3i.ONE


func _ready() -> void:
	_world = get_node(world_path) as VoxelWorldManager
	_hud = get_node(hud_path) as MainHUD
	_marker = get_node(quarry_marker_path) as QuarryMarker
	_hud.tool_selected.connect(set_mode)
	_hud.block_selected.connect(select_block)
	_hud.quarry_size_changed.connect(_on_quarry_size_changed)
	_hud.quarry_confirmed.connect(_confirm_quarry)
	_hud.quarry_cancelled.connect(_cancel_quarry)
	_world.world_reset.connect(_on_world_reset)
	get_window().focus_exited.connect(_clear_pending_input)
	_valid_material = _ghost_material(Color(0.22, 0.65, 1.0, 0.48))
	_invalid_material = _ghost_material(Color(1.0, 0.25, 0.22, 0.48))
	_refresh_preview_mesh()
	set_mode(Mode.MINE)


func _ghost_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func set_mode(next_mode: int) -> void:
	_clicks.clear()
	_cancel_quarry()
	mode = next_mode as Mode
	_hud.set_mode(mode)
	_hide_preview()
	if mode == Mode.MINE:
		_hud.set_status("LPM: wykop blok lub zetnij drzewo")
	elif mode == Mode.QUARRY:
		_hud.set_status("LPM: ustaw początek kamieniołomu")
	elif mode == Mode.CRAFT:
		_hud.set_status("LPM na pień: 1 kłoda → 2 deski · na kuźnię: 1 ruda + 1 deska → 1 miecz · PPM: zakończ · Esc: pauza")
	elif mode == Mode.SUMMON:
		_hud.set_status("LPM na Kryształ: przyzwij cywila · koszt: 1 ruda · praca: 3 s · PPM: zakończ · Esc: pauza")
	else:
		_update_build_status()


func select_block(block_type: Catalog.BlockType) -> void:
	if not Catalog.is_buildable(block_type):
		return
	selected_block = block_type
	_hud.set_selected_block(block_type)
	block_rotation = 0
	_refresh_preview_mesh()
	if mode != Mode.BUILD:
		set_mode(Mode.BUILD)
	_update_build_status()


func _refresh_preview_mesh() -> void:
	# Instantiate only on selection changes, never in the cursor/physics loop.
	if is_instance_valid(_preview) and _preview_block_id == selected_block:
		return
	if is_instance_valid(_preview):
		_preview.get_parent().remove_child(_preview)
		_preview.queue_free()
	_preview_meshes.clear()
	_preview_block_id = selected_block
	_preview = Catalog.instantiate_preview(selected_block)
	if _preview == null:
		return
	_preview.name = "BuildPreview"
	_preview.hide()
	_collect_preview_meshes(_preview)
	_preview_valid = false # Ensure a new scene receives its initial override.
	_set_preview_valid(true)
	_world.add_child(_preview)


func _collect_preview_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.material_overlay = null
		_preview_meshes.append(visual)
	for child: Node in node.get_children():
		_collect_preview_meshes(child)


func _set_preview_valid(valid: bool) -> void:
	if _preview_valid == valid:
		return
	_preview_valid = valid
	var hologram := _valid_material if valid else _invalid_material
	for visual: MeshInstance3D in _preview_meshes:
		# Overrides all mesh surfaces without editing shared meshes/materials.
		visual.material_override = hologram


func _hide_preview() -> void:
	if is_instance_valid(_preview):
		_preview.hide()


## Shared by cursor updates and editor/tests that provide an already picked cell.
func _show_build_preview(cell: Vector3i) -> void:
	if not is_instance_valid(_preview):
		return
	_preview.transform = Catalog.placement_transform(selected_block, block_rotation, cell)
	_set_preview_valid(_world.can_place_blueprint(cell, selected_block, block_rotation))
	_preview.show()


func _update_build_status() -> void:
	_hud.set_status("%s: %s · LPM: projekt · R / rolka: obrót %d° · Shift/Ctrl + rolka: kamera" % [
		Catalog.display_name(selected_block), Catalog.cost_text(selected_block), block_rotation * 90])


func _input(event: InputEvent) -> void:
	# Camera handles scroll in _unhandled_input. Reserve only unmodified
	# world-space Build scroll here; sliders and other GUI keep their input.
	if not _world.enable_controls or not _world.can_issue_orders() or mode != Mode.BUILD or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.shift_pressed or event.ctrl_pressed or _hud.is_pointer_over_ui(event.position):
				return
			_rotate_block(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _world.enable_controls or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			var flow := get_node_or_null("../GameFlowManager")
			if flow != null and flow.owns_game_scene():
				return # ESC należy do menedżera przepływu aktualnej sceny.
			set_mode(Mode.MINE)
			get_viewport().set_input_as_handled()
		elif mode == Mode.BUILD and (event.physical_keycode == KEY_R or event.keycode == KEY_R):
			_rotate_block(1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if _hud.is_pointer_over_ui(event.position):
			return # Sidebar/scroll gestures never become queued world orders.
		if not _world.can_issue_orders():
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.shift_pressed:
				return # Existing world debug removal owns Shift+LMB.
			_clicks.append({"screen": event.position, "mode": mode,
				"block": selected_block, "rotation": block_rotation})
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and mode != Mode.MINE:
			set_mode(Mode.MINE)
			get_viewport().set_input_as_handled()


func _rotate_block(direction: int) -> void:
	block_rotation = posmod(block_rotation + direction, 4)
	_update_build_status()


func _physics_process(_delta: float) -> void:
	if not _world.enable_controls or not _world.can_issue_orders():
		_clear_pending_input()
		_hide_preview()
		return
	if _quarry_commit:
		_quarry_commit = false
		if _quarry_active:
			var count := _world.request_quarry(_confirmed_anchor, _confirmed_size)
			_cancel_quarry()
			_hud.set_status("Kamieniołom: %d nowych zleceń · LPM: następny obszar" % count)
	for click: Dictionary in _clicks:
		_handle_world_click(click)
	_clicks.clear()
	_update_build_preview()


func _handle_world_click(click: Dictionary) -> void:
	var screen: Vector2 = click["screen"]
	match int(click["mode"]):
		Mode.MINE:
			var tree := _world.pick_tree(screen)
			if tree != null:
				var accepted := _world.request_chop(tree)
				_hud.set_status("Zlecono ścięcie drzewa · 3 kłody" if accepted else "Drzewo jest niedostępne")
				return
			var cell := _world.pick_mine_cell(screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT:
				var accepted := _world.request_mine(cell)
				_hud.set_status("Zlecono wykopanie bloku" if accepted else "Ten blok nie może otrzymać zlecenia")
		Mode.BUILD:
			var cell := _world.pick_build_cell(screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT:
				var accepted := _world.request_blueprint(cell, int(click["block"]) as Catalog.BlockType, int(click["rotation"]))
				_hud.set_status("Projekt postawiony · koszt: %s · R / rolka: obrót" % Catalog.cost_text(int(click["block"]) as Catalog.BlockType) if accepted else "Brak miejsca lub podparcia dla tego projektu")
		Mode.CRAFT:
			var cell := _world.pick_mine_cell(screen)
			if cell == VoxelWorldManager.NO_BUILD_HIT:
				_hud.set_status("Wybierz ukończony Pień Cieśli lub Kuźnię")
				return
			var accepted: bool = _world.request_craft(cell)
			if accepted:
				var station_id := int(_world.get_voxel_material(cell)) as Catalog.BlockType
				_hud.set_status("Zlecono: %s · czeka na składniki i pracownika" % Catalog.craft_text(station_id))
			else:
				_hud.set_status("Wybierz ukończony Pień Cieśli lub Kuźnię · projekt nie produkuje")
		Mode.QUARRY:
			var anchor := _world.pick_mine_cell(screen)
			if anchor == VoxelWorldManager.NO_BUILD_HIT:
				anchor = _world.pick_build_cell(screen)
			if anchor != VoxelWorldManager.NO_BUILD_HIT:
				_place_quarry(anchor)
		Mode.SUMMON:
			if not _pick_home_crystal(screen):
				_hud.set_status("Wybierz bezpośrednio żywy Kryształ")
				return
			var accepted := _world.request_summon()
			_hud.set_status("Zlecono przyzwanie · czeka na 1 rudę i cywila" if accepted
				else "Kryształ jest niedostępny — przyzwanie nie zostało zlecone")


## Called from the physics click queue. Terrain, trees and racks occlude the crystal;
## its support block is never an alias for selecting the crystal itself.
func _pick_home_crystal(screen: Vector2) -> bool:
	var crystal := _world.get_home_crystal()
	if not is_instance_valid(crystal) or not crystal.is_alive():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var origin := camera.project_ray_origin(screen)
	var endpoint := origin + camera.project_ray_normal(screen) * camera.far
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, 2 | 8 | 16)
	query.collide_with_areas = true
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider := hit["collider"] as Area3D
	return is_instance_valid(collider) and collider.name == &"PickArea" and collider.get_parent() == crystal


func _place_quarry(anchor: Vector3i) -> void:
	if not Integrity.contains(anchor):
		return
	_quarry_anchor = anchor
	_quarry_active = true
	_hud.set_quarry_bounds(Vector3i(Integrity.SIZE_X - anchor.x, anchor.y + 1, Integrity.SIZE_Z - anchor.z))
	_marker.configure(_world, anchor, _hud.get_quarry_size())
	_hud.show_quarry_panel(true)
	_hud.set_status("Dopasuj obszar suwakami i zatwierdź · PPM / Esc: anuluj")


func _on_quarry_size_changed(size: Vector3i) -> void:
	if _quarry_active:
		_marker.set_size(size)


func _confirm_quarry() -> void:
	# UI may signal outside physics: task creation is deferred to next tick.
	if _quarry_active:
		_confirmed_anchor = _quarry_anchor
		_confirmed_size = _hud.get_quarry_size()
		_quarry_commit = true


func _cancel_quarry() -> void:
	_quarry_active = false
	_quarry_commit = false
	_marker.cancel()
	_hud.show_quarry_panel(false)
	if mode == Mode.QUARRY:
		_hud.set_status("LPM: ustaw początek kamieniołomu")


func _update_build_preview() -> void:
	_hide_preview()
	if mode != Mode.BUILD or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	var screen := get_viewport().get_mouse_position()
	if _hud.is_pointer_over_ui(screen) or get_viewport().get_camera_3d() == null:
		return
	var cell := _world.pick_build_cell(screen)
	if cell == VoxelWorldManager.NO_BUILD_HIT:
		return
	_show_build_preview(cell)


func _on_world_reset() -> void:
	block_rotation = 0
	set_mode(Mode.MINE)


func _clear_pending_input() -> void:
	_clicks.clear()
	_quarry_commit = false


func suspend_player_input() -> void:
	_clear_pending_input()
	_hide_preview()
