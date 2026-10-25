extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const R = preload("res://scripts/combat/unit_regeneration.gd")
const Damage = preload("res://scripts/combat/unit_damage_profile.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _run() -> void:
	var scene := Fixture.create(self,true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	worker.set_physics_process(false)
	var id := world.get_entity_id(worker)
	_check(not worker.serialize().has("regeneration"),"default worker retains existing non-regenerating balance")
	var profile := {"version":1,"rate":0.125,"delay":2.0}
	_check(worker.configure_regeneration(profile),"opt-in fractional regeneration configures")
	profile.rate = 999.0
	var copy := worker.get_regeneration_state()
	copy.rate = 999.0
	_check(worker.get_regeneration_state().rate == 0.125,"profile and getter aliases cannot modify actor state")
	worker.take_damage(5.0)
	worker._tick_regeneration(1.0)
	worker._tick_regeneration(1.0)
	_check(worker.health == 95.0,"two-second strict boundary remains blocked")
	var audio: Node = root.get_node("AudioManager")
	var played: int = audio.metrics.played
	worker._tick_regeneration(1.0)
	_check(worker.health == 95.125 and audio.metrics.played == played,"eligible fractional heal is silent")
	worker._tick_regeneration(0.5)
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK,"regeneration checkpoint passes real world codec")
	worker = world.resolve_entity(id) as WorkerAI
	worker.set_physics_process(false)
	_check(worker.health == 95.125 and worker.get_regeneration_state().tick_age == 0.5,"saved partial tick and fractional HP restore without immediate heal")
	worker._tick_regeneration(0.5)
	_check(worker.health == 95.25,"restored remaining half tick heals once")
	worker.configure_damage_profile({"version":1,"resistances":{"melee":1.0}})
	var age: float = worker.get_regeneration_state().damage_age
	worker.take_damage(10.0)
	_check(worker.health == 95.25 and worker.get_regeneration_state().damage_age == age,"immune hit does not restart healing delay")
	worker.take_typed_damage(0.25,Damage.Kind.ABSOLUTE)
	_check(worker.health == 95.0 and worker.get_regeneration_state().damage_age == 0.0,"real typed damage restarts healing delay")
	for key: String in ["rate","delay","tick_age","damage_age","version"]:
		var bad := world.serialize()
		bad.workers[0].regeneration[key] = true
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and world.resolve_entity(id) == worker,"bad clock/profile rejects before teardown "+key)
	var legacy := world.serialize()
	legacy.erase("unit_health_version")
	_check(world.deserialize(legacy) == ERR_FILE_CORRUPT,"regeneration requires explicit modern health contract")
	var manager: Node = root.get_node("SaveManager")
	var original_path: String = manager.save_path
	manager.save_path = "user://unit-regeneration-test.sav"
	worker._tick_regeneration(0.5)
	var saved := worker.get_regeneration_state()
	_check(manager.save_game(world) == OK,"actual compressed save writes regeneration clocks")
	worker._tick_regeneration(10.0)
	_check(manager.load_game(world) == OK,"actual compressed save reloads regeneration clocks")
	worker = world.resolve_entity(id) as WorkerAI
	worker.set_physics_process(false)
	_check(worker.get_regeneration_state() == saved and worker.health == 95.0,"compressed roundtrip preserves pending delay exactly")
	for suffix: String in ["",".tmp",".bak"]:
		if FileAccess.file_exists(manager.save_path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(manager.save_path+suffix))
	manager.save_path = original_path
	worker.configure_regeneration({"version":1,"rate":0.5,"delay":0.0})
	worker.autonomy_enabled = false
	worker.set_physics_process(true)
	paused = true
	var frozen := worker.get_regeneration_state()
	for frame in range(5): await process_frame
	_check(worker.get_regeneration_state() == frozen,"actual SceneTree pause freezes regeneration clocks")
	paused = false
	for frame in range(70): await physics_frame
	_check(worker.health == 95.5,"native physics advances one silent heal after unpause")
	worker.set_physics_process(false)
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		var selected: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selected)
		scene.get_node("CameraBase").set_process(false)
		var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
		camera.global_position = worker.global_position+Vector3(4,4,6)
		camera.look_at(worker.global_position-Vector3.UP*0.5)
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/unit-regeneration.png") == OK,"GPU captures native regenerated fractional health and inspector")
	worker.health = 99.875
	worker._tick_regeneration(100.0)
	_check(worker.health == 100.0,"large elapsed step makes one bounded heal")
	worker.take_typed_damage(1000.0,Damage.Kind.ABSOLUTE)
	worker._tick_regeneration(100.0)
	_check(worker.health == 0.0 and not worker.is_alive(),"dead worker never regenerates")
	var enemy := (load("res://scenes/enemy.tscn") as PackedScene).instantiate() as EnemyAI
	world.get_node("Enemies").add_child(enemy)
	enemy.configure(world.get_node("VoxelPathfinder"),world,world.get_home_crystal(),Vector3i(8,0,3))
	enemy.set_physics_process(false)
	_check(not enemy.serialize().has("regeneration") and enemy.configure_regeneration({"version":1,"rate":0.25,"delay":0.0}),"hostile regeneration also defaults off and accepts explicit profile")
	enemy.take_damage(1.0)
	enemy._tick_regeneration(1.0)
	_check(enemy.health == 79.25,"hostile uses the same bounded fractional scheduling")
	_check(world.deserialize(world.serialize()) == OK and world.get_node("Enemies").get_child(0).get_regeneration_state().rate == 0.25,"hostile regeneration restores through full validation")
	scene.free()
	print("%s: unit regeneration physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
