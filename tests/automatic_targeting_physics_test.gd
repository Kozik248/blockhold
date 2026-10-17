extends "res://tests/station_recipe_physics_test.gd"
func _preference(enabled: bool) -> void:
	var unit := world.get_workers()[0] as WorkerAI
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_AUTOMATIC_TARGETING,[world.get_entity_id(unit)],Vector3i.ZERO,0,0,{"enabled":enabled})).accepted == 1,"preference command applies on the simulation boundary")
func _enemy(cell: Vector3i) -> EnemyAI:
	world.get_enemy_spawner().spawn_cell = cell
	var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
	if enemy != null: enemy.set_physics_process(false)
	return enemy
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	var worker := world.get_workers()[0] as WorkerAI
	worker.role = WorkerAI.Role.KNIGHT
	worker._apply_role_visual()
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	_preference(false)
	var enemy := _enemy(Vector3i(6,0,3))
	_check(enemy != null,"native hostile exists within normal sensing radius")
	if enemy == null:
		scene.free()
		quit(1)
		return
	var start := worker.global_position
	var scans: int = worker.polling_metrics.knight_scans
	for tick in range(120):
		await physics_frame
		await process_frame
	_check(enemy.health == enemy.max_health and Vector2(start.x,start.z).distance_to(Vector2(worker.global_position.x,worker.global_position.z)) < 0.03,"disabled acquisition causes no automatic pursuit or damage")
	_check(worker.polling_metrics.knight_scans == scans,"disabled acquisition skips heavy target scans")
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[world.get_entity_id(worker)],Vector3i.ZERO,world.get_entity_id(enemy))).accepted == 1,"explicit attack is still accepted while automatic acquisition is off")
	_check(await _until(func(): return not is_instance_valid(enemy) or enemy.health < enemy.max_health,15.0),"native knight follows the explicit target and lands a real melee hit")
	_check(await _until(func(): return not is_instance_valid(enemy) or not enemy.is_alive(),15.0),"explicit combat completes despite the disabled preference")
	var second := _enemy(Vector3i(8,0,3))
	for tick in range(90):
		await physics_frame
		await process_frame
	_check(second != null and second.health == second.max_health and worker.unit_order.kind == 0,"completed explicit order does not chain into a new automatic target")
	_preference(true)
	_check(await _until(func(): return not is_instance_valid(second) or second.health < second.max_health,15.0),"enabling acquisition resumes normal autonomous combat")
	if is_instance_valid(second):
		var health: int = second.health
		_preference(false)
		_check(await _until(func(): return not is_instance_valid(second) or second.health < health,15.0),"disabling new targets preserves the already active fight")
		await _until(func(): return not is_instance_valid(second) or not second.is_alive(),15.0)
	var third := _enemy(Vector3i(10,0,4))
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK_MOVE,[world.get_entity_id(worker)],Vector3i(11,0,5))).accepted == 1,"explicit attack-move retains its acquisition semantics")
	_check(await _until(func(): return not is_instance_valid(third) or third.health < third.max_health,15.0),"attack-move finds and hits a hostile even with automatic preference disabled")
	scene.free()
	print("%s: automatic targeting native (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
