extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(value:bool,label:String) -> void:
 checks += 1
 if not value:failures += 1;printerr("FAIL: "+label)
func run() -> void:
 var scene := Fixture.create(self)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 var manager := root.get_node("SaveManager")
 if not manager.has_method("slot_summary") or not manager.has_method("set_slot_name"):
  check(false,"manual slots expose verified summaries and persistent player names")
  scene.free();quit(1);return
 var original_path:String = manager.save_path
 var original_slot:int = manager.active_slot
 var before := world.serialize()
 check(manager.slot_summary(2).error == ERR_FILE_NOT_FOUND and not manager.slot_summary(2).exists,"empty slot is explicit rather than another checkpoint")
 check(manager.set_slot_name(2,"  Most nad doliną  ") == OK and manager.get_slot_name(2) == "Most nad doliną","name trims outer whitespace and preserves Polish characters")
 manager.select_slot(2)
 check(manager.save_game(world) == OK,"normal compressed checkpoint writes with existing transaction")
 var path:String = manager.save_path
 var original_bytes := FileAccess.get_file_as_bytes(path)
 var selected_before:int = manager.active_slot
 var summary:Dictionary = manager.slot_summary(2)
 check(summary.exists and summary.error == OK and not summary.backup and summary.name == "Most nad doliną" and summary.modified_unix > 0,"existing slot reports actual validated file, name and timestamp")
 check(manager.active_slot == selected_before and manager.save_path == path and world.serialize() == before,"summary changes neither slot selection nor simulation")
 check(manager.set_slot_name(2,"Nowa nazwa") == OK and FileAccess.get_file_as_bytes(path) == original_bytes,"rename changes preferences only, never save contents")
 check(manager.set_slot_name(0,"Obcy autozapis") != OK and manager.set_slot_name(4,"Obcy slot") != OK and manager.set_slot_name(2,"a".repeat(49)) != OK and manager.set_slot_name(2,"wiersz\nnowy") != OK and manager.get_slot_name(2) == "Nowa nazwa","invalid slot, autosave, long and multiline names cannot change accepted name")
 var fresh:Node = load("res://scripts/system/save_manager.gd").new()
 root.add_child(fresh)
 check(fresh.get_slot_name(2) == "Nowa nazwa","fresh manager reads saved player name")
 fresh.free()
 check(manager.set_slot_name(2,"") == OK and manager.get_slot_name(2) == "Slot 2","empty name restores default label")
 var backup_path := path+".bak"
 check(DirAccess.rename_absolute(path,backup_path) == OK,"controlled checkpoint loss leaves actual valid backup")
 summary = manager.slot_summary(2)
 check(summary.error == OK and summary.exists and summary.backup and summary.path == backup_path,"backup summary uses same missing-primary rule as normal Load")
 var corrupt := FileAccess.open(path,FileAccess.WRITE)
 corrupt.store_string("broken")
 corrupt.close()
 summary = manager.slot_summary(2)
 check(summary.exists and summary.error != OK and not summary.backup,"existing corrupt primary is explicit and never silently replaced by backup")
 check(manager.slot_summary(-1).error == ERR_INVALID_PARAMETER and manager.active_slot == selected_before,"invalid summary request is rejected without selection changes")
 # Preferences write failure must not leave a name that was not persisted.
 var preferences:String = manager.PREFERENCES
 var guarded := preferences+".guard"
 check(DirAccess.rename_absolute(preferences,guarded) == OK and DirAccess.make_dir_absolute(preferences) == OK,"controlled preferences destination blocks rename writes")
 check(manager.set_slot_name(2,"Niezapisana nazwa") != OK and manager.get_slot_name(2) == "Slot 2" and FileAccess.get_file_as_bytes(path).get_string_from_utf8() == "broken","failed preference write rolls back name and never modifies save")
 DirAccess.remove_absolute(preferences)
 DirAccess.rename_absolute(guarded,preferences)
 world.preset = 7
 world.start_game_session()
 world.game_session.elapsed_seconds = 123.0
 manager.select_slot(3)
 check(manager.save_game(world) == OK,"normal game session checkpoint saved for verified mode and clock")
 summary = manager.slot_summary(3)
 check(summary.error == OK and summary.mode == world.game_session.mode and summary.seed == world.game_session.seed_value and summary.elapsed_seconds == 123.0,"summary uses validated actual mode seed and play time")
 manager.select_slot(original_slot)
 manager.save_path = original_path
 scene.free()
 print("%s: save slot details (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
