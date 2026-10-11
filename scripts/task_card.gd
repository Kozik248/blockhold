class_name TaskCard
extends PanelContainer
## Karta zadania: jedna żółta kropka odpowiada jednemu przypisanemu cywilowi.
## UI tworzy/usuwa tylko różnicę kropek, więc powtórzony odczyt nic nie alokuje.

const DOT_SIZE := Vector2(8.0, 8.0)
const DOT_COLOR := Color("f2cf58")

@export var task_name: String = "Zadanie":
	set(value):
		task_name = value
		_refresh_title()

var current_count: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_title()
	_refresh_tooltip()


func set_task_name(value: String) -> void:
	task_name = value


func update_dots(count: int) -> void:
	# Nie limitujemy liczby pracowników: szerokość przejmuje ScrollContainer HUD-u.
	var wanted := maxi(count, 0)
	var dots := get_node_or_null("Content/DotsContainer") as HBoxContainer
	if dots == null:
		return
	if wanted == current_count and dots.get_child_count() == wanted:
		return
	while dots.get_child_count() > wanted:
		var dot := dots.get_child(dots.get_child_count() - 1)
		# queue_free() jest odroczone; odłączamy od razu, by licznik dzieci był aktualny.
		dots.remove_child(dot)
		dot.queue_free()
	while dots.get_child_count() < wanted:
		var dot := ColorRect.new()
		dot.name = "WorkerDot%d" % dots.get_child_count()
		dot.custom_minimum_size = DOT_SIZE
		dot.color = DOT_COLOR
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(dot)
	current_count = wanted
	_refresh_tooltip()


func get_dot_count() -> int:
	return current_count


func _refresh_title() -> void:
	var title := get_node_or_null("Content/Title") as Label
	if title != null:
		title.text = task_name
	_refresh_tooltip()


func _refresh_tooltip() -> void:
	tooltip_text = "%s · Pracownicy: %d" % [task_name, current_count]
