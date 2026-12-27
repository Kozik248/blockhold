extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Realne ticki silnika: tłum nie skanuje i nie odpytuje kolejki naraz.
## --headless --path . --script res://tests/ai_polling_test.gd

const Schedule = preload("res://scripts/ai/ai_polling_schedule.gd")
const WorkerScene = preload("res://scenes/worker.tscn")
const I = preload("res://scripts/world/structural_integrity_manager.gd")
const INTERVAL := 12
var checks := 0
var failures := 0


class PhysicsInvocation:
	extends Node
	signal finished
	var callback: Callable

	func _physics_process(_delta: float) -> void:
		set_physics_process(false)
		# Jolt direct body state is available in a physics notification even
		# with its separate thread enabled. The callback may intentionally
		# exercise multiple deterministic AI timer steps on this same tick.
		callback.call()
		finished.emit()


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	_test_schedule()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	world.preset = 5
	world.enable_controls = false
	root.add_child(scene)
	# Równa arena pozwala odseparować koszt sensora od celowego oblężenia.
	for y in range(1, 5):
		for z in range(16):
			for x in range(16):
				world.voxels[I.index_of(Vector3i(x, y, z))] = Catalog.BlockType.AIR
	world.get_node("VoxelPathfinder").rebuild(world.voxels)
	world._rebuild_static()
	world.set_physics_process(false)
	scene.get_node("PlayerController").set_physics_process(false)
	world.get_home_crystal().reset_crystal(true)
	world.get_home_crystal().set_physics_process(false)
	world.get_warehouse().set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	world.get_enemy_spawner().max_enemies = INTERVAL
	world.get_weapon_rack().set_active(false)
	for worker in world.get_workers():
		worker.set_physics_process(false)
	world.get_node("TaskManager").clear_tasks()
	var workers: Array[WorkerAI] = []
	var enemies: Array[EnemyAI] = []
	for n in range(INTERVAL):
		var worker := WorkerScene.instantiate() as WorkerAI
		var ok := world.initialize_worker(worker, Vector3i(3 + n % 4, 0, 3 + n / 4))
		_check(ok, "civilian %d is configured on a safe cell" % n)
		if ok:
			workers.append(worker)
		else:
			worker.free()
	for n in range(INTERVAL):
		world.get_enemy_spawner().spawn_cell = Vector3i(14, 0, 14)
		var enemy := world.get_enemy_spawner().spawn_enemy()
		_check(enemy != null, "enemy %d is configured for real physics ticking" % n)
		if enemy != null:
			enemy.move_speed = 0.1
			enemies.append(enemy)
	if workers.size() != INTERVAL or enemies.size() != INTERVAL:
		scene.free()
		_finish()
		return
	await _test_real_ticks(workers, enemies)
	await _test_graph_replans(world, enemies)
	for worker in workers:
		worker.set_physics_process(false)
	for enemy in enemies:
		enemy.set_physics_process(false)
	await _in_physics(func() -> void:
		_test_event_interrupts(world, workers[0], enemies[0])
		_test_intercept_reuse(world, workers[1], enemies)
		_test_manual_cooldown(workers[2])
		_test_wall_visibility_cache(world, enemies[0]))
	# Resume outside the physics notification before freeing the scene.
	await process_frame
	scene.free()
	_finish()


func _in_physics(callback: Callable) -> void:
	var invocation := PhysicsInvocation.new()
	invocation.callback = callback
	root.add_child(invocation)
	await invocation.finished
	invocation.queue_free()


func _finish() -> void:
	print("%s: AI staggered polling (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _test_schedule() -> void:
	var slots: Array[int] = []
	var phases: Dictionary = {}
	for _n in range(INTERVAL):
		var slot := Schedule.claim_slot()
		slots.append(slot)
		phases[slot % INTERVAL] = true
	_check(phases.size() == INTERVAL, "consecutive agents cover all twelve independent phases")
	for frame in range(INTERVAL * 2):
		var polls := 0
		for slot in slots:
			polls += int(Schedule.is_due(slot, INTERVAL, frame))
		_check(polls == 1, "exactly one of twelve agents has its heavy tick at frame %d" % frame)
	_check(Schedule.is_due(123, 1, 0), "interval one explicitly enables every-tick polling")
	_check(Schedule.is_due(0, 0, 0), "invalid zero period is clamped before modulo")


func _sum_metric(agents: Array, metric: String) -> int:
	var total := 0
	for actor in agents:
		total += int(actor.polling_metrics.get(metric, 0))
	return total


func _test_real_ticks(workers: Array[WorkerAI], enemies: Array[EnemyAI]) -> void:
	# Wspólny start. Kolejność faz decyduje, kto pierwszy zajmie następne pole.
	var starts: Array[Vector3] = []
	for enemy in enemies:
		starts.append(enemy.global_position)
	var initial_frame := Engine.get_physics_frames()
	var scan_burst := false
	var task_burst := false
	var threat_burst := false
	for _tick in range(120):
		var before_frame := Engine.get_physics_frames()
		var scans := _sum_metric(enemies, "knight_scans")
		var polls := _sum_metric(workers, "task_polls")
		var threats := _sum_metric(workers, "threat_scans")
		await physics_frame
		await process_frame
		var elapsed := maxi(1, Engine.get_physics_frames() - before_frame)
		scan_burst = scan_burst or _sum_metric(enemies, "knight_scans") - scans > elapsed
		task_burst = task_burst or _sum_metric(workers, "task_polls") - polls > elapsed
		threat_burst = threat_burst or _sum_metric(workers, "threat_scans") - threats > elapsed
	var elapsed_frames := Engine.get_physics_frames() - initial_frame
	var enemy_scans := _sum_metric(enemies, "knight_scans")
	_check(not scan_burst, "twelve enemies never scan all workers on the same physics tick")
	_check(not task_burst, "twelve civilians distribute task claims across physics ticks")
	_check(not threat_burst, "civilian threat scans are spread instead of synchronized at 0.5 s")
	_check(enemy_scans > 0 and enemy_scans <= elapsed_frames + 1,
		"enemy group performs at most one scan per tick instead of twelve")
	_check(_sum_metric(workers, "task_polls") > 0, "staggering does not starve civilian autonomy")
	_check(_sum_metric(workers, "threat_scans") > 0, "staggering still samples threats")
	var movers := 0
	for index in enemies.size():
		if enemies[index].global_position.distance_to(starts[index]) > 0.05:
			movers += 1
	_check(movers == 1,
		"Exactly one attacker advances between polls while the next cell is reserved")
	_check(_sum_metric(enemies, "path_queries") == enemies.size(),
		"valid siege routes are planned once, not recalculated every physics tick")
	print("AI_METRICS: %d enemies, %d physics ticks, %d group scans (unthrottled baseline %d)." % [
		enemies.size(), elapsed_frames, enemy_scans, enemies.size() * elapsed_frames])


func _place(actor: Node3D, world: Node3D, cell: Vector3i) -> void:
	actor.current_cell = cell
	actor._segment_to = cell
	actor._at_anchor = true
	actor._path.clear()
	actor._waypoints.clear()
	actor.is_moving = false
	actor.global_position = world.to_global(world.get_node("VoxelPathfinder").surface_position(cell))


func _test_graph_replans(world: VoxelWorldManager, enemies: Array[EnemyAI]) -> void:
	for enemy in enemies:
		enemy.set_physics_process(false)
		_place(enemy, world, Vector3i(14, 0, 14))
	# Wspólny sygnał jest rzeczywistym zdarzeniem na grafie.
	var before := _sum_metric(enemies, "path_queries")
	world.get_node("VoxelPathfinder").graph_changed.emit()
	_check(_sum_metric(enemies, "path_queries") == before,
		"graph_changed marks routes dirty without twelve synchronous A* calls")
	for enemy in enemies:
		enemy.set_physics_process(true)
	var burst := false
	for _tick in range(INTERVAL + 1):
		var before_frame := Engine.get_physics_frames()
		var paths := _sum_metric(enemies, "path_queries")
		await physics_frame
		await process_frame
		var elapsed := maxi(1, Engine.get_physics_frames() - before_frame)
		burst = burst or _sum_metric(enemies, "path_queries") - paths > elapsed
	_check(not burst, "a graph invalidation spreads siege A* replans across twelve phases")
	_check(_sum_metric(enemies, "path_queries") == before + enemies.size(),
		"each dirty siege route is refreshed exactly once within a polling cycle")


func _test_event_interrupts(world: VoxelWorldManager, knight: WorkerAI, enemy: EnemyAI) -> void:
	knight.role = WorkerAI.Role.KNIGHT
	knight.state = WorkerAI.State.GUARDING
	_place(knight, world, Vector3i(13, 0, 14))
	_place(enemy, world, Vector3i(14, 0, 14))
	enemy._ai_poll_slot = (Engine.get_physics_frames() + 1) % INTERVAL
	enemy.set_physics_process(true)
	_check(not enemy._heavy_poll_ready(), "damage scenario occurs outside the enemy sensor phase")
	var scans: int = enemy.polling_metrics.knight_scans
	enemy.take_damage(1, knight)
	_check(enemy.state == EnemyAI.State.IN_COMBAT and enemy._combat_target == knight,
		"taking melee damage engages the knight immediately outside any polling phase")
	_check(enemy.polling_metrics.knight_scans == scans,
		"event-driven combat priority does not need a group scan")
	var hp := knight.health
	enemy._physics_process(enemy.melee_attack_seconds)
	_check(knight.health == hp - enemy.melee_damage,
		"active combat damage timer advances on every tick, independent of scan staggering")
	enemy.set_physics_process(false)
	knight.role = WorkerAI.Role.CIVILIAN
	knight.autonomy_enabled = false
	knight.reset_to(Vector3i(3, 0, 3))
	_check(knight.move_to(Vector3i(5, 0, 3)), "movement interrupt scenario has a valid route")
	knight._physics_process(0.1)
	var position := knight.global_position
	var support := knight._segment_to
	world.request_remove_voxel(support)
	world._physics_process(0.0)
	_check(not knight.is_moving and knight.global_position.is_equal_approx(position),
		"removed support interrupts movement synchronously without waiting for a heavy tick")
	world.voxels[I.index_of(support)] = BlockCatalog.BlockType.STONE
	var changed: Array[Vector3i] = [support]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)


func _test_intercept_reuse(world: VoxelWorldManager, knight: WorkerAI, enemies: Array[EnemyAI]) -> void:
	knight.clear_assignment()
	knight.role = WorkerAI.Role.KNIGHT
	knight.autonomy_enabled = true
	knight.state = WorkerAI.State.GUARDING
	_place(knight, world, Vector3i(3, 0, 3))
	_place(enemies[1], world, Vector3i(8, 0, 3))
	var plans: int = knight.polling_metrics.intercept_plans
	knight._physics_process(0.6)
	_check(knight.state == WorkerAI.State.INTERCEPTING and knight.is_moving,
		"reachable distant enemy is still acquired and intercepted")
	_check(knight.polling_metrics.intercept_plans == plans + 1,
		"acquisition reuses the chosen intercept cell instead of running its A* search twice")


func _test_manual_cooldown(worker: WorkerAI) -> void:
	worker.clear_assignment()
	worker.autonomy_enabled = true
	worker.configure_threats(null)
	var polls: int = worker.polling_metrics.task_polls
	worker._physics_process(0.51)
	_check(worker.polling_metrics.task_polls == polls + 1,
		"manual stepping advances a delta cooldown despite an unchanged Engine frame")
	worker._physics_process(0.1)
	_check(worker.polling_metrics.task_polls == polls + 1,
		"manual stepping still honors the task polling cooldown")


func _test_wall_visibility_cache(world: VoxelWorldManager, enemy: EnemyAI) -> void:
	_place(enemy, world, Vector3i(5, 0, 8))
	var next_cell := Vector3i(6, 0, 8)
	var wall := next_cell + Vector3i.UP
	world.voxels[I.index_of(wall)] = BlockCatalog.BlockType.STONE
	world.voxels[I.index_of(wall + Vector3i.UP)] = BlockCatalog.BlockType.STONE
	var changed: Array[Vector3i] = [wall, wall + Vector3i.UP]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
	var queries: int = enemy.polling_metrics.wall_visibility_checks
	for _tick in range(30):
		enemy._attack_wall(next_cell, 0.01)
	_check(enemy.state == EnemyAI.State.ATTACKING_WALL and enemy._wall_cell == wall,
		"wall visibility cache retains a physically reachable siege blocker")
	_check(enemy.polling_metrics.wall_visibility_checks == queries + 1,
		"stationary siege repeats no voxel raycast across thirty unchanged ticks")
	_check(enemy._attack_time > 0.29 and enemy._attack_time < 0.31,
		"wall work timer still advances every tick while visibility is cached")
	world.get_node("VoxelPathfinder").graph_changed.emit()
	enemy._attack_wall(next_cell, 0.01)
	_check(enemy.polling_metrics.wall_visibility_checks == queries + 2,
		"graph event immediately invalidates cached wall visibility")
	enemy.global_position += Vector3.RIGHT * 0.02
	enemy._attack_wall(next_cell, 0.01)
	_check(enemy.polling_metrics.wall_visibility_checks == queries + 3,
		"changing physical position also invalidates cached wall visibility")
