extends SceneTree

const Catalog = preload("res://scripts/economy/block_catalog.gd")
## Integracja zbrojowni, ról, pojedynku i konsekwencji śmierci.
## --headless --path . --script res://tests/combat_poc_test.gd

const I = preload("res://scripts/world/structural_integrity_manager.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const DT := 0.05
var checks := 0
var failures := 0


class EphemeralKnight:
	extends Node3D
	var role := 1
	var faction_id := Faction.Id.PLAYER
	var current_cell := Vector3i.ZERO
	var _world: Node3D
	var _pathfinder: Node
	var health := 100

	func is_alive() -> bool:
		return health > 0 and not is_queued_for_deletion()

	func take_damage(amount: int, _attacker: Node3D = null) -> void:
		health = maxi(0, health - amount)


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	_test_rearm_mine_and_arrival()
	_test_rearm_stock_and_cargo()
	_test_rearm_haul_and_unavailable_rack()
	_test_duel_timing_and_loot()
	_test_wall_priority_and_knight_death()
	_test_crystal_priority()
	_test_interception_and_stale_target()
	_test_sensor_and_freed_knight()
	_test_round_end_and_detached_targets()
	_test_melee_obstructions()
	_test_reset_and_civilian_recovery()
	await _test_rack_click()
	if failures == 0:
		print("PASS: combat PoC regression suite (%d checks)." % checks)
	else:
		printerr("FAIL: combat PoC: %d/%d checks failed." % [failures, checks])
	quit(0 if failures == 0 else 1)


func _fixture() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node = scene.get_node("VoxelWorldManager")
	world.preset = 5
	world.enable_controls = false
	root.add_child(scene)
	world.set_physics_process(false)
	world.get_node("WorkerAI").set_physics_process(false)
	world.get_enemy_spawner().set_physics_process(false)
	world.get_enemy_spawner().spawning_enabled = false
	_check(RackFixture.supply(world, world.get_weapon_rack()), "combat fixture supplies a physical sword before issuing equipment orders")
	return scene


func _tick(world: Node, delta: float = DT) -> void:
	world._physics_process(delta)
	for enemy in world.get_node("Enemies").get_children():
		if enemy.is_alive():
			enemy._physics_process(delta)
	world.get_node("WorkerAI")._physics_process(delta)


func _spawn(world: Node, cell: Vector3i) -> EnemyAI:
	world.get_enemy_spawner().spawn_cell = cell
	var enemy: EnemyAI = world.get_enemy_spawner().spawn_enemy()
	if enemy != null:
		enemy.set_physics_process(false)
	return enemy


func _equip(world: Node) -> Node:
	var worker: Node = world.get_node("WorkerAI")
	worker.move_speed = 8.0
	_check(world.get_weapon_rack().request_equip(worker), "rack accepts a reachable civilian")
	for frame in range(160):
		_tick(world)
		if worker.role == WorkerAI.Role.KNIGHT:
			break
	_check(worker.role == WorkerAI.Role.KNIGHT, "civilian becomes a knight after walking to the rack")
	return worker


func _put(actor: Node, world: Node, cell: Vector3i) -> void:
	# Kontrolowane ustawienie scenariusza; nie jest funkcją ruchu badanego AI.
	actor.current_cell = cell
	actor._segment_to = cell
	actor._at_anchor = true
	actor.is_moving = false
	actor._path.clear()
	actor._waypoints.clear()
	actor.global_position = world.to_global(world.get_node("VoxelPathfinder").surface_position(cell))


func _open_arena(world: Node) -> void:
	for y in range(1, 16):
		for z in range(16):
			for x in range(16):
				world.voxels[I.index_of(Vector3i(x, y, z))] = Catalog.BlockType.AIR
	world._rebuild_static()
	world.get_node("VoxelPathfinder").rebuild(world.voxels)


func _resources(world: Node) -> Array[Node]:
	var result: Array[Node] = []
	for body in world.get_node("Debris").get_children():
		if not body.picked_up and not body.is_queued_for_deletion():
			result.append(body)
	return result


func _task(manager: Node, id: int) -> Dictionary:
	for task: Dictionary in manager.tasks:
		if task.id == id:
			return task
	return {}


func _test_rearm_mine_and_arrival() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	var rack: Node = world.get_weapon_rack()
	_check(worker.role == WorkerAI.Role.CIVILIAN and worker.health == 100, "new worker starts civilian with 100 HP")
	var id: int = manager.add_mine_task(Vector3i(6, 1, 8))
	worker._physics_process(0.51)
	_check(manager.owns_task(id, worker.get_instance_id()), "mining assignment is genuinely reserved before rearming")
	var before: Vector3 = worker.global_position
	_check(rack.request_equip(worker), "manual rearm command interrupts mining")
	_check(worker.role == WorkerAI.Role.CIVILIAN and worker.state == WorkerAI.State.EQUIPPING,
		"command starts EQUIPPING but does not grant knight role remotely")
	_check(worker.global_position == before, "rearm command does not teleport the worker")
	_check(worker.current_task.is_empty() and not manager.owns_task(id, worker.get_instance_id()) \
		and _task(manager, id).get("state", -1) == TaskManager.TaskState.PENDING,
		"rearming returns mining reservation to the global queue")
	_check(not rack.equip(worker), "rack rejects immediate equip while worker is still travelling")
	for frame in range(120):
		_tick(world)
		if worker.role == WorkerAI.Role.KNIGHT:
			break
	_check(worker.role == WorkerAI.Role.KNIGHT and worker.current_cell == rack.cell,
		"role changes only at the rack support cell")
	_check(worker.state == WorkerAI.State.GUARDING and worker.health == 100, "equipped knight enters GUARDING with 100 HP")
	for frame in range(40):
		_tick(world)
	_check(worker.current_task.is_empty() and _task(manager, id).get("state", -1) == TaskManager.TaskState.PENDING,
		"guard does not poll or reserve the pending civilian job")
	_check(world.get_voxel_material(Vector3i(6, 1, 8)) > Catalog.BlockType.AIR, "knight does not finish the abandoned mining action")
	_check(_resources(world).is_empty(), "rearming without cargo does not create free material")
	scene.free()


func _test_rearm_stock_and_cargo() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var manager: Node = world.get_node("TaskManager")
	worker.reset_to(Vector3i(12, 0, 2))
	world.place_blueprint(Vector3i(3, 1, 5))
	var stock: Node = world.deposit_resource(Catalog.BlockType.STONE)
	stock.sleeping = true
	worker._physics_process(0.51)
	_check(worker.state == WorkerAI.State.FETCHING_RESOURCE and not worker.current_task.is_empty(),
		"construction reserves warehouse stock before fetching")
	var id: int = worker.current_task.get("id", -1)
	_check(world.get_warehouse().available_count() == 0, "build owns its specific physical stock")
	_check(world.get_weapon_rack().request_equip(worker), "rearm can interrupt the trip to the warehouse")
	_check(world.get_warehouse().available_count() == 1 and world.get_warehouse().total_count() == 1,
		"uncollected build stock is released instead of duplicated or lost")
	_check(_task(manager, id).get("state", -1) == TaskManager.TaskState.PENDING,
		"abandoned build is pending again")
	_check(_resources(world).size() == 1, "cancelling an uncollected build creates no additional resource")
	scene.free()

	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	worker = world.get_node("WorkerAI")
	manager = world.get_node("TaskManager")
	worker.move_speed = 10.0
	world.place_blueprint(Vector3i(3, 1, 5))
	stock = world.deposit_resource(Catalog.BlockType.STONE)
	stock.sleeping = true
	for frame in range(180):
		_tick(world)
		if worker.carried_material > Catalog.BlockType.AIR:
			break
	_check(worker.carried_material == Catalog.BlockType.STONE and world.get_warehouse().total_count() == 0,
		"second build has withdrawn exactly one material before rearm")
	id = worker.current_task.get("id", -1)
	_check(world.get_weapon_rack().request_equip(worker), "rearm can interrupt a carried construction material")
	_check(worker.carried_material == Catalog.BlockType.AIR and _resources(world).size() == 1,
		"rearm drops the one carried build resource exactly once")
	if not _resources(world).is_empty():
		var drop: Node = _resources(world)[0]
		_check(drop.material_id == Catalog.BlockType.STONE and not drop.stored and not drop.freeze,
			"build interruption preserves material identity and restores physics")
	_check(world.has_blueprint(Vector3i(3, 1, 5)) and _task(manager, id).get("state", -1) == TaskManager.TaskState.PENDING,
		"changing class leaves the unbuilt blueprint and pending construction intact")
	scene.free()


func _test_rearm_haul_and_unavailable_rack() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var body: Node = world.spawn_debris(Catalog.BlockType.STONE, world.to_global(Vector3(3.5, 1.3, 9.5)))
	body.sleeping = true
	body._physics_process(0.3)
	worker.move_speed = 6.0
	for frame in range(160):
		_tick(world)
		if worker.state == WorkerAI.State.HAULING:
			break
	_check(worker.state == WorkerAI.State.HAULING and worker.carried_material == Catalog.BlockType.STONE, "haul fixture picks up a real physical body")
	_check(world.get_weapon_rack().request_equip(worker), "haul can be interrupted by the equipment command")
	_check(worker.carried_material == Catalog.BlockType.AIR and _resources(world).size() == 1,
		"cancelled haul returns one body without retaining carried material")
	if not _resources(world).is_empty():
		var drop: Node = _resources(world)[0]
		drop.sleeping = true
		drop._physics_process(0.3)
		_check(world.get_node("TaskManager").tasks.size() == 1,
			"dropped equipment-command cargo advertises a fresh HAUL after settling")
	scene.free()

	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	worker = world.get_node("WorkerAI")
	var rack: Node = world.get_weapon_rack()
	rack.set_active(false)
	_check(not rack.request_equip(worker) and worker.role == WorkerAI.Role.CIVILIAN,
		"inactive rack cannot grant the knight role")
	rack.set_active(true)
	_check(RackFixture.supply(world, rack), "reactivated empty rack receives replacement equipment")
	_check(rack.request_equip(worker), "reactivated rack starts a fresh equipment route")
	world.request_remove_voxel(rack.cell)
	world._physics_process(DT)
	for frame in range(80):
		worker._physics_process(DT)
	_check(not rack.is_available() and worker.role == WorkerAI.Role.CIVILIAN,
		"destroying rack support during the route prevents class conversion")
	_check(not rack.request_equip(worker), "unreachable unsupported rack rejects subsequent orders")
	scene.free()


func _test_duel_timing_and_loot() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker := _equip(world)
	var enemy := _spawn(world, Vector3i(5, 0, 8))
	_check(enemy != null and enemy.health == 80, "enemy spawns with 80 HP")
	if enemy == null:
		scene.free()
		return
	worker._physics_process(0.01)
	enemy._physics_process(0.01)
	_check(worker.state == WorkerAI.State.IN_COMBAT and enemy.state == EnemyAI.State.IN_COMBAT,
		"adjacent combatants both prioritize melee")
	_check(worker.state != WorkerAI.State.FLEEING and worker.current_task.is_empty(),
		"knight never uses civilian panic or task claiming")
	var knight_position: Vector3 = worker.global_position
	var enemy_position := enemy.global_position
	for frame in range(27):
		_tick(world)
	_check(worker.health == 100 and enemy.health == 80, "neither melee strike lands before 1.5 seconds")
	for frame in range(4):
		_tick(world)
	_check(worker.health == 80 and enemy.health == 55, "first exchange deals exactly 20 and 25 damage")
	_check(not world.get_weapon_rack().request_equip(worker) and worker.health == 80,
		"repeated equipment orders cannot heal or reset an existing knight")
	_check(worker.global_position == knight_position and enemy.global_position == enemy_position,
		"combatants stop navigation while adjacent and fighting")
	worker.take_damage(-10, enemy)
	enemy.take_damage(0, worker)
	_check(worker.health == 80 and enemy.health == 55, "invalid nonpositive damage never heals a combatant")
	var deaths: Array[int] = [0]
	enemy.died.connect(func() -> void: deaths[0] += 1)
	enemy.take_damage(1000, worker)
	enemy.take_damage(1000, worker)
	_check(not enemy.is_alive() and enemy.health == 0 and deaths[0] == 1,
		"lethal repeated damage emits one death and immediately invalidates the enemy")
	_check(not enemy.visible and enemy.is_queued_for_deletion(), "dead enemy capsule disappears before deferred deletion")
	_check(_resources(world).size() == 1, "enemy death produces exactly one physical reward")
	if not _resources(world).is_empty():
		var loot: Node = _resources(world)[0]
		_check(loot.material_id == Catalog.BlockType.STONE and not loot.stored and not loot.freeze,
			"enemy reward is a real nonstored falling stone resource")
		_check(loot.global_position.distance_to(enemy_position) < 1.0, "loot appears at the defeated enemy")
		loot.sleeping = true
		loot._physics_process(0.3)
		loot._physics_process(0.3)
		var tasks: Node = world.get_node("TaskManager")
		var hauling := 0
		var replenishing := 0
		for job: Dictionary in tasks.tasks:
			hauling += int(job.type == TaskManager.TaskType.HAUL)
			replenishing += int(job.type == TaskManager.TaskType.SUPPLY_RACK and job.state == TaskManager.TaskState.PENDING)
		_check(hauling == 1 and replenishing == 1 and tasks.tasks.size() == 2,
			"settled loot registers one HAUL while consumed equipment awaits one replacement sword")
	worker._physics_process(0.1)
	_check(worker.state == WorkerAI.State.GUARDING and worker.current_task.is_empty(),
		"victorious knight drops its dead target and returns to guard without claiming loot")
	scene.free()


func _test_wall_priority_and_knight_death() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker := _equip(world)
	_put(worker, world, Vector3i(3, 0, 1))
	var enemy := _spawn(world, Vector3i(5, 0, 8))
	for frame in range(20):
		enemy._physics_process(DT)
	_check(enemy.state == EnemyAI.State.ATTACKING_WALL, "isolated enemy begins its real siege wall attack")
	var wall := enemy._wall_cell
	_put(worker, world, Vector3i(4, 0, 8))
	enemy._physics_process(DT)
	_check(enemy.state == EnemyAI.State.IN_COMBAT, "adjacent knight interrupts an ongoing wall attack immediately")
	for frame in range(50):
		world._physics_process(DT)
		enemy._physics_process(DT)
	_check(world.get_voxel_material(wall) > Catalog.BlockType.AIR and world._removals.is_empty(),
		"enemy does not keep attacking the wall in the background during melee")
	_check(worker.health < 100, "siege interruption applies actual melee damage to the knight")
	worker.take_damage(10000, enemy)
	worker.take_damage(10000, enemy)
	_check(not worker.is_alive() and worker.health == 0 and worker.state == WorkerAI.State.DEAD,
		"lethal knight damage is clamped and enters DEAD once")
	_check(not worker.visible and not worker.is_moving, "dead knight capsule and movement disappear")
	_check(not world.get_weapon_rack().request_equip(worker), "dead worker cannot be revived by an equipment command")
	for frame in range(55):
		world._physics_process(DT)
		enemy._physics_process(DT)
	_check(world.get_voxel_material(wall) == Catalog.BlockType.AIR, "surviving enemy resumes and completes the interrupted siege after knight death")
	_check(enemy.state != EnemyAI.State.IN_COMBAT, "enemy releases a dead melee target instead of getting stuck")
	scene.free()


func _test_crystal_priority() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_open_arena(world)
	var worker := _equip(world)
	var crystal: Node = world.get_home_crystal()
	_put(worker, world, Vector3i(7, 0, 8))
	var enemy := _spawn(world, crystal.cell)
	for frame in range(45):
		enemy._physics_process(DT)
	_check(enemy.state == EnemyAI.State.IN_COMBAT and crystal.health == crystal.max_health,
		"knight beside an enemy at the crystal takes priority over objective damage")
	_check(worker.health == 80, "crystal defence redirects one completed strike to the knight")
	worker.take_damage(10000, enemy)
	for frame in range(25):
		enemy._physics_process(DT)
	_check(enemy.state == EnemyAI.State.ATTACKING_CRYSTAL and crystal.health < crystal.max_health,
		"enemy resumes crystal damage when its defending knight dies")
	scene.free()


func _test_interception_and_stale_target() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_open_arena(world)
	var worker := _equip(world)
	worker.move_speed = 3.0
	var enemy := _spawn(world, Vector3i(11, 0, 8))
	var saw_intercept := false
	var saw_combat := false
	var start: Vector3 = worker.global_position
	for frame in range(220):
		_tick(world)
		saw_intercept = saw_intercept or worker.state == WorkerAI.State.INTERCEPTING
		saw_combat = saw_combat or worker.state == WorkerAI.State.IN_COMBAT
		if not enemy.is_alive():
			break
	_check(saw_intercept and worker.global_position.distance_to(start) > 1.0,
		"eight-cell sensor starts navigation to intercept a distant moving enemy")
	_check(saw_combat, "interception follows the moving enemy into valid melee range")
	_check(not enemy.is_alive() and worker.is_alive(), "default 100/80 HP duel ends with the knight defeating the enemy")
	_check(_resources(world).size() == 1, "complete autonomous interception creates one reward without mining")
	worker._physics_process(DT)
	var second := _spawn(world, Vector3i(12, 0, 8))
	for frame in range(12):
		worker._physics_process(DT)
	_check(worker.state == WorkerAI.State.INTERCEPTING or worker.state == WorkerAI.State.IN_COMBAT,
		"guard can acquire a second live target after victory")
	second.free()
	for frame in range(15):
		worker._physics_process(DT)
	_check(worker.state == WorkerAI.State.GUARDING and worker.is_alive(),
		"externally freed enemy is safely discarded through its weak target reference")
	scene.free()


func _test_sensor_and_freed_knight() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker := _equip(world)
	var far_enemy := _spawn(world, Vector3i(14, 0, 8))
	for frame in range(15):
		worker._physics_process(DT)
	_check(worker.state == WorkerAI.State.GUARDING and not worker.is_moving,
		"knight does not acquire a ten-cell-distant enemy outside its sensor")
	far_enemy.despawn()
	var trapped := _spawn(world, Vector3i(8, 0, 8))
	var start: Vector3 = worker.global_position
	for frame in range(30):
		worker._physics_process(DT)
	_check(worker.global_position == start and trapped.health == 80,
		"knight neither teleports nor attacks through a sealed ring towards an unreachable target")
	var reachable := _spawn(world, Vector3i(4, 0, 13))
	for frame in range(100):
		worker._physics_process(DT)
		if reachable.health < 80:
			break
	_check(reachable.health < 80 and trapped.health == 80,
		"nearer unreachable enemy does not starve a farther reachable interception")
	scene.free()

	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	var temporary := EphemeralKnight.new()
	temporary._world = world
	temporary._pathfinder = world.get_node("VoxelPathfinder")
	temporary.current_cell = Vector3i(4, 0, 8)
	world.add_child(temporary)
	temporary.global_position = world.to_global(Vector3(4.5, 1.0, 8.5))
	temporary.add_to_group("voxel_workers")
	var enemy := _spawn(world, Vector3i(5, 0, 8))
	enemy._physics_process(0.1)
	_check(enemy.state == EnemyAI.State.IN_COMBAT, "enemy holds a live external knight target")
	temporary.free() # Natychmiast zwalnia obiekt, nie tylko ustawia flagę DEAD.
	enemy._physics_process(0.1)
	_check(enemy.state == EnemyAI.State.ATTACKING_WALL and enemy.is_alive(),
		"freed knight reference is discarded safely and enemy resumes its wall attack")
	scene.free()


func _test_round_end_and_detached_targets() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_open_arena(world)
	var worker := _equip(world)
	var enemy := _spawn(world, Vector3i(5, 0, 8))
	_tick(world, 0.25)
	_check(worker.state == WorkerAI.State.IN_COMBAT and enemy.state == EnemyAI.State.IN_COMBAT,
		"round-end scenario starts during an active melee exchange")
	world.get_home_crystal().take_damage(10000)
	var worker_hp: int = worker.health
	var enemy_hp: int = enemy.health
	var worker_position: Vector3 = worker.global_position
	var enemy_position: Vector3 = enemy.global_position
	for frame in range(80):
		_tick(world)
	_check(worker.health == worker_hp and enemy.health == enemy_hp,
		"destroying the crystal freezes both melee timers without post-game damage")
	_check(Vector2(worker.global_position.x, worker.global_position.z).is_equal_approx(
		Vector2(worker_position.x, worker_position.z)) \
		and Vector2(enemy.global_position.x, enemy.global_position.z).is_equal_approx(
			Vector2(enemy_position.x, enemy_position.z)),
		"round-ended combatants receive no horizontal movement input")
	# AI stops after the crystal dies, but CharacterBody gravity must still run.
	# Jolt may settle a newly configured capsule by its tiny safe margin.
	_check(absf(worker.global_position.y - worker_position.y) <= 0.005 \
		and absf(enemy.global_position.y - enemy_position.y) <= 0.005,
		"idle physics only allows bounded floor-contact settling on this flat arena")
	scene.free()

	scene = _fixture()
	world = scene.get_node("VoxelWorldManager")
	worker = _equip(world)
	enemy = _spawn(world, Vector3i(5, 0, 8))
	var temporary := EphemeralKnight.new()
	temporary._world = world
	temporary._pathfinder = world.get_node("VoxelPathfinder")
	temporary.current_cell = Vector3i(4, 0, 8)
	world.add_child(temporary)
	temporary.global_position = worker.global_position
	temporary.add_to_group("voxel_workers")
	enemy.take_damage(1, temporary)
	_check(enemy._combat_target == temporary, "test knight is the retained enemy combat target")
	world.remove_child(temporary) # Żywy obiekt, ale już poza drzewem sceny.
	_check(not CombatRules.valid_target(enemy, temporary) and not CombatRules.can_melee(enemy, temporary),
		"removed-but-unfreed knight is rejected before reading its global transform")
	_check(not CombatRules.can_melee_from(world, world.get_node("VoxelPathfinder"),
		enemy.current_cell, enemy.global_position, temporary),
		"approach queries also reject a target detached from the scene tree")
	enemy._physics_process(0.1)
	_check(enemy._combat_target == worker,
		"enemy safely replaces detached combat target with another live adjacent knight")
	temporary.free()
	worker._physics_process(0.1)
	var enemy_parent: Node = enemy.get_parent()
	enemy_parent.remove_child(enemy)
	_check(not enemy.is_alive(), "enemy outside the scene tree is not a live gameplay target")
	worker._physics_process(0.6)
	_check(worker.state == WorkerAI.State.GUARDING and not worker.is_moving,
		"knight drops a removed-but-unfreed enemy and safely returns to guarding")
	enemy.free()
	scene.free()


func _test_melee_obstructions() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	_open_arena(world)
	var worker := _equip(world)
	var enemy := _spawn(world, Vector3i(5, 0, 8))
	_check(CombatRules.can_melee(worker, enemy), "clear adjacent supported cells allow melee")
	_put(enemy, world, Vector3i(5, 0, 9))
	_check(not CombatRules.can_melee(worker, enemy), "diagonal cell is outside cardinal melee adjacency")
	_put(enemy, world, Vector3i(6, 0, 8))
	_check(not CombatRules.can_melee(worker, enemy), "two-cell separation cannot be attacked at range")
	# Sam dystans modeli nie wystarcza: między modelami jest solidny voxel.
	worker.global_position = world.to_global(Vector3(4.99, 1.0, 8.5))
	enemy.global_position = world.to_global(Vector3(6.01, 1.0, 8.5))
	world.voxels[I.index_of(Vector3i(5, 1, 8))] = Catalog.BlockType.STONE
	world.voxels[I.index_of(Vector3i(5, 2, 8))] = Catalog.BlockType.STONE
	world._rebuild_static()
	var changed: Array[Vector3i] = [Vector3i(5, 1, 8), Vector3i(5, 2, 8)]
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
	_check(not CombatRules.can_melee(worker, enemy), "close model positions cannot bypass a solid wall")
	var before: int = enemy.health
	for frame in range(35):
		worker._physics_process(DT)
	_check(enemy.health == before, "blocked knight cannot damage an enemy through newly inserted voxels")
	# Utrata podpory podczas zwarcia natychmiast odbiera możliwość uderzenia.
	# The preceding interception may already have moved the physical feet to
	# the next cell while current_cell still names the segment's old source.
	# Center this controlled fixture on its actual flat support before deleting
	# that floor, otherwise recovery to an intact neighboring cell is correct.
	var feet: Vector3 = world.to_local(worker.global_position)
	var actual_support := Vector3i(floori(feet.x), floori(feet.y - 0.05), floori(feet.z))
	# The wall-blocking assertion is complete. A new visibility rule can leave
	# the knight waiting instead of intercepting; explicitly construct the
	# independent adjacent supported contact before testing floor removal.
	for wall_cell: Vector3i in [Vector3i(5,1,8),Vector3i(5,2,8)]: world.voxels[I.index_of(wall_cell)] = Catalog.BlockType.AIR
	world._rebuild_static()
	world.get_node("VoxelPathfinder").update_cells(world.voxels,changed)
	_put(worker, world, actual_support)
	_put(enemy, world, actual_support+Vector3i.RIGHT)
	worker.state = WorkerAI.State.IN_COMBAT
	worker._knight_target = weakref(enemy)
	_check(CombatRules.can_melee(worker, enemy), "loss-of-floor fixture begins in reachable supported melee")
	world.voxels[I.index_of(actual_support)] = Catalog.BlockType.AIR
	changed.assign([actual_support])
	world.get_node("VoxelPathfinder").update_cells(world.voxels, changed)
	worker._physics_process(DT)
	_check(worker.state == WorkerAI.State.FALLING, "physically deleted floor interrupts knight combat before another AI action")
	_check(not CombatRules.can_melee(worker, enemy), "unsupported combatant cannot continue melee from floating coordinates")
	scene.free()


func _test_reset_and_civilian_recovery() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	var enemy := _spawn(world, Vector3i(4, 0, 8))
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.FLEEING, "civilian still panics before becoming a knight")
	enemy.take_damage(10000)
	worker._physics_process(0.01)
	_check(worker.state == WorkerAI.State.IDLE and worker.role == WorkerAI.Role.CIVILIAN,
		"enemy death ends civilian panic without changing class")
	_check(_resources(world).size() == 1, "civilian recovery leaves the dead enemy reward available")
	world._generate_demo()
	world.get_enemy_spawner().spawning_enabled = false
	_check(RackFixture.supply(world, world.get_weapon_rack()), "map reset begins with empty equipment and accepts a new sword")
	worker = _equip(world)
	worker.take_damage(10000)
	_spawn(world, Vector3i(15, 0, 15))
	world._generate_demo()
	world.get_enemy_spawner().spawning_enabled = false
	_check(worker.is_alive() and worker.visible and worker.health == 100 and worker.role == WorkerAI.Role.CIVILIAN,
		"map reset revives the persistent worker as a healthy civilian")
	_check(worker.current_task.is_empty() and worker.carried_material == Catalog.BlockType.AIR, "reset clears all former combat and logistics ownership")
	_check(world.get_enemy_spawner().alive_count() == 0 and _resources(world).is_empty(),
		"reset removes enemies and resources without creating kill rewards")
	_spawn(world, Vector3i(15, 0, 15))
	world.get_enemy_spawner().clear_enemies()
	world.get_enemy_spawner().clear_enemies()
	_check(world.get_enemy_spawner().alive_count() == 0 and _resources(world).is_empty(),
		"debug cleanup is idempotent despawn and cannot farm death loot")
	scene.free()


func _test_rack_click() -> void:
	var scene := _fixture()
	var world: Node = scene.get_node("VoxelWorldManager")
	var worker: Node = world.get_node("WorkerAI")
	world.enable_controls = true
	await physics_frame
	await physics_frame
	var rack: Node3D = world.get_weapon_rack()
	# RTS PPM belongs to selection/movement; the public rack command remains
	# the explicit equipment API instead of reviving the removed legacy handler.
	_check(rack.request_equip(worker), "rack's public equipment command accepts a civilian")
	_check(worker.state == WorkerAI.State.EQUIPPING and worker.role == WorkerAI.Role.CIVILIAN,
		"explicit rack command issues equipment travel, not immediate role conversion")
	var has_plan := false
	for value: int in world.blueprints_voxels:
		has_plan = has_plan or value > Catalog.BlockType.AIR
	_check(not has_plan, "rack equipment command does not place an accidental blueprint")
	scene.free()
