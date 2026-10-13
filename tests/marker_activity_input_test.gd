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
	var point := root.get_final_transform() * button.get_global_rect().get_center()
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
	await physics_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 800)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.enable_controls = true
	scene.get_node("PlayerController").set_physics_process(true)
	await process_frame
	await process_frame
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i.ONE)
	var worker := world.get_workers()[0] as WorkerAI
	worker.command_assign_marker(marker)
	var hud := scene.get_node("MainHUD") as MainHUD
	var card := hud.get_marker_card(marker.get_instance_id())
	_check(card != null and card.activity_button != null and card.activity_button.text == "Pauza", "quarry card exposes pause action")
	if card == null:
		scene.free()
		quit(1)
		return
	_check(hud.general_task_card.activity_button == null and hud.idle_task_card.activity_button == null, "general worker cards have no quarry controls")
	await _click(card.activity_button)
	_check(not marker.work_enabled and card.activity_button.text == "Wznów", "real card click pauses flag and updates action")
	_check(worker.assigned_marker() == marker and card.get_dot_count() == 1, "paused card preserves assigned-worker dot")
	await _click(card.activity_button)
	_check(marker.work_enabled and card.activity_button.text == "Pauza", "real Resume click reactivates same flag")
	await _click(card.activity_button)
	var manager := root.get_node("SaveManager")
	var id: int = world.get_entity_id(marker)
	_check(manager.save_game(world) == OK and manager.load_game(world) == OK, "paused quarry survives compressed file round trip")
	marker = world.resolve_entity(id) as TaskMarker3D
	card = hud.get_marker_card(marker.get_instance_id())
	_check(not marker.work_enabled and card.activity_button.text == "Wznów" and card.get_dot_count() == 0, "restored card reads pause and keeps manual-reassignment rule")
	await _click(card.activity_button)
	_check(marker.work_enabled, "restored card resumes current marker rather than destroyed node")
	scene.get_node("GameFlowManager").pause_game()
	hud.marker_activity_requested.emit(id, marker.revision, false)
	await process_frame
	_check(marker.work_enabled, "global pause rejects late card action")
	scene.get_node("GameFlowManager").resume_game()
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	await _click(card.activity_button)
	_check(not marker.work_enabled and card.activity_button.text == "Wznów", "real pause action also works at 720p")
	_check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(card.get_global_rect()), "card action fits 720p")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/marker-activity.png") == OK, "marker activity screenshot exported")
	scene.free()
	print("%s: marker activity input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
