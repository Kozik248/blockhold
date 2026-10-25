extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _arrow(spin: SpinBox, up: bool) -> void:
	await process_frame
	var point := spin.get_global_rect().get_center() + Vector2(spin.size.x / 2.0 - 7.0, (-1.0 if up else 1.0) * spin.size.y / 4.0)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await process_frame
	await physics_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	scene.get_node("PlayerController").set_physics_process(true)
	await process_frame
	await process_frame
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(3, 1, 3))
	Fixture.set_cell(world, marker.anchor, C.BlockType.STONE)
	Fixture.sync(world)
	marker.set_process(false)
	var hud := scene.get_node("MainHUD") as MainHUD
	var card := hud.get_marker_card(marker.get_instance_id())
	await process_frame
	await process_frame
	hud.task_list_scroll.ensure_control_visible(card)
	await process_frame
	print("Staffing layout: card=%s panel=%s auto=%s priority=%s" % [str(card.get_global_rect()), str(hud.task_list_panel.get_global_rect()), str(card.auto_workers_spin.get_global_rect()), str(card.staffing_priority_spin.get_global_rect())])
	_check(card.auto_workers_spin.value == 0 and card.staffing_priority_spin.value == 0, "card defaults to manual staffing")
	await _arrow(card.auto_workers_spin, true)
	_check(marker.auto_workers == 1 and card.auto_workers_spin.value == 1, "real Auto up-arrow queues command for physics execution")
	await _arrow(card.staffing_priority_spin, true)
	_check(marker.staffing_priority == 1 and marker.auto_workers == 1, "real priority arrow retains existing recruitment target")
	await _arrow(card.staffing_priority_spin, false)
	await _arrow(card.staffing_priority_spin, false)
	_check(marker.staffing_priority == -1, "negative priority is reachable with actual down-arrow")
	var id: int = world.get_entity_id(marker)
	var saver := root.get_node("SaveManager")
	_check(saver.save_game(world) == OK and saver.load_game(world) == OK, "real compressed checkpoint retains automatic policy")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	await process_frame
	await process_frame
	hud.task_list_scroll.ensure_control_visible(card)
	await process_frame
	_check(marker.auto_workers == 1 and card.auto_workers_spin.value == 1 and card.staffing_priority_spin.value == -1, "restored UI displays saved policy")
	scene.get_node("GameFlowManager").pause_game()
	hud.marker_staffing_requested.emit(id, marker.revision, 20, 10)
	await process_frame
	_check(marker.auto_workers == 1 and marker.staffing_priority == -1, "game pause rejects late policy edit")
	scene.get_node("GameFlowManager").resume_game()
	await _arrow(card.auto_workers_spin, false)
	_check(marker.auto_workers == 0, "post-load real arrow disables automatic recruitment")
	card.auto_workers_spin.get_line_edit().release_focus()
	card.staffing_priority_spin.get_line_edit().release_focus()
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	var bottom := hud._root.get_node("BottomBar") as Control
	_check(hud.task_list_panel.get_global_rect().end.y < bottom.get_global_rect().position.y, "additional staffing row remains above build tools at 720p")
	for spin: SpinBox in [card.auto_workers_spin, card.staffing_priority_spin]:
		_check(card.get_global_rect().encloses(spin.get_global_rect()), "staffing control fits inside scrollable card")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/marker-staffing.png") == OK, "staffing screenshot exported")
	scene.free()
	print("%s: automatic staffing input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
