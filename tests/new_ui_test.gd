extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## --headless --path . --script res://tests/new_ui_test.gd
## Menu routing, queued intent cancellation and bounded live quarry preview.

const Hud = preload("res://scripts/ui/main_hud.gd")
const Marker = preload("res://scripts/ai/quarry_marker.gd")
const Controller = preload("res://scripts/system/player_controller.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")

var _checks := 0
var _failures := 0
var _controller_completed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	await _test_hud_and_marker()
	await _test_controller()
	_check(_controller_completed, "controller integration reached the end without a script error")
	print("%s: tool UI (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_hud_and_marker() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	var world := Node3D.new()
	world.position = Vector3(-8, 0, -8)
	root.add_child(world)
	var marker := Marker.new()
	root.add_child(marker)
	await process_frame
	await process_frame
	_check(hud.get_quarry_size() == Vector3i(3, 3, 3), "new quarry starts at 3x3x3")
	_check(not hud._build_panel.visible and not hud._quarry_panel.visible, "subpanels start hidden")
	_check(hud.get_node("Root/BottomBar/Content/Tools").get_child_count() == 5
		and hud._tool_buttons[Hud.BUILD] == null and hud._block_buttons.is_empty(),
		"five bottom tools leave building to the initially closed category sidebar")
	_check(hud._mode == Hud.SELECT and hud._tool_buttons[Hud.SELECT].name == &"Select"
		and hud._tool_buttons[Hud.SELECT].text.contains("Zaznacz")
		and hud._tool_buttons[Hud.SELECT].button_pressed,
		"Select replaces single-cell mining as the selected startup tool")
	_check(hud._tool_buttons[Hud.MINE].name == &"Mine"
		and hud._tool_buttons[Hud.MINE].text.contains("Kop / Ścinaj"),
		"explicit mining and tree chopping remain available outside the default selection tool")
	_check(not hud.is_pointer_over_ui(Vector2(5, 5)), "empty screen remains available for world clicks")
	for button: Button in hud._tool_buttons:
		if button == null:
			continue
		_check(button.focus_mode == Control.FOCUS_NONE, "tool selection cannot steal WASD keyboard focus")
		_check(Rect2(Vector2.ZERO, Vector2(1280, 800)).encloses(button.get_global_rect()), "every tool fits in the target viewport")
	hud.open_category(Catalog.build_category(Catalog.BlockType.STAIRS))
	_check(hud._build_panel.visible and not hud._quarry_panel.visible and hud._mode == Hud.SELECT,
		"browsing wooden structures opens the catalog without changing the active tool")
	hud._block_buttons[Catalog.BlockType.STAIRS].pressed.emit()
	_check(hud._block_buttons[Catalog.BlockType.STAIRS].button_pressed
		and hud._block_buttons[Catalog.BlockType.STAIRS].text.is_empty()
		and hud._block_buttons[Catalog.BlockType.STAIRS].tooltip_text.contains("1 × deska"),
		"selected wooden stairs are highlighted and show their crafted-resource cost")
	hud.open_category(Catalog.build_category(Catalog.BlockType.CHOPPING_BLOCK))
	_check(hud._block_buttons[Catalog.BlockType.CHOPPING_BLOCK].tooltip_text.contains("Pień Cieśli") and hud._block_buttons[Catalog.BlockType.CHOPPING_BLOCK].tooltip_text.contains("1 × kamień"),
		"functional menu exposes chopping station with its startup cost")
	_check(hud._block_buttons[Catalog.BlockType.STOCKPILE].tooltip_text.contains("1 × deska"),
		"stockpile shows its exact crafted-resource cost")
	_check(hud._block_buttons[Catalog.BlockType.FORGE].tooltip_text.contains("Kuźnia") and hud._block_buttons[Catalog.BlockType.FORGE].tooltip_text.contains("2 × kamień"),
		"functional menu exposes forge with a two-stone construction cost")
	await process_frame
	for button: Button in hud._block_buttons.values():
		_check(Rect2(Vector2.ZERO, Vector2(1280, 800)).encloses(button.get_global_rect()),
			"functional structure buttons fit inside the target viewport")
	hud._tool_buttons[Hud.CRAFT].pressed.emit()
	_check(not hud._build_panel.visible and not hud._quarry_panel.visible
		and hud._tool_buttons[Hud.CRAFT].button_pressed, "production tool hides unrelated panels and is selected exclusively")
	var craft_hint: String = hud._tool_buttons[Hud.CRAFT].tooltip_text
	_check(craft_hint.contains("tryb produkcji") and craft_hint.contains("ukończone stanowisko"),
		"production tooltip directs the player to choose a mode and station")
	_check(craft_hint.contains("wybierz produkt"), "production tooltip explains how to choose among station recipes")
	hud._tool_buttons[Hud.SUMMON].pressed.emit()
	_check(hud._tool_buttons[Hud.SUMMON].button_pressed and not hud._tool_buttons[Hud.CRAFT].button_pressed
		and not hud._build_panel.visible and not hud._quarry_panel.visible, "Summon selects exclusively and hides unrelated panels")
	_check(hud._tool_buttons[Hud.SUMMON].text.contains("Przyzwij Pracownika")
		and hud._tool_buttons[Hud.SUMMON].tooltip_text.contains("1 ruda")
		and hud._tool_buttons[Hud.SUMMON].tooltip_text.contains("3 s"), "Summon explains its cost and work duration")
	hud._tool_buttons[Hud.QUARRY].pressed.emit()
	_check(not hud._build_panel.visible and not hud._quarry_panel.visible, "Quarry panel waits for marker placement")
	hud.show_quarry_panel(true)
	marker.configure(world, Vector3i(4, 7, 5), hud.get_quarry_size())
	hud.quarry_size_changed.connect(marker.set_size)
	hud._sliders[0].value = 5
	hud._sliders[1].value = 4
	hud._sliders[2].value = 6
	_check(marker.volume == Vector3i(5, 4, 6), "all sliders update world volume immediately")
	_check(marker._box.scale == Vector3(5, 4, 6), "marker mesh scale represents voxel dimensions")
	_check(marker._box.position == Vector3(6.5, 6, 8), "marker expands +X/+Z and down including anchor layer")
	_check(marker.global_transform == world.global_transform, "marker retains voxel world's transform")
	hud.set_quarry_bounds(Vector3i(2, 1, 1))
	_check(hud.get_quarry_size() == Vector3i(3, 1, 3)
		and hud._sliders[0].min_value == 3 and hud._sliders[2].min_value == 3,
		"full Quarry keeps width and length at least 3 even when callers request smaller bounds")
	hud.set_quarry_stairs(false)
	hud.set_quarry_bounds(Vector3i(2, 1, 1))
	_check(hud.get_quarry_size() == Vector3i(2, 1, 1) and marker.volume == hud.get_quarry_size(), "bounds clamp both sliders and rendered volume")
	hud._sliders[0].value = 16
	_check(hud.get_quarry_size().x == 2, "boundary slider cannot select out-of-bounds cells")
	marker.cancel()
	_check(not marker.visible, "cancel hides quarry marker")
	hud.free()
	marker.free()
	world.free()


func _wheel(up: bool, shift: bool = false, ctrl: bool = false) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	event.position = Vector2(10, 10)
	event.pressed = true
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	return event


func _click(button: MouseButton, pressed: bool, screen: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = screen
	event.global_position = screen
	return event


func _test_controller() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 3
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	var player := scene.get_node("PlayerController") as PlayerController
	var hud := scene.get_node("MainHUD") as MainHUD
	var marker := scene.get_node("QuarryMarker") as QuarryMarker
	player.set_physics_process(false)
	await process_frame
	await process_frame
	_check(player.mode == Controller.Mode.SELECT, "Main starts with RTS unit selection")
	hud._tool_buttons[Hud.MINE].pressed.emit()
	_check(player.mode == Controller.Mode.MINE and player.mode != Controller.Mode.SELECT,
		"explicit Mine button routes to its separate mining/chopping mode")
	hud._tool_buttons[Hud.SELECT].pressed.emit()
	_check(player.mode == Controller.Mode.SELECT and hud._tool_buttons[Hud.SELECT].button_pressed
		and not hud._tool_buttons[Hud.MINE].button_pressed,
		"Select button restores unit control without leaving explicit Mine selected")
	hud.open_category(Catalog.build_category(Catalog.BlockType.STAIRS))
	hud._block_buttons[Catalog.BlockType.STAIRS].pressed.emit()
	_check(player.mode == Controller.Mode.BUILD and player.selected_block == 11, "building menu selects actual controller block ID")
	player._input(_wheel(true))
	_check(player.block_rotation == 1, "unmodified wheel rotates blueprint")
	player._input(_wheel(false))
	_check(player.block_rotation == 0, "reverse wheel rotates back")
	player._input(_wheel(true, true))
	player._input(_wheel(true, false, true))
	_check(player.block_rotation == 0, "Shift/Ctrl wheel remains reserved for camera elevation")
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	player._unhandled_input(key)
	_check(player.block_rotation == 1, "R rotates current blueprint")
	key.echo = true
	player._unhandled_input(key)
	_check(player.block_rotation == 1, "key repeats do not spin blueprint uncontrollably")
	for i in range(3):
		player._input(_wheel(true))
	_check(player.block_rotation == 0, "four quarter-turns wrap exactly to zero")
	var ui_wheel := _wheel(true)
	ui_wheel.position = hud._tool_buttons[0].get_global_rect().get_center()
	player._input(ui_wheel)
	_check(player.block_rotation == 0, "wheel over GUI does not rotate blueprint")
	player._unhandled_input(_click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10)))
	_check(player._clicks.size() == 1, "world click queues intent before physics")
	player._clear_pending_input()
	_check(player._clicks.is_empty(), "window focus loss discards queued clicks")
	player._unhandled_input(_click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10)))
	player.set_mode(Controller.Mode.QUARRY)
	_check(player._clicks.is_empty(), "switching tools cancels stale queued clicks")
	player._place_quarry(Vector3i(Integrity.SIZE_X - 1, 1, Integrity.SIZE_Z - 1))
	_check(marker.visible and hud._quarry_panel.visible, "placing quarry reveals marker and panel")
	_check(marker.anchor == Vector3i(Integrity.SIZE_X - 3, 1, Integrity.SIZE_Z - 3)
		and marker.volume == Vector3i(3, 2, 3), "world boundary normalizes a safe minimum 3x3 quarry and clips only depth")
	player._confirm_quarry()
	_check(player._quarry_commit, "confirmation waits for physics tick")
	hud._sliders[1].value = 1
	_check(player._confirmed_size == Vector3i(3, 2, 3), "confirmation captures exact reviewed volume before subsequent UI edits")
	world.world_reset.emit()
	_check(not player._quarry_commit and not player._quarry_active and not marker.visible and not hud._quarry_panel.visible,
		"world reset cancels pending quarry confirmation and hides all quarry UI")
	_check(player.mode == Controller.Mode.SELECT and player.block_rotation == 0, "world reset restores Select and default rotation")
	var category_button := hud.get_node("Root/BuildSidebar/CategoryBar").find_child("Wood", true, false) as Button
	var position := category_button.get_global_rect().get_center()
	root.push_input(_click(MOUSE_BUTTON_LEFT, true, position), true)
	root.push_input(_click(MOUSE_BUTTON_LEFT, false, position), true)
	_check(player.mode == Controller.Mode.SELECT and hud._build_panel.visible and player._clicks.is_empty(),
		"actual category click browses structures without changing tool or leaking a world click")
	await process_frame
	await process_frame
	position = hud._block_buttons[Catalog.BlockType.STAIRS].get_global_rect().get_center()
	root.push_input(_click(MOUSE_BUTTON_LEFT, true, position), true)
	root.push_input(_click(MOUSE_BUTTON_LEFT, false, position), true)
	_check(player.mode == Controller.Mode.BUILD and player._clicks.is_empty(),
		"actual structure click selects Build without leaking a world click")
	var debug_click := _click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10))
	debug_click.shift_pressed = true
	world.developer_mode = true
	player._unhandled_input(debug_click)
	_check(player._clicks.is_empty(), "Shift+LMB remains owned by debug removal")
	world.developer_mode = false
	player._unhandled_input(_click(MOUSE_BUTTON_RIGHT, true, Vector2(10, 10)))
	_check(player.mode == Controller.Mode.SELECT and not player._preview.visible, "RMB exits Build into Select and hides ghost")
	hud.open_category(Catalog.build_category(Catalog.BlockType.CHOPPING_BLOCK))
	hud._block_buttons[Catalog.BlockType.CHOPPING_BLOCK].pressed.emit()
	_check(player.mode == Controller.Mode.BUILD and player.selected_block == 13,
		"functional menu routes the chopping station to blueprint placement")
	_check(hud._status.text.contains("1 × kamień"), "build status shows the selected recipe cost")
	hud._block_buttons[Catalog.BlockType.FORGE].pressed.emit()
	_check(player.mode == Controller.Mode.BUILD and player.selected_block == 14
		and hud._status.text.contains("2 × kamień"), "forge selection routes correct ID and quantity to controller")
	hud._tool_buttons[Hud.CRAFT].pressed.emit()
	_check(player.mode == Controller.Mode.CRAFT and not player._preview.visible
		and hud._status.text.contains("ukończone stanowisko produkcji"),
		"production button selects controller mode and directs the player to a completed station")
	_check(hud._status.text.contains("PPM: zakończ") and hud._status.text.contains("Esc: pauza"),
		"production mode explains how to exit or pause")
	player._unhandled_input(_click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10)))
	_check(player._clicks.size() == 1 and player._clicks[0]["mode"] == Controller.Mode.CRAFT,
		"production clicks preserve their mode while awaiting the physics tick")
	player._unhandled_input(_click(MOUSE_BUTTON_RIGHT, true, Vector2(10, 10)))
	_check(player.mode == Controller.Mode.SELECT and player._clicks.is_empty(),
		"canceling production discards the queued work order")
	position = hud._tool_buttons[Hud.SUMMON].get_global_rect().get_center()
	root.push_input(_click(MOUSE_BUTTON_LEFT, true, position), true)
	root.push_input(_click(MOUSE_BUTTON_LEFT, false, position), true)
	_check(player.mode == Controller.Mode.SUMMON and player._clicks.is_empty(),
		"actual Summon GUI click selects the tool without queueing a world order")
	_check(not player._preview.visible and hud._status.text.contains("1 ruda") and hud._status.text.contains("3 s"),
		"Summon has no build ghost and describes ore payment")
	player._unhandled_input(_click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10)))
	_check(player._clicks.size() == 1 and player._clicks[0]["mode"] == Controller.Mode.SUMMON,
		"Summon click is deferred with its original tool mode")
	key.echo = false
	key.keycode = KEY_ESCAPE
	player._unhandled_input(key)
	_check(player.mode == Controller.Mode.SELECT and player._clicks.is_empty(), "Escape clears a queued Summon into Select")
	player.set_mode(Controller.Mode.SUMMON)
	player._unhandled_input(_click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10)))
	player._clear_pending_input()
	_check(player._clicks.is_empty(), "focus loss clears a queued Summon")
	player._unhandled_input(_click(MOUSE_BUTTON_LEFT, true, Vector2(10, 10)))
	world.world_reset.emit()
	_check(player.mode == Controller.Mode.SELECT and player._clicks.is_empty(), "map reset clears a queued Summon into Select")
	scene.free()
	_controller_completed = true
