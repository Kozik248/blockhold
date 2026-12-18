extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const P = preload("res://scripts/economy/production_policy.gd")
const STATION := Vector3i(9, 1, 5)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _hint(panel: PanelContainer) -> String:
	return panel.rows.get_child(0).tooltip_text
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var panel := (scene.get_node("MainHUD") as MainHUD).production_queue_panel
	world._register_block(STATION, C.BlockType.FORGE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	manager.add_craft_batches(STATION, 1)
	panel.show()
	panel.refresh(manager)
	_check(_hint(panel).contains("ukończonego magazynu"), "manual queue explains missing forge warehouse")
	_check(panel.summary.text.contains("1 partia"), "single manual batch has Polish singular label")
	manager.tasks[0].intent_active = false
	panel.refresh(manager)
	_check(_hint(panel).contains("wstrzymana") and _hint(panel).contains("Wznów"), "paused manual row explains resume action")
	manager.tasks[0].intent_active = true
	manager.tasks[0].state = TaskManager.TaskState.RESERVED
	panel.refresh(manager)
	_check(_hint(panel).contains("Cywil realizuje"), "owned batch is described as work rather than someone else's reservation")
	manager.tasks[0].state = TaskManager.TaskState.PENDING
	manager.set_production_policy(STATION, P.Mode.TARGET, 1, true)
	panel.page = 7
	panel.view_option.select(1)
	panel.view_option.item_selected.emit(1)
	_check(panel.page == 0 and panel.policy_view and panel.summary.text.contains("1 stanowisko"), "switching views resets pagination and labels one station correctly")
	_check(_hint(panel).contains("zamówionymi partiami"), "target explains coverage by actual manual promise without claiming completed stock")
	_check(panel.stock_legend.visible, "active target explains stock plus orders")
	var title := panel.rows.get_child(0).get_node("Title") as Label
	_check(title.text.contains("0 + 1 · cel 1") and _hint(panel).contains("Zapas osady: 0 · Zamówione: 1 · Cel: 1"),
		"manual production is a promise, not physical stock")
	manager.tasks[0].intent_active = false
	panel.refresh(manager)
	_check(title.text.contains("0 + 0 · cel 1") and not _hint(panel).contains("zamówionymi partiami"),
		"pausing the contributing order removes the promise on the next refresh")
	manager.tasks[0].intent_active = true
	manager.set_production_policy(STATION, P.Mode.TARGET, 1, false)
	panel.refresh(manager)
	_check(not panel.stock_legend.visible, "paused target hides unused legend")
	_check(_hint(panel).contains("wstrzymana"), "paused policy gives pause diagnosis")
	_check(title.text.contains("wstrzymane") and _hint(panel).contains("Zamówione: 1"), "pause keeps the manual promise visible in details")
	manager.set_production_policy(STATION, P.Mode.CONTINUOUS, 1, true)
	manager._resolve_production_policies()
	panel.refresh(manager)
	_check(_hint(panel).contains("ukończonego magazynu"), "continuous derived demand shares actual missing-warehouse diagnosis")
	_check(not _hint(panel).contains("Zapas osady:") and title.text.contains("ciągle"), "switching to continuous clears target details")
	_check(not panel.stock_legend.visible, "continuous work has no numeric target legend")
	var before := manager.tasks.duplicate(true)
	var next_id: int = world._entity_registry.next_id
	for index in range(20): panel.refresh(manager)
	_check(manager.tasks == before and world._entity_registry.next_id == next_id,
		"repeated visible diagnosis neither plans, reserves nor allocates entity identities")
	panel.policy_view = false
	for pair: Array in [[1, "partia"], [2, "partie"], [4, "partie"], [5, "partii"], [12, "partii"], [22, "partie"]]:
		_check(panel._count_label(pair[0]) == pair[1], "manual count label %d" % int(pair[0]))
	panel.policy_view = true
	for pair: Array in [[1, "stanowisko"], [2, "stanowiska"], [14, "stanowisk"], [24, "stanowiska"]]:
		_check(panel._count_label(pair[0]) == pair[1], "policy count label %d" % int(pair[0]))
	scene.free()
	print("%s: production queue hints (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
