class_name TaskCard
extends PanelContainer
## Karta zadania: jedna żółta kropka odpowiada jednemu przypisanemu cywilowi.
## UI tworzy/usuwa tylko różnicę kropek, więc powtórzony odczyt nic nie alokuje.

const DOT_SIZE := Vector2(8.0, 8.0)
const DOT_COLOR := Color("f2cf58")
signal activity_requested
var activity_button: Button
signal worker_limit_requested(limit: int)
var worker_limit_spin: SpinBox
signal filter_requested(mask: int)
var filter_buttons: Array[CheckBox] = []
signal inspect_requested
var inspect_button: Button
signal staffing_requested(count: int, priority: int)
var auto_workers_spin: SpinBox
var staffing_priority_spin: SpinBox

func set_staffing_control(count: int, priority: int) -> void:
	if auto_workers_spin == null:
		var row := HBoxContainer.new()
		row.name = "Staffing"
		get_node("Content").add_child(row)
		auto_workers_spin = SpinBox.new()
		staffing_priority_spin = SpinBox.new()
		for spin: SpinBox in [auto_workers_spin, staffing_priority_spin]:
			spin.step = 1
			spin.custom_minimum_size.x = 130
			spin.get_line_edit().add_theme_font_size_override("font_size", 13)
			row.add_child(spin)
		auto_workers_spin.name = "AutoWorkers"
		auto_workers_spin.max_value = 4096
		auto_workers_spin.prefix = "Auto "
		auto_workers_spin.tooltip_text = "Docelowa ekipa z wolnych cywilów. 0 = tylko ręczny przydział. Limit nadal obowiązuje. Zmniejszenie kończy bieżącą dostawę."
		staffing_priority_spin.name = "StaffingPriority"
		staffing_priority_spin.min_value = -10
		staffing_priority_spin.max_value = 10
		staffing_priority_spin.prefix = "Priorytet "
		staffing_priority_spin.tooltip_text = "Wyższy priorytet wybiera strefę dla nowych wolnych cywilów. Nie przerywa trwającej pracy."
		auto_workers_spin.value_changed.connect(func(value: float): staffing_requested.emit(int(value), int(staffing_priority_spin.value)))
		staffing_priority_spin.value_changed.connect(func(value: float): staffing_requested.emit(int(auto_workers_spin.value), int(value)))
	auto_workers_spin.set_value_no_signal(count)
	staffing_priority_spin.set_value_no_signal(priority)

func enable_inspect_control() -> void:
	if inspect_button != null: return
	inspect_button = Button.new()
	inspect_button.name = "Inspect"
	inspect_button.text = "Edytuj"
	inspect_button.focus_mode = Control.FOCUS_NONE
	inspect_button.add_theme_font_size_override("font_size", 13)
	inspect_button.tooltip_text = "Otwórz rozmiar i położenie strefy także wtedy, gdy flagę zasłaniają drzewa."
	inspect_button.pressed.connect(func(): inspect_requested.emit())
	get_node("Content/TitleActions").add_child(inspect_button)

func set_filter_control(mask: int, resources: bool = false) -> void:
	if filter_buttons.is_empty():
		var row: Container = HFlowContainer.new() if resources and preload("res://scripts/economy/economy_catalog.gd").group_count() > 5 else HBoxContainer.new()
		if row is HFlowContainer: row.custom_minimum_size.x = 380
		row.name = "MaterialFilter"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		get_node("Content").add_child(row)
		var names := ["Kamień", "Ruda", "Kłody", "Deski", "Miecze"] if resources else ["Ziemia", "Kamień", "Ruda", "Inne"]
		if resources:
			var economy = preload("res://scripts/economy/economy_catalog.gd")
			for group in range(5,economy.group_count()): names.append(economy.name_for_material(economy.material_for_group(group)))
		for index in range(names.size()):
			var button := CheckBox.new()
			button.text = names[index]
			button.focus_mode = Control.FOCUS_NONE
			button.add_theme_font_size_override("font_size", 13)
			button.tooltip_text = "Wybiera nowe towary do zebrania. Niesiony materiał zostanie dostarczony." if resources else "Wybiera nowe cele. Rozpoczęta praca kończy się; pominięty blok zatrzymuje niższą warstwę."
			button.toggled.connect(func(_enabled: bool):
				var selected := 0
				for bit in range(filter_buttons.size()):
					if filter_buttons[bit].button_pressed: selected |= 1 << bit
				filter_requested.emit(selected))
			filter_buttons.append(button)
			row.add_child(button)
	for index in range(filter_buttons.size()):
		filter_buttons[index].set_pressed_no_signal((mask & (1 << index)) != 0)

func set_worker_limit_control(limit: int) -> void:
	if worker_limit_spin == null:
		worker_limit_spin = SpinBox.new()
		worker_limit_spin.name = "WorkerLimit"
		worker_limit_spin.min_value = 0
		worker_limit_spin.max_value = 4096
		worker_limit_spin.step = 1
		worker_limit_spin.prefix = "Limit "
		worker_limit_spin.custom_minimum_size.x = 110
		worker_limit_spin.get_line_edit().add_theme_font_size_override("font_size", 13)
		worker_limit_spin.tooltip_text = "Limit nowych przydziałów ekipy. 0 = bez limitu. Obniżenie zachowuje obecnych pracowników."
		worker_limit_spin.value_changed.connect(func(value: float): worker_limit_requested.emit(int(value)))
		var header := get_node("Content/TitleActions")
		header.add_child(worker_limit_spin)
		header.move_child(worker_limit_spin, 1)
	worker_limit_spin.set_value_no_signal(limit)

func enable_activity_control(active: bool) -> void:
	if activity_button == null:
		var header := HBoxContainer.new()
		header.name = "TitleActions"
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var content := get_node("Content")
		var title := get_node("Content/Title") as Label
		content.remove_child(title)
		content.add_child(header)
		content.move_child(header, 0)
		header.add_child(title)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		activity_button = Button.new()
		activity_button.name = "Activity"
		activity_button.focus_mode = Control.FOCUS_NONE
		activity_button.add_theme_font_size_override("font_size", 13)
		activity_button.mouse_filter = Control.MOUSE_FILTER_STOP
		activity_button.pressed.connect(func(): activity_requested.emit())
		header.add_child(activity_button)
	activity_button.text = "Pauza" if active else "Wznów"
	activity_button.tooltip_text = "Wstrzymuje pracę w strefie; przypisana ekipa i pozyskany towar pozostają."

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
	if title == null: title = get_node_or_null("Content/TitleActions/Title") as Label
	if title != null:
		title.text = task_name
	_refresh_tooltip()


func _refresh_tooltip() -> void:
	tooltip_text = "%s · Pracownicy: %d" % [task_name, current_count]
