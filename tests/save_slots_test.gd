extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var manager := root.get_node("SaveManager")
	var original_path: String = manager.save_path
	var original_slot: int = manager.active_slot
	_check(manager.select_slot(1) and manager.save_path == "user://savegame.sav", "slot one preserves original saved-file path")
	world.get_workers()[0].health = 83
	_check(manager.save_game(world) == OK, "slot one writes real compressed checkpoint")
	_check(manager.select_slot(2) and manager.save_path == "user://savegame-2.sav" and not manager.has_save(), "new slot two does not silently fall back to another file")
	world.get_workers()[0].health = 57
	_check(manager.save_game(world) == OK, "second independent manual slot writes")
	manager.select_slot(1)
	_check(manager.load_game(world) == OK and world.get_workers()[0].health == 83, "slot one restores its own original world")
	manager.select_slot(2)
	_check(manager.load_game(world) == OK and world.get_workers()[0].health == 57, "slot two restores independent world")
	_check(not manager.select_slot(-1) and not manager.select_slot(4) and manager.active_slot == 2, "invalid slot selection cannot change current path")
	world.preset = 7
	world.start_game_session()
	manager.autosave_enabled = true
	manager._autosave_elapsed = 0.0
	manager.tick_autosave(299.0, world)
	_check(not FileAccess.file_exists("user://autosave.sav"), "autosave does not fire before interval")
	paused = true
	manager.tick_autosave(10.0, world)
	_check(manager._autosave_elapsed == 299.0, "pause does not accumulate autosave time")
	paused = false
	var path: String = manager.save_path
	manager.tick_autosave(1.0, world)
	_check(FileAccess.file_exists("user://autosave.sav") and manager.save_path == path and manager.active_slot == 2,
		"autosave writes separate verified file and keeps manual selection")
	manager.select_slot(0)
	_check(manager.has_save() and manager.read_save().error == OK and manager.save_game(world) == ERR_UNAVAILABLE,
		"autosave selection is readable and protected from manual overwrite")
	manager.select_slot(2)
	_check(manager.load_game(world) == OK and world.get_workers()[0].health == 57,
		"autosave did not overwrite selected manual checkpoint")
	manager.select_slot(3)
	world.get_workers()[0].health = 42
	_check(manager.save_game(world) == OK, "third manual slot also writes an independent checkpoint")
	var previous: Dictionary = manager.read_save()
	DirAccess.make_dir_absolute(manager.save_path + ".tmp")
	world.get_workers()[0].health = 11
	_check(manager.save_game(world) != OK and manager.read_save().data == previous.data,
		"blocked temporary destination preserves previous valid slot")
	DirAccess.remove_absolute(manager.save_path + ".tmp")
	var corrupt := FileAccess.open(manager.save_path, FileAccess.WRITE)
	corrupt.store_string("invalid checkpoint")
	corrupt.close()
	_check(manager.load_game(world) != OK and world.get_workers()[0].health == 11,
		"corrupt selected slot does not destroy current world")
	manager.select_slot(1)
	_check(manager.load_game(world) == OK and world.get_workers()[0].health == 83,
		"corruption in third slot leaves first slot readable")
	world.preset = 7
	world.start_game_session()
	manager.select_slot(2)
	manager.autosave_enabled = false
	manager.tick_autosave(1000.0, world)
	_check(manager._autosave_elapsed == 0.0, "disabled autosave does not schedule a hidden write")
	manager.set_autosave(true)
	manager.tick_autosave(20.0, world)
	manager._busy = true
	manager.tick_autosave(300.0, world)
	manager._busy = false
	_check(manager._autosave_elapsed == 20.0, "busy save transaction does not schedule another write")
	world.game_session.defeat()
	manager.tick_autosave(300.0, world)
	_check(manager._autosave_elapsed == 20.0, "finished session does not autosave over active-game checkpoint")
	manager.select_slot(3)
	manager.set_autosave(false)
	var fresh := load("res://scripts/system/save_manager.gd").new() as Node
	root.add_child(fresh)
	_check(fresh.active_slot == 3 and not fresh.autosave_enabled, "fresh manager reads persisted slot and autosave preference")
	fresh.free()
	world.game_session.start(0, 17)
	world.game_session.elapsed_seconds = 40.0
	manager.set_autosave(true)
	manager.tick_autosave(20.0, world)
	world.game_session.start(0, 18)
	manager.tick_autosave(1.0, world)
	_check(manager._autosave_elapsed == 1.0, "new session resets old autosave countdown")
	manager._autosave_elapsed = 299.0
	manager.select_slot(1)
	_check(manager.load_game(world) == OK and manager._autosave_elapsed == 0.0,
		"successful explicit load starts a fresh autosave interval")
	manager._autosave_elapsed = 17.0
	manager.select_slot(3)
	_check(manager.load_game(world) != OK and manager._autosave_elapsed == 17.0,
		"failed load does not alter current autosave interval")
	manager.select_slot(original_slot)
	manager.save_path = original_path
	scene.free()
	print("%s: save slots (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
