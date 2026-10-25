class_name SelectionMarquee
extends Control
## Nakładka wyłącznie wizualna: nie przechwytuje myszy ani gestów HUD.

var selection_rect := Rect2()
const FILL := Color(0.18, 0.85, 0.35, 0.18)
const BORDER := Color(0.40, 1.0, 0.55, 0.92)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func show_drag(start: Vector2, finish: Vector2) -> void:
	selection_rect = Rect2(start, finish - start).abs()
	show()
	queue_redraw()


func cancel() -> void:
	selection_rect = Rect2()
	hide()
	queue_redraw()


func _draw() -> void:
	if selection_rect.has_area():
		draw_rect(selection_rect, FILL, true)
		draw_rect(selection_rect, BORDER, false, 2.0)
