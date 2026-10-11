class_name PlayerController
extends Node
## Intencje kliknięć są kolejkowane, a raycasty wykonywane wyłącznie w fizyce.

enum Mode { SELECT, QUARRY, BUILD, CRAFT, SUMMON, MINE, DECONSTRUCT }

const Catalog = preload("res://scripts/block_catalog.gd")
const Integrity = preload("res://scripts/structural_integrity_manager.gd")
const BuildLine = preload("res://scripts/voxel_build_line.gd")
const Marquee = preload("res://scripts/selection_marquee.gd")
const PREVIEW_VALIDATION_INTERVAL := 0.1
const SELECTION_DRAG_THRESHOLD := 6.0

@export var world_path: NodePath = ^"../VoxelWorldManager"
@export var hud_path: NodePath = ^"../MainHUD"
@export var quarry_marker_path: NodePath = ^"../QuarryMarker"

var mode := Mode.SELECT
var selected_workers: Array[WorkerAI] = []
var is_dragging_selection := false
var _selection_button_down := false
var _selection_start := Vector2.ZERO
var _selection_pointer := Vector2.ZERO
var _selection_box: SelectionMarquee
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


func _ghost_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func set_mode(next_mode: int) -> void:
	_clicks.clear()
	_cancel_selection_drag()
	_cancel_build_drag()
	_cancel_quarry()
	mode = next_mode as Mode
	_hud.set_mode(mode)
	_hide_preview()
	if mode == Mode.SELECT:
		_hud.set_status("LPM: wybierz / zaznacz grupę · PPM: ruch lub przydział do flagi (%d zaznaczonych)" % selected_workers.size())
	elif mode == Mode.MINE:
		_hud.set_status("LPM: flaga kopania lub ścinanie drzewa · kliknij flagę: przydział i przesuwanie")
	elif mode == Mode.QUARRY:
		_hud.set_status("LPM: ustaw początek kamieniołomu")
	elif mode == Mode.CRAFT:
		_hud.set_status("LPM na pień: 1 kłoda → 2 deski · na kuźnię: 1 ruda + 1 deska → 1 miecz · PPM: zakończ · Esc: pauza")
	elif mode == Mode.SUMMON:
		_hud.set_status("LPM na Kryształ: przyzwij cywila · koszt: 1 ruda · praca: 3 s · PPM: zakończ · Esc: pauza")
	elif mode == Mode.DECONSTRUCT:
		_hud.set_status("LPM na ukończoną konstrukcję: rozbiórka · praca: 2 s · zwrot kosztu budowy · PPM: zakończ")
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
	_hud.set_status("%s: %s · LPM / przeciągnij: projekty · R / rolka: obrót %d° · PPM: anuluj" % [
		Catalog.display_name(selected_block), Catalog.cost_text(selected_block), block_rotation * 90])


func _input(event: InputEvent) -> void:
	if _world.is_world_loading():
		return
	# GUI can consume a release before _unhandled_input. Observe only an
	# already active gesture here; releasing over a panel cancels the plan.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed \
			and (_hud.is_pointer_over_ui(event.position) or not get_viewport().get_visible_rect().has_point(event.position)):
		_clicks.clear()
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
				_clicks.clear()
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
		if event.keycode == KEY_ESCAPE:
			var flow := get_node_or_null("../GameFlowManager")
			if flow != null and flow.owns_game_scene():
				return # ESC należy do menedżera przepływu aktualnej sceny.
			set_mode(Mode.SELECT)
			get_viewport().set_input_as_handled()
		elif mode == Mode.BUILD and (event.physical_keycode == KEY_R or event.keycode == KEY_R):
			_rotate_block(1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and (is_dragging_build or is_dragging_marker or _selection_button_down):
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
		if not _world.can_issue_orders():
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.shift_pressed:
				return # Existing world debug removal owns Shift+LMB.
			var click := {"screen": event.position, "mode": mode,
				"block": selected_block, "rotation": block_rotation}
			if mode == Mode.BUILD:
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
			_clicks.append(click)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var allow_move := mode == Mode.SELECT
			if allow_move:
				_cancel_selection_drag()
				_clicks.clear()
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
	if not _world.enable_controls or not _world.can_issue_orders() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_clear_pending_input()
		_hide_preview()
		return
	if _quarry_commit:
		_quarry_commit = false
		if _quarry_active:
			var marker := _world.create_quarry_marker(_confirmed_anchor, _confirmed_size)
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
	if click.get("action", "") == "context_order":
		_issue_context_order(screen, click.get("allow_move", true))
		return
	if click.get("action", "") == "release":
		if is_dragging_marker:
			_update_marker_drag(screen)
			_cancel_marker_drag(false)
		elif is_dragging_build:
			_finish_build_drag(screen)
		elif is_dragging_selection:
			_finish_selection_drag(screen)
		return
	var picked_marker := _world.pick_task_marker(screen)
	if picked_marker != null:
		_select_task_marker(picked_marker)
		_begin_marker_drag(screen)
		return
	match int(click["mode"]):
		Mode.SELECT:
			_begin_selection_drag(screen)
		Mode.MINE:
			var tree := _world.pick_tree(screen)
			if tree != null:
				var accepted := _world.request_chop(tree)
				_hud.set_status("Zlecono ścięcie drzewa · 3 kłody" if accepted else "Drzewo jest niedostępne")
				return
			var cell := _world.pick_mine_cell(screen)
			if cell != VoxelWorldManager.NO_BUILD_HIT:
				var accepted := _world.request_mine(cell)
				_hud.set_status("Ustawiono flagę kopania · zaznacz ekipę i PPM na flagę" if accepted else "Ten blok nie może otrzymać zlecenia")
		Mode.BUILD:
			if click.get("action", "single") == "begin":
				_begin_build_drag(screen, int(click["block"]) as Catalog.BlockType, int(click["rotation"]))
				return
			if click.get("action", "single") == "end":
				_finish_build_drag(screen)
				return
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
		Mode.DECONSTRUCT:
			# The same physics-only picking supports greedy structures and
			# functional prefabs. Ownership, not a shared terrain ID, decides.
			var cell := _world.pick_mine_cell(screen)
			if cell == VoxelWorldManager.NO_BUILD_HIT or not _world.can_deconstruct(cell):
				_hud.set_status("Wybierz ukończoną konstrukcję gracza · teren i projekty nie podlegają rozbiórce")
				return
			var task_id: int = _world.get_task_manager().add_deconstruct_task(cell)
			_hud.set_status("Zlecono rozbiórkę · cywil odzyska materiały po 2 s pracy" if task_id >= 0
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


func _is_selectable(worker: WorkerAI) -> bool:
	return is_instance_valid(worker) and worker.is_inside_tree() and not worker.is_queued_for_deletion() \
		and worker.is_alive() and worker.is_visible_in_tree() and worker._world == _world \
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
	# Kapsułki mają collision_layer=0 (nie blokują siebie). Ray/capsule jest
	# analityczny, więc zaznaczanie nie wymaga nowych Area3D w broadphase Jolt.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var nearest := camera.far
	var picked: WorkerAI
	for worker: WorkerAI in _world.get_workers():
		if not _is_selectable(worker):
			continue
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
	var marker := _world.pick_task_marker(screen)
	if marker != null:
		var accepted := 0
		for worker: WorkerAI in selected_workers:
			if worker.command_assign_marker(marker):
				accepted += 1
		_hud.set_status("Przydział do flagi: %d/%d jednostek · górnikami mogą być cywile" % [accepted, selected_workers.size()])
		return
	if allow_move:
		_issue_direct_move(screen)


func _issue_direct_move(screen: Vector2) -> void:
	_prune_selection()
	if selected_workers.is_empty():
		_hud.set_status("Najpierw zaznacz pracownika lub grupę jednostek")
		return
	var target := _world.pick_mine_cell(screen)
	if target == VoxelWorldManager.NO_BUILD_HIT:
		_hud.set_status("Wskaż teren, po którym jednostki mogą przejść")
		return
	var accepted := 0
	for worker: WorkerAI in selected_workers:
		if worker.command_direct_move(target):
			accepted += 1
	_hud.set_status("Rozkaz ruchu: %d/%d jednostek · cel %s" % [accepted, selected_workers.size(), target])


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
			_marker_edits.size = TaskMarker3D.normalize_volume(marker.anchor, size, marker.preserve_stairs)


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
		marker.remove_marker()
		return
	if edits.has("size"):
		marker.set_volume(edits.size)


func get_selected_task_marker() -> TaskMarker3D:
	var marker := _selected_task_marker.get_ref() as TaskMarker3D if _selected_task_marker != null else null
	return marker if is_instance_valid(marker) and not marker.is_queued_for_deletion() else null


func _select_task_marker(marker: TaskMarker3D) -> void:
	set_mode(Mode.QUARRY)
	_selected_task_marker = weakref(marker)
	marker.zone_changed.connect(_on_selected_marker_zone_changed)
	marker.allocation_changed.connect(_on_selected_marker_allocation_changed)
	marker.marker_removed.connect(_on_selected_marker_removed)
	_refresh_marker_panel()
	_hud.show_quarry_panel(true)
	_hud.set_status("Flaga kopalni · przeciągnij LPM: przenieś · suwaki: rozmiar · PPM z ekipą: przydziel")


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
	_hud.set_quarry_stairs(marker.preserve_stairs)
	_hud.set_quarry_bounds(Vector3i(Integrity.SIZE_X - marker.anchor.x,
		marker.anchor.y + 1, Integrity.SIZE_Z - marker.anchor.z), false)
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
	marker.begin_relocation()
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
		marker.relocate(_fit_quarry_anchor(picked + _marker_grab_offset, marker.preserve_stairs), _marker_drag_volume)


func _cancel_marker_drag(restore: bool) -> void:
	if is_dragging_marker:
		var marker := get_selected_task_marker()
		if marker != null:
			if restore:
				marker.relocate(_marker_drag_origin)
				marker.set_volume(_marker_drag_volume)
			marker.end_relocation()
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
	_show_build_preview(cell)


func _on_world_reset() -> void:
	block_rotation = 0
	clear_selection()
	set_mode(Mode.SELECT)


func _clear_pending_input() -> void:
	_clicks.clear()
	_cancel_selection_drag()
	_quarry_commit = false
	_marker_edits.clear()
	_cancel_marker_drag(true)
	_refresh_marker_panel() # GUI szkic anulowany przed tickiem: pokaż rzeczywisty stan.
	_cancel_build_drag()


func suspend_player_input() -> void:
	_clear_pending_input()
	_hide_preview()


func _begin_build_drag(screen: Vector2, block_type: Catalog.BlockType, rotation: int) -> void:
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
	var cells := BuildLine.get_block_line(start_cell, end_cell, _drag_dimensions())
	if cells != _drag_cells:
		_drag_cells = cells
		_mark_drag_preview_dirty()
	if _drag_preview_dirty or _drag_preview_elapsed >= PREVIEW_VALIDATION_INTERVAL:
		_drag_validity = _world.preview_bulk_blueprints(_drag_cells, _drag_block, _drag_rotation)
		_drag_preview_dirty = false
		_drag_preview_elapsed = 0.0
		_render_build_line()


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
	var accepted := _world.place_bulk_blueprints(_drag_cells, _drag_block, _drag_rotation)
	_cancel_build_drag()
	_hud.set_status("Postawiono %d / %d projektów · czerwone pola pominięto · przeciągnij LPM: następna linia" % [accepted, planned])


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
