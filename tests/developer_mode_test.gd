extends SceneTree
## Acceptance: normal play cannot invoke demo tools; F3 opts in explicitly.

var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)

func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

func _run() -> void:
	var scene := load("res://scenes/main.tscn").instantiate() as Node
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.generate_on_ready = false
	world.preset = 0
	root.add_child(scene)
	world.set_physics_process(false)
	var player := scene.get_node("PlayerController") as PlayerController
	player.set_physics_process(false)
	var badge := scene.get_node("HUD/Panel/Text/DeveloperStatus") as Label
	_check(not world.developer_mode and not badge.visible, "new game defaults to normal play")
	for code: Key in [KEY_1, KEY_8, KEY_HOME, KEY_P, KEY_K, KEY_SPACE]:
		world._unhandled_input(_key(code))
	_check(world.preset == 0 and not world._reset_requested and world._removals.is_empty()
		and not world._clear_enemies_requested and not world._toggle_spawner_requested,
		"normal play ignores destructive demo shortcuts")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(10, 10)
	click.shift_pressed = true
	world._unhandled_input(click)
	_check(world._clicks.is_empty(), "normal Shift click never queues instant destruction")
	player._unhandled_input(click)
	_check(player._clicks.size() == 1, "normal Shift click reaches the active player tool")
	world._unhandled_input(_key(KEY_F3))
	_check(world.developer_mode and badge.visible and badge.text.contains("DEWELOPERSKI"),
		"F3 enables explicitly labelled developer tools")
	_check(player._clicks.is_empty(), "mode change discards unresolved player gestures")
	player._unhandled_input(click)
	world._unhandled_input(click)
	_check(player._clicks.is_empty() and world._clicks.size() == 1,
		"developer Shift click has exactly one input owner")
	world._unhandled_input(_key(KEY_4))
	_check(world.preset == 0 and world._reset_requested, "demo selection waits for a physics tick")
	world._unhandled_input(_key(KEY_P))
	world._unhandled_input(_key(KEY_K))
	world._unhandled_input(_key(KEY_SPACE))
	_check(world._toggle_spawner_requested and world._clear_enemies_requested,
		"developer mode enables enemy test tools")
	# Already accepted work from AI must survive turning off developer input.
	world.request_remove_voxel(Vector3i(8, 0, 8))
	world._unhandled_input(_key(KEY_F3))
	_check(not world.developer_mode and not badge.visible and world._clicks.is_empty()
		and not world._reset_requested and not world._toggle_spawner_requested
		and not world._clear_enemies_requested, "disabling developer mode cancels all unresolved debug actions")
	_check(not world._developer_base_removal_requested, "disabling tools cancels pending base destruction")
	_check(world._removals.size() == 1, "disabling tools preserves accepted simulation work")
	world._removals.clear()
	world._physics_process(0.0)
	_check(world.preset == 0, "cancelled preset never executes on a later tick")
	world._unhandled_input(_key(KEY_F))
	_check(world._rearm_requested, "paid equipment shortcut remains available in normal play")
	world.clear_pending_player_input()
	world.developer_mode = true
	world._unhandled_input(_key(KEY_2))
	world._physics_process(0.0)
	_check(world.preset == 1 and not world._reset_requested, "enabled preset executes on physics tick")
	var repeated := _key(KEY_F3)
	repeated.echo = true
	world._unhandled_input(repeated)
	_check(world.developer_mode, "key repeat cannot toggle developer mode")
	world.enable_controls = false
	world._unhandled_input(_key(KEY_F3))
	_check(world.developer_mode, "disabled world input cannot toggle developer mode")
	world.enable_controls = true
	root.push_input(_key(KEY_F3), true)
	_check(not world.developer_mode, "real viewport F3 event disables tools")
	root.push_input(_key(KEY_F3), true)
	_check(world.developer_mode, "real viewport F3 event enables tools")
	# Legacy demos can run without a PlayerController. Their screen rays are
	# debug input too, and must not leak into normal play after a mode change.
	player.name = "LegacyPlayer"
	world.preset = 3
	world.get_node("WorkerAI").autonomy_enabled = false
	click.shift_pressed = false
	world._unhandled_input(click)
	click.button_index = MOUSE_BUTTON_RIGHT
	world._unhandled_input(click)
	world.get_node("WorkerAI").autonomy_enabled = true
	world._unhandled_input(click)
	_check(world._mine_clicks.size() == 1 and world._move_clicks.size() == 1
		and world._build_clicks.size() == 1, "explicit mode supports legacy demo mouse commands")
	world.developer_mode = false
	_check(world._mine_clicks.is_empty() and world._move_clicks.is_empty()
		and world._build_clicks.is_empty(), "disabling tools cancels legacy screen rays")
	player.name = "PlayerController"
	world.developer_mode = true
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/m0-developer-mode.png") == OK,
			"rendered developer badge exports for review")
	scene.free()
	print("%s: developer mode (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
