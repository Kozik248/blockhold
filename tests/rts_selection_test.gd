extends SceneTree
## Selection filtering and real CharacterBody/Jolt direct-order integration.
## --headless --path . --script res://tests/rts_selection_test.gd

const C = preload("res://scripts/economy/block_catalog.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
var completed := false


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
	return condition


func _watchdog() -> void:
	await create_timer(1200.0, true, false, true).timeout
	if not completed:
		printerr("FAIL: RTS selection suite timed out")
		quit(1)


func _frames(count: int = 3) -> void:
	for frame in range(count):
		await physics_frame


func _until(predicate: Callable, label: String, frames: int = 1200) -> bool:
	for frame in range(frames):
		await physics_frame
		if predicate.call():
			return true
	printerr("TIMEOUT: " + label)
	return false


func _fixture(physical: bool = false) -> Node3D:
	var scene := Fixture.create(self, physical)
	current_scene = scene
	var rig := scene.get_node("CameraBase") as RTSCameraController
	rig.set_process(false)
	return scene


func _camera(scene: Node3D) -> Camera3D:
	root.size = Vector2i(1280, 800)
	var camera := Camera3D.new()
	camera.name = "RTSTestCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 22.0
	camera.far = 150.0
	scene.add_child(camera)
	var center := Vector3(8, 1, 8)
	camera.global_position = center + Vector3(10, 16, 20)
	camera.look_at(center)
	camera.current = true
	return camera


func _cleanup(scene: Node3D) -> void:
	paused = false
	current_scene = null
	scene.free()


func _run() -> void:
	_watchdog()
	await _test_selection_filtering()
	await _test_freed_selection_and_world_load()
	await _test_order_releases_logistics()
	await _test_equipment_and_knight_override()
	await _test_physical_orders_and_resume()
	await _test_graph_interrupt()
	await _test_falling_and_dead_orders()
	completed = true
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	print("%s: RTS selection/direct move (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_selection_filtering() -> void:
	var scene := _fixture()
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var player := scene.get_node("PlayerController") as PlayerController
	var first := world.get_workers()[0]
	var second := Fixture.extra_worker(world, Vector3i(7, 0, 5))
	var knight := Fixture.extra_worker(world, Vector3i(10, 0, 7))
	second.autonomy_enabled = false
	knight.autonomy_enabled = false
	knight.role = WorkerAI.Role.KNIGHT
	knight._apply_role_visual()
	var camera := _camera(scene)
	await _frames()
	_check(player.mode == PlayerController.Mode.SELECT, "default mode is RTS selection")
	_check(player._selection_box != null and player._selection_box.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"marquee is a mouse-transparent 2D control")
	var p1 := camera.unproject_position(first.global_position + Vector3.UP * 0.85)
	var p2 := camera.unproject_position(second.global_position + Vector3.UP * 0.85)
	var rect := Rect2(p1.min(p2) - Vector2.ONE * 8, (p1 - p2).abs() + Vector2.ONE * 16)
	player.select_workers_in_rect(rect)
	_check(player.selected_workers.size() == 2 and first in player.selected_workers and second in player.selected_workers,
		"screen rectangle selects both own civilians")
	_check(knight not in player.selected_workers, "units outside the rectangle remain unselected")
	_check(first.is_selected and second.is_selected and not knight.is_selected,
		"controller selection and unit selection visuals agree")
	player.select_workers_in_rect(Rect2(rect.end, -rect.size))
	_check(player.selected_workers.size() == 2, "reverse drag rectangle has identical contents")
	player.select_workers_in_rect(Rect2(Vector2.ZERO, Vector2(root.size)))
	_check(player.selected_workers.size() == 3 and knight.is_selected,
		"knights are selectable members of our population")
	player.set_selected_workers([second, second, first])
	_check(player.selected_workers.size() == 2, "duplicate references cannot duplicate selection or move dispatch")
	_check(not knight.is_selected, "replacing selection clears the previous knight ring")
	var ring := first.get_node("SelectionIndicator/Ring") as MeshInstance3D
	_check(ring.visible and ring.mesh != null and ring.position.y > 0.0,
		"yellow selection mesh is visible immediately above the feet")
	_check(ring.get_parent() == first.get_node("SelectionIndicator"),
		"selection ring is separate from the animated unit mesh")
	_check(first.get_node("SelectionIndicator").find_children("*", "CollisionShape3D").is_empty(),
		"selection marker adds no collider")
	player.clear_selection()
	_check(player.selected_workers.is_empty() and not first.is_selected and not second.is_selected and not ring.visible,
		"clear selection removes both references and visual rings")
	second.hide()
	knight.global_position = camera.global_position + camera.global_basis.z * 4.0
	player.select_workers_in_rect(Rect2(Vector2(-10000, -10000), Vector2(20000, 20000)))
	_check(player.selected_workers.size() == 1 and first in player.selected_workers,
		"marquee excludes hidden workers and units behind the camera")
	knight.global_position = camera.global_position - camera.global_basis.z * 4.0 + camera.global_basis.x * 200.0
	player.select_workers_in_rect(Rect2(Vector2(-100000, -100000), Vector2(200000, 200000)))
	_check(knight not in player.selected_workers,
		"oversized selection rectangles cannot include workers outside the camera frustum")
	second.show()
	knight.reset_to(Vector3i(10, 0, 7))
	first.health = 0
	first.state = WorkerAI.State.DEAD
	player.set_selected_workers([first, second])
	_check(player.selected_workers.size() == 1 and second.is_selected and not first.is_selected,
		"dead references are rejected by direct selection assignment")
	var foreign_world := Node3D.new()
	scene.add_child(foreign_world)
	var foreign := load("res://scenes/worker.tscn").instantiate() as WorkerAI
	foreign_world.add_child(foreign)
	foreign._world = foreign_world
	foreign.add_to_group("voxel_workers")
	foreign.set_physics_process(false)
	foreign.global_position = second.global_position
	player.set_selected_workers([foreign, second])
	_check(player.selected_workers.size() == 1 and not foreign.is_selected,
		"another world's worker cannot be selected even at the same screen position")
	player.select_workers_in_rect(Rect2(Vector2.ZERO, Vector2(root.size)))
	_check(foreign not in player.selected_workers, "marquee filters by WorldManager population rather than all group nodes")
	player.clear_selection()
	player.set_selected_workers([second])
	second._die("RTS test death")
	player.set_physics_process(true)
	await _frames()
	_check(player.selected_workers.is_empty() and not second.is_selected,
		"death immediately hides the ring and the controller prunes the dead selection")
	var temporary := Fixture.extra_worker(world, Vector3i(11, 0, 4))
	temporary.autonomy_enabled = false
	player.set_selected_workers([temporary])
	temporary.queue_free()
	await process_frame
	await _frames()
	_check(player.selected_workers.is_empty(), "freed selected nodes are pruned without a stale object access")
	player.set_selected_workers([knight])
	world.world_reset.emit()
	_check(player.selected_workers.is_empty() and not knight.is_selected,
		"world reset clears transient selection")
	_cleanup(scene)


func _test_freed_selection_and_world_load() -> void:
	var scene := _fixture()
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var player := scene.get_node("PlayerController") as PlayerController
	var first := world.get_workers()[0]
	var extra := Fixture.extra_worker(world, Vector3i(8, 0, 5))
	extra.autonomy_enabled = false
	player.set_selected_workers([first, extra])
	extra.free()
	player._prune_selection()
	_check(player.selected_workers.size() == 1 and first in player.selected_workers,
		"immediately freed selected worker is pruned while the living selection survives")
	_check(first.is_selected, "pruning a freed peer keeps the surviving unit ring")
	extra = Fixture.extra_worker(world, Vector3i(8, 0, 5))
	extra.autonomy_enabled = false
	player.set_selected_workers([first, extra])
	var data := world.serialize()
	_check(data.workers.size() == 2 and first.is_selected and extra.is_selected,
		"world snapshot begins with two genuinely selected live actors")
	_check(world.deserialize(data) == OK, "full world deserialization succeeds with selected workers being destroyed")
	_check(player.selected_workers.is_empty(), "world load clears all selected references before new orders")
	var restored := world.get_workers()
	var rings_clear := restored.size() == 2
	for worker: WorkerAI in restored:
		rings_clear = rings_clear and not worker.is_selected and not worker.get_node("SelectionIndicator/Ring").visible
	_check(rings_clear, "every restored actor starts with hidden selection feedback")
	_cleanup(scene)


func _test_order_releases_logistics() -> void:
	var scene := _fixture(true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	var manager := world.get_node("TaskManager") as TaskManager
	var target := Vector3i(8, 1, 8)
	Fixture.set_cell(world, target, C.BlockType.DIRT)
	Fixture.sync(world)
	worker.reset_to(Vector3i(3, 0, 8))
	await _frames()
	var marker := Fixture.marker(world, target, Vector3i.ONE)
	worker.autonomy_enabled = true
	worker.ai_tick_interval = 1
	worker.command_assign_marker(marker)
	if _check(await _until(func(): return worker.assigned_marker() == marker and not worker.current_task.is_empty(),
		"mine reservation"), "civilian really owns a quarry slot and MINE before direct command"):
		var task_id: int = worker.current_task.id
		worker.carried_material = C.BlockType.WOOD_LOG
		worker._show_carried_resource()
		worker.set_selected(true)
		_check(worker.command_direct_move(Vector3i(3, 0, 14)), "direct order is accepted during autonomous mining")
		_check(worker.state == WorkerAI.State.DIRECT_MOVE and worker.is_moving,
			"direct command overrides the current AI state and starts physical movement")
		_check(worker.current_task.is_empty() and not manager.owns_task(task_id, worker.get_instance_id()),
			"direct command releases the exclusive MINE reservation")
		_check(worker.assigned_marker() == null and not marker.is_assigned(worker),
			"direct command releases the quarry allocation")
		_check(worker.carried_material == C.BlockType.AIR and not worker._carry_visual.visible,
			"carried resource is detached immediately")
		_check(worker.is_selected, "interrupting logistics does not erase unit selection")
		_check(await _until(func(): return world.get_node("Debris").get_child_count() == 1,
			"pooled cargo activation", 40), "exactly one pooled physical resource is dropped")
		var dropped := world.get_node("Debris").get_child(0) as DebrisBlock
		_check(dropped.material_id == C.BlockType.WOOD_LOG and not dropped.freeze and not dropped.stored,
			"cargo drop has active Jolt physics and preserves material")
		await _frames(15)
		_check(worker.state == WorkerAI.State.DIRECT_MOVE and worker.current_task.is_empty() and worker.assigned_marker() == null,
			"autonomy does not steal work or a flag while a direct order is running")
		_check(world.get_voxel_material(target) == C.BlockType.DIRT,
			"cancelled old mining target remains solid")
	_cleanup(scene)


func _test_equipment_and_knight_override() -> void:
	var scene := _fixture(true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(11, 0, 8)
	rack.charges = 1
	rack.set_active(true)
	worker.autonomy_enabled = true
	await _frames()
	_check(worker.request_rearm(rack) and worker.state == WorkerAI.State.EQUIPPING,
		"civilian reserves a real rack charge before the override")
	_check(worker.command_direct_move(Vector3i(3, 0, 12)), "direct command overrides EQUIPPING")
	_check(worker._equip_rack == null and rack._equipment_owner == null and rack.charges == 1,
		"override releases equipment reservation without consuming the sword")
	worker.autonomy_enabled = false
	worker.reset_to(Vector3i(3, 0, 3))
	worker.role = WorkerAI.Role.KNIGHT
	worker._apply_role_visual()
	worker.state = WorkerAI.State.IN_COMBAT
	worker._combat_time = 0.8
	worker._panic_enemies[999] = null
	_check(worker.command_direct_move(Vector3i(14, 0, 3)), "knight obeys the same direct command")
	_check(worker.role == WorkerAI.Role.KNIGHT and worker.state == WorkerAI.State.DIRECT_MOVE,
		"manual movement changes the state, not the class")
	_check(worker._knight_target == null and worker._panic_enemies.is_empty() and worker._combat_time == 0.0,
		"direct command clears combat targets and remembered panic")
	worker.autonomy_enabled = true
	await _frames(15)
	_check(worker.state == WorkerAI.State.DIRECT_MOVE,
		"knight patrol/combat polling cannot overwrite the player's active order")
	_cleanup(scene)


func _test_physical_orders_and_resume() -> void:
	var scene := _fixture(true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	worker.move_speed = 5.0
	worker.ai_tick_interval = 1
	var from := worker.global_position
	_check(worker.command_direct_move(Vector3i(11, 0, 3)), "walkable direct destination produces a route")
	_check(worker.global_position.is_equal_approx(from), "issuing an order does not teleport the capsule")
	await _frames(10)
	_check(worker.global_position.x > from.x and worker.global_position.x < 11.5,
		"real physics advances through the route gradually")
	var redirected := worker.global_position
	_check(worker.command_direct_move(Vector3i(7, 0, 11)), "new order can replace an active direct route")
	_check(worker.global_position.is_equal_approx(redirected), "mid-step redirection preserves the actual physical position")
	_check(await _until(func(): return not worker.is_moving, "direct arrival"), "physical direct route reaches its destination")
	_check(worker.current_cell == Vector3i(7, 0, 11) and worker.state == WorkerAI.State.IDLE,
		"arrival updates the support cell and returns to IDLE")
	_check(worker.is_on_floor() and world.to_local(worker.global_position).distance_to(Vector3(7.5, 1, 11.5)) < 0.08,
		"arrival rests on the actual voxel surface")
	worker.set_selected(true)
	_check(worker.command_direct_move(worker.current_cell) and not worker.is_moving and worker.state == WorkerAI.State.IDLE,
		"command to the current cell finishes immediately without a stuck DIRECT_MOVE")
	var data := worker.serialize()
	_check(not data.has("is_selected") and not data.has("selected") and not data.has("state"),
		"selection and direct-order FSM state are absent from save data")
	worker.deserialize(data)
	_check(not worker.is_selected and worker.state == WorkerAI.State.IDLE,
		"restoration clears transient selection and resumes civilian IDLE")
	_check(not worker.command_direct_move(Vector3i(50, 0, 50)) and worker.state == WorkerAI.State.IDLE and not worker.is_moving,
		"unreachable direct target does not leave a phantom moving state")
	var target := Vector3i(11, 1, 11)
	Fixture.set_cell(world, target, C.BlockType.DIRT)
	Fixture.sync(world)
	var marker := Fixture.marker(world, target, Vector3i.ONE)
	worker.autonomy_enabled = true
	worker._poll_time = 0.0
	await _frames(40)
	_check(worker.assigned_marker() == null and marker.assigned_workers.is_empty(),
		"civilian does not automatically steal a flag after direct-move arrival")
	_cleanup(scene)


func _test_graph_interrupt() -> void:
	var scene := _fixture(true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	worker.move_speed = 2.0
	await _frames()
	_check(worker.command_direct_move(Vector3i(12, 0, 3)), "graph-interrupt test begins with a live direct path")
	await _frames(8)
	var before := worker.global_position
	world.request_remove_voxel(Vector3i(10, 0, 3))
	await _frames(6)
	_check(not worker.is_moving and worker.state == WorkerAI.State.IDLE,
		"destroying a future direct-route cell cancels movement synchronously")
	_check(worker.global_position.distance_to(before) < 0.1,
		"cancelled route does not keep advancing on the stale graph")
	_check(worker.last_interrupt_reason != "", "path-loss cancellation records a useful reason")
	_cleanup(scene)


func _test_falling_and_dead_orders() -> void:
	var scene := _fixture(true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0]
	for y in range(1, 5):
		Fixture.set_cell(world, Vector3i(5, y, 5), C.BlockType.DIRT)
	Fixture.sync(world)
	worker.reset_to(Vector3i(5, 4, 5))
	await _frames(5)
	_check(worker.is_on_floor(), "high-pillar fixture establishes a real floor contact")
	_check(worker.command_direct_move(worker.current_cell), "on-floor direct command is accepted before collapse")
	world.request_remove_voxel(Vector3i(5, 1, 5))
	_check(await _until(func(): return worker.state == WorkerAI.State.FALLING, "direct worker fall", 60),
		"BFS collapse transitions a manually controlled worker into FALLING")
	var position := worker.global_position
	_check(not worker.command_direct_move(Vector3i(3, 0, 3)) and worker.state == WorkerAI.State.FALLING,
		"DIRECT_MOVE cannot override physical falling")
	await _frames(8)
	_check(worker.global_position.y < position.y and absf(worker.velocity.x) + absf(worker.velocity.z) < 0.001,
		"falling preserves gravity and blocks voluntary horizontal motion")
	_check(await _until(func(): return worker.state == WorkerAI.State.IDLE and worker.is_on_floor(),
		"lower landing", 120), "fallen worker recovers on the lower support")
	_check(worker.current_cell == Vector3i(5, 0, 5), "landing recovers the lower voxel coordinate")
	worker._die("RTS dead-order fixture")
	_check(not worker.command_direct_move(Vector3i(3, 0, 3)) and worker.state == WorkerAI.State.DEAD,
		"dead workers cannot accept direct commands")
	worker.set_selected(true)
	_check(not worker.is_selected and not worker.get_node("SelectionIndicator/Ring").visible,
		"death cannot be bypassed by selection feedback")
	_cleanup(scene)
