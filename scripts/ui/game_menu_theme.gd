extends RefCounted
## Wspólny wygląd menu głównego, pauzy i porażki.

const GOLD := Color("efc96f")
const TEXT := Color("e1e8ed")
const MUTED := Color("9aafbc")
const RED := Color("ff7474")


static func box(fill: Color, border: Color, padding: int = 20) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


static func create() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_stylebox("normal", "Button", box(Color("202e3b"), Color("405362"), 12))
	theme.set_stylebox("hover", "Button", box(Color("304657"), GOLD, 12))
	theme.set_stylebox("pressed", "Button", box(Color("3f4036"), GOLD, 12))
	var focus := box(Color.TRANSPARENT, GOLD, 0)
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("panel", "PanelContainer", box(Color("0d1721"), Color("405362"), 32))
	return theme



static func reveal_feedback(card:ScrollContainer,target:Control) -> void:
	if not card.is_inside_tree() or not target.is_visible_in_tree() or not card.is_ancestor_of(target):return
	# The visible client excludes panel padding; scrollbar offsets are integers.
	var visible := card.get_global_rect()
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		visible.position += Vector2(style.content_margin_left,style.content_margin_top)
		visible.size -= Vector2(style.content_margin_left+style.content_margin_right,style.content_margin_top+style.content_margin_bottom)
	var rect := target.get_global_rect()
	if rect.end.y > visible.end.y:
		card.scroll_vertical += ceili(rect.end.y-visible.end.y)
	elif rect.position.y < visible.position.y:
		card.scroll_vertical += floori(rect.position.y-visible.position.y)
