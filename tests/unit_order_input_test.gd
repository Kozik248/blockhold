extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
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
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_physics_process(true)
	var worker := world.get_workers()[0] as WorkerAI
	worker.role = WorkerAI.Role.KNIGHT
	worker.autonomy_enabled = true
	worker._apply_role_visual()
	var civilian := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var hud := scene.get_node("MainHUD") as MainHUD
	var flow := scene.get_node("GameFlowManager") as CanvasLayer
	scene.get_node("CameraBase").set_view(Vector3(8, 1, 8), 40.0, -57.5, 26.0, true)
	await process_frame
	await process_frame
	controller.set_selected_workers([worker, civilian])
	await process_frame
	await process_frame
	var panel := hud.unit_orders_panel
	_check(panel.visible and hud.is_pointer_over_ui(panel.get_global_rect().get_center()), "unit panel is visible for selection and blocks world clicks")
	var buttons := panel.get_child(0).get_child(1)
	var stop := buttons.get_node("Order_%d" % Cmd.Kind.STOP) as Button
	await _click(stop.get_global_rect().get_center())
	_check(worker.unit_order.kind == Order.Kind.STOP and civilian.unit_order.kind == Order.Kind.STOP,
		"real Stop button queues one group command for both roles")
	var defense := buttons.get_node("Order_%d" % Cmd.Kind.DEFEND) as Button
	await _click(defense.get_global_rect().get_center())
	_check(controller._unit_point_order == Cmd.Kind.DEFEND, "defense button asks for a ground point without changing selection")
	var camera := root.get_camera_3d()
	var anchor := Vector3i(6, 0, 6)
	var screen := camera.unproject_position(world.to_global(Vector3(anchor) + Vector3(0.5, 1.0, 0.5)))
	await _click(screen)
	_check(worker.unit_order.kind == Order.Kind.DEFEND and worker.unit_order.cell == anchor
		and civilian.unit_order.kind == Order.Kind.STOP, "ground click orders selected knights while leaving selected civilians unchanged")
	world.get_enemy_spawner().spawn_cell = Vector3i(9, 0, 6)
	var enemy := world.get_enemy_spawner().spawn_enemy()
	_check(enemy != null, "clickable hostile target is physical EnemyAI")
	if enemy != null:
		enemy.set_physics_process(false)
		await physics_frame
		await process_frame
		screen = camera.unproject_position(enemy.global_position + Vector3.UP)
		await _click(screen, MOUSE_BUTTON_RIGHT)
		_check(worker.unit_order.kind == Order.Kind.ATTACK and worker.unit_order.target_id == world.get_entity_id(enemy),
			"real right click analytically picks the intended hostile and sends its stable ID")
	var back := buttons.get_node("Order_%d" % Cmd.Kind.RETURN_WORK) as Button
	await _click(back.get_global_rect().get_center())
	_check(worker.role == WorkerAI.Role.CIVILIAN and worker.unit_order.kind == Order.Kind.AUTO
		and civilian.unit_order.kind == Order.Kind.AUTO, "work button returns both roles to their civilian queue")
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(5, 0, 3)
	rack.charges = 1
	rack.set_active(true)
	var arm := buttons.get_node("Order_%d" % Cmd.Kind.REARM) as Button
	controller._refresh_unit_panel()
	# Container layout follows the immediate selection-help refresh on the next frame.
	# Real input must target the rendered button rectangle, not its previous layout.
	await process_frame
	await process_frame
	await _click(arm.get_global_rect().get_center())
	_check(worker.state == WorkerAI.State.EQUIPPING and civilian.state != WorkerAI.State.EQUIPPING
		and rack.charges == 1, "group rearm reserves one physical sword for exactly one selected civilian")
	worker.command_stop()
	controller.set_selected_workers([civilian])
	await _click(arm.get_global_rect().get_center())
	_check(civilian.state == WorkerAI.State.EQUIPPING and worker.state != WorkerAI.State.EQUIPPING,
		"rearm uses the selected civilian rather than the first world worker")
	civilian.command_stop()
	worker.role = WorkerAI.Role.KNIGHT
	worker._apply_role_visual()
	controller.set_selected_workers([worker])
	controller._refresh_unit_panel()
	await _click(defense.get_global_rect().get_center())
	_check(controller._unit_point_order == Cmd.Kind.DEFEND, "point order is pending before testing pause cancellation")
	_check(flow.pause_game() and controller._unit_point_order == -1, "pause cancels an unfinished point order")
	_check(not defense.can_process(), "unit actions cannot act behind pause")
	flow.resume_game()
	controller.clear_selection()
	_check(not panel.visible, "clearing selection hides the panel")
	controller.set_selected_workers([worker])
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/unit-orders.png") == OK, "selected army panel rendered")
	scene.free()
	paused = false
	print("%s: unit order input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
