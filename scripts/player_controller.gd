class_name PlayerController
extends Node
## Intencje kliknięć są kolejkowane, a raycasty wykonywane wyłącznie w fizyce.

enum Mode { SELECT, QUARRY, BUILD, CRAFT, SUMMON, MINE, DECONSTRUCT, STORAGE }

const Catalog = preload("res://scripts/block_catalog.gd")
const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const BuildLine = preload("res://scripts/voxel_build_line.gd")
const BuildShape = preload("res://scripts/voxel_build_shape.gd")
const Marquee = preload("res://scripts/selection_marquee.gd")
const PREVIEW_VALIDATION_INTERVAL := 0.1
const SELECTION_DRAG_THRESHOLD := 6.0

@export var world_path: NodePath = ^"../VoxelWorldManager"
@export var hud_path: NodePath = ^"../MainHUD"
@export var quarry_marker_path: NodePath = ^"../QuarryMarker"

var mode := Mode.SELECT
var selected_workers: Array[WorkerAI] = []
var _unit_point_order := -1
var _unit_panel_time := 0.0
var is_dragging_selection := false
var _selection_button_down := false
var _selection_start := Vector2.ZERO
var _selection_pointer := Vector2.ZERO
var _selection_box: SelectionMarquee
var _chop_area_down := false
var _chop_area_dragging := false
var _chop_area_start := Vector2.ZERO
var _chop_area_pointer := Vector2.ZERO
var _chop_area_cell := Vector3i(-1, -1, -1)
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
var _selected_task_marker: WeakRef
var is_dragging_marker := false
var _marker_drag_origin := Vector3i.ZERO
var _marker_drag_volume := Vector3i.ONE
var _marker_drag_start := Vector2.ZERO
var _marker_drag_pointer := Vector2.ZERO
var _marker_grab_offset := Vector3i.ZERO
var _marker_motion_dirty := false
var _marker_drag_started := false
var _marker_edits: Dictionary = {}
var is_dragging_build := false
var start_cell := Vector3i.ZERO
var end_cell := Vector3i.ZERO
var _build_button_down := false
var _drag_has_anchor := false
var _drag_block: Catalog.BlockType = Catalog.BlockType.STONE
var _drag_rotation := 0
var _drag_shape := 0
var _drag_layers := 1
var _drag_pointer := Vector2.ZERO
var _drag_plane_offset := Vector3.ZERO
var _drag_cells: Array[Vector3i] = []
var _drag_validity: Array[bool] = []
var _drag_previews: Array[Node3D] = []
var _drag_preview_meshes: Array = [] # Array of Array[MeshInstance3D].
var _drag_preview_dirty := true
var _drag_preview_elapsed := 0.0


func _ready() -> void:
	_world = get_node(world_path) as VoxelWorldManager
	_hud = get_node(hud_path) as MainHUD
	_marker = get_node(quarry_marker_path) as QuarryMarker
	_hud.tool_selected.connect(set_mode)
	_hud.unit_order_requested.connect(_queue_unit_order)
	_hud.automatic_targeting_requested.connect(_queue_automatic_targeting)
	_hud.selection_class_requested.connect(func(role: int): select_role(role, Input.is_key_pressed(KEY_SHIFT)))
	_hud.selection_group_requested.connect(func(slot: int, storing: bool):
		if storing: store_selection_group(slot)
		else: recall_selection_group(slot, Input.is_key_pressed(KEY_SHIFT)))
	_hud.intent_edit_requested.connect(_queue_intent_edit)
	_hud.intent_priority_requested.connect(_queue_intent_priority)
	_hud.marker_activity_requested.connect(func(id: int, revision: int, active: bool):
		if _world.can_issue_orders(): _clicks.append({"action": "marker_activity", "screen": Vector2.ZERO, "target_id": id, "revision": revision, "active": active}))
	_hud.marker_worker_limit_requested.connect(func(id: int, revision: int, limit: int):
		if _world.can_issue_orders(): _clicks.append({"action": "marker_limit", "screen": Vector2.ZERO, "target_id": id, "revision": revision, "limit": limit}))
	_hud.marker_filter_requested.connect(func(id: int, revision: int, mask: int):
		if _world.can_issue_orders(): _clicks.append({"action": "marker_filter", "screen": Vector2.ZERO, "target_id": id, "revision": revision, "mask": mask}))
	_hud.marker_staffing_requested.connect(func(id: int, revision: int, count: int, priority: int):
		if _world.can_issue_orders(): _clicks.append({"action": "marker_staffing", "screen": Vector2.ZERO, "target_id": id, "revision": revision, "count": count, "priority": priority}))
	_hud.marker_inspect_requested.connect(func(id: int):
		if _world.can_issue_orders(): _clicks.append({"action": "marker_inspect", "screen": Vector2.ZERO, "target_id": id}))
	_hud.production_policy_edit_requested.connect(_queue_production_policy_edit)
	_hud.stockpile_filter_requested.connect(_queue_stockpile_filter)
	_hud.station_recipe_panel.command_requested.connect(func(command: Dictionary):
		if _world.can_issue_orders() and not get_tree().paused:
			_clicks.append({"screen":Vector2.ZERO,"action":"recipe_command","command":command.duplicate(true)}))
	_hud.block_selected.connect(select_block)
	_hud.quarry_size_changed.connect(_on_quarry_size_changed)
	_hud.quarry_confirmed.connect(_confirm_quarry)
	_hud.quarry_cancelled.connect(_cancel_quarry)
	_hud.quarry_deleted.connect(_delete_selected_marker)
	_world.world_reset.connect(_on_world_reset)
	_world.blueprints_changed.connect(_mark_drag_preview_dirty)
	get_window().focus_exited.connect(_clear_pending_input)
	_valid_material = _ghost_material(Color(0.22, 0.65, 1.0, 0.48))
	_invalid_material = _ghost_material(Color(1.0, 0.25, 0.22, 0.48))
	# An occupied candidate shares faces with the real block. Draw its red
	# overlay without depth testing to avoid flickering coplanar surfaces.
	_invalid_material.no_depth_test = true
	var selection_layer := CanvasLayer.new()
	selection_layer.name = "SelectionLayer"
	selection_layer.layer = 4 # Nad światem, pod MainHUD (5) i menu pauzy (20).
	add_child(selection_layer)
	_selection_box = Marquee.new()
	_selection_box.name = "SelectionMarquee"
	selection_layer.add_child(_selection_box)
	_refresh_preview_mesh()
	set_mode(Mode.SELECT)
	var library_tool := preload("res://scripts/blueprint_library_tool.gd").new()
	library_tool.name = "BlueprintLibraryTool"
	add_child(library_tool)
	var gate_tool := preload("res://scripts/gate_tool.gd").new()
	gate_tool.name = "GateTool"
	add_child(gate_tool)
	var rack_tool := preload("res://scripts/rack_loadout_tool.gd").new()
	rack_tool.name = "RackLoadoutTool"
	add_child(rack_tool)


func _ghost_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func set_mode(next_mode: int) -> void:
	var rack_tool := get_node_or_null("RackLoadoutTool")
	if rack_tool != null: rack_tool._cancel()
	_unit_point_order = -1
	_clicks.clear()
	_cancel_selection_drag()
	_cancel_chop_area()
	_cancel_build_drag()
	_cancel_quarry()
	mode = next_mode as Mode
	_refresh_unit_panel()
	_hud.set_mode(mode)
	_hide_preview()
	if mode == Mode.SELECT:
		_hud.set_status("LPM: wybierz / zaznacz grupę · PPM: ruch lub przydział do flagi (%d zaznaczonych)" % selected_workers.size())
	elif mode == Mode.MINE:
		_hud.set_status("LPM: flaga lub pojedyncze drzewo · Alt + przeciągnij LPM: ścinanie obszaru · PPM: zakończ")
	elif mode == Mode.QUARRY:
		_hud.set_status("LPM: ustaw początek kamieniołomu")
	elif mode == Mode.CRAFT:
		_hud.set_status("LPM na pień: 1 kłoda → 2 deski · na kuźnię: 1 ruda + 1 deska → 1 miecz · PPM: zakończ · Esc: pauza")
	elif mode == Mode.SUMMON:
		_hud.set_status("LPM na Kryształ: przyzwij cywila · koszt: 1 ruda · praca: 3 s · PPM: zakończ · Esc: pauza")
	elif mode == Mode.DECONSTRUCT:
		_hud.set_status("LPM na ukończoną konstrukcję: rozbiórka · praca: 2 s · zwrot kosztu budowy · PPM: zakończ")
	elif mode == Mode.STORAGE:
		_hud.set_status("LPM na Magazyn: filtr surowca i limit kolejnych dostaw · obecne przedmioty są zachowane")
	else:
		_update_build_status()


func select_block(block_type: Catalog.BlockType) -> void:
	if not Catalog.is_buildable(block_type):
		return
	_clicks.clear()
	_cancel_build_drag()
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
	_free_drag_previews()
	_preview_meshes.clear()
	_preview_block_id = selected_block
	_preview = Catalog.instantiate_preview(selected_block)
	if _preview == null:
		return
	_preview.name = "BuildPreview"
	_preview.hide()
	_collect_preview_meshes(_preview, _preview_meshes)
	_preview_valid = false # Ensure a new scene receives its initial override.
	_set_preview_valid(true)
	_world.add_child(_preview)


func _collect_preview_meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var visual := node as MeshInstance3D
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.material_overlay = null
		into.append(visual)
	for child: Node in node.get_children():
		_collect_preview_meshes(child, into)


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
	for preview: Node3D in _drag_previews:
		preview.hide()


## Shared by cursor updates and editor/tests that provide an already picked cell.
func _show_build_preview(cell: Vector3i) -> void:
	if not is_instance_valid(_preview):
		return
	_preview.transform = Catalog.placement_transform(selected_block, block_rotation, cell)
	_set_preview_valid(_world.can_place_blueprint(cell, selected_block, block_rotation))
	_preview.show()


func _update_build_status() -> void:
	if _hud.build_shape > 0:
		_hud.set_status("%s · %s, %d warstw · LPM / przeciągnij: cała grupa · R: obrót · PPM: anuluj" % [Catalog.display_name(selected_block), ["Linia", "Warstwa", "Ściana", "Obwód"][_hud.build_shape], int(_hud.build_layers_spin.value)])
		return
	_hud.set_status("%s: %s · LPM / przeciągnij: projekty · R / rolka: obrót %d° · PPM: anuluj" % [
		Catalog.display_name(selected_block), Catalog.cost_text(selected_block), block_rotation * 90])


func _input(event: InputEvent) -> void:
	if _chop_area_down and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _hud.is_pointer_over_ui(event.position) or not get_viewport().get_visible_rect().has_point(event.position):
			_cancel_world_clicks()
			_cancel_chop_area()
	if _world.is_world_loading():
		return
	# GUI can consume a release before _unhandled_input. Observe only an
	# already active gesture here; releasing over a panel cancels the plan.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed \
			and (_hud.is_pointer_over_ui(event.position) or not get_viewport().get_visible_rect().has_point(event.position)):
		_cancel_world_clicks()
		_cancel_selection_drag()
		_cancel_build_drag()
		_cancel_marker_drag(true)
	if _selection_button_down and event is InputEventMouseMotion:
		_selection_pointer = event.position
		_refresh_selection_box()
	if is_dragging_marker and event is InputEventMouseMotion:
		_marker_drag_pointer = event.position
		_marker_motion_dirty = true
	if is_dragging_build:
		if event is InputEventMouseMotion:
			_drag_pointer = event.position
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if _hud.is_pointer_over_ui(event.position) or not get_viewport().get_visible_rect().has_point(event.position):
				_cancel_world_clicks()
				_cancel_build_drag()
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
	if not _world.enable_controls or _world.is_world_loading() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if key >= KEY_1 and key <= KEY_9 and not event.alt_pressed and not event.meta_pressed \
				and (not _world.developer_mode or event.ctrl_pressed) and _world.can_issue_orders():
			var focused := get_viewport().gui_get_focus_owner()
			if focused is LineEdit or focused is TextEdit: return
			var slot: int = key - KEY_1 + 1
			if event.ctrl_pressed: store_selection_group(slot)
			else: recall_selection_group(slot, event.shift_pressed)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			var flow := get_node_or_null("../GameFlowManager")
			if flow != null and flow.owns_game_scene():
				return # ESC należy do menedżera przepływu aktualnej sceny.
			set_mode(Mode.SELECT)
			get_viewport().set_input_as_handled()
		elif mode == Mode.BUILD and (event.physical_keycode == KEY_R or event.keycode == KEY_R):
			_rotate_block(1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and (is_dragging_build or is_dragging_marker or _selection_button_down or _chop_area_down):
		if _chop_area_down:
			_chop_area_pointer = event.position
			_selection_box.show_drag(_chop_area_start, _chop_area_pointer)
		if _selection_button_down:
			_selection_pointer = event.position
			_refresh_selection_box()
		if is_dragging_build:
			_drag_pointer = event.position
		if is_dragging_marker:
			_marker_drag_pointer = event.position
			_marker_motion_dirty = true
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			# The flag raycast runs in physics, so a fast press/release must
			# preserve both intents even before is_dragging_marker becomes true.
			_build_button_down = false
			_selection_button_down = false
			_clicks.append({"screen": event.position, "mode": mode, "action": "release"})
			get_viewport().set_input_as_handled()
			return
		if not event.pressed:
			return
		if _hud.is_pointer_over_ui(event.position):
			return # Sidebar/scroll gestures never become queued world orders.
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
		if not _world.can_issue_orders():
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _unit_point_order >= 0:
				_clicks.append({"screen": event.position, "action": "unit_point", "kind": _unit_point_order})
				_unit_point_order = -1
				get_viewport().set_input_as_handled()
				return
			if event.shift_pressed and _world.developer_mode:
				return # Opt-in world debug removal owns Shift+LMB.
			var click := {"screen": event.position, "mode": mode,
				"block": selected_block, "rotation": block_rotation, "batches": _hud.craft_batches,
				"production_mode": _hud.production_mode}
			if mode == Mode.BUILD:
				click.shape = _hud.build_shape
				click.layers = int(_hud.build_layers_spin.value)
				is_dragging_build = true
				_build_button_down = true
				_drag_has_anchor = false
				_drag_pointer = event.position
				click.action = "begin"
			elif mode == Mode.SELECT:
				_selection_button_down = true
				_selection_start = event.position
				_selection_pointer = event.position
				click.action = "select_begin"
			elif mode == Mode.MINE and event.alt_pressed:
				_chop_area_down = true
				_chop_area_start = event.position
				_chop_area_pointer = event.position
				click.action = "chop_area_begin"
			_clicks.append(click)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var allow_move := mode == Mode.SELECT
			if allow_move:
				_cancel_selection_drag()
				_cancel_world_clicks()
			else:
				set_mode(Mode.SELECT)
			# Sprawdzenie flagi jest odroczone do fizyki. Przydział ma priorytet
			# również przy otwartym panelu kopalni; teren kończy inne narzędzia.
			if allow_move or not selected_workers.is_empty():
				_clicks.append({"screen": event.position, "mode": mode,
					"action": "context_order", "allow_move": allow_move})
			get_viewport().set_input_as_handled()


func _rotate_block(direction: int) -> void:
	block_rotation = Catalog.normalize_rotation(block_rotation + direction)
	if is_dragging_build:
		_drag_rotation = block_rotation
		for click: Dictionary in _clicks:
			if click.get("action", "") == "begin":
				click.rotation = block_rotation
		_mark_drag_preview_dirty()
	_update_build_status()


func _physics_process(delta: float) -> void:
	_prune_selection()
	_unit_panel_time -= delta
	if _unit_panel_time <= 0.0:
		_unit_panel_time = 0.25
		_refresh_unit_panel()
	if not _world.enable_controls or not _world.can_issue_orders() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_clear_pending_input()
		_hide_preview()
		return
	if _quarry_commit:
		_quarry_commit = false
		if _quarry_active:
			var result := _issue_world_command(GameCommand.Kind.QUARRY, _confirmed_anchor,
				{"size": _confirmed_size, "preserve_stairs": true})
			var marker := _world.resolve_entity(int(result.get("entity_id", 0))) as TaskMarker3D
			_cancel_quarry()
			if marker != null:
				_select_task_marker(marker)
				_hud.set_status("Flaga utworzona · zaznacz ekipę i PPM na flagę · przeciągnij LPM: przenieś")
	_apply_marker_edits()
	# A fast click may press and release before the same physics tick.
	var clicks := _clicks.duplicate()
	_clicks.clear()
	for click: Dictionary in clicks:
		_handle_world_click(click)
	if is_dragging_selection:
		_refresh_selection_box()
	if is_dragging_marker and _marker_motion_dirty:
		_update_marker_drag(_marker_drag_pointer)
		_marker_motion_dirty = false
	_drag_preview_elapsed += delta
	_update_build_preview()


func _handle_world_click(click: Dictionary) -> void:
	var screen: Vector2 = click["screen"]
	if click.get("action", "") == "marker_inspect":
		var marker := _world.resolve_entity(int(click.target_id)) as TaskMarker3D
		if marker != null: _select_task_marker(marker)
		return
	if click.get("action", "") == "marker_filter":
		var command := _world.make_game_command(GameCommand.Kind.SET_MARKER_FILTER, [], Vector3i.ZERO,
			int(click.target_id), int(click.revision), {"mask": int(click.mask)})
		var result := _world.execute_game_command(command)
		var marker := _world.resolve_entity(int(click.target_id)) as TaskMarker3D
		if marker != null:
			var card := _hud.get_marker_card(marker.get_instance_id())
			if card != null: card.set_filter_control(marker.material_filter, marker.task_type == TaskMarker3D.TaskType.CLEANUP)
		_hud.set_status("Filtr nowych celów zastosowany; rozpoczęta praca kończy się." if result.accepted > 0 else "Flaga jest już niedostępna.")
		return
	if click.get("action", "") == "stockpile_filter":
		var cell: Vector3i = click.cell
		var command := _world.make_game_command(GameCommand.Kind.SET_STOCKPILE_FILTER, [], cell,
			int(click.target_id), _world.get_command_target_revision(cell),
			{"material_key": str(click.material_key), "max_count": int(click.max_count)})
		var result := _world.execute_game_command(command)
		_hud.set_status("Filtr magazynu zastosowany; obecne przedmioty zachowane" if result.accepted > 0 else "Magazyn jest już niedostępny")
		return
	if click.get("action", "") == "policy_edit":
		var cell: Vector3i = click.cell
		var command := _world.make_game_command(GameCommand.Kind.SET_PRODUCTION_POLICY, [], cell,
			int(click.target_id), _world.get_command_target_revision(cell),
			{"mode": int(click.mode), "limit": int(click.limit), "active": bool(click.active)})
		_world.execute_game_command(command)
		_hud.production_queue_panel.refresh(_world.get_node("TaskManager"))
		return
	if click.get("action", "") == "recipe_command":
		var result := _world.execute_game_command(click.command)
		if result.accepted > 0:
			_hud.set_status("Przyjęto %d osobnych zleceń zestawu." % int(result.accepted) if click.command.payload.has("bundle_key") else "Wybrany produkt przyjęty do produkcji.")
		elif result.reason == "queue_capacity":
			_hud.set_status("Kolejka jest pełna. Zmniejsz liczbę partii lub poczekaj na ukończenie zleceń.")
		else:
			_hud.set_status("Stanowisko lub zapis świata zmieniły się. Wybierz stację ponownie.")
		_hud.production_queue_panel.refresh(_world.get_task_manager())
		return
	if click.get("action", "") == "intent_priority":
		var command := _world.make_game_command(GameCommand.Kind.SET_INTENT_PRIORITY, [], Vector3i.ZERO,
			int(click.intent_id), 0, {"priority": int(click.priority)})
		_world.execute_game_command(command)
		_hud.production_queue_panel.refresh(_world.get_node("TaskManager"))
		return
	if click.get("action", "") == "marker_activity":
		var command := _world.make_game_command(GameCommand.Kind.SET_MARKER_ACTIVE, [], Vector3i.ZERO,
			int(click.target_id), int(click.revision), {"active": bool(click.active)})
		var result := _world.execute_game_command(command)
		_hud.set_status(("Praca wznowiona." if click.active else "Praca wstrzymana; ekipa pozostaje przypisana.") if result.accepted > 0 else "Flaga jest już niedostępna.")
		return
	if click.get("action", "") == "marker_limit":
		var command := _world.make_game_command(GameCommand.Kind.SET_MARKER_LIMIT, [], Vector3i.ZERO,
			int(click.target_id), int(click.revision), {"limit": int(click.limit)})
		var result := _world.execute_game_command(command)
		if result.accepted == 0:
			var marker := _world.resolve_entity(int(click.target_id)) as TaskMarker3D
			if marker != null:
				var card := _hud.get_marker_card(marker.get_instance_id())
				if card != null: card.set_worker_limit_control(marker.worker_limit)
		_hud.set_status("Limit nowych przydziałów: %s. Obecna ekipa pozostaje." % ("bez limitu" if click.limit == 0 else str(click.limit)) if result.accepted > 0 else "Flaga jest już niedostępna.")
		return
	if click.get("action", "") == "marker_staffing":
		var command := _world.make_game_command(GameCommand.Kind.SET_MARKER_STAFFING, [], Vector3i.ZERO,
			int(click.target_id), int(click.revision), {"count": int(click.count), "priority": int(click.priority)})
		var result := _world.execute_game_command(command)
		_hud.set_status("Automatyczna ekipa: %d. Priorytet: %d." % [click.count, click.priority] if result.accepted > 0 else "Flaga jest już niedostępna.")
		_hud.refresh_general_cards()
		return
	if click.get("action", "") == "intent_edit":
		var kind := GameCommand.Kind.CANCEL_INTENT if bool(click.cancel) else GameCommand.Kind.SET_INTENT_ACTIVE
		var payload := {} if bool(click.cancel) else {"active": bool(click.active)}
		var command := _world.make_game_command(kind, [], Vector3i.ZERO, int(click.intent_id), 0, payload)
		var result := _world.execute_game_command(command)
		_hud.set_status("Zlecenie usunięte; niewykorzystane materiały wracają do gospodarki" if bool(click.cancel) and result.accepted > 0
			else ("Zlecenie wznowione" if bool(click.active) else "Zlecenie wstrzymane; materiały są zwalniane") if result.accepted > 0 else "Zlecenie jest już niedostępne")
		_hud.production_queue_panel.refresh(_world.get_node("TaskManager"))
		return
	if click.get("action", "") == "automatic_targeting":
		var command: Dictionary = click.command.duplicate(true)
		command.id = _world.make_game_command(GameCommand.Kind.SET_AUTOMATIC_TARGETING,command.actors,Vector3i.ZERO,0,0,command.payload).id
		var result := _world.execute_game_command(command)
		_show_order_result(result,command.actors.size(),"Wybór nowych celów")
		_refresh_unit_panel()
		return
	if click.get("action", "") == "unit_order":
		_issue_selected_unit_order(int(click.kind))
		return
	if click.get("action", "") == "unit_point":
		var cell := _world.pick_mine_cell(screen)
		if cell != VoxelWorldManager.NO_BUILD_HIT:
			_issue_selected_unit_order(int(click.kind), cell)
		return
	if click.get("action", "") == "context_order":
		_issue_context_order(screen, click.get("allow_move", true))
		return
	if click.get("action", "") == "release":
		if _chop_area_dragging:
			_finish_chop_area(screen)
		elif is_dragging_marker:
			_update_marker_drag(screen)
			_cancel_marker_drag(false)
		elif is_dragging_build:
			_finish_build_drag(screen)
		elif is_dragging_selection:
			_finish_selection_drag(screen)
		return
	if click.get("action", "") == "chop_area_begin":
		_chop_area_cell = _world.pick_mine_cell(screen)
		if _chop_area_cell == VoxelWorldManager.NO_BUILD_HIT: _cancel_chop_area()
		else: _chop_area_dragging = true
		return
	var picked_marker := _world.pick_task_marker(screen)
	if picked_marker != null:
		if picked_marker._world != _world or picked_marker.faction_id != Faction.Id.PLAYER:
			return
		_select_task_marker(picked_marker)
		_begin_marker_drag(screen)
		return
	match int(click["mode"]):
		Mode.SELECT:
			if get_node("GateTool").inspect_at(screen): return
			if get_node("RackLoadoutTool").inspect_at(screen): return
			_begin_selection_drag(screen)
		Mode.MINE:
			var tree := _world.pick_tree(screen)
			if tree != null:
				var command := _world.make_game_command(GameCommand.Kind.CHOP, [], Vector3i.ZERO, _world.get_entity_id(tree))
				var accepted: bool = _world.execute_game_command(command).accepted > 0
				_hud.set_status("Zlecono ścięcie drzewa · 3 kłody" if accepted else "Drzewo jest niedostępne")
				return
			var cell := _world.pick_mine_cell(screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT:
				var accepted: bool = _issue_world_command(GameCommand.Kind.MINE, cell).accepted > 0
				_hud.set_status("Ustawiono flagę kopania · zaznacz ekipę i PPM na flagę" if accepted else "Ten blok nie może otrzymać zlecenia")
		Mode.BUILD:
			if click.get("action", "single") == "begin":
				_begin_build_drag(screen, int(click["block"]) as Catalog.BlockType, int(click["rotation"]), int(click.get("shape", 0)), int(click.get("layers", 1)))
				return
			if click.get("action", "single") == "end":
				_finish_build_drag(screen)
				return
			var cell := _world.pick_build_cell(screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT:
				var accepted: bool = _issue_world_command(GameCommand.Kind.BLUEPRINT, cell,
					{"block": int(click["block"]), "rotation": int(click["rotation"])}).accepted > 0
				_hud.set_status("Projekt postawiony · koszt: %s · R / rolka: obrót" % Catalog.cost_text(int(click["block"]) as Catalog.BlockType) if accepted else "Brak miejsca lub podparcia dla tego projektu")
		Mode.CRAFT:
			var cell := _world.pick_mine_cell(screen)
			if cell == VoxelWorldManager.NO_BUILD_HIT:
				_hud.set_status("Wybierz ukończony Pień Cieśli lub Kuźnię")
				return
			var batches := int(click.get("batches", 1))
			var production_mode := int(click.get("production_mode", 0))
			if production_mode != 3 and _hud.station_recipe_panel.open_for(_world,cell,batches,production_mode):
				_hud.set_status("Wybierz produkt tego stanowiska.")
				return
			if production_mode != 0:
				var payload := {"mode": 0 if production_mode == 3 else production_mode,
					"limit": batches, "active": production_mode != 3}
				var policy_result := _issue_world_command(GameCommand.Kind.SET_PRODUCTION_POLICY, cell, payload)
				_hud.set_status(("Produkcja ciągła włączona" if production_mode == 1 else
					"Produkcja do zapasu %d włączona" % batches if production_mode == 2 else "Automatyczna produkcja wyłączona")
					if policy_result.accepted > 0 else "Wybierz ukończone stanowisko produkcji")
				return
			var result := _issue_world_command(GameCommand.Kind.CRAFT, cell, {"batches": batches})
			var accepted := int(result.accepted)
			if accepted > 0:
				var station_id := int(_world.get_voxel_material(cell)) as Catalog.BlockType
				_hud.set_status("Zlecono %d partii: %s · czeka na składniki i pracownika" % [accepted, Catalog.craft_text(station_id)])
			else:
				_hud.set_status("Kolejka jest pełna — zmniejsz liczbę partii lub poczekaj na ukończenie zleceń" if result.reason == "queue_capacity"
					else "Nie można przyjąć partii · sprawdź ukończenie stanowiska i dostępność świata")
		Mode.STORAGE:
			var cell := _world.pick_mine_cell(screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT and _world.get_warehouse().has_stockpile(cell):
				_hud.stockpile_filter_panel.open_for(_world, cell)
			else:
				_hud.set_status("Wybierz ukończoną płytkę Magazynu")
		Mode.DECONSTRUCT:
			# The same physics-only picking supports greedy structures and
			# functional prefabs. Ownership, not a shared terrain ID, decides.
			var cell := _world.pick_mine_cell(screen)
			if cell == VoxelWorldManager.NO_BUILD_HIT or not _world.can_deconstruct(cell):
				_hud.set_status("Wybierz ukończoną konstrukcję gracza · teren i projekty nie podlegają rozbiórce")
				return
			var accepted: bool = _issue_world_command(GameCommand.Kind.DECONSTRUCT, cell).accepted > 0
			_hud.set_status("Zlecono rozbiórkę · cywil odzyska materiały po 2 s pracy" if accepted
				else "Nie można zlecić rozbiórki tej konstrukcji")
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
			var accepted: bool = _issue_world_command(GameCommand.Kind.SUMMON).accepted > 0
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


func _is_selectable(worker: WorkerAI) -> bool:
	return is_instance_valid(worker) and worker.is_inside_tree() and not worker.is_queued_for_deletion() \
		and worker.is_alive() and worker.is_visible_in_tree() and worker._world == _world \
		and worker.faction_id == Faction.Id.PLAYER \
		and worker.is_in_group("voxel_workers")


func set_selected_workers(workers: Array[WorkerAI]) -> void:
	var accepted: Array[WorkerAI] = []
	for worker: WorkerAI in workers:
		if is_instance_valid(worker) and _is_selectable(worker) and not accepted.has(worker):
			accepted.append(worker)
	for worker: WorkerAI in selected_workers:
		if is_instance_valid(worker):
			worker.set_selected(false)
			if worker.died.is_connected(_on_selected_worker_died):
				worker.died.disconnect(_on_selected_worker_died)
	selected_workers = accepted
	_refresh_unit_panel()
	for worker: WorkerAI in selected_workers:
		worker.set_selected(true)
		worker.died.connect(_on_selected_worker_died)
	if is_instance_valid(_hud) and mode == Mode.SELECT:
		_hud.set_status("Zaznaczono: %d · PPM na teren: bezpośredni ruch" % selected_workers.size())


func clear_selection() -> void:
	set_selected_workers([])


func _prune_selection() -> void:
	for worker: WorkerAI in selected_workers:
		# Freed Object nie może trafić nawet jako argument typowany WorkerAI.
		if not is_instance_valid(worker) or not _is_selectable(worker):
			set_selected_workers(selected_workers)
			return


func _on_selected_worker_died() -> void:
	_prune_selection()


func select_workers_in_rect(rectangle: Rect2) -> void:
	var camera := get_viewport().get_camera_3d()
	var selected: Array[WorkerAI] = []
	var rect := rectangle.abs()
	var screen := get_viewport().get_visible_rect()
	if camera != null:
		for worker: WorkerAI in _world.get_workers():
			if not _is_selectable(worker):
				continue
			# Punkt logicznej kapsułki: nie podskakuje razem z animacją modelu.
			var center := worker.to_global(Vector3(0, 0.85, 0))
			if camera.is_position_behind(center) or not camera.is_position_in_frustum(center):
				continue
			var point := camera.unproject_position(center)
			if screen.has_point(point) and rect.has_point(point):
				selected.append(worker)
	set_selected_workers(selected)


func _begin_selection_drag(screen: Vector2) -> void:
	is_dragging_selection = true
	_selection_start = screen
	_refresh_selection_box()


func _refresh_selection_box() -> void:
	if not is_instance_valid(_selection_box):
		return
	if is_dragging_selection and _selection_pointer.distance_to(_selection_start) >= SELECTION_DRAG_THRESHOLD:
		_selection_box.show_drag(_selection_start, _selection_pointer)
	else:
		_selection_box.cancel()


func _finish_selection_drag(screen: Vector2) -> void:
	var start := _selection_start
	_cancel_selection_drag()
	if _hud.is_pointer_over_ui(screen) or not get_viewport().get_visible_rect().has_point(screen):
		return
	if screen.distance_to(start) >= SELECTION_DRAG_THRESHOLD:
		select_workers_in_rect(Rect2(start, screen - start))
	else:
		var worker := _pick_worker(screen)
		var selected: Array[WorkerAI] = []
		if worker != null:
			selected.append(worker)
		set_selected_workers(selected)


func _cancel_selection_drag() -> void:
	is_dragging_selection = false
	_selection_button_down = false
	if is_instance_valid(_selection_box):
		_selection_box.cancel()


func _pick_worker(screen: Vector2) -> WorkerAI:
	var candidates: Array = []
	for worker: WorkerAI in _world.get_workers():
		if _is_selectable(worker):
			candidates.append(worker)
	return _pick_capsule_actor(screen, candidates) as WorkerAI


func _pick_enemy(screen: Vector2) -> EnemyAI:
	var candidates: Array = []
	for enemy: EnemyAI in _world.get_node("Enemies").get_children():
		if enemy.is_alive() and enemy.faction_id == Faction.Id.HOSTILE:
			candidates.append(enemy)
	return _pick_capsule_actor(screen, candidates) as EnemyAI


func _pick_capsule_actor(screen: Vector2, candidates: Array) -> Node3D:
	# Kapsułki mają collision_layer=0 (nie blokują siebie). Ray/capsule jest
	# analityczny, więc zaznaczanie nie wymaga nowych Area3D w broadphase Jolt.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var nearest := camera.far
	var picked: Node3D
	for worker: Node3D in candidates:
		var collider := worker.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collider == null or not collider.shape is CapsuleShape3D:
			continue
		var local_origin := collider.to_local(origin)
		var local_direction := collider.global_basis.inverse() * direction
		var distance := _ray_capsule_distance(local_origin, local_direction, collider.shape as CapsuleShape3D)
		if distance >= 0.0 and distance < nearest:
			picked = worker
			nearest = distance
	if picked == null:
		return null
	# Jeden raycast dopiero na kliknięcie: skała, drzewo, kryształ czy gruz
	# przed jednostką zasłaniają ją. Prostokąt działa przez projekcję, bez rayów.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * nearest, 1 | 2 | 4 | 8 | 16 | 32)
	query.collide_with_areas = true
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(query)
	return picked if hit.is_empty() else null


func _ray_capsule_distance(origin: Vector3, direction: Vector3, shape: CapsuleShape3D) -> float:
	var radius := shape.radius
	var half_segment := maxf(0.0, shape.height * 0.5 - radius)
	var nearest := INF
	# Środkowy cylinder, następnie dwie sferyczne końcówki. Parametr t
	# pozostaje odległością świata także po transformacji/skali kolidera.
	var a := direction.x * direction.x + direction.z * direction.z
	var b := 2.0 * (origin.x * direction.x + origin.z * direction.z)
	var c := origin.x * origin.x + origin.z * origin.z - radius * radius
	var discriminant := b * b - 4.0 * a * c
	if a > 0.000001 and discriminant >= 0.0:
		var root := sqrt(discriminant)
		for distance: float in [(-b - root) / (2.0 * a), (-b + root) / (2.0 * a)]:
			if distance >= 0.0 and absf(origin.y + direction.y * distance) <= half_segment:
				nearest = minf(nearest, distance)
	for y: float in [-half_segment, half_segment]:
		var relative := origin - Vector3(0, y, 0)
		a = direction.length_squared()
		b = 2.0 * relative.dot(direction)
		c = relative.length_squared() - radius * radius
		discriminant = b * b - 4.0 * a * c
		if a <= 0.000001 or discriminant < 0.0:
			continue
		var distance := (-b - sqrt(discriminant)) / (2.0 * a)
		if distance >= 0.0:
			nearest = minf(nearest, distance)
	return nearest


## Flaga jest celem kontekstowym PPM; nie wydajemy potem rozkazu ruchu.
func _issue_context_order(screen: Vector2, allow_move: bool = true) -> void:
	_prune_selection()
	if selected_workers.is_empty():
		if allow_move:
			_hud.set_status("Najpierw zaznacz pracownika lub grupę jednostek")
		return
	if allow_move:
		var enemy := _pick_enemy(screen)
		if enemy != null:
			_issue_selected_unit_order(GameCommand.Kind.ATTACK, Vector3i.ZERO, _world.get_entity_id(enemy))
			return
		if _world._pick_weapon_rack(screen):
			issue_selected_rearm(_world._picked_rack)
			_world._picked_rack = null
			return
	var marker := _world.pick_task_marker(screen)
	if marker != null:
		var command := _world.make_game_command(GameCommand.Kind.ASSIGN_MARKER,
			_selected_entity_ids(), Vector3i.ZERO, _world.get_entity_id(marker), marker.revision)
		var result := _world.execute_game_command(command)
		_show_order_result(result, selected_workers.size(), "Przydział do flagi (cywile)")
		return
	if allow_move:
		_issue_direct_move(screen)


func _refresh_unit_panel() -> void:
	if not is_instance_valid(_hud):
		return
	var knights := 0
	for worker: WorkerAI in selected_workers:
		if is_instance_valid(worker) and worker.role == WorkerAI.Role.KNIGHT:
			knights += 1
	_hud.update_unit_selection(selected_workers.size(), knights, mode == Mode.SELECT, selected_workers.filter(func(worker: WorkerAI): return is_instance_valid(worker) and worker.automatic_targeting).size())
	_hud.update_unit_details(selected_workers)


func select_role(role: int, additive: bool = false) -> void:
	if not _world.can_issue_orders() or role not in [WorkerAI.Role.CIVILIAN, WorkerAI.Role.KNIGHT]: return
	var chosen: Array[WorkerAI] = []
	if additive: chosen.assign(selected_workers)
	for worker: WorkerAI in _world.get_workers():
		if _is_selectable(worker) and worker.role == role and worker not in chosen: chosen.append(worker)
	set_mode(Mode.SELECT)
	set_selected_workers(chosen)
	_hud.set_status("Zaznaczono %d jednostek · Ctrl + 1–9 zapisuje grupę" % selected_workers.size())


func store_selection_group(slot: int) -> void:
	if not _world.can_issue_orders(): return
	_prune_selection()
	var count: int = _world.selection_groups.store(slot, selected_workers)
	_hud.set_status("Grupa %d: zapisano %d jednostek · %d wywołuje, Shift + %d dodaje" % [slot, count, slot, slot])


func recall_selection_group(slot: int, additive: bool = false) -> void:
	if not _world.can_issue_orders(): return
	var chosen: Array[WorkerAI] = []
	if additive: chosen.assign(selected_workers)
	for worker: WorkerAI in _world.selection_groups.members(slot):
		if _is_selectable(worker) and worker not in chosen: chosen.append(worker)
	set_mode(Mode.SELECT)
	set_selected_workers(chosen)
	_hud.set_status("Grupa %d: wybrano %d jednostek" % [slot, selected_workers.size()])


func _queue_automatic_targeting(enabled: bool) -> void:
	if not _world.can_issue_orders() or get_tree().paused: return
	_prune_selection()
	var ids: Array[int] = []
	for worker: WorkerAI in selected_workers: ids.append(_world.get_entity_id(worker))
	if ids.is_empty(): return
	var command := _world.make_game_command(GameCommand.Kind.SET_AUTOMATIC_TARGETING,ids,Vector3i.ZERO,0,0,{"enabled":enabled})
	_clicks.append({"screen":Vector2.ZERO,"action":"automatic_targeting","command":command})


func _queue_unit_order(kind: int) -> void:
	if not _world.can_issue_orders():
		return
	if kind in [GameCommand.Kind.DEFEND, GameCommand.Kind.ATTACK_MOVE]:
		set_mode(Mode.SELECT)
		_unit_point_order = kind
		_hud.set_status("Wskaż punkt na terenie dla wybranych rycerzy")
	else:
		_clicks.append({"screen": Vector2.ZERO, "action": "unit_order", "kind": kind})


func _queue_intent_priority(intent_id: int, priority: int) -> void:
	if not _world.can_issue_orders() or get_tree().paused: return
	_clicks.append({"screen": Vector2.ZERO, "action": "intent_priority", "intent_id": intent_id, "priority": priority})


func _queue_intent_edit(intent_id: int, active: bool, cancel: bool) -> void:
	if not _world.can_issue_orders() or get_tree().paused:
		return
	_clicks.append({"screen": Vector2.ZERO, "action": "intent_edit", "intent_id": intent_id, "active": active, "cancel": cancel})


func _queue_production_policy_edit(cell: Vector3i, target_id: int, mode: int, limit: int, active: bool) -> void:
	if not _world.can_issue_orders() or get_tree().paused: return
	_clicks.append({"screen": Vector2.ZERO, "action": "policy_edit", "cell": cell,
		"target_id": target_id, "mode": mode, "limit": limit, "active": active})


func _queue_stockpile_filter(cell: Vector3i, target_id: int, material_key: String, max_count: int) -> void:
	if not _world.can_issue_orders() or get_tree().paused: return
	_clicks.append({"screen": Vector2.ZERO, "action": "stockpile_filter", "cell": cell,
		"target_id": target_id, "material_key": material_key, "max_count": max_count})


func _issue_selected_unit_order(kind: int, cell := Vector3i.ZERO, target_id: int = 0) -> void:
	_prune_selection()
	if kind == GameCommand.Kind.REARM:
		issue_selected_rearm()
		return
	var ids: Array[int] = []
	for worker: WorkerAI in selected_workers:
		if kind in [GameCommand.Kind.DEFEND, GameCommand.Kind.ATTACK, GameCommand.Kind.ATTACK_MOVE] and worker.role != WorkerAI.Role.KNIGHT:
			continue
		ids.append(_world.get_entity_id(worker))
	if ids.is_empty():
		_hud.set_status("Zaznacz odpowiednie jednostki; rozkazy walki wymagają rycerzy")
		return
	var command := _world.make_game_command(kind as GameCommand.Kind, ids, cell, target_id)
	var result := _world.execute_game_command(command)
	_show_order_result(result, ids.size(), "Rozkaz przyjęty")


func _show_order_result(result: Dictionary, count: int, title: String) -> void:
	if result.reason == "navigation_pending":
		_hud.set_status("Przyjęto %d jednostek · czekam na nawigację; ruch wznowi się automatycznie" % result.accepted)
	elif result.reason == "path":
		_hud.set_status("Brak bezpiecznej drogi dla całej grupy · dotychczasowe rozkazy zachowane")
	elif result.reason == "formation_capacity":
		_hud.set_status("Brak dostępnych miejsc wokół celu · wybierz bardziej otwarty punkt")
	elif result.reason == "marker_capacity":
		_hud.set_status("Limit ekipy kopalni nie mieści całej grupy. Zmniejsz zaznaczenie lub zwiększ limit; dotychczasowe rozkazy zachowane.")
	else:
		_hud.set_status("%s: %d/%d jednostek" % [title, result.accepted, count])


func issue_selected_rearm(explicit_rack: WeaponRack = null) -> void:
	_prune_selection()
	var count := 0
	for worker: WorkerAI in selected_workers:
		if worker.role != WorkerAI.Role.CIVILIAN:
			continue
		var racks: Array[WeaponRack] = [explicit_rack] if explicit_rack != null else _world.get_weapon_racks()
		racks.sort_custom(func(a: WeaponRack, b: WeaponRack) -> bool:
			return worker.global_position.distance_squared_to(a.global_position) < worker.global_position.distance_squared_to(b.global_position))
		for rack: WeaponRack in racks:
			if rack.faction_id != Faction.Id.PLAYER or not rack.has_equipment():
				continue
			var result := _world.execute_game_command(_world.make_rearm_command(worker, rack))
			if int(result.accepted) > 0:
				count += 1
				break
	_hud.set_status("Idzie po wyposażenie: %d · każdy rycerz wymaga osobnego miecza" % count)


func _issue_direct_move(screen: Vector2) -> void:
	_prune_selection()
	if selected_workers.is_empty():
		_hud.set_status("Najpierw zaznacz pracownika lub grupę jednostek")
		return
	var target := _world.pick_mine_cell(screen)
	if target == VoxelWorldManager.NO_BUILD_HIT:
		_hud.set_status("Wskaż teren, po którym jednostki mogą przejść")
		return
	var command := _world.make_game_command(GameCommand.Kind.MOVE, _selected_entity_ids(), target)
	var result := _world.execute_game_command(command)
	_show_order_result(result, selected_workers.size(), "Rozkaz ruchu")


func _issue_world_command(kind: GameCommand.Kind, cell: Vector3i = Vector3i.ZERO, payload: Dictionary = {}) -> Dictionary:
	return _world.execute_game_command(_world.make_world_command(kind, cell, payload))


func _selected_entity_ids() -> Array[int]:
	var ids: Array[int] = []
	for worker: WorkerAI in selected_workers:
		ids.append(_world.get_entity_id(worker))
	return ids


func _place_quarry(anchor: Vector3i) -> void:
	if not Integrity.contains(anchor):
		return
	# Pełny kamieniołom zawsze mieści 3×3; przy prawym/dolnym brzegu
	# przesuwamy początek strefy zamiast obcinać przestrzeń dla schodów.
	anchor = _fit_quarry_anchor(anchor, true)
	_cancel_marker_drag(true)
	_deselect_task_marker()
	_hud.set_quarry_editing(false)
	_hud.set_quarry_allocation(0)
	_hud.set_quarry_task_type(TaskMarker3D.TaskType.QUARRY)
	_hud.set_quarry_stairs(true)
	_quarry_anchor = anchor
	_quarry_active = true
	_hud.set_quarry_bounds(Vector3i(Integrity.SIZE_X - anchor.x, anchor.y + 1, Integrity.SIZE_Z - anchor.z))
	_marker.configure(_world, anchor, _hud.get_quarry_size())
	_hud.show_quarry_panel(true)
	_hud.set_status("Kamieniołom min. 3×3 · naturalne schody pozostaną przy krawędzi · zatwierdź objętość")


func _fit_quarry_anchor(anchor: Vector3i, preserve_stairs: bool) -> Vector3i:
	var side_minimum := 3 if preserve_stairs else 1
	return Vector3i(clampi(anchor.x, 0, Integrity.SIZE_X - side_minimum),
		clampi(anchor.y, 0, Integrity.SIZE_Y - 1),
		clampi(anchor.z, 0, Integrity.SIZE_Z - side_minimum))


func _on_quarry_size_changed(size: Vector3i) -> void:
	if _quarry_active:
		var normalized := TaskMarker3D.normalize_volume(_quarry_anchor, size, true)
		_hud.set_quarry_size(normalized)
		_marker.set_size(normalized)
	else:
		var marker := get_selected_task_marker()
		if marker != null:
			_marker_edits.size = marker.normalize_size(size)


func _delete_selected_marker() -> void:
	if get_selected_task_marker() != null:
		_marker_edits.delete = true


func _apply_marker_edits() -> void:
	var marker := get_selected_task_marker()
	var edits := _marker_edits.duplicate()
	_marker_edits.clear()
	if marker == null:
		return
	if edits.get("delete", false):
		_cancel_marker_drag(false)
		_issue_marker_command(marker, GameCommand.Kind.MARKER_DELETE)
		return
	if edits.has("size"):
		_issue_marker_command(marker, GameCommand.Kind.MARKER_RESIZE, Vector3i.ZERO, {"size": edits.size})


func _issue_marker_command(marker: TaskMarker3D, kind: GameCommand.Kind,
		cell: Vector3i = Vector3i.ZERO, payload: Dictionary = {}) -> Dictionary:
	return _world.execute_game_command(_world.make_game_command(kind, [], cell,
		_world.get_entity_id(marker), marker.revision, payload))


func get_selected_task_marker() -> TaskMarker3D:
	var marker := _selected_task_marker.get_ref() as TaskMarker3D if _selected_task_marker != null else null
	return marker if is_instance_valid(marker) and not marker.is_queued_for_deletion() else null


func _select_task_marker(marker: TaskMarker3D) -> void:
	if marker._world != _world or marker.faction_id != Faction.Id.PLAYER:
		return
	set_mode(Mode.QUARRY)
	_selected_task_marker = weakref(marker)
	marker.zone_changed.connect(_on_selected_marker_zone_changed)
	marker.allocation_changed.connect(_on_selected_marker_allocation_changed)
	marker.marker_removed.connect(_on_selected_marker_removed)
	_refresh_marker_panel()
	_hud.show_quarry_panel(true)
	_hud.set_status(marker.task_label() + " · przeciągnij LPM: przenieś · suwaki: rozmiar · PPM z ekipą: przydziel")


func _deselect_task_marker() -> void:
	var marker := get_selected_task_marker()
	if marker != null:
		marker.zone_changed.disconnect(_on_selected_marker_zone_changed)
		marker.allocation_changed.disconnect(_on_selected_marker_allocation_changed)
		marker.marker_removed.disconnect(_on_selected_marker_removed)
	_selected_task_marker = null
	_marker_edits.clear()


func _refresh_marker_panel() -> void:
	var marker := get_selected_task_marker()
	if marker == null:
		return
	_hud.set_quarry_task_type(marker.task_type)
	_hud.set_quarry_stairs(marker.preserve_stairs)
	_hud.set_quarry_bounds(Vector3i(Integrity.SIZE_X - marker.anchor.x,
		(marker.anchor.y if marker.task_type == TaskMarker3D.TaskType.TUNNEL else (marker.anchor.y + 1 if marker.task_type == TaskMarker3D.TaskType.QUARRY else 1)), Integrity.SIZE_Z - marker.anchor.z), false)
	_hud.set_quarry_size(marker.volume)
	_hud.set_quarry_allocation(marker.assigned_workers.size())
	_hud.set_quarry_editing(true)


func _on_selected_marker_zone_changed(_marker_node: TaskMarker3D, _revision: int) -> void:
	_refresh_marker_panel()


func _on_selected_marker_allocation_changed(_marker_node: TaskMarker3D) -> void:
	_refresh_marker_panel()


func _on_selected_marker_removed(_marker_node: TaskMarker3D) -> void:
	is_dragging_marker = false
	_selected_task_marker = null
	_marker_edits.clear()
	if is_instance_valid(_hud):
		_hud.show_quarry_panel(false)


func _begin_marker_drag(screen: Vector2) -> void:
	var marker := get_selected_task_marker()
	if marker == null:
		return
	is_dragging_marker = true
	if _issue_marker_command(marker, GameCommand.Kind.MARKER_BEGIN).accepted == 0:
		is_dragging_marker = false
		return
	_marker_drag_origin = marker.anchor
	_marker_drag_volume = marker.volume
	_marker_drag_start = screen
	_marker_drag_pointer = screen
	_marker_motion_dirty = false
	_marker_drag_started = false
	_marker_grab_offset = Vector3i.ZERO
	var picked := _world.pick_marker_ground_cell(screen)
	if picked != VoxelWorldManager.NO_BUILD_HIT:
		_marker_grab_offset = Vector3i(marker.anchor.x - picked.x, 0, marker.anchor.z - picked.z)


func _update_marker_drag(screen: Vector2) -> void:
	var marker := get_selected_task_marker()
	if marker == null or not is_dragging_marker or _hud.is_pointer_over_ui(screen):
		return
	if not _marker_drag_started:
		if screen.distance_to(_marker_drag_start) < 6.0:
			return
		_marker_drag_started = true
	var picked := _world.pick_marker_ground_cell(screen)
	if picked != VoxelWorldManager.NO_BUILD_HIT:
		_issue_marker_command(marker, GameCommand.Kind.MARKER_MOVE,
			_fit_quarry_anchor(picked + _marker_grab_offset, marker.preserve_stairs), {"size": _marker_drag_volume})


func _cancel_marker_drag(restore: bool) -> void:
	if is_dragging_marker:
		var marker := get_selected_task_marker()
		if marker != null:
			_issue_marker_command(marker, GameCommand.Kind.MARKER_FINISH, Vector3i.ZERO, {"restore": restore})
	is_dragging_marker = false
	_marker_motion_dirty = false
	_marker_drag_started = false


func _confirm_quarry() -> void:
	# UI may signal outside physics: task creation is deferred to next tick.
	if _quarry_active:
		_confirmed_anchor = _quarry_anchor
		_confirmed_size = TaskMarker3D.normalize_volume(_quarry_anchor, _hud.get_quarry_size(), true)
		_quarry_commit = true


func _cancel_quarry() -> void:
	_cancel_marker_drag(true)
	_deselect_task_marker()
	_quarry_active = false
	_quarry_commit = false
	_marker.cancel()
	_hud.show_quarry_panel(false)
	if mode == Mode.QUARRY:
		_hud.set_status("LPM: ustaw początek kamieniołomu")


func _update_build_preview() -> void:
	if is_dragging_build:
		if is_instance_valid(_preview):
			_preview.hide()
		if mode == Mode.BUILD and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
				and _drag_has_anchor and not _hud.is_pointer_over_ui(_drag_pointer):
			_update_build_drag(_drag_pointer)
		else:
			_hide_preview()
			_mark_drag_preview_dirty()
		return
	_hide_preview()
	if mode != Mode.BUILD or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	var screen := get_viewport().get_mouse_position()
	if _hud.is_pointer_over_ui(screen) or get_viewport().get_camera_3d() == null:
		return
	var cell := _world.pick_build_cell(screen)
	if cell == VoxelWorldManager.NO_BUILD_HIT:
		return
	if _hud.build_shape > 0:
		_drag_block = selected_block
		_drag_rotation = block_rotation
		_drag_shape = _hud.build_shape
		_drag_layers = int(_hud.build_layers_spin.value)
		var cells := BuildShape.generate(cell, cell, _drag_dimensions(), _drag_shape, _drag_layers)
		if cells != _drag_cells:
			_drag_cells = cells
			_mark_drag_preview_dirty()
		if _drag_preview_dirty or _drag_preview_elapsed >= PREVIEW_VALIDATION_INTERVAL:
			_validate_shape()
			_drag_preview_dirty = false
			_drag_preview_elapsed = 0.0
			_render_build_line()
		else:
			for index in range(_drag_previews.size()): _drag_previews[index].visible = index < _drag_cells.size()
		return
	_show_build_preview(cell)


func _on_world_reset() -> void:
	if is_instance_valid(_hud.station_recipe_panel): _hud.station_recipe_panel.close()
	block_rotation = 0
	clear_selection()
	set_mode(Mode.SELECT)


func _cancel_chop_area() -> void:
	_chop_area_down = false
	_chop_area_dragging = false
	_chop_area_cell = Vector3i(-1, -1, -1)
	if is_instance_valid(_selection_box): _selection_box.cancel()


func _finish_chop_area(screen: Vector2) -> void:
	var start := _chop_area_cell
	_cancel_chop_area()
	if _hud.is_pointer_over_ui(screen) or not get_viewport().get_visible_rect().has_point(screen): return
	var finish := _world.pick_mine_cell(screen)
	if finish == VoxelWorldManager.NO_BUILD_HIT: return
	if _hud.forestry_zone_toggle.button_pressed:
		if _hud.area_task_option.selected == 2:
			var height := mini(int(_hud.area_height_spin.value), Integrity.SIZE_Y - start.y)
			if height < 2 or start.y < 1:
				_hud.set_status("Wskaż dolny blok ściany nad podłogą; tunel potrzebuje co najmniej dwóch warstw.")
				return
			var result := _issue_world_command(GameCommand.Kind.TUNNEL_AREA, start, {"end": finish, "height": height})
			_hud.set_status("Tunel utworzony · zaznacz ekipę i PPM na flagę przy wejściu." if result.accepted > 0 else "Nie można utworzyć tunelu.")
			return
		var cleanup: bool = _hud.area_task_option.selected == 1
		var result := _issue_world_command(GameCommand.Kind.CLEANUP_AREA if cleanup else GameCommand.Kind.FORESTRY_AREA, start, {"end": finish})
		_hud.set_status(("Strefa zbierania" if cleanup else "Strefa ścinania") + (" utworzona · zaznacz cywilów i PPM na flagę." if result.accepted > 0 else " nie została utworzona."))
		return
	var result := _issue_world_command(GameCommand.Kind.CHOP_AREA, start, {"end": finish})
	_hud.set_status("Zlecono ścinanie %d drzew z obszaru · cele zachowują się po zapisie" % result.accepted if result.accepted > 0
		else "Brak nowych drzew lub miejsca w kolejce · ścinanie obszaru nie zostało dodane")


func _cancel_world_clicks() -> void:
	# Release nad HUD anuluje gest terenu, ale SpinBox emituje wartość na press.
	# Zachowaj jawne polecenia kontrolek aż do kroku fizyki.
	for index in range(_clicks.size() - 1, -1, -1):
		if _clicks[index].get("action", "") not in ["unit_order", "automatic_targeting", "intent_priority", "intent_edit", "policy_edit", "recipe_command", "stockpile_filter", "marker_activity", "marker_limit", "marker_filter", "marker_staffing", "marker_inspect"]:
			_clicks.remove_at(index)

func _clear_pending_input() -> void:
	_unit_point_order = -1
	_clicks.clear()
	_cancel_selection_drag()
	_cancel_chop_area()
	_quarry_commit = false
	_marker_edits.clear()
	_cancel_marker_drag(true)
	_refresh_marker_panel() # GUI szkic anulowany przed tickiem: pokaż rzeczywisty stan.
	_cancel_build_drag()


func suspend_player_input() -> void:
	_clear_pending_input()
	_hide_preview()
	var library_tool := get_node_or_null("BlueprintLibraryTool")
	if library_tool != null: library_tool._cancel()


func _begin_build_drag(screen: Vector2, block_type: Catalog.BlockType, rotation: int, shape: int = 0, layers: int = 1) -> void:
	# Input may already contain motion received between press and this tick.
	var latest_pointer := _drag_pointer if is_dragging_build else screen
	var anchor := _world.pick_build_cell(screen)
	if anchor == VoxelWorldManager.NO_BUILD_HIT or not _world.can_issue_orders():
		_cancel_build_drag()
		return
	is_dragging_build = true
	_build_button_down = true
	_drag_has_anchor = true
	_drag_block = block_type
	_drag_rotation = Catalog.normalize_rotation(rotation)
	_drag_shape = shape
	_drag_layers = layers
	start_cell = anchor
	end_cell = anchor
	_drag_pointer = latest_pointer
	# Preserve the initial pick even when it hits a wall's side rather than its
	# top. Subsequent picks use this fixed horizontal plane, including over void.
	_drag_plane_offset = Vector3.ZERO
	var intersection := _intersect_build_plane(screen)
	if intersection.is_finite():
		_drag_plane_offset = Vector3(anchor) + Vector3(0.5, 0.0, 0.5) - intersection
	_drag_cells.clear()
	_mark_drag_preview_dirty()
	_update_build_drag(_drag_pointer)


func _intersect_build_plane(screen: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3(INF, INF, INF)
	var origin := _world.to_local(camera.project_ray_origin(screen))
	var direction := _world.global_basis.inverse() * camera.project_ray_normal(screen)
	if absf(direction.y) < 0.000001:
		return Vector3(INF, INF, INF)
	var distance := (float(start_cell.y) - origin.y) / direction.y
	if distance < 0.0 or distance > camera.far:
		return Vector3(INF, INF, INF)
	return origin + direction * distance


func _pick_drag_cell(screen: Vector2) -> Vector3i:
	var intersection := _intersect_build_plane(screen)
	if not intersection.is_finite():
		return VoxelWorldManager.NO_BUILD_HIT
	var point := intersection + _drag_plane_offset
	# A cursor far beyond the map cannot allocate an unbounded number of ghosts.
	return Vector3i(clampi(floori(point.x), 0, Integrity.SIZE_X - 1), start_cell.y,
		clampi(floori(point.z), 0, Integrity.SIZE_Z - 1))


func _drag_dimensions() -> Vector3i:
	var result := Vector3i.ONE
	for offset: Vector3i in Catalog.footprint(_drag_block, _drag_rotation):
		result = result.max(offset + Vector3i.ONE)
	return result


func _update_build_drag(screen: Vector2) -> void:
	if not is_dragging_build or not _drag_has_anchor:
		return
	var picked := _pick_drag_cell(screen)
	if picked == VoxelWorldManager.NO_BUILD_HIT:
		_hide_preview()
		_mark_drag_preview_dirty()
		return
	end_cell = picked
	var cells := BuildLine.get_block_line(start_cell, end_cell, _drag_dimensions()) if _drag_shape == 0 else BuildShape.generate(start_cell, end_cell, _drag_dimensions(), _drag_shape, _drag_layers)
	if cells != _drag_cells:
		_drag_cells = cells
		_mark_drag_preview_dirty()
	if _drag_preview_dirty or _drag_preview_elapsed >= PREVIEW_VALIDATION_INTERVAL:
		if _drag_shape == 0: _drag_validity = _world.preview_bulk_blueprints(_drag_cells, _drag_block, _drag_rotation)
		else: _validate_shape()
		_drag_preview_dirty = false
		_drag_preview_elapsed = 0.0
		_render_build_line()

func _validate_shape() -> void:
	var valid := not _drag_cells.is_empty() and _world.preview_blueprint_design(BuildShape.origin(_drag_cells), BuildShape.entries(_drag_cells, _drag_block, _drag_rotation))
	_drag_validity.clear()
	for cell: Vector3i in _drag_cells: _drag_validity.append(valid)
	if is_dragging_build:
		_hud.set_status("%d prefabów · %d warstw · całość %s · koszt: %s" % [_drag_cells.size(), _drag_layers, "dostępna" if valid else "odrzucona (kolizja / podpora / limit)", _shape_cost_text()])

func _shape_cost_text() -> String:
	return preload("res://scripts/blueprint_library.gd").cost_text(BuildShape.entries(_drag_cells, _drag_block, _drag_rotation)) if not _drag_cells.is_empty() else "—"


func _render_build_line() -> void:
	# Grow only as needed; moving the cursor reuses sanitized prefab instances.
	while _drag_previews.size() < _drag_cells.size():
		var preview := Catalog.instantiate_preview(_drag_block)
		if preview == null:
			return
		preview.name = "BuildLinePreview%d" % _drag_previews.size()
		var meshes: Array[MeshInstance3D] = []
		_collect_preview_meshes(preview, meshes)
		_world.add_child(preview)
		_drag_previews.append(preview)
		_drag_preview_meshes.append(meshes)
	for index in range(_drag_previews.size()):
		var preview := _drag_previews[index]
		preview.visible = index < _drag_cells.size()
		if not preview.visible:
			continue
		preview.transform = Catalog.placement_transform(_drag_block, _drag_rotation, _drag_cells[index])
		var valid := index < _drag_validity.size() and _drag_validity[index]
		for mesh: MeshInstance3D in _drag_preview_meshes[index]:
			mesh.material_override = _valid_material if valid else _invalid_material


func _finish_build_drag(screen: Vector2) -> void:
	if not is_dragging_build or not _drag_has_anchor:
		_cancel_build_drag()
		return
	if _hud.is_pointer_over_ui(screen) or _pick_drag_cell(screen) == VoxelWorldManager.NO_BUILD_HIT:
		_cancel_build_drag()
		return
	_update_build_drag(screen)
	var planned := _drag_cells.size()
	# Revalidate current world state, regardless of the cached preview colors.
	var atomic := _drag_shape > 0
	var accepted := 0
	if atomic:
		if not _drag_cells.is_empty(): accepted = _issue_world_command(GameCommand.Kind.BUILD_DESIGN, BuildShape.origin(_drag_cells), {"entries": BuildShape.entries(_drag_cells, _drag_block, _drag_rotation)}).accepted
	else:
		accepted = _issue_world_command(GameCommand.Kind.BUILD_LINE, Vector3i.ZERO, {"cells": _drag_cells, "block": int(_drag_block), "rotation": _drag_rotation}).accepted
	_cancel_build_drag()
	_hud.set_status("Ustawiono całą grupę: %d prefabów." % accepted if atomic and accepted > 0 else "Cała grupa odrzucona: kolizja, podpora lub limit 512 prefabów / 4096 komórek." if atomic else "Postawiono %d / %d projektów · czerwone pola pominięto · przeciągnij LPM: następna linia" % [accepted, planned])


func _mark_drag_preview_dirty() -> void:
	_drag_preview_dirty = true


func _cancel_build_drag() -> void:
	is_dragging_build = false
	_build_button_down = false
	_drag_has_anchor = false
	_drag_cells.clear()
	_drag_validity.clear()
	_hide_preview()


func _free_drag_previews() -> void:
	for preview: Node3D in _drag_previews:
		if is_instance_valid(preview):
			preview.queue_free()
	_drag_previews.clear()
	_drag_preview_meshes.clear()


func _exit_tree() -> void:
	clear_selection()
	_free_drag_previews()
	if is_instance_valid(_preview):
		_preview.queue_free()
