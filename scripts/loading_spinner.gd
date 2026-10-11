extends Control
## Runs under the loading screen's PROCESS_MODE_ALWAYS, even in tree pause.
var angle := 0.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		angle = fmod(angle + delta * 3.5, TAU)
		queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_arc(center, 22.0, 0.0, TAU, 64, Color("304657"), 4.0, true)
	draw_arc(center, 22.0, angle, angle + TAU * 0.72, 48, Color("e2c079"), 4.0, true)
