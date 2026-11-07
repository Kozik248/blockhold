extends Control
## Read-only top-down terrain, actual actors and camera focus. No game orders.
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const COLUMN_LIMIT := 64
const TIME_BUDGET_USEC := 1000
const VOID := Color("13232e")
var _world: VoxelWorldManager
var _rig: RTSCameraController
var _image := Image.create(I.SIZE_X,I.SIZE_Z,false,Image.FORMAT_RGBA8)
var _texture: ImageTexture
var _full_cursor := -1
var _initial_columns: Array[Vector2i] = []
var _initial_cursor := 0
var _batches: Array[Array] = []
var _batch_cursor := 0
var _dirty: Dictionary = {}
var _marker_elapsed := 0.0
var last_column_count := 0
var last_slice_usec := 0
var _markers: Array[Dictionary] = []
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	tooltip_text = "LPM: przesuń kamerę. Zieleń: własne jednostki, błękit: wojsko, czerwień: wrogowie, szarość: neutralni, złoto: kryształ."
	_image.fill(VOID)
	_texture = ImageTexture.create_from_image(_image)
	resized.connect(queue_redraw)
func bind_world(world: VoxelWorldManager) -> void:
	if _world == world: return
	if is_instance_valid(_world):
		_world.map_geometry_changed.disconnect(request_columns)
		_world.world_reset.disconnect(request_full)
		_world.world_ready.disconnect(request_full)
	_world = world
	_rig = world.get_node_or_null("../CameraBase") as RTSCameraController if is_instance_valid(world) else null
	_markers.clear()
	if is_instance_valid(_world):
		_world.map_geometry_changed.connect(request_columns)
		_world.world_reset.connect(request_full)
		_world.world_ready.connect(request_full)
	request_full()
func request_full() -> void:
	_full_cursor = 0
	_batches.clear()
	_batch_cursor = 0
	_dirty.clear()
	_initial_columns.clear()
	_initial_cursor = 0
	_image.fill(VOID)
	if _texture != null: _texture.update(_image)
	_markers.clear()
	_marker_elapsed = 0.0
	if is_instance_valid(_world):
		# Reveal the real starting neighborhood before a row scan reaches it.
		# Only a bounded local list is prepared; scanning keeps its slice budget.
		var center := Vector2i(_world.base_cell.x,_world.base_cell.z)
		for radius: int in range(5):
			for z: int in range(-radius,radius+1):
				for x: int in range(-radius,radius+1):
					if maxi(absi(x),absi(z)) != radius: continue
					var column := center + Vector2i(x,z)
					if column.x >= 0 and column.x < I.SIZE_X and column.y >= 0 and column.y < I.SIZE_Z:
						_initial_columns.append(column)
		_refresh_markers()
	queue_redraw()
func request_columns(cells: Array[Vector3i]) -> void:
	if cells.is_empty() or not is_visible_in_tree():
		request_full()
	else:
		# A changed column may already have been scanned in the full refresh.
		_batches.append(cells.duplicate())
func refresh_pending() -> bool:
	return _initial_cursor < _initial_columns.size() or _full_cursor >= 0 or not _batches.is_empty() or not _dirty.is_empty()
func map_rect() -> Rect2:
	var side := maxf(1.0,minf(size.x-16.0,size.y-38.0))
	return Rect2(Vector2((size.x-side)*0.5,28),Vector2(side,side))
func _scan_column(column: Vector2i) -> void:
	var index := column.x+column.y*I.SIZE_X+(I.SIZE_Y-1)*I.SIZE_X*I.SIZE_Z
	var color := VOID
	for y in range(I.SIZE_Y-1,-1,-1):
		var material := int(_world.voxels[index])
		if material != C.BlockType.AIR:
			color = C.terrain_color(material as C.BlockType)
			if color.a == 0.0: color = Color("b6b6a2")
			color = color.lightened(float(y)/float(I.SIZE_Y)*0.25)
			break
		index -= I.SIZE_X*I.SIZE_Z
	_image.set_pixelv(column,color)
func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_world): return
	var started := Time.get_ticks_usec()
	last_column_count = 0
	var ops := 0
	while ops < COLUMN_LIMIT and Time.get_ticks_usec()-started < TIME_BUDGET_USEC:
		if not _batches.is_empty() and (ops%2 == 0 or _full_cursor < 0 and _dirty.is_empty()):
			var batch: Array = _batches[0]
			if _batch_cursor >= batch.size():
				_batches.pop_front()
				_batch_cursor = 0
			else:
				var cell: Vector3i = batch[_batch_cursor]
				_batch_cursor += 1
				if I.contains(cell): _dirty[Vector2i(cell.x,cell.z)] = true
		elif _initial_cursor < _initial_columns.size():
			_scan_column(_initial_columns[_initial_cursor])
			_initial_cursor += 1
			last_column_count += 1
		elif _full_cursor >= 0:
			var column := Vector2i(_full_cursor%I.SIZE_X,_full_cursor/I.SIZE_X)
			_scan_column(column)
			last_column_count += 1
			_full_cursor += 1
			if _full_cursor == I.SIZE_X*I.SIZE_Z: _full_cursor = -1
		elif not _dirty.is_empty():
			var column := Vector2i.ZERO
			for candidate: Vector2i in _dirty:
				column = candidate
				break
			_dirty.erase(column)
			_scan_column(column)
			last_column_count += 1
		else: break
		ops += 1
	last_slice_usec = Time.get_ticks_usec()-started
	if last_column_count > 0:
		_texture.update(_image)
		queue_redraw()
	_marker_elapsed += delta
	if _marker_elapsed >= 0.2:
		_marker_elapsed = 0.0
		_refresh_markers()
		queue_redraw()
func _actor_color(actor: Node3D) -> Color:
	match actor.get("faction_id"):
		Faction.Id.HOSTILE: return Color("e87363")
		Faction.Id.PLAYER: return Color("658fdc") if actor.get("role") is int and WorkerRole.is_military(actor.get("role")) else Color("7bd86a")
	return Color("9aafbc")
func _refresh_markers() -> void:
	_markers.clear()
	for worker: WorkerAI in _world.get_workers():
		if worker.is_alive():
			var color := _actor_color(worker)
			_markers.append({"position":_world.to_local(worker.global_position),"color":color,"radius":2.5})
	var enemies := _world.get_node_or_null("Enemies")
	if enemies != null:
		for enemy: Node3D in enemies.get_children():
			if enemy.is_alive(): _markers.append({"position":_world.to_local(enemy.global_position),"color":_actor_color(enemy),"radius":3.0})
	var crystal := _world.get_home_crystal()
	if is_instance_valid(crystal) and crystal.is_alive():
		_markers.append({"position":Vector3(crystal.cell)+Vector3(0.5,0,0.5),"color":Color("efc96f"),"radius":4.0})
func _point(local: Vector3) -> Vector2:
	return map_rect().position+Vector2(local.x/I.SIZE_X,local.z/I.SIZE_Z)*map_rect().size
func _draw() -> void:
	draw_style_box(get_theme_stylebox("panel"),Rect2(Vector2.ZERO,size))
	draw_string(get_theme_default_font(),Vector2(8,19),"Mapa…" if refresh_pending() else "Mapa",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("e1e8ed"))
	var area := map_rect()
	if _texture != null: draw_texture_rect(_texture,area,false)
	draw_rect(area,Color("405362"),false,1)
	for marker: Dictionary in _markers:
		var point := _point(marker.position)
		if area.has_point(point): draw_circle(point,marker.radius,marker.color)
	if is_instance_valid(_world) and is_instance_valid(_rig):
		var point := _point(_world.to_local(_rig.global_position))
		if area.has_point(point):
			draw_line(point-Vector2(5,0),point+Vector2(5,0),Color.WHITE,1)
			draw_line(point-Vector2(0,5),point+Vector2(0,5),Color.WHITE,1)
	draw_string(get_theme_default_font(),area.position+Vector2(5,14),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		accept_event()
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	if not is_instance_valid(_world) or not is_instance_valid(_rig) or _world.is_world_loading() or get_tree().paused: return
	var area := map_rect()
	if not area.has_point(event.position): return
	var unit: Vector2 = (event.position-area.position)/area.size
	var local := Vector3(unit.x*I.SIZE_X,0,unit.y*I.SIZE_Z)
	_rig.focus_horizontal(_world.to_global(local))
	queue_redraw()