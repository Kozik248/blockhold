extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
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

func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	var manager := world.get_node("TaskManager") as TaskManager
	var hud := scene.get_node("MainHUD") as MainHUD
	await process_frame
	_check(Help.worker_reason(worker).contains("wyłączona"), "disabled autonomy has a concrete recovery action")
	worker.unit_order = Order.create(Order.Kind.STOP)
	_check(Help.worker_reason(worker).contains("Stop"), "explicit Stop outranks disabled autonomy")
	worker.state = WorkerAI.State.FALLING
	_check(Help.worker_reason(worker).contains("spada"), "falling takes priority over Stop")
	worker.state = WorkerAI.State.FLEEING
	_check(Help.worker_reason(worker).contains("ucieka"), "panic explains interruption")
	worker.state = WorkerAI.State.IDLE
	worker.unit_order = Order.create()
	worker.role = WorkerAI.Role.KNIGHT
	_check(Help.worker_reason(worker).contains("odkłada miecz"), "knight explanation describes return to economy")
	worker.role = WorkerAI.Role.CIVILIAN
	worker.autonomy_enabled = true
	_check(Help.worker_reason(worker).contains("Brak zleceń"), "empty queue gives an actionable hint")
	var id := manager.add_mine_task(Vector3i(7, 0, 7))
	_check(id > 0, "fixture creates a real pending mine")
	var before := manager.tasks.duplicate(true)
	for iteration in range(20):
		Help.worker_reason(worker)
	_check(Help.worker_reason(worker).contains("dostępne zlecenie"), "pending queue does not invent a missing path or material")
	_check(manager.tasks == before, "repeated diagnostics never claim or mutate tasks")
	manager.tasks[0].state = TaskManager.TaskState.RESERVED
	_check(Help.worker_reason(worker).contains("inni cywile"), "reserved tasks explain why an idle worker waits")
	manager.tasks[0].intent_active = false
	_check(Help.worker_reason(worker).contains("nieaktywne"), "inactive intentions are distinct from occupied work")
	worker._skipped_tasks[id] = true
	_check(Help.worker_reason(worker).contains("dojścia"), "only a real rejected task reports an access failure")
	worker._skipped_tasks.clear()
	worker.is_selected = true
	hud.refresh_general_cards()
	_check(hud.unit_orders_panel.explanation.text.contains("nieaktywne"), "HUD displays current selected worker reason")
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	second.is_selected = true
	second.command_stop()
	hud.refresh_general_cards()
	_check(hud.unit_orders_panel.explanation.text.contains("Różne stany"), "mixed group shows a bounded summary")
	_check(hud.unit_orders_panel.explanation.tooltip_text.contains("Stop") and hud.unit_orders_panel.explanation.tooltip_text.contains("nieaktywne"),
		"mixed group retains both concrete reasons in tooltip")
	second.is_selected = false
	worker.is_selected = false
	hud.refresh_general_cards()
	_check(hud.unit_orders_panel.explanation.text.is_empty(), "clearing selection removes stale explanation")
	_check(hud.unit_orders_panel.explanation.tooltip_text.is_empty(), "clearing selection also removes tooltip reasons")
	world.game_session.mode = 1
	var entries := Help.steps(world)
	_check(entries.size() == 5 and not entries[4].done, "guide covers five economy-to-defense steps")
	worker.role = WorkerAI.Role.KNIGHT
	worker.unit_order = Order.create(Order.Kind.DEFEND, worker.current_cell)
	entries = Help.steps(world)
	_check(entries[3].done and entries[4].done, "live equipped defender satisfies equipment and defense observations")
	_check(entries[4].text.contains("Wojsko: 1 · Rozkazy obrony: 1"), "only living military with defense orders count")
	worker.unit_order = Order.create(Order.Kind.ATTACK, Vector3i.ZERO, 42)
	entries = Help.steps(world)
	_check(not entries[4].done and entries[4].text.contains("Wojsko: 1 · Rozkazy obrony: 0")
		and entries[4].text.contains("ponownie wyznacz obronę"), "explicit attack replaces defense and explains how to restore it")
	worker.unit_order = Order.create(Order.Kind.HOLD, worker.current_cell)
	_check(Help.steps(world)[4].done, "live military Hold also satisfies guide defense observation")
	_check(Help.worker_reason(worker).contains("bez pościgu"), "held unit reason explicitly explains no pursuit")
	worker.role = WorkerAI.Role.CIVILIAN
	worker.unit_order = Order.create()
	_check(not Help.steps(world)[4].done, "guide observations track current state instead of stale completion")
	var panel := hud.first_game_panel
	_check(not panel.content.visible, "demo does not automatically open first game guide")
	world.start_game_session()
	panel.refresh(world)
	# Fixture uses a demo preset; a normal session is activated explicitly.
	world.game_session.start(0, 17)
	panel.refresh(world)
	_check(panel.content.visible, "first active session opens the guide")
	panel.toggle.pressed.emit()
	panel.refresh(world)
	_check(not panel.content.visible, "refresh respects user closing the guide")
	panel.toggle.pressed.emit()
	panel.next.pressed.emit()
	panel.refresh(world)
	_check(panel.step == 1 and panel.instruction.text.contains("Przygotuj deski"), "guide navigates to the Sandbox plank workflow")
	world.game_session.active = false
	panel.refresh(world)
	panel.fit_space(true,160.0,false)
	_check(not panel.visible,"responsive layout cannot reopen a guide for an inactive session")
	scene.free()
	await process_frame
	print("%s: first game help (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
