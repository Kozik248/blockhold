extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(value:bool,text:String) -> void:
 checks += 1
 if not value:failures += 1;printerr("FAIL: "+text)
func run() -> void:
 var scene := Fixture.create(self)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 var manager := root.get_node("SaveManager")
 check(manager.select_slot(1) and manager.save_game(world) == OK,"real manual checkpoint and preferences exist")
 var checkpoint := FileAccess.get_file_as_bytes(manager.save_path)
 var state := world.serialize()
 var preferences:String = manager.PREFERENCES
 var guarded := preferences+".guard"
 var preferences_bytes := FileAccess.get_file_as_bytes(preferences)
 manager._autosave_elapsed = 37.0
 check(DirAccess.make_dir_absolute(preferences+".tmp") == OK,"actual temporary destination can be blocked independently of primary")
 check(not manager.select_slot(2) and manager.active_slot == 1 and manager.save_path == manager.slot_path(1),"temporary write failure rolls back slot and actual target")
 check(manager.call("set_autosave",false) != OK and manager.autosave_enabled and manager._autosave_elapsed == 37.0,"temporary write failure preserves auto setting and interval")
 check(manager.set_slot_name(2,"Lost name") != OK and manager.get_slot_name(2) == "Slot 2","temporary write failure rolls back renamed slot")
 check(FileAccess.get_file_as_bytes(preferences) == preferences_bytes and FileAccess.get_file_as_bytes(manager.save_path) == checkpoint and world.serialize() == state,"blocked temporary file preserves exact original preferences and checkpoint bytes")
 check(DirAccess.remove_absolute(preferences+".tmp") == OK,"controlled temporary directory removed")
 check(DirAccess.rename_absolute(preferences,guarded) == OK and DirAccess.make_dir_absolute(preferences) == OK,"isolated destination causes an actual preferences write failure")
 manager._autosave_elapsed = 37.0
 check(not manager.select_slot(2) and manager.active_slot == 1 and manager.save_path == manager.slot_path(1),"failed selection keeps the actual previous save target")
 var error:Variant = manager.call("set_autosave",false)
 check(error is int and error != OK and manager.autosave_enabled and manager._autosave_elapsed == 37.0,"failed autosave preference restores both enabled state and countdown")
 check(FileAccess.get_file_as_bytes(guarded) == preferences_bytes and FileAccess.get_file_as_bytes(manager.save_path) == checkpoint and world.serialize() == state,"preferences errors leave prior bytes and complete simulation untouched")
 manager._busy = true
 check(not manager.select_slot(3),"busy transaction rejects another slot")
 error = manager.call("set_autosave",false)
 check(error == ERR_BUSY and manager.autosave_enabled and manager._autosave_elapsed == 37.0,"busy transaction rejects autosave mutation without resetting countdown")
 manager._busy = false
 check(DirAccess.remove_absolute(preferences) == OK and DirAccess.rename_absolute(guarded,preferences) == OK,"restore original preference destination")
 check(manager.select_slot(2),"retry selects another slot after destination recovers")
 error = manager.call("set_autosave",false)
 check(error == OK and not manager.autosave_enabled and manager._autosave_elapsed == 0.0,"successful preference retry commits and restarts timer")
 var fresh:Node = load("res://scripts/system/save_manager.gd").new()
 root.add_child(fresh)
 check(fresh.active_slot == 2 and fresh.save_path == manager.slot_path(2) and not fresh.autosave_enabled,"fresh manager reads only successfully committed choices")
 fresh.free()
 check(FileAccess.get_file_as_bytes(manager.slot_path(1)) == checkpoint and world.serialize() == state,"successful preference changes never rewrite checkpoint or world")
 scene.free()
 print("%s: save preference transactions (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
