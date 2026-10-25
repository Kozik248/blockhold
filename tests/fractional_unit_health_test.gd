extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const Details = preload("res://scripts/ui/unit_selection_details.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + description)
func _run() -> void:
	var scene := Fixture.create(self,true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	worker.set_physics_process(false)
	var id := world.get_entity_id(worker)
	var initial := world.serialize()
	_check(initial.unit_health_version == 1 and initial.workers[0].health is int, "new explicit health version retains integral legacy encoding")
	worker.take_damage(0.25)
	_check(worker.health == 99.75, "fractional damage is committed without integer rounding")
	_check(worker.heal(0.125) == 0.125 and worker.health == 99.875, "fractional healing reports actual restored HP")
	var audio: Node = root.get_node("AudioManager")
	var played: int = audio.metrics.played
	_check(worker.heal(0.125) == 0.125 and audio.metrics.played == played, "healing never emits impact or equipment audio")
	var current: float = worker.health
	for invalid: float in [0.0,-1.0,NAN,INF,-INF]:
		worker.take_damage(invalid)
		_check(worker.heal(invalid) == 0.0 and worker.health == current, "invalid damage and healing do nothing: " + str(invalid))
	worker.health = 0.125
	worker.set_selected(true)
	worker.health_changed.emit(worker.health,worker.max_health)
	var bar: MeshInstance3D = worker.get_node("HealthIndicator")
	_check(worker.is_alive() and bar.visible and bar._current == 0.125, "sub-one positive health remains alive and visible")
	_check(preload("res://scripts/combat/unit_health_values.gd").label(0.00001) == "<0.001", "tiny positive life never displays zero HP")
	_check(Details.capture([worker]).text.contains("0.125/100"), "numeric inspector preserves fractional life")
	var snapshot := world.serialize()
	_check(Validator.validate(snapshot) == OK and snapshot.workers[0].health == 0.125, "fractional snapshot validates exact value")
	for repeat in range(3):
		_check(world.deserialize(snapshot) == OK, "fractional checkpoint restores " + str(repeat))
		worker = world.resolve_entity(id) as WorkerAI
		worker.set_physics_process(false)
		_check(worker.health == 0.125 and world.serialize().workers[0].health == 0.125, "repeated restore cannot round or heal")
	for invalid: Variant in [true,2,-1,"1",null]:
		var bad := snapshot.duplicate(true)
		bad.unit_health_version = invalid
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and world.resolve_entity(id) == worker, "unsupported health header rejects before teardown: " + str(invalid))
	for invalid: Variant in [NAN,INF,-INF,true,"0.5",0.0,-0.5,101.0]:
		var bad := snapshot.duplicate(true)
		bad.workers[0].health = invalid
		_check(world.deserialize(bad) == ERR_FILE_CORRUPT and world.resolve_entity(id) == worker, "malformed living HP rejects before teardown: " + str(invalid))
	var legacy := initial.duplicate(true)
	legacy.erase("unit_health_version")
	_check(Validator.validate(legacy) == OK, "unversioned integral legacy snapshot remains valid")
	legacy.workers[0].health = 99.75
	_check(Validator.validate(legacy) == ERR_FILE_CORRUPT, "unversioned legacy contract still rejects fractional data")
	_check(worker.heal(1000.0) == 99.875 and worker.health == 100.0, "healing caps at maximum and reports actual amount")
	worker.max_health = 100.5
	worker.take_damage(0.25)
	_check(worker.heal(0.375) == 0.375 and worker.health == 100.125, "fractional maximum supports exact bounded healing")
	var manager: Node = root.get_node("SaveManager")
	var original_path: String = manager.save_path
	manager.save_path = "user://fractional-unit-health-test.sav"
	_check(manager.save_game(world) == OK, "fractional HP writes through actual compressed SaveManager")
	worker.take_damage(0.0625)
	_check(manager.load_game(world) == OK, "actual compressed SaveManager loads fractional snapshot")
	worker = world.resolve_entity(id) as WorkerAI
	worker.set_physics_process(false)
	_check(worker.health == 100.125 and worker.max_health == 100.5, "compressed codec preserves exact fractional current and maximum")
	for suffix: String in ["", ".tmp", ".bak"]:
		var owned_path: String = manager.save_path+suffix
		if FileAccess.file_exists(owned_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(owned_path))
	manager.save_path = original_path
	worker.take_damage(1000.0)
	_check(not worker.is_alive() and worker.health == 0.0 and worker.heal(100.0) == 0.0, "zero health dies and healing cannot resurrect")
	worker.take_damage(0.1)
	_check(worker.health == 0.0, "dead actor ignores repeated fractional damage")
	_check(world.deserialize(initial) == OK, "restore initial world for hostile checks")
	var enemy := (load("res://scenes/enemy.tscn") as PackedScene).instantiate() as EnemyAI
	world.get_node("Enemies").add_child(enemy)
	enemy.configure(world.get_node("VoxelPathfinder"),world,world.get_home_crystal(),Vector3i(8,0,3))
	enemy.set_physics_process(false)
	enemy.take_damage(0.375)
	_check(enemy.health == 79.625 and enemy.heal(0.125) == 0.125 and enemy.health == 79.75, "hostile health uses same unrounded damage and bounded healing")
	var hostile_snapshot := world.serialize()
	_check(Validator.validate(hostile_snapshot) == OK and world.deserialize(hostile_snapshot) == OK, "fractional hostile snapshot restores through full world validation")
	_check(world.get_node("Enemies").get_child(0).health == 79.75, "hostile fractional HP survives actual restore")
	scene.free()
	print("%s: fractional unit health (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
