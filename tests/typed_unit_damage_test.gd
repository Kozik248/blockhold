extends "res://tests/station_recipe_physics_test.gd"
const Damage = preload("res://scripts/combat/unit_damage_profile.gd")
const RackFixture = preload("res://tests/rack_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
func _run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	var worker := world.get_workers()[0] as WorkerAI
	worker.set_physics_process(false)
	var profile := {"version":1,"resistances":{"melee":0.25,"piercing":0.5,"explosive":0.75,"magic":1.0,"siege":0.125}}
	_check(worker.configure_damage_profile(profile), "validated five-type resistance profile applies")
	profile.resistances.melee = 1.0
	var returned := worker.get_damage_profile()
	returned.resistances.melee = 0.0
	_check(worker.get_damage_profile().resistances.melee == 0.25, "assignment and getter copies isolate mutable profile aliases")
	var audio: Node = root.get_node("AudioManager")
	var expected := [6.0,4.0,2.0,8.0,0.0,7.0,8.0]
	for kind in range(7):
		worker.health = worker.max_health
		var played: int = audio.metrics.played
		worker.take_typed_damage(8.0,kind)
		_check(worker.health == 100.0-expected[kind], "typed resistance or bypass matches exact arithmetic for type " + str(kind))
		if kind == Damage.Kind.MAGIC: _check(audio.metrics.played == played, "full resistance does not emit phantom impact")
	worker.health = 100.0
	worker.take_damage(0.5)
	_check(worker.health == 99.625, "existing melee entry point preserves fractional resisted damage")
	for kind: int in [-1,7,1000]:
		worker.take_typed_damage(100.0,kind)
	_check(worker.health == 99.625, "undefined type IDs reject without changing actor")
	var good := worker.get_damage_profile()
	var bad_profiles: Array = [{},{"version":true,"resistances":{}},{"version":2,"resistances":{}},{"version":1,"resistances":{"absolute":0.5}},{"version":1,"resistances":{"melee":-0.1}},{"version":1,"resistances":{"melee":1.1}},{"version":1,"resistances":{"melee":NAN}},{"version":1,"resistances":{"melee":true}},{"version":1,"resistances":{"melee":"0.5"}},{"version":1,"resistances":{},"extra":0}]
	for bad: Dictionary in bad_profiles:
		_check(not worker.configure_damage_profile(bad) and worker.get_damage_profile() == good, "invalid profile reload rejects atomically " + str(bad))
	var snapshot := world.serialize()
	var id := world.get_entity_id(worker)
	_check(Validator.validate(snapshot) == OK and world.deserialize(snapshot) == OK, "profile and fractional HP restore through validated world")
	worker = world.resolve_entity(id) as WorkerAI
	worker.set_physics_process(false)
	_check(worker.health == 99.625 and worker.get_damage_profile() == good, "exact HP and profile survive load")
	for bad: Dictionary in bad_profiles:
		var corrupt := snapshot.duplicate(true)
		corrupt.workers[0].damage_profile = bad
		_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and world.resolve_entity(id) == worker, "malformed saved profile fails before teardown")
	var legacy := snapshot.duplicate(true)
	legacy.erase("unit_health_version")
	legacy.workers[0].health = 100
	_check(Validator.validate(legacy) == ERR_FILE_CORRUPT, "legacy health format cannot carry a new resistance profile")
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(7,0,3)
	rack.set_active(true)
	_check(RackFixture.supply(world,rack), "native equipment ownership fixture supplies actual sword")
	worker.health = 99.625 # The fixture's explicit spawn/reset restores health before this assertion.
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	worker.set_physics_process(true)
	_check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1, "ordinary owned command begins paid equipment approach")
	_check(await _until(func(): return worker.role == WorkerAI.Role.KNIGHT,12.0), "native Jolt arrival commits paid equipment")
	worker.set_physics_process(false)
	_check(worker.health == 99.625 and worker.get_damage_profile() == good, "paid equipment change preserves health and explicit resistance profile")
	world.get_enemy_spawner().spawn_cell = Vector3i(8,0,3)
	var enemy := world.get_enemy_spawner().spawn_enemy() as EnemyAI
	enemy.set_physics_process(false)
	_check(enemy.configure_damage_profile({"version":1,"resistances":{"melee":0.25}}), "hostile actors accept their own profile")
	worker._knight_target = weakref(enemy)
	worker._tick_knight(worker.knight_attack_seconds)
	_check(enemy.health == 61.25, "real melee contact routes authored 25 damage through hostile resistance with no rounding")
	var after_contact := world.serialize()
	_check(Validator.validate(after_contact) == OK and world.deserialize(after_contact) == OK, "mixed actors with typed combat state restore")
	worker = world.resolve_entity(id) as WorkerAI
	worker.set_physics_process(false)
	var restored: EnemyAI = world.get_node("Enemies").get_child(0)
	_check(restored.health == 61.25 and restored.get_damage_profile().resistances.melee == 0.25, "hostile profile and fractional hit survive actual save/load")
	worker.health = 73.125
	worker.set_selected(true)
	worker.health_changed.emit(worker.health,worker.max_health)
	var controller := scene.get_node("PlayerController") as PlayerController
	controller.set_selected_workers([worker])
	_check(scene.get_node("MainHUD").unit_orders_panel.details.text.contains("73.125/100"), "actual inspector presents fractional combat health")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/typed-unit-damage.png") == OK, "GPU captures actual fractional health presentation")
	scene.free()
	print("%s: typed unit damage (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
