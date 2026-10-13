extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _click(button: Button) -> void:
	await process_frame
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame
	await physics_frame
func _key(code: Key, ctrl: bool = false, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	var knight := Fixture.extra_worker(world, Vector3i(7, 0, 3))
	knight.role = WorkerAI.Role.KNIGHT
	var foreign := Fixture.extra_worker(world, Vector3i(9, 0, 3))
	foreign.faction_id = Faction.Id.HOSTILE
	var hud := scene.get_node("MainHUD") as MainHUD
	await process_frame
	await _click(hud.selection_class_buttons[WorkerAI.Role.CIVILIAN])
	_check(controller.selected_workers.size() == 2 and first.is_selected and second.is_selected and not foreign.is_selected,
		"real Cywile button selects own living civilians with no starting selection")
	await _key(KEY_1, true)
	_check(world.selection_groups.slots.has(1) and world.selection_groups.slots[1].size() == 2, "real Ctrl+1 stores current two stable actor IDs")
	if not world.selection_groups.slots.has(1):
		print("Group key diagnostic: focus=%s mode=%d allowed=%s captured=%d" % [str(root.gui_get_focus_owner()), controller.mode, world.can_issue_orders(), Input.mouse_mode])
		scene.free()
		quit(1)
		return
	await _click(hud.selection_class_buttons[WorkerAI.Role.KNIGHT])
	_check(controller.selected_workers == [knight], "real Rycerze button selects only own knight")
	await _key(KEY_1, false, true)
	_check(controller.selected_workers.size() == 3 and knight.is_selected and first.is_selected and second.is_selected,
		"real Shift+1 adds saved group to current class selection")
	await _key(KEY_1)
	_check(controller.selected_workers.size() == 2 and not knight.is_selected, "plain 1 recalls saved group replacing selection")
	hud.selection_slot_option.select(1)
	await _click(hud.selection_store_button)
	_check(world.selection_groups.slots[2].size() == 2, "visible Zapisz stores selected slot two")
	controller.set_selected_workers([] as Array[WorkerAI])
	await _click(hud.selection_recall_button)
	_check(controller.selected_workers.size() == 2, "visible Wybierz recalls selected slot even when nothing is selected")
	var editor := LineEdit.new()
	editor.position = Vector2(140, 80)
	editor.size = Vector2(180, 36)
	scene.add_child(editor)
	editor.grab_focus()
	await _key(KEY_3, true)
	_check(root.gui_get_focus_owner() == editor and not world.selection_groups.slots.has(3),
		"focused text editing keeps numeric shortcuts from storing an unrelated group")
	editor.release_focus()
	editor.queue_free()
	await process_frame
	var before: Array = world.selection_groups.slots[1].duplicate()
	var flow := scene.get_node("GameFlowManager") as GameFlowManager
	flow.pause_game()
	await _key(KEY_1, true)
	_check(world.selection_groups.slots[1] == before, "menu pause blocks group keyboard edits")
	flow.resume_game()
	var snapshot := world.serialize()
	var old_instance: int = first.get_instance_id()
	_check(world.deserialize(snapshot) == OK, "actual checkpoint restores group memberships")
	await _key(KEY_1)
	_check(controller.selected_workers.size() == 2 and controller.selected_workers[0].get_instance_id() != old_instance,
		"keyboard recall uses restored live nodes rather than stale object references")
	root.size = Vector2i(1280, 720)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(hud.selection_recall_button.get_global_rect().end.y <= 720 and hud.selection_tools_row.get_global_rect().end.x <= 1280,
		"class/group controls fit 720-pixel viewport inside original bottom bar")
	_check(root.get_texture().get_image().save_png("res://output/selection-groups.png") == OK, "GPU renders class selection and saved group controls")
	scene.free()
	paused = false
	print("%s: selection groups input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
