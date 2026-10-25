extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
func _run() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var worker := world.get_workers()[0] as WorkerAI
	var rack := world.get_weapon_rack()
	rack.set_active(true)
	_check(RackFixture.supply(world,rack),"fighter pays an original physical sword")
	_check(worker.reset_to(rack.get_access_cell(worker.current_cell)),"civilian reaches the real equipment access before changing role")
	worker.autonomy_enabled = true
	_check(rack.request_equip(worker) and rack.equip(worker),"normal equipment reservation creates the knight")
	worker.set_physics_process(true)
	for frame in range(20): await physics_frame
	worker.set_physics_process(false)
	_check(worker.is_on_floor() and worker.role == WorkerAI.Role.KNIGHT and worker.equipment_resource_id > 0,"equipped capsule establishes native floor contact")
	var target := Vector3i(-1,-1,-1)
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		if nav.can_step(worker.current_cell,worker.current_cell+direction):
			target = worker.current_cell+direction
			break
	_check(target.x >= 0,"fixture has a genuinely open adjacent contact")
	if target.x < 0:
		scene.free()
		quit(1)
		return
	world.get_enemy_spawner().spawn_cell = target
	var enemy := world.get_enemy_spawner().spawn_enemy()
	enemy.set_physics_process(false)
	var worker_id := world.get_entity_id(worker)
	var enemy_id := world.get_entity_id(enemy)
	var original := world.serialize()
	for pair: Array in [[1,1],[2,2],[0,1],[2,0],[1,2],[2,1]]:
		_check(world.deserialize(original) == OK,"original identities and physical equipment reload for the next allegiance")
		worker = world.resolve_entity(worker_id) as WorkerAI
		enemy = world.resolve_entity(enemy_id) as EnemyAI
		worker.set_physics_process(false)
		enemy.set_physics_process(false)
		worker.faction_id = pair[0]
		enemy.faction_id = pair[1]
		var opposed: bool = pair == [1,2] or pair == [2,1]
		var label := str(pair)
		_check(CombatRules.can_melee(worker,enemy) == opposed and CombatRules.can_melee(enemy,worker) == opposed,"symmetric physical contact obeys allegiance " + label)
		var result := world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,enemy_id))
		if worker.faction_id == Faction.Id.PLAYER:
			_check((result.accepted == 1) == opposed,"owned Attack rejects same and neutral allegiance " + label)
		else:
			_check(result.accepted == 0,"foreign and neutral worker remains outside player command ownership " + label)
		enemy._combat_target = worker
		var health := worker.health
		_check(enemy._tick_combat(enemy.melee_attack_seconds) == opposed and worker.health == health-(enemy.melee_damage if opposed else 0),"cached target cannot bypass allegiance " + label)
		enemy._combat_target = null
		enemy.state = EnemyAI.State.MOVING_TO_CRYSTAL
		_check(enemy._tick_combat(0.0) == opposed,"ordinary scan respects the same allegiance " + label)
		enemy._combat_target = null
		enemy.state = EnemyAI.State.MOVING_TO_CRYSTAL
		enemy.take_damage(1,worker)
		_check((enemy.state == EnemyAI.State.IN_COMBAT) == opposed,"damage retaliation respects allegiance " + label)
		_check(world.deserialize(world.serialize()) == OK,"changed ownership passes ordinary save validation " + label)
		worker = world.resolve_entity(worker_id) as WorkerAI
		enemy = world.resolve_entity(enemy_id) as EnemyAI
		_check(worker.faction_id == pair[0] and enemy.faction_id == pair[1] and worker.equipment_resource_id > 0,"restored actors keep exact ownership and original paid equipment " + label)
	scene.free()
	print("%s: combat hostility (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)