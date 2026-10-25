extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Order = preload("res://scripts/combat/unit_order.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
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
	var id := world.get_entity_id(worker)
	_check(Order.valid(Order.create()), "default unit order DTO validates")
	var former_command := world.make_game_command(Cmd.Kind.MOVE, [id], Vector3i(4, 0, 3))
	former_command.version = 2
	_check(Cmd.valid(former_command), "version two command remains accepted by the new boundary")
	var future_kind := world.make_game_command(Cmd.Kind.STOP, [id])
	future_kind.version = 2
	_check(not Cmd.valid(future_kind), "version two cannot smuggle a new military opcode")
	for bad: Variant in [null, [], {}, true, Order.create(99)]:
		_check(not Order.valid(bad), "invalid unit order shape/kind rejects")
	var stop := world.make_game_command(Cmd.Kind.STOP, [id])
	_check(world.execute_game_command(stop).accepted == 1 and worker.unit_order.kind == Order.Kind.STOP, "STOP holds a selected civilian")
	_check(world.execute_game_command(stop).reason == "duplicate", "repeated STOP is deduplicated")
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK and world.get_workers()[0].unit_order.kind == Order.Kind.STOP, "STOP survives save/load")
	worker = world.get_workers()[0]
	var resume := world.make_game_command(Cmd.Kind.RETURN_WORK, [id])
	_check(world.execute_game_command(resume).accepted == 1 and worker.unit_order.kind == Order.Kind.AUTO, "civilian resumes the existing work queue")
	worker.role = WorkerAI.Role.KNIGHT
	worker._apply_role_visual()
	worker.autonomy_enabled = true
	var defend := world.make_game_command(Cmd.Kind.DEFEND, [id], Vector3i(4, 0, 3))
	_check(world.execute_game_command(defend).accepted == 1 and worker.unit_order.kind == Order.Kind.DEFEND, "DEFEND captures a fixed rally point")
	var before := worker.unit_order.duplicate(true)
	var invalid := world.make_game_command(Cmd.Kind.DEFEND, [id], Vector3i(-1, 0, 0))
	_check(world.execute_game_command(invalid).reason == "target" and worker.unit_order == before, "invalid rally point preserves the previous order")
	var second := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	var second_id := world.get_entity_id(second)
	var mixed := world.make_game_command(Cmd.Kind.ATTACK_MOVE, [id, second_id], Vector3i(6, 0, 3))
	_check(world.execute_game_command(mixed).reason == "role" and worker.unit_order == before, "whole military group validates roles before aborting any unit")
	second.faction_id = Faction.Id.HOSTILE
	mixed = world.make_game_command(Cmd.Kind.STOP, [id, second_id])
	_check(world.execute_game_command(mixed).reason == "ownership" and worker.unit_order == before, "foreign member rejects the whole group")
	second.faction_id = Faction.Id.PLAYER
	world.get_enemy_spawner().spawn_cell = Vector3i(7, 0, 3)
	var enemy := world.get_enemy_spawner().spawn_enemy()
	_check(enemy != null, "real hostile target exists")
	if enemy == null:
		_finish(scene)
		return
	enemy.set_physics_process(false)
	var enemy_id := world.get_entity_id(enemy)
	var attack := world.make_game_command(Cmd.Kind.ATTACK, [id], Vector3i.ZERO, enemy_id)
	_check(world.execute_game_command(attack).accepted == 1 and worker.unit_order.target_id == enemy_id, "ATTACK addresses the intended enemy identity")
	enemy.faction_id = Faction.Id.PLAYER
	invalid = world.make_game_command(Cmd.Kind.ATTACK, [id], Vector3i.ZERO, enemy_id)
	_check(world.execute_game_command(invalid).reason == "target", "friendly target cannot receive attack")
	enemy.faction_id = Faction.Id.HOSTILE
	snapshot = world.serialize()
	var corrupt := snapshot.duplicate(true)
	corrupt.workers[0].unit_order.target_id = second_id
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "saved attack cannot target another worker")
	corrupt = snapshot.duplicate(true)
	corrupt.workers[0].unit_order.kind = true
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT, "saved order rejects boolean as a kind")
	_check(world.deserialize(snapshot) == OK and world.get_workers()[0].unit_order.target_id == enemy_id, "attack checkpoint rebinds to the restored enemy")
	worker = world.get_workers()[0]
	var gear_before: int = world.serialize().debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.SWORD).size()
	var health: int = worker.health
	resume = world.make_game_command(Cmd.Kind.RETURN_WORK, [id])
	_check(world.execute_game_command(resume).accepted == 1 and worker.role == WorkerAI.Role.CIVILIAN
		and worker.health == health, "return to work changes role without free healing")
	_check(world.serialize().debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.SWORD).size() == gear_before + 1,
		"return releases exactly one physical sword")
	resume = world.make_game_command(Cmd.Kind.RETURN_WORK, [id])
	world.execute_game_command(resume)
	_check(world.serialize().debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.SWORD).size() == gear_before + 1,
		"repeated return cannot mint another sword")
	var legacy := snapshot.duplicate(true)
	for record: Dictionary in legacy.workers:
		record.erase("unit_order")
	_check(world.deserialize(legacy) == OK and world.get_workers()[0].unit_order.kind == Order.Kind.AUTO, "older worker snapshots default to automatic behavior")
	_finish(scene)

func _finish(scene: Node) -> void:
	scene.free()
	print("%s: unit orders (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
