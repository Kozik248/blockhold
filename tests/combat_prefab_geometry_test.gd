extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _case(rotation: int) -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	var gate := Vector3i(8,1,8)
	var floor := gate + Vector3i.DOWN
	var axis := C._rotate_cell(Vector3i.BACK,rotation)
	var from := floor - axis
	world._register_block(gate,C.BlockType.GATE,rotation,C.BlockType.WOOD_PLANK,[6,6,6])
	Fixture.sync(world)
	_check(not nav.can_step(from,floor),"closed rotated portal blocks the ordinary combat approach")
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":true})).accepted == 1,"normal gate command opens actual portal")
	var worker := world.get_workers()[0] as WorkerAI
	var rack := world.get_weapon_rack()
	rack.set_active(true)
	_check(RackFixture.supply(world,rack),"fixture pays one original physical sword to the rack")
	worker.reset_to(rack.get_access_cell(worker.current_cell))
	worker.autonomy_enabled = true
	_check(rack.request_equip(worker) and rack.equip(worker),"real equipment reservation makes the fighter a knight")
	worker.set_physics_process(true)
	_check(worker.command_direct_move(from),"equipped knight receives a normal movement order to portal")
	var last_tick := Engine.get_physics_frames() + 30 * Engine.physics_ticks_per_second
	while (worker.current_cell != from or worker.is_moving) and Engine.get_physics_frames() < last_tick:
		await physics_frame
		await process_frame
	_check(worker.current_cell == from and not worker.is_moving and worker.role == WorkerAI.Role.KNIGHT and worker.equipment_resource_id > 0,
		"native movement reaches approach without resetting class or paid equipment")
	worker.set_physics_process(false)
	world.get_enemy_spawner().spawn_cell = floor
	var enemy := world.get_enemy_spawner().spawn_enemy()
	_check(enemy != null,"hostile actor spawns in an actually walkable open doorway")
	if enemy == null:
		scene.free()
		return
	enemy.set_physics_process(false)
	await physics_frame
	await process_frame
	_check(nav.can_step(from,floor) and CombatRules.can_melee(worker,enemy) and CombatRules.can_melee(enemy,worker),
		"reserved open-gate cells do not become a phantom wall between adjacent actual actors")
	var enemy_health := enemy.health
	_check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[world.get_entity_id(worker)],Vector3i.ZERO,
		world.get_entity_id(enemy))).accepted == 1,"normal owned Attack command selects the actual hostile actor")
	worker._tick_knight(worker.knight_attack_seconds)
	_check(enemy.health == enemy_health-worker.knight_damage,"normal knight attack applies one real hit through the free portal")
	var worker_health := worker.health
	enemy._combat_target = worker
	var engaged := enemy._tick_combat(enemy.melee_attack_seconds)
	if worker.health != worker_health-enemy.melee_damage:
		print("TRACE hostile contact: engaged=%s contact=%s health=%d before=%d damage=%d timer=%s seconds=%s role=%d" % [engaged,CombatRules.can_melee(enemy,worker),worker.health,worker_health,enemy.melee_damage,enemy._attack_time,enemy.melee_attack_seconds,worker.role])
	_check(worker.health == worker_health-enemy.melee_damage,"normal hostile attack uses the same free contact geometry")
	var worker_id := world.get_entity_id(worker)
	var enemy_id := world.get_entity_id(enemy)
	_check(world.deserialize(world.serialize()) == OK,"fighters, their health and open geometry survive ordinary checkpoint")
	worker = world.resolve_entity(worker_id) as WorkerAI
	enemy = world.resolve_entity(enemy_id) as EnemyAI
	_check(worker != null and enemy != null and worker.health == worker_health-enemy.melee_damage
		and enemy.health == enemy_health-worker.knight_damage and CombatRules.can_melee(worker,enemy),"restored original actors retain health and free portal contact")
	if FileAccess.file_exists("res://scripts/system/contact_visibility.gd"):
		var visibility: GDScript = load("res://scripts/system/contact_visibility.gd")
		var placement := C.placement_transform(C.BlockType.GATE_OPEN,rotation,gate)
		_check(not visibility.clear_segment(world,placement*Vector3(0.075,0.85,-0.5),placement*Vector3(0.075,0.85,0.5)),"real frame post blocks an exact segment")
		_check(not visibility.clear_segment(world,placement*Vector3(0.5,1.85,-0.5),placement*Vector3(0.5,1.85,0.5)),"real upper beam blocks a raised segment")
		_check(visibility.clear_segment(world,placement*Vector3(0.5,0.85,-0.5),placement*Vector3(0.5,0.85,0.5)),"actual void beneath beam remains clear")
		# Crossing a corner can spend under 10 cm inside a thin collider. Exact
		# segment/box intersection must still catch it, without actor teleport.
		_check(not visibility.clear_segment(world,placement*Vector3(0.14,0.85,-0.005),placement*Vector3(0.16,0.85,0.015)),"thin post at a cell boundary blocks a sub-sample corner crossing")
		_check(not visibility.clear_segment(world,Vector3(NAN,1,1),Vector3.ZERO),"nonfinite contact coordinates reject before grid enumeration")
		var world_point := world.global_position
		world.position += Vector3(13,0,-7)
		_check(CombatRules.can_melee(worker,enemy),"translated world retains identical local contact geometry")
		world.global_position = world_point
	if DisplayServer.get_name() != "headless" and rotation == 0:
		root.size = Vector2i(1280,720)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(8.5,1.2,8.5)),40.0,-24.0,14.0,true)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/combat-open-gate.png") == OK,"GPU captures real opponents at the open portal")
	scene.free()
func _run() -> void:
	for rotation in range(4): await _case(rotation)
	print("%s: combat prefab geometry (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
