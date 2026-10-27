extends RefCounted
## Enter the real Window input pipeline, including embedded dialogs and native Escape handling.
static func route(view: Viewport, point: Vector2 = Vector2.ZERO) -> Dictionary:
	assert(view is Window)
	var window: Window = view as Window
	while window.is_embedded():
		var parent: Node = window.get_parent()
		assert(parent != null)
		window = parent.get_window()
	var logical: Vector2 = window.get_screen_transform().affine_inverse() * (view.get_screen_transform() * point)
	return {"window": window, "window_id": window.get_window_id(), "logical": logical, "pixel": window.get_final_transform() * logical}
static func warp(target: Dictionary) -> void:
	var window: Window = target.window
	window.warp_mouse(target.logical)
static func motion(target: Dictionary) -> void:
	var event := InputEventMouseMotion.new()
	event.window_id = target.window_id
	event.position = target.pixel
	event.global_position = target.pixel
	Input.parse_input_event(event)
static func button(target: Dictionary, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.window_id = target.window_id
	event.position = target.pixel
	event.global_position = target.pixel
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
static func key(target: Dictionary, keycode: Key, pressed: bool, ctrl: bool = false, unicode: int = 0) -> void:
	var event := InputEventKey.new()
	event.window_id = target.window_id
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	event.unicode = unicode if pressed else 0
	Input.parse_input_event(event)
