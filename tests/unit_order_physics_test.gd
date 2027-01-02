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
	print("Military physics %d: %s" % [checks, message])
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func _wait_until(condition: Callable, seconds: float = 15.0) -> bool:
	var last_tick := Engine.get_physics_frames() + ceili(seconds * Engine.physics_ticks_per_second)
	while not condition.call() and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	return bool(condition.call())

func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	var rack := world.get_weapon_rack()
	var pallet := Vector3i(5, 0, 3)
	world._register_block(pallet, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var sword := world.deposit_resource(C.BlockType.SWORD, pallet)
	rack.cell = Vector3i(7, 0, 3)
	rack.set_active(true)
	worker.health = 73
	worker.autonomy_enabled = true
	_check(sword != null and await _wait_until(func() -> bool: return rack.charges == 1), "real stored sword is delivered to the rack through Jolt")
	var id := world.get_entity_id(worker)
	_check(world.execute_game_command(world.make_rearm_command(worker, rack)).accepted == 1, "selected paid rearm is accepted")
	_check(await _wait_until(func() -> bool: return worker.role == WorkerAI.Role.KNIGHT)
		and rack.charges == 0 and worker.health == 73, "actual promotion consumes one sword without healing")
	var move := world.make_game_command(Cmd.Kind.MOVE, [id], Vector3i(12, 0, 3))
	world.execute_game_command(move)
	_check(await _wait_until(func() -> bool: return worker.is_moving and not worker._at_anchor, 3.0), "direct move starts a real partial physical step")
	var point := worker.global_position
	world.execute_game_command(world.make_game_command(Cmd.Kind.STOP, [id]))
	_check(worker.global_position.distance_to(point) < 0.05, "STOP does not teleport an unfinished segment")
	_check(await _wait_until(func() -> bool: return not worker.is_moving, 3.0)
		and worker.current_cell != Vector3i(12, 0, 3) and worker.unit_order.kind == Order.Kind.STOP,
		"STOP finishes only the current safe step")
	var anchor := Vector3i(5, 0, 5)
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND, [id], anchor)).accepted == 1, "defense point command starts")
	_check(await _wait_until(func() -> bool: return worker.current_cell == anchor and not worker.is_moving), "defender reaches its fixed point")
	var spawner := world.get_enemy_spawner()
	spawner.spawn_cell = Vector3i(15, 0, 15)
	var far := spawner.spawn_enemy()
	_check(far != null, "far hostile exists")
	if far == null:
		_finish(scene)
		return
	far.set_physics_process(false)
	await create_timer(0.7).timeout
	_check(worker.current_cell == anchor and not worker.is_moving, "defender ignores a hostile outside its fixed radius")
	spawner.spawn_cell = Vector3i(7, 0, 5)
	var near := spawner.spawn_enemy()
	_check(near != null, "near hostile exists")
	if near == null:
		_finish(scene)
		return
	near.set_physics_process(false)
	_check(await _wait_until(func() -> bool: return near.health < near.max_health, 7.0), "defender intercepts and damages an in-zone hostile through actual combat")
	near.current_cell = Vector3i(15, 0, 5)
	near._segment_to = near.current_cell
	near.global_position = world.to_global(world.get_node("VoxelPathfinder").surface_position(near.current_cell))
	_check(await _wait_until(func() -> bool: return worker.current_cell == anchor and not worker.is_moving, 7.0), "defender returns after the target leaves its radius")
	var far_id := world.get_entity_id(far)
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK, [id], Vector3i.ZERO, far_id)).accepted == 1,
		"manual attack selects a named distant enemy")
	_check(await _wait_until(func() -> bool: return worker._knight_target != null and worker._knight_target.get_ref() == far, 3.0),
		"manual attack keeps the intended target rather than selecting another hostile")
	far.take_damage(10000)
	_check(await _wait_until(func() -> bool: return worker.unit_order.kind != Order.Kind.ATTACK, 3.0), "finished target releases the explicit attack order")
	near.take_damage(10000)
	await process_frame
	var destination := Vector3i(11, 0, 10)
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE, [id], destination)).accepted == 1, "new movement starts before its checkpoint")
	await create_timer(0.15).timeout
	var snapshot := world.serialize()
	_check(world.deserialize(snapshot) == OK, "partial move and full destination restore together")
	worker = world.get_workers()[0] as WorkerAI
	_check(await _wait_until(func() -> bool: return worker.current_cell == destination and not worker.is_moving),
		"restored motor continues beyond the saved segment to the original destination")
	spawner = world.get_enemy_spawner()
	spawner.spawn_cell = Vector3i(13, 0, 10)
	var incidental := spawner.spawn_enemy()
	_check(incidental != null, "incidental enemy exists for attack-move")
	if incidental != null:
		incidental.set_physics_process(false)
		var goal := Vector3i(8, 0, 10)
		_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK_MOVE, [id], goal)).accepted == 1,
			"attack-move starts toward a distinct destination")
		_check(await _wait_until(func() -> bool: return incidental.health < incidental.max_health, 7.0),
			"attack-move interrupts travel to engage an incidental enemy")
		incidental.take_damage(10000)
		_check(await _wait_until(func() -> bool: return worker.current_cell == goal and not worker.is_moving and worker.unit_order.kind == Order.Kind.DEFEND, 8.0),
			"attack-move resumes its destination and defends it after the fight")
	var health: int = worker.health
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK, [id])).accepted == 1
		and worker.role == WorkerAI.Role.CIVILIAN and worker.health == health, "paid soldier returns to work without healing")
	world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK, [id]))
	var dropped: Array = world.serialize().debris.filter(func(record: Dictionary) -> bool: return record.material_id == C.BlockType.SWORD)
	_check(dropped.size() == 1, "repeat return exposes only one reusable physical sword")
	var supplied: bool = await _wait_until(func() -> bool: return rack.charges == 1, 60.0)
	_check(supplied, "returned sword can be hauled and supplied to the original rack")
	if not supplied:
		printerr("Motor diagnostic: cell=%s position=%s moving=%s anchor=%s restored=%s autonomy=%s processing=%s path=%s pickup=%s" % [
			str(worker.current_cell), str(worker.global_position), str(worker.is_moving), str(worker._at_anchor),
			str(worker._restored_step_pending), str(worker.autonomy_enabled), str(worker.is_physics_processing()),
			str(worker._path), str(worker._build_pickup)])
		printerr("Return diagnostic: state=%d order=%s task=%s interrupt=%s stock=%s debris=%s" % [
			worker.state, str(worker.unit_order), str(worker.current_task), worker.last_interrupt_reason,
			str(world.serialize().warehouses), str(world.serialize().debris)])
	_check(world.execute_game_command(world.make_rearm_command(worker, rack)).accepted == 1
		and await _wait_until(func() -> bool: return worker.role == WorkerAI.Role.KNIGHT),
		"the same conserved equipment enables another paid promotion")
	_finish(scene)

func _finish(scene: Node) -> void:
	scene.free()
	print("%s: unit order physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
