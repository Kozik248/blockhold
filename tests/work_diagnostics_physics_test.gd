extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const D = preload("res://scripts/ui/work_diagnostics.gd")
const Help = preload("res://scripts/ui/first_game_help.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
const FORGE := Vector3i(9, 1, 5)
const ORE_PLATE := Vector3i(2, 0, 2)
const PLANK_PLATE := Vector3i(4, 0, 2)
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _wait_until(condition: Callable, seconds: float = 40.0) -> bool:
	var ticks := ceili(seconds * 60.0)
	for index in range(ticks):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _count(world: VoxelWorldManager, material: int) -> int:
	var count := 0
	for body: Node3D in world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.get("picked_up") and body.get("material_id") == material:
			count += 1
	return count
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	var worker := world.get_workers()[0] as WorkerAI
	var warehouse := world.get_warehouse()
	worker.reset_to(Vector3i(3, 0, 5))
	world._register_block(FORGE, C.BlockType.FORGE, 0, C.BlockType.STONE)
	world._register_block(ORE_PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	world._register_block(PLANK_PLATE, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var id := manager.add_craft_task(FORGE)
	worker.autonomy_enabled = true
	await create_timer(0.8).timeout
	_check(worker.current_task.is_empty() and Help.worker_reason(worker).contains("Brak wolnego kompletu"),
		"native idle worker reports physical recipe shortage")
	_check(warehouse.deposit_resource(C.BlockType.ORE, ORE_PLATE) != null, "ore delivered physically")
	_check(warehouse.deposit_resource(C.BlockType.WOOD_PLANK, PLANK_PLATE) != null, "plank delivered physically")
	_check(warehouse.reserve(900, Vector3i(-1, -1, -1), C.BlockType.ORE), "competing reservation blocks native recipe")
	await create_timer(0.8).timeout
	_check(worker.current_task.is_empty() and D.pending_reasons(manager, D.capture(manager))[0].missing == {C.BlockType.ORE: 1},
		"only competing ore reservation remains in shortage")
	warehouse.release(900)
	var crafted: bool = await _wait_until(func(): return _count(world, C.BlockType.SWORD) == 1)
	_check(crafted, "release resumes native fetch/delivery/work and produces exactly one sword")
	var pending := false
	for task: Dictionary in manager.tasks:
		pending = pending or task.id == id
	_check(not pending, "completed recipe removes its blocker from queue")
	_check(not Help.worker_reason(worker).contains("Brak wolnego kompletu"), "old recipe shortage no longer shown after completion")
	worker.command_stop()
	await create_timer(0.4).timeout
	for index in range(4):
		_check(warehouse.deposit_resource(C.BlockType.ORE, ORE_PLATE) != null, "ore palette filled")
		# The plank pallet is empty after production. Occupy it with a different type.
		_check(warehouse.deposit_resource(C.BlockType.WOOD_PLANK, PLANK_PLATE) != null, "incompatible palette filled")
	var marker := Fixture.marker(world, Vector3i(8, 0, 8), Vector3i.ONE)
	_check(manager.assign_marker(worker, marker), "manager assigns miner to a real flag")
	worker._attach_marker(marker)
	worker.unit_order = Order.create()
	worker.autonomy_enabled = true
	var body := world.spawn_debris(C.BlockType.ORE, world.to_global(Vector3(7.5, 1.4, 7.5))) as DebrisBlock
	var resource_id := world.get_resource_id(body)
	_check(manager.register_marker_drop(worker, marker, body), "flag owns actual falling ore")
	worker.state = WorkerAI.State.MARKER_WAITING
	var capacity_wait: bool = await _wait_until(func(): return worker.state == WorkerAI.State.MARKER_WAITING \
		and Help.worker_reason(worker).contains("Brak miejsca"), 8.0)
	_check(capacity_wait, "native miner waits with exact capacity diagnosis after ore settles")
	_check(world.resolve_resource(resource_id) == body and not body.picked_up, "blocked ore is preserved in world")
	world._register_block(Vector3i(6, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var resumed: bool = await _wait_until(func():
		var resource := world.resolve_resource(resource_id)
		return is_instance_valid(resource) and resource.get("stored") == true)
	_check(resumed, "adding compatible palette resumes actual mine haul automatically")
	_check(not Help.worker_reason(worker).contains("Brak miejsca"), "capacity hint disappears after delivery")
	var occurrences := 0
	for resource: Node3D in world.get_node("Debris").get_children():
		if not resource.is_queued_for_deletion() and world.get_resource_id(resource) == resource_id:
			occurrences += 1
	_check(occurrences == 1, "resumed delivery preserves exactly one original resource identity")
	scene.free()
	await process_frame
	print("%s: work diagnostics physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
