class_name MainMenu
extends Control

const MenuTheme = preload("res://scripts/game_menu_theme.gd")
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
var _switching := false
@onready var _start: Button = $Center/Card/Content/Start
@onready var _quit: Button = $Center/Card/Content/Quit
@onready var _status: Label = $Center/Card/Content/Status


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = MenuTheme.create()
	_start.pressed.connect(start_game)
	_quit.pressed.connect(quit_game)
	_start.grab_focus.call_deferred()


func start_game() -> void:
	if _switching:
		return
	_switching = true
	_start.disabled = true
	_quit.disabled = true
	var tree := get_tree()
	tree.paused = false
	# Wywołanie usuwa starą scenę i dodaje nową bez ręcznego free().
	var error := tree.change_scene_to_file(game_scene)
	if error != OK:
		_switching = false
		_start.disabled = false
		_quit.disabled = false
		_status.text = "Nie udało się rozpocząć gry. Spróbuj ponownie."
		_status.show()
		push_error("MainMenu: scene change failed (%s): %s" % [game_scene, error])


func quit_game() -> void:
	if _switching:
		return
	_switching = true
	get_tree().paused = false
	get_tree().quit()

