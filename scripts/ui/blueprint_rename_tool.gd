extends Node
## A draft is a portable project snapshot; no world identity or placement is edited.
const Library = preload("res://scripts/system/blueprint_library.gd")
var host: Node
var dialog: ConfirmationDialog
var editor: LineEdit
var notice: Label
var selected: Dictionary = {}

func _ready() -> void:
	host = get_parent()
	dialog = ConfirmationDialog.new()
	dialog.name = "RenameProjectDialog"
	dialog.title = "Zmień nazwę projektu"
	dialog.exclusive = true
	dialog.transient = true
	dialog.dialog_hide_on_ok = false
	dialog.dialog_autowrap = true
	add_child(dialog)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	dialog.add_child(body)
	notice = Label.new()
	notice.name = "Notice"
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size = Vector2(300, 44)
	body.add_child(notice)
	editor = LineEdit.new()
	editor.name = "ProjectName"
	editor.max_length = 64
	editor.custom_minimum_size = Vector2(300, 32)
	body.add_child(editor)
	dialog.get_ok_button().text = "Zapisz nazwę"
	dialog.get_cancel_button().text = "Anuluj"
	dialog.confirmed.connect(_confirmed)
	dialog.canceled.connect(cancel)
	editor.text_submitted.connect(func(_text: String): _confirmed())

func open_rename() -> void:
	if host.load_error != OK or not host.world.can_issue_orders(): return
	var index: int = host.names.selected
	if index < 0 or index >= host.designs.size(): return
	host._cancel_library_dialogs()
	host._cancel()
	host.player.suspend_player_input()
	selected = host.designs[index].duplicate(true)
	editor.text = selected.name
	notice.text = "Podaj nową nazwę (1–64 znaki)."
	var parent_size: Vector2i = Vector2i(get_viewport().get_visible_rect().size) if dialog.is_embedded() else get_window().size
	dialog.size = Vector2i(mini(440, parent_size.x - 40), mini(190, parent_size.y - 80))
	dialog.popup_centered()
	editor.grab_focus.call_deferred()
	editor.select_all.call_deferred()

func cancel() -> void:
	selected.clear()
	if is_instance_valid(editor): editor.release_focus(); editor.text = ""
	if is_instance_valid(dialog): dialog.hide()

func _confirmed() -> void:
	if selected.is_empty(): return
	if host.load_error != OK or not host.world.can_issue_orders(): cancel(); return
	var caption: String = editor.text.strip_edges()
	var disk: Dictionary = host._current_library_for_write()
	if disk.error != OK: cancel(); return
	var result := Library.renamed(disk.designs, selected, caption)
	if result.error == ERR_DOES_NOT_EXIST:
		host.designs = disk.designs
		host._refresh()
		cancel()
		host.details.text = "Projekt zmieniono lub usunięto poza grą. Wybierz ponownie; plik zachowano."
		return
	if result.error == ERR_ALREADY_EXISTS:
		notice.text = "Ta nazwa już istnieje. Wpisz inną nazwę."
		return
	if result.error != OK:
		notice.text = "Podaj nazwę projektu (1–64 znaki, bez znaków sterujących)."
		return
	if not result.unchanged:
		var error := Library.write_file(result.designs)
		if error != OK:
			notice.text = "Zmiana nazwy nie powiodła się. Projekt i wpisaną nazwę zachowano."
			return
	host.designs = result.designs
	host._refresh()
	host.names.select(result.index)
	host._refresh_details()
	cancel()
	host.hud.set_status("Nazwa projektu: " + caption)
