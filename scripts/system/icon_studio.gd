class_name BlockIconStudio
extends SubViewport
## One offscreen, isolated studio shared by all build-menu cards. Each result is
## an immutable image snapshot; the live viewport texture never reaches the UI.

const ICON_SIZE := Vector2i(256, 256)
const FRAME_COUNT := 2
const FRAME_PADDING := 1.2
const VIEW_DIRECTION := Vector3(1.0, 1.0, 1.0)

class IconRequest extends RefCounted:
	signal completed(texture: Texture2D)
	var scene: PackedScene
	var epoch: int
	var texture: Texture2D
	var done := false

var _cache: Dictionary[PackedScene, ImageTexture] = {}
var _pending: Dictionary[PackedScene, IconRequest] = {}
var _requests: Array[IconRequest] = []
var _current: IconRequest
var _cache_epoch := 0
var _frames_remaining := 0
var _exiting := false
var _camera: Camera3D
var _light: DirectionalLight3D
var _container: Node3D


func _ready() -> void:
	_exiting = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = ICON_SIZE
	transparent_bg = true
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	# own_world_3d creates a separate scenario and physics space. The camera's
	# explicit environment also prevents inherited lighting from changing icons.
	PhysicsServer3D.space_set_active(find_world_3d().space, false)
	_camera = get_node_or_null("Camera3D") as Camera3D
	_light = get_node_or_null("KeyLight") as DirectionalLight3D
	_container = get_node_or_null("BlockContainer") as Node3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		add_child(_camera)
	if _light == null:
		_light = DirectionalLight3D.new()
		_light.name = "KeyLight"
		_light.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
		_light.light_energy = 1.0
		_light.shadow_enabled = true
		_light.light_angular_distance = 2.0
		add_child(_light)
	if _container == null:
		_container = Node3D.new()
		_container.name = "BlockContainer"
		add_child(_container)
	_container.process_mode = Node.PROCESS_MODE_DISABLED
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.current = true
	if _camera.environment == null:
		var environment := Environment.new()
		environment.background_mode = Environment.BG_CLEAR_COLOR
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color.WHITE
		environment.ambient_light_energy = 0.55
		environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		_camera.environment = environment


## Requests can overlap, but model swaps and captures are strictly serialized.
## A cache hit returns immediately. Awaiting also works while the game is paused.
func generate_icon(packed_scene: PackedScene) -> Texture2D:
	if packed_scene == null or _exiting or not is_inside_tree() or not is_node_ready():
		return null
	# --headless uses the dummy renderer: it cannot provide a viewport image.
	# RenderingDevice == null is unsuitable here, as Compatibility uses OpenGL.
	if DisplayServer.get_name() == "headless" or not RenderingServer.render_loop_enabled:
		return null
	if _cache.has(packed_scene):
		return _cache[packed_scene]
	var request := _pending.get(packed_scene) as IconRequest
	if request == null or request.epoch != _cache_epoch:
		request = IconRequest.new()
		request.scene = packed_scene
		request.epoch = _cache_epoch
		_pending[packed_scene] = request
		_requests.append(request)
		if _current == null:
			_start_next_request()
	if request.done:
		return request.texture
	var texture: Texture2D = await request.completed
	# Only a local result is used after await; _exit_tree resolves all waiters.
	return texture


func invalidate_cache() -> void:
	_cache.clear()
	_cache_epoch += 1
	# Old requests may finish for their callers, but cannot repopulate this cache.


func is_busy() -> bool:
	return _current != null or not _requests.is_empty()


func _start_next_request() -> void:
	if _exiting or not is_inside_tree() or _current != null or _requests.is_empty():
		return
	_current = _requests.pop_front()
	_clear_model()
	var source := _current.scene.instantiate()
	var corners: Array[Vector3] = []
	# Never add the gameplay instance to the tree. Copy only authored static
	# meshes, so physics, groups, scripts, timers, particles, audio and signals
	# cannot run even through _enter_tree or _ready callbacks.
	_strip_scripts(source)
	_copy_visuals(source, Transform3D.IDENTITY, true, corners)
	source.free()
	if corners.is_empty():
		_finish_request(null)
		return
	_fit_camera(corners)
	_frames_remaining = FRAME_COUNT
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not RenderingServer.frame_post_draw.is_connected(_on_frame_post_draw):
		RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


static func _strip_scripts(node: Node) -> void:
	for child: Node in node.get_children():
		_strip_scripts(child)
	node.set_script(null)


func _copy_visuals(node: Node, parent_transform: Transform3D, parent_visible: bool,
		corners: Array[Vector3]) -> void:
	var accumulated := parent_transform
	var authored_visible := parent_visible
	if node is Node3D:
		var spatial := node as Node3D
		accumulated = spatial.transform if spatial.top_level else parent_transform * spatial.transform
		authored_visible = parent_visible and spatial.visible
	if node is MeshInstance3D and authored_visible:
		var authored := node as MeshInstance3D
		if authored.mesh != null:
			var visual := MeshInstance3D.new()
			visual.name = authored.name
			visual.process_mode = Node.PROCESS_MODE_DISABLED
			visual.transform = accumulated
			visual.mesh = authored.mesh
			visual.material_override = authored.material_override
			visual.material_overlay = authored.material_overlay
			visual.cast_shadow = authored.cast_shadow
			visual.transparency = authored.transparency
			visual.extra_cull_margin = authored.extra_cull_margin
			for surface in range(authored.mesh.get_surface_count()):
				visual.set_surface_override_material(surface, authored.get_surface_override_material(surface))
			_container.add_child(visual)
			var bounds := authored.mesh.get_aabb()
			for corner in range(8):
				corners.append(accumulated * bounds.get_endpoint(corner))
	for child: Node in node.get_children():
		_copy_visuals(child, accumulated, authored_visible, corners)


func _fit_camera(corners: Array[Vector3]) -> void:
	var bounds := AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		bounds = bounds.expand(corner)
	var center := bounds.get_center()
	_container.position = -center
	# Project every transformed mesh corner onto the isometric camera basis.
	# This fits long bricks, shallow stockpiles and rotated nested decorations.
	var basis := Basis.looking_at(-VIEW_DIRECTION.normalized(), Vector3.UP)
	var view_min := Vector3(INF, INF, INF)
	var view_max := Vector3(-INF, -INF, -INF)
	for corner: Vector3 in corners:
		var projected := basis.transposed() * (corner - center)
		view_min = view_min.min(projected)
		view_max = view_max.max(projected)
	var extent := view_max - view_min
	var screen_center := (view_min + view_max) * 0.5
	var distance := maxf(bounds.size.length(), 0.1)
	_camera.basis = basis
	_camera.position = basis * Vector3(screen_center.x, screen_center.y, view_max.z + distance)
	_camera.size = maxf(maxf(extent.x, extent.y) * FRAME_PADDING, 0.01)
	_camera.near = maxf(distance * 0.01, 0.001)
	_camera.far = extent.z + distance * 2.0
	_light.directional_shadow_max_distance = _camera.far
	_light.directional_shadow_pancake_size = maxf(bounds.size.length(), 0.1)


func _on_frame_post_draw() -> void:
	if _exiting or _current == null:
		return
	_frames_remaining -= 1
	if _frames_remaining > 0:
		return
	var image := get_texture().get_image()
	var texture: ImageTexture
	if image != null and not image.is_empty():
		texture = ImageTexture.create_from_image(image)
	_finish_request(texture)


func _finish_request(texture: ImageTexture) -> void:
	var request := _current
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_disconnect_draw_signal()
	_clear_model()
	_current = null
	if _pending.get(request.scene) == request:
		_pending.erase(request.scene)
	if texture != null and request.epoch == _cache_epoch:
		_cache[request.scene] = texture
	if not _requests.is_empty():
		call_deferred("_start_next_request")
	request.texture = texture
	request.done = true
	# Last operation: a caller may remove the studio while receiving its result.
	request.completed.emit(texture)


func _clear_model() -> void:
	if not is_instance_valid(_container):
		return
	for child: Node in _container.get_children():
		child.free()
	_container.transform = Transform3D.IDENTITY


func _disconnect_draw_signal() -> void:
	if RenderingServer.frame_post_draw.is_connected(_on_frame_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_frame_post_draw)


func _exit_tree() -> void:
	_exiting = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_disconnect_draw_signal()
	_clear_model()
	var cancelled: Array[IconRequest] = _requests.duplicate()
	if _current != null:
		cancelled.push_front(_current)
	_current = null
	_requests.clear()
	_pending.clear()
	# Resolve before this Node is freed, including duplicate request waiters.
	for request: IconRequest in cancelled:
		request.done = true
		request.texture = null
		request.completed.emit(null)
