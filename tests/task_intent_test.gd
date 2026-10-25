extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Intent = preload("res://scripts/ai/task_intent.gd")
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
	var tasks := world.get_node("TaskManager") as TaskManager
	var cutter := Vector3i(8, 1, 8)
	var forge := Vector3i(11, 1, 8)
	world.place_blueprint(cutter, C.BlockType.CHOPPING_BLOCK)
	world.commit_build(cutter, C.BlockType.STONE)
	world.place_blueprint(forge, C.BlockType.FORGE)
	_check(world.commit_build(forge, [C.BlockType.STONE, C.BlockType.STONE]), "forge fixture pays both required stones")
	var tree := world.spawn_tree(Vector3i(6, 0, 8))
	_check(tree != null and world.request_chop(tree) and world.request_chop(tree), "duplicate chop clicks address one live target")
	_check(world.request_craft(cutter) and world.request_craft(cutter) and world.request_craft(forge), "each craft click creates a batch")
	_check(world.request_summon() and world.request_summon(), "summon clicks remain distinct paid requests")
	_check(tasks.add_mine_task(Vector3i(9, 0, 11)) > 0, "direct mining backend is a persistent request")
	_check(tasks.add_deconstruct_task(forge) > 0, "paid demolition is a persistent request")
	var snapshot := world.serialize()
	_check(snapshot.task_intents.size() == 8, "only manual pending intents are serialized, without duplicate chopping")
	var identities := {}
	for record: Dictionary in snapshot.task_intents:
		_check(Intent.valid(record) and not identities.has(record.id), "intent has a typed DTO and a unique stable ID")
		identities[record.id] = true
	var worker: Node = world.get_workers()[0]
	for key: String in ["id", "kind", "target_id", "cell", "material", "quantity", "active", "priority", "work_seconds"]:
		var corrupt := snapshot.duplicate(true)
		corrupt.task_intents[0][key] = "bad"
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and is_instance_valid(worker), "malformed intent rejects before teardown: " + key)
	var corrupt := snapshot.duplicate(true)
	corrupt.task_intents[0].id = corrupt.workers[0].entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "intent identity cannot collide with an actor")
	corrupt = snapshot.duplicate(true)
	corrupt.task_intents.append(corrupt.task_intents[0].duplicate(true))
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "duplicate intent identity rejects")
	corrupt = snapshot.duplicate(true)
	corrupt.task_intents[0].target_id = corrupt.crystal.entity_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "chopping cannot masquerade as another entity")
	corrupt = snapshot.duplicate(true)
	corrupt.task_intents[0].work_seconds = INF
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "non-finite work progress rejects")
	corrupt = snapshot.duplicate(true)
	corrupt.task_intents[0].work_seconds = 1.1
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "progress cannot exceed the target's work duration")
	corrupt = snapshot.duplicate(true)
	corrupt.task_intents[0].quantity = 2
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "schema one keeps one paid operation per intent")
	corrupt = snapshot.duplicate(true)
	corrupt.task_intents.append(corrupt.task_intents[0].duplicate(true))
	corrupt.task_intents[-1].id = corrupt.entity_identity.next_id
	corrupt.entity_identity.next_id += 1
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "duplicate chop target cannot silently merge separate identities")
	_check(world.deserialize(snapshot) == OK and world.serialize().task_intents == snapshot.task_intents,
		"save/load preserves sequence, stable IDs, targets and quantities exactly")
	_check(tasks.tasks.size() == 8 and tasks.tasks.all(func(task: Dictionary) -> bool: return task.state == TaskManager.TaskState.PENDING and task.owner_id == 0),
		"workers and live reservations are reconstructed independently of intents")
	var summon_count := 0
	for task: Dictionary in tasks.tasks:
		if task.type == TaskManager.TaskType.SUMMON_WORKER:
			summon_count += 1
	_check(summon_count == 2, "two summon intentions survive without merging")
	var pending := tasks.tasks[0]
	var pending_id: int = pending.intent_id
	pending.intent_active = false
	pending.intent_priority = 5
	pending.work_seconds = 0.4
	var modified := world.serialize()
	_check(world.deserialize(modified) == OK and tasks.tasks[0].intent_id == pending_id
		and not tasks.tasks[0].intent_active and tasks.tasks[0].intent_priority == 5
		and is_equal_approx(tasks.tasks[0].work_seconds, 0.4), "activity, priority and partial work are durable")
	var mine: Dictionary = tasks.tasks.filter(func(task: Dictionary) -> bool: return task.type == TaskManager.TaskType.MINE)[0]
	mine.intent_priority = 5
	var claimed := tasks.get_next_task(world.get_workers()[0].current_cell, world.get_workers()[0].get_instance_id())
	_check(not claimed.is_empty() and claimed.intent_id == mine.intent_id and claimed.intent_id != pending_id,
		"higher priority beats nearer work while inactive intention remains unclaimed")
	tasks.release_task(claimed.id, world.get_workers()[0].get_instance_id())
	tasks.tasks[0].intent_active = true
	tasks.tasks[0].intent_priority = 10
	claimed = tasks.get_next_task(world.get_workers()[0].current_cell, world.get_workers()[0].get_instance_id())
	_check(not claimed.is_empty() and claimed.intent_id == pending_id, "reactivated intention is claimable without another request")
	tasks.release_task(claimed.id, world.get_workers()[0].get_instance_id())
	var target := world.resolve_entity(tasks.tasks[0].intent_target_id) as Node3D
	_check(target != null, "restored chop resolves the intended tree")
	target.support_removed()
	_check(world.serialize().task_intents.size() == 7, "target removal retires the chop intent")
	var before := world.serialize()
	var legacy := before.duplicate(true)
	legacy.erase("task_intents")
	_check(world.deserialize(legacy) == OK and tasks.tasks.is_empty(), "legacy save keeps its original derived-queue behavior")
	for index in range(Intent.MAX_PENDING):
		if not world.request_summon():
			_check(false, "queue unexpectedly rejects a request below its saveable limit")
			break
	var at_capacity := world.serialize()
	_check(at_capacity.task_intents.size() == Intent.MAX_PENDING, "maximum pending queue remains serializable")
	var high_water: int = at_capacity.entity_identity.next_id
	_check(not world.request_summon() and not world.request_craft(cutter)
		and tasks.add_mine_task(Vector3i(10, 0, 10)) < 0, "full queue rejects further manual requests consistently")
	_check(world.serialize().entity_identity.next_id == high_water, "rejected requests do not consume logical identities")
	_check(world.deserialize(at_capacity) == OK and world.serialize().task_intents == at_capacity.task_intents,
		"maximum queue preserves every separate intention on load")
	scene.free()
	print("%s: task intents (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
