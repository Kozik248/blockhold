extends SceneTree
## Real TaskMarker/Worker/Save lifecycle, independent of the graphics backend.

const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const CardScene = preload("res://scenes/task_card.tscn")
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	await _test_card_component()
	await _test_marker_lifecycle()
	await _test_general_population()
	await _test_reset_and_restore()
	await process_frame
	print("%s: task cards (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_card_component() -> void:
	var card := CardScene.instantiate() as TaskCard
	root.add_child(card)
	var dots := card.get_node("Content/DotsContainer") as HBoxContainer
	_check(card.get_dot_count() == 0 and dots.get_child_count() == 0, "new card contains no placeholder dots")
	card.set_task_name("Kopalnia A")
	_check(card.get_node("Content/Title").text == "Kopalnia A", "card title updates the scene label")
	card.update_dots(5)
	_check(card.get_dot_count() == 5 and dots.get_child_count() == 5, "one dot is created for each assigned worker")
	var first := dots.get_child(0)
	card.update_dots(5)
	_check(dots.get_child(0) == first and dots.get_child_count() == 5, "same count preserves existing UI nodes")
	var colors := true
	for dot: ColorRect in dots.get_children():
		colors = colors and dot.custom_minimum_size == Vector2(8, 8) and dot.color == TaskCard.DOT_COLOR \
			and dot.mouse_filter == Control.MOUSE_FILTER_IGNORE
	_check(colors, "all dots are eight-pixel gold controls that do not capture world input")
	card.update_dots(70)
	_check(card.get_dot_count() == 70 and dots.get_child_count() == 70, "component keeps all seventy workers without a hidden cap")
	card.update_dots(2)
	_check(card.get_dot_count() == 2 and dots.get_child_count() == 2, "shrinking detaches removed dots synchronously")
	_check(dots.get_child(0) == first, "shrinking preserves the surviving dots")
	card.update_dots(-5)
	_check(card.get_dot_count() == 0 and dots.get_child_count() == 0, "negative counts safely clamp to zero")
	_check(card.tooltip_text.contains("Kopalnia A") and card.tooltip_text.contains("0"), "tooltip identifies both task and actual count")
	card.free()
	await process_frame


func _setup_hud(scene: Node3D) -> MainHUD:
	var hud := scene.get_node("MainHUD") as MainHUD
	hud.configure_task_tracking(scene.get_node("VoxelWorldManager") as VoxelWorldManager)
	return hud


func _test_marker_lifecycle() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	marker.set_process(false)
	# The flag intentionally predates HUD binding: bootstrap must include it.
	var hud := _setup_hud(scene)
	await process_frame
	var id := marker.get_instance_id()
	var card := hud.get_marker_card(id)
	_check(is_instance_valid(card) and card.get_dot_count() == 0, "bootstrap creates a card for an existing unallocated flag")
	_check(hud.general_task_card.task_name == "Budowanie / Logistyka", "one permanent economy card has the requested title")
	_check(is_instance_valid(hud.idle_task_card), "idle population has its own optional card")
	var original_card := card
	hud.configure_task_tracking(world)
	card = hud.get_marker_card(id)
	_check(card != null and hud.task_list_container.get_child_count() == 3,
		"repeating tracking configuration cannot duplicate a marker card")
	_check(card == original_card, "same-world rebinding preserves the existing live marker card")
	var workers: Array[WorkerAI] = [world.get_workers()[0]]
	for index in range(69):
		workers.append(Fixture.extra_worker(world, Vector3i(3, 0, 3)))
	for worker: WorkerAI in workers:
		manager.assign_marker(worker, marker)
		worker._attach_marker(marker)
	_check(card.get_dot_count() == 70, "allocation events immediately display all seventy real civilian workers")
	_check(marker.get_assigned_worker_count() == 70, "card count matches the marker's pruned public count")
	manager.assign_marker(workers[0], marker)
	_check(card.get_dot_count() == 70, "idempotent repeated assignment creates no phantom dot")
	var second := Fixture.marker(world, Vector3i(12, 0, 8), Vector3i(3, 1, 3))
	second.set_process(false)
	var second_card := hud.get_marker_card(second.get_instance_id())
	_check(is_instance_valid(second_card), "new marker event creates its card synchronously")
	manager.assign_marker(workers[0], second)
	workers[0]._attach_marker(second)
	_check(card.get_dot_count() == 69 and second_card.get_dot_count() == 1, "reassignment immediately updates both marker cards")
	workers[1]._die("task card count test")
	_check(card.get_dot_count() == 68, "worker death immediately removes its marker dot")
	workers[2].queue_free()
	await process_frame
	marker._prune_workers()
	_check(card.get_dot_count() == 67, "externally deleted assigned worker is pruned without an invalid-reference failure")
	manager.release_marker(workers[3])
	_check(card.get_dot_count() == 66, "released ownership immediately removes one marker dot")
	second.remove_marker()
	_check(hud.get_marker_card(second.get_instance_id()) == null, "explicit marker removal immediately erases its card lookup")
	_check(second_card.is_queued_for_deletion() and second_card.get_parent() == null, "removed card detaches immediately and schedules UI cleanup")
	await process_frame
	_check(not is_instance_valid(second_card), "removed card is freed after the deferred queue")
	var empty := Fixture.marker(world, Vector3i(9, 4, 9), Vector3i.ONE)
	empty.set_process(false)
	var empty_id := empty.get_instance_id()
	_check(hud.get_marker_card(empty_id) != null, "empty zone gets a card before its completion scan")
	_check(empty.check_completion(), "real marker completion detects exhausted zone")
	_check(hud.get_marker_card(empty_id) == null, "exhaustion removes its matching card through the event path")
	var ghost := Fixture.marker(world, Vector3i(13, 0, 12), Vector3i.ONE)
	ghost.set_process(false)
	var ghost_id := ghost.get_instance_id()
	ghost.free()
	_check(hud.get_marker_card(ghost_id) == null, "external marker free removes its card through tree-exit cleanup")
	scene.free()
	await process_frame


func _test_general_population() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var hud := _setup_hud(scene)
	var manager := world.get_node("TaskManager") as TaskManager
	var first := world.get_workers()[0]
	var extra := Fixture.extra_worker(world, Vector3i(4, 0, 4))
	hud.refresh_general_cards()
	_check(hud.general_task_card.get_dot_count() == 0 and hud.idle_task_card.get_dot_count() == 2, "initial free civilians appear only on idle card")
	first.state = WorkerAI.State.WORKING
	var economies := [WorkerAI.State.MOVING_TO_TASK, WorkerAI.State.FETCHING_RESOURCE,
		WorkerAI.State.HAULING, WorkerAI.State.WORKING, WorkerAI.State.DIRECT_MOVE,
		WorkerAI.State.FLEEING, WorkerAI.State.FALLING]
	for state: WorkerAI.State in economies:
		extra.state = state
		hud.refresh_general_cards()
		_check(hud.general_task_card.get_dot_count() == 2 and hud.idle_task_card.get_dot_count() == 0,
			"all unassigned alive civilians with state %d != IDLE match the requested global predicate" % state)
	extra.state = WorkerAI.State.IDLE
	hud.refresh_general_cards()
	_check(hud.general_task_card.get_dot_count() == 1 and hud.idle_task_card.get_dot_count() == 1, "idle and general cards are disjoint")
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	marker.set_process(false)
	manager.assign_marker(first, marker)
	first._attach_marker(marker)
	first.state = WorkerAI.State.HAULING
	hud.refresh_general_cards()
	_check(hud.get_marker_card(marker.get_instance_id()).get_dot_count() == 1 \
		and hud.general_task_card.get_dot_count() == 0, "marker member hauling loot stays on its flag and cannot double count as logistics")
	first.state = WorkerAI.State.IDLE
	hud.refresh_general_cards()
	_check(hud.idle_task_card.get_dot_count() == 1, "idle marker member remains assigned and does not also enter idle card")
	manager.release_marker(first)
	first._release_marker_assignment()
	first.state = WorkerAI.State.WORKING
	extra.role = WorkerAI.Role.KNIGHT
	extra.state = WorkerAI.State.IN_COMBAT
	hud.refresh_general_cards()
	_check(hud.general_task_card.get_dot_count() == 1 and hud.idle_task_card.get_dot_count() == 0, "knight combat cannot inflate civilian logistics count")
	var foreign := Fixture.extra_worker(world, Vector3i(6, 0, 4))
	var other_world := Node3D.new()
	scene.add_child(other_world)
	foreign._world = other_world
	foreign.state = WorkerAI.State.WORKING
	hud.refresh_general_cards()
	_check(hud.general_task_card.get_dot_count() == 1, "foreign-world worker group entries are ignored")
	first._die("general card population test")
	hud.refresh_general_cards()
	_check(hud.general_task_card.get_dot_count() == 0, "dead or queued civilian no longer contributes a global dot")
	extra.role = WorkerAI.Role.CIVILIAN
	extra.state = WorkerAI.State.IDLE
	hud.refresh_general_cards()
	_check(hud.idle_task_card.get_dot_count() == 1, "returning to civilian role refreshes idle population")
	var population_polls: Array[int] = [0]
	hud._task_card_timer.timeout.connect(func(): population_polls[0] += 1)
	_check(is_equal_approx(hud._task_card_timer.wait_time, 0.5), "population timer retains the actual half-second game interval")
	extra.state = WorkerAI.State.DIRECT_MOVE
	# Observe the real game-clock timer; an unrelated wall-clock timer can race it.
	_check(await _wait_for_population_poll(population_polls, population_polls[0]), "actual population timer emits before its bounded watchdog")
	_check(hud.general_task_card.get_dot_count() == 1 and hud.idle_task_card.get_dot_count() == 0, "live half-second timer picks up a worker state transition")
	extra.state = WorkerAI.State.IDLE
	paused = true
	var paused_polls: int = population_polls[0]
	var paused_remaining: float = hud._task_card_timer.time_left
	await create_timer(1.1, true, false, true).timeout
	_check(hud.general_task_card.get_dot_count() == 1, "population polling stops during game pause")
	_check(population_polls[0] == paused_polls and is_equal_approx(hud._task_card_timer.time_left, paused_remaining), "paused native population timer emits nothing and preserves remaining game time")
	paused = false
	_check(await _wait_for_population_poll(population_polls, paused_polls), "actual population timer emits again after ordinary resume")
	_check(hud.general_task_card.get_dot_count() == 0 and hud.idle_task_card.get_dot_count() == 1, "population polling recovers after resume")
	scene.free()
	await process_frame


func _test_reset_and_restore() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var hud := _setup_hud(scene)
	var worker := world.get_workers()[0]
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i(3, 1, 3))
	marker.set_process(false)
	var old_id := marker.get_instance_id()
	world.get_node("TaskManager").assign_marker(worker, marker)
	worker._attach_marker(marker)
	var original_card := hud.get_marker_card(old_id)
	var general := hud.general_task_card
	var idle := hud.idle_task_card
	var snapshot := world.serialize()
	_check(snapshot.task_markers.size() == 1, "fixture snapshots the actual active marker")
	_check(world.deserialize(snapshot) == OK, "world load accepts serialized marker population")
	var restored := world.get_task_markers()
	for restored_marker: TaskMarker3D in restored:
		restored_marker.set_process(false)
	for restored_worker: WorkerAI in world.get_workers():
		restored_worker.set_physics_process(false)
		restored_worker.autonomy_enabled = false
	_check(hud.get_marker_card(old_id) == null, "load clears stale instance-ID card mapping")
	_check(not is_instance_valid(original_card) or original_card.is_queued_for_deletion(), "old load card cannot stay active")
	_check(restored.size() == 1 and hud.get_marker_card(restored[0].get_instance_id()) != null, "restored marker obtains a fresh card through normal registration")
	_check(hud.get_marker_card(restored[0].get_instance_id()).get_dot_count() == 1, "load rebuilds explicit crew dot on the fresh marker card")
	_check(hud.general_task_card == general and hud.idle_task_card == idle, "load preserves the two permanent card instances")
	hud.refresh_general_cards()
	_check(hud.general_task_card.get_dot_count() == 0 and hud.idle_task_card.get_dot_count() == 0, "restored crew member is not counted again as an unassigned idle civilian")
	var new_id := restored[0].get_instance_id()
	world._clear_task_markers()
	world.world_reset.emit()
	_check(hud.get_marker_card(new_id) == null, "world reset clears every marker card")
	_check(hud.task_list_container.get_child_count() == 2, "only the permanent general and idle cards remain after reset")
	var queued := Fixture.marker(world, Vector3i(15, 0, 13), Vector3i.ONE)
	queued.set_process(false)
	var queued_id := queued.get_instance_id()
	_check(hud.get_marker_card(queued_id) != null, "registered pending-deletion marker starts with one live card")
	queued.queue_free()
	world.get_node("TaskManager").clear_tasks()
	_check(hud.get_marker_card(queued_id) == null and hud.task_list_container.get_child_count() == 2,
		"queue_free then clear_tasks cannot leave an orphan marker card before tree exit")
	hud.configure_task_tracking(null)
	var unbound := Fixture.marker(world, Vector3i(14, 0, 14), Vector3i.ONE)
	unbound.set_process(false)
	_check(hud.get_marker_card(unbound.get_instance_id()) == null, "unbinding disconnects manager events from the old world")
	hud.configure_task_tracking(world)
	_check(hud.get_marker_card(unbound.get_instance_id()) != null, "rebinding bootstraps markers created while tracking was detached")
	scene.free()
	await process_frame


func _wait_for_population_poll(counter: Array[int], previous: int) -> bool:
	var deadline := Time.get_ticks_msec() + 1200000
	while counter[0] <= previous and Time.get_ticks_msec() < deadline:
		await process_frame
	return counter[0] > previous
