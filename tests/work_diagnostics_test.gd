extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const D = preload("res://scripts/ui/work_diagnostics.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
const FORGE := Vector3i(9, 1, 8)
const PLATE := Vector3i(2, 0, 2)
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _reason(manager: TaskManager, task: Dictionary) -> Dictionary:
	return D.task_reason(manager, task, D.capture(manager))
func _job(manager: TaskManager, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id: return task
	return {}
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var warehouse := world.get_warehouse()
	world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE)
	Fixture.sync(world)
	var job := _job(manager, manager.add_craft_task(FORGE))
	_check(not job.is_empty(), "real forge creates a pending recipe")
	_check(_reason(manager, job).code == "NO_WAREHOUSE", "forge cannot substitute loose inputs for missing warehouse")
	world._register_block(PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var reason := _reason(manager, job)
	_check(reason.code == "NO_PRODUCER" and reason.text.contains("Pień Cieśli"), "missing plank identifies absent completed producer")
	_check(reason.missing.get(C.BlockType.ORE) == 1 and reason.missing.get(C.BlockType.WOOD_PLANK) == 1,
		"missing recipe reports both physical ingredients")
	world._register_block(Vector3i(11, 1, 8), C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	Fixture.sync(world)
	_check(_reason(manager, job).code == "MATERIALS", "completed producer removes station-specific diagnosis")
	var ore := warehouse.deposit_resource(C.BlockType.ORE, PLATE)
	_check(ore != null, "fixture stores ore physically")
	world._register_block(Vector3i(4, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var plank := warehouse.deposit_resource(C.BlockType.WOOD_PLANK, Vector3i(4, 0, 2))
	_check(plank != null, "fixture stores plank on a separate compatible pallet")
	_check(_reason(manager, job).code == "READY", "physical deliveries remove material blocker without claiming job")
	_check(warehouse.reserve(900, Vector3i(-1, -1, -1), C.BlockType.ORE), "another task reserves actual ore")
	reason = _reason(manager, job)
	_check(reason.code == "MATERIALS" and reason.missing == {C.BlockType.ORE: 1}, "reserved ore is not promised to waiting forge")
	warehouse.release(900)
	_check(_reason(manager, job).code == "READY", "releasing reservation removes blocker")
	job.intent_active = false
	_check(_reason(manager, job).code == "INACTIVE", "inactive manual intent remains explicit")
	job.intent_active = true
	job.state = TaskManager.TaskState.RESERVED
	_check(_reason(manager, job).code == "RESERVED", "reserved task is distinct from station busy")
	var second := _job(manager, manager.add_craft_task(FORGE))
	_check(_reason(manager, second).code == "STATION_BUSY", "second recipe waits for first recipe at the same station")
	job.state = TaskManager.TaskState.PENDING
	_check(_reason(manager, second).code == "READY", "free station removes busy blocker")
	var tasks_before := manager.tasks.duplicate(true)
	var reservations_before := warehouse._reservations.duplicate()
	var ids_before: int = world.serialize().entity_identity.next_id
	for iteration in range(20):
		D.pending_reasons(manager, D.capture(manager))
	_check(manager.tasks == tasks_before and warehouse._reservations == reservations_before,
		"repeated snapshot/query does not claim, plan or reserve")
	_check(world.serialize().entity_identity.next_id == ids_before, "diagnostic does not allocate entity IDs")
	var old_state: Dictionary = world.block_states[FORGE]
	world.block_states[FORGE] = old_state.duplicate(true)
	_check(_reason(manager, job).code == "TARGET_GONE", "replacement station cannot validate stale recipe")
	world.block_states[FORGE] = old_state
	var builder := {"id": 998, "type": TaskManager.TaskType.BUILD, "state": TaskManager.TaskState.PENDING,
		"target_cell": Vector3i(7, 1, 7), "requirements": [C.BlockType.STONE]}
	_check(_reason(manager, builder).code == "TARGET_GONE", "absent blueprint is a stale target")
	_check(world.place_blueprint(Vector3i(7, 1, 7), C.BlockType.STONE), "fixture plans a real supported block")
	Fixture.set_cell(world, Vector3i(7, 0, 7), C.BlockType.AIR)
	Fixture.sync(world)
	_check(_reason(manager, builder).code == "BUILD_NOT_READY", "unsupported blueprint reports actual support blocker")
	Fixture.set_cell(world, Vector3i(7, 0, 7), C.BlockType.STONE)
	Fixture.sync(world)
	_check(_reason(manager, builder).code == "MATERIALS", "real support removes support blocker before material check")
	_check(D.missing_materials([C.BlockType.STONE, C.BlockType.STONE], {C.BlockType.STONE: 1}) == {C.BlockType.STONE: 1},
		"repeated ingredients keep quantity rather than presence-only check")
	var body := world.spawn_debris(C.BlockType.ORE, Vector3(6.5, 1.3, 6.5)) as DebrisBlock
	body.sleeping = true
	body.set_physics_process(false)
	var haul := _job(manager, manager.add_haul_task(body))
	_check(not haul.is_empty(), "real loose resource registers a hauling job")
	# Occupied palettes contain ore/plank. A third palette enables stone builds.
	for index in range(3):
		_check(warehouse.deposit_resource(C.BlockType.ORE, PLATE) != null, "fixture fills ore stack")
	reason = _reason(manager, haul)
	_check(reason.code == "CAPACITY", "full ore stack and incompatible plank stack report capacity")
	world._register_block(Vector3i(6, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	_check(_reason(manager, haul).code == "READY", "new empty palette clears capacity blocker")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.is_selected = true
	warehouse.reserve(901, Vector3i(-1, -1, -1), C.BlockType.WOOD_PLANK)
	var hud := scene.get_node("MainHUD") as MainHUD
	hud.configure_task_tracking(world)
	hud.refresh_general_cards()
	_check(hud.unit_orders_panel.explanation.text.contains("Brak wolnego kompletu"), "selection exposes exact shortage")
	_check(hud.general_task_card.tooltip_text.contains("Brak wolnego kompletu"), "economy card exposes queue diagnosis without selection")
	var blocked_text: String = hud.unit_orders_panel.explanation.text
	warehouse.release(901)
	hud.refresh_general_cards()
	_check(_reason(manager, job).code == "READY" and hud.unit_orders_panel.explanation.text != blocked_text,
		"HUD refresh replaces resolved plank shortage with any remaining different blocker")
	scene.free()
	await process_frame
	print("%s: work diagnostics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
