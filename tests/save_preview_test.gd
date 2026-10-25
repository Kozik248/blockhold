extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
var checks := 0
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,label:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+label)
func run() -> void:
 if not ResourceLoader.exists("res://scripts/system/save_preview.gd"):
  check(false,"save snapshots support bounded optional world previews")
  quit(1);return
 var preview:Script = load("res://scripts/system/save_preview.gd")
 var image := Image.create(320,180,false,Image.FORMAT_RGB8)
 image.fill(Color(0.1,0.7,0.5))
 var png := image.save_png_to_buffer()
 check(preview.decode(png) != null,"CPU-generated actual320x180 PNG decodes")
 check(preview.decode(PackedByteArray()) == null and preview.decode(PackedByteArray([1,2,3])) == null,"missing and non-PNG bytes are optional absent previews")
 var huge := Image.create(321,180,false,Image.FORMAT_RGB8).save_png_to_buffer()
 check(preview.decode(huge) == null,"unexpected dimensions rejected before image allocation")
 var oversized := png.duplicate()
 oversized.resize(preview.MAX_PNG_BYTES+1)
 check(preview.decode(oversized) == null,"oversized encoded preview rejected")
 var scene := Fixture.create(self)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 var manager := root.get_node("SaveManager")
 manager.select_slot(2)
 check(manager.save_game(world,png) == OK and manager.read_save().data.get("preview_png",PackedByteArray()) == png,"same compressed and hashed save transaction carries exact preview bytes")
 check(manager.slot_summary(2).preview_png == png,"slot information returns exact valid preview without altering selection")
 var before := FileAccess.get_file_as_bytes(manager.save_path)
 check(manager.save_game(world,huge) == ERR_INVALID_DATA and FileAccess.get_file_as_bytes(manager.save_path) == before,"invalid requested preview cannot replace valid world checkpoint")
 check(manager.load_game(world) == OK,"preview does not interfere with ordinary world Load")
 manager.select_slot(3)
 check(manager.save_game(world) == OK and manager.slot_summary(3).preview_png.is_empty(),"old synchronous caller still writes valid checkpoint with no fabricated image")
 var state:Dictionary = manager.read_save().data
 state.preview_png = "malformed optional legacy metadata"
 check(manager._write_snapshot(state) == OK and manager.load_game(world) == OK and manager.slot_summary(3).preview_png.is_empty(),"unusable optional image never makes a valid saved world unloadable")
 check(await manager.save_with_preview(world) == OK and not paused and not manager._busy,"headless capture falls back to ordinary save and restores transaction/pause state")
 scene.free()
 print("%s: save previews (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
