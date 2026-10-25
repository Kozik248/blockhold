extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const P = preload("res://scripts/economy/production_policy.gd")
const STATION := Vector3i(8, 1, 5)
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := world.get_node("TaskManager") as TaskManager
	world._register_block(STATION, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	world._register_block(Vector3i(2, 0, 2), C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	world.get_warehouse().deposit_resource(C.BlockType.WOOD_LOG, Vector3i(2, 0, 2))
	var command := world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY, STATION, {"mode": P.Mode.TARGET, "limit": 3, "active": true})
	_check(Cmd.valid(command) and world.execute_game_command(command).accepted == 1, "owned target-stock command sets station policy")
	var old := command.duplicate(true)
	old.version = 5
	_check(not Cmd.valid(old), "old version cannot claim policy opcode")
	_check(world.execute_game_command(command).accepted == 0, "replay does not reconfigure policy twice")
	_check(manager._resolve_production_policies() and manager.tasks.size() == 1, "target below stock creates one policy batch")
	_check(not manager._resolve_production_policies() and manager.tasks.size() == 1, "pending batch is not duplicated by repeated policy polling")
	var root: Dictionary = manager.tasks[0]
	_check(root.get("policy_cell") == STATION and not root.has("intent_id"), "policy batch is derived from stable station rather than fake manual intent")
	root.work_seconds = 0.35
	_check(manager.set_production_policy(STATION, P.Mode.TARGET, 3, false) and manager.tasks.is_empty(), "policy pause removes derived demand")
	_check(is_equal_approx(manager.production_policies[STATION].work_seconds, 0.35), "policy pause retains earned work seed")
	var snapshot := world.serialize()
	_check(snapshot.production_policies.size() == 1 and P.valid(snapshot.production_policies[0]), "paused policy is a bounded object-free DTO")
	var corrupt := snapshot.duplicate(true)
	corrupt.production_policies[0].target_id += 1
	var worker := world.get_workers()[0] as WorkerAI
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and is_instance_valid(worker), "wrong station identity rejects policy before teardown")
	corrupt = snapshot.duplicate(true)
	corrupt.production_policies[0].work_seconds = 2.1
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "progress longer than recipe duration rejects")
	corrupt = snapshot.duplicate(true)
	corrupt.production_policies.append(corrupt.production_policies[0].duplicate(true))
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "duplicate station policy rejects")
	_check(world.deserialize(snapshot) == OK, "real paused policy checkpoint restores")
	manager = world.get_node("TaskManager") as TaskManager
	_check(not manager.production_policies[STATION].active and not manager._resolve_production_policies(), "restored pause does not restart production")
	_check(manager.set_production_policy(STATION, P.Mode.TARGET, 3, true) and manager._resolve_production_policies(), "resume creates one actual batch")
	_check(is_equal_approx(manager.tasks[0].work_seconds, 0.35) and manager.production_policies[STATION].work_seconds == 0.0,
		"earned work moves once into resumed batch")
	manager.set_production_policy(STATION, P.Mode.MANUAL, 1, false)
	_check(manager.production_policies.is_empty() and manager.tasks.is_empty(), "manual mode disables policy and cleans its derived work")
	manager.add_craft_batches(STATION, 2)
	manager.set_production_policy(STATION, P.Mode.TARGET, 3, true)
	_check(not manager._resolve_production_policies() and manager.tasks.size() == 2,
		"two real manual promises already satisfy target without extra automatic batch")
	manager.set_production_policy(STATION, P.Mode.MANUAL, 1, false)
	_check(manager.tasks.size() == 2, "disabling automatic policy leaves unrelated manual batches intact")
	manager.clear_tasks()
	manager.rebuild_workstations()
	manager.set_production_policy(STATION, P.Mode.CONTINUOUS, 1, true)
	manager._resolve_production_policies()
	_check(manager.tasks.size() == 1, "continuous mode creates bounded one-batch pipeline")
	var stale := world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY, STATION, {"mode": 0, "limit": 1, "active": false})
	world._register_block(STATION, C.BlockType.CHOPPING_BLOCK, 0, C.BlockType.STONE)
	_check(world.execute_game_command(stale).accepted == 0, "old policy command cannot control replacement station")
	var legacy := snapshot.duplicate(true)
	legacy.erase("production_policies")
	_check(world.deserialize(legacy) == OK and manager.production_policies.is_empty(), "legacy world has no invented automatic policies")
	scene.free()
	await process_frame
	print("%s: production policy (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
