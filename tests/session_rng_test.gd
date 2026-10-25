extends SceneTree
const Rng = preload("res://scripts/system/session_rng.gd")
const Fixture = preload("res://tests/task_marker_fixture.gd")
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)

func _run() -> void:
	var first := Rng.new(12345)
	var second := Rng.new(12345)
	var standalone_world := VoxelWorldManager.new()
	_check(standalone_world._session_rng.seed_value > 0, "unattached world already owns an initialized session RNG")
	standalone_world.free()
	for index in range(20):
		randi() # Cosmetic/global randomness must not alter either session stream.
		_check(first.choose_map_seed(0) == second.choose_map_seed(0), "map seed sequence ignores global RNG")
	var before := first.serialize()
	_check(first.choose_map_seed(6789) == 6789 and first.serialize() == before, "explicit map seed neither changes the map nor advances session RNG")
	first.simulation_int(0, 100)
	_check(first.choose_map_seed(0) == second.choose_map_seed(0), "simulation draws do not advance the map stream")
	var saved := first.serialize()
	second.restore(saved)
	_check(first.simulation_int(0, 1000000) == second.simulation_int(0, 1000000), "restored simulation state continues the same sequence")
	_check(first.choose_map_seed(0) == second.choose_map_seed(0), "restored map state continues the same sequence")
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.simulation_random_int(0, 100)
	var snapshot := world.serialize()
	var expected := world.simulation_random_int(0, 1000000)
	_check(world.deserialize(snapshot) == OK and world.simulation_random_int(0, 1000000) == expected, "world save/load preserves the next simulation draw")
	var worker := world.get_workers()[0]
	var corrupt := snapshot.duplicate(true)
	corrupt.session_rng.maps_state = "bad"
	_check(world.deserialize(corrupt) == ERR_FILE_CORRUPT and is_instance_valid(worker), "bad RNG state rejects before world teardown")
	var legacy := snapshot.duplicate(true)
	legacy.erase("session_rng")
	_check(world.deserialize(legacy) == OK, "legacy save without RNG extension remains readable")
	scene.free()
	print("%s: session RNG (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
