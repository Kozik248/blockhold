extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func design(caption:String,rotation:int=0)->Dictionary:
 return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.LARGE_BLOCK),"rotation":rotation}]}
func raw(text:String)->void:
 var file:=FileAccess.open(L.PATH,FileAccess.WRITE);file.store_string(text);file.close()
func _initialize()->void:call_deferred("_run")
func _run()->void:
 var scene:=F.create(self);current_scene=scene
 var world:=scene.get_node("VoxelWorldManager") as VoxelWorldManager;world.enable_controls=true
 var player:=scene.get_node("PlayerController") as PlayerController
 await process_frame;await process_frame
 var tool=player.get_node("BlueprintLibraryTool")
 var a:=design("A");var b:=design("B");var c:=design("C")
 tool.designs=[a];tool.load_error=OK;tool._refresh()
 check(L.write_file([a,b])==OK,"external valid library saved")
 tool.captured=c.entries.duplicate(true);tool.name_edit.text="C";tool._save_capture()
 check(L.read_file().get("designs")==[a,b,c],"capture appends to latest disk collection without losing external B")
 check(tool.designs==[a,b,c] and tool.captured.is_empty(),"successful save refreshes UI only after persistence")
 tool.designs=[a,b];tool.load_error=OK;tool._refresh();tool.names.select(0)
 check(L.write_file([b,a,c])==OK,"external reorder fixture")
 tool._delete_design()
 check(L.read_file().get("designs")==[b,c],"delete resolves selected project by content, not stale index; external C survives")
 tool.designs=[a,b];tool.load_error=OK;tool._refresh();tool.names.select(0)
 var changed:=design("A",1);check(L.write_file([changed,b,c])==OK,"external replacement fixture")
 var bytes:=FileAccess.get_file_as_bytes(L.PATH);tool._delete_design()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes,"changed selected project is not deleted or overwritten")
 tool.designs=[a];tool.load_error=OK;tool._refresh();tool.names.select(0);check(L.write_file([b])==OK,"external removal fixture")
 bytes=FileAccess.get_file_as_bytes(L.PATH);tool._delete_design()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes,"missing selected project cannot delete unrelated B")
 for action in ["save","delete"]:
  tool.designs=[a];tool.load_error=OK;tool.captured=c.entries.duplicate(true);tool.name_edit.text="C";tool._refresh();tool.names.select(0)
  raw("{broken-external-library");bytes=FileAccess.get_file_as_bytes(L.PATH)
  if action=="save":tool._save_capture()
  else:tool._delete_design()
  check(FileAccess.get_file_as_bytes(L.PATH)==bytes,"corrupt disk bytes survive "+action)
  check(tool.load_error!=OK and tool.save_button.disabled and tool.delete_button.disabled,"unreadable disk locks subsequent writes "+action)
  check(tool.captured==c.entries,"capture remains available after failed "+action)
 tool.designs=[a];tool.load_error=OK;tool.captured=c.entries.duplicate(true);tool.name_edit.text="C";tool._refresh()
 check(L.write_file([a,c])==OK,"external duplicate fixture");bytes=FileAccess.get_file_as_bytes(L.PATH);tool._save_capture()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and tool.captured==c.entries,"new external duplicate is rejected without losing captured design")
 tool.designs=[a];tool.load_error=OK;tool._refresh();tool.names.select(0);DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH));tool._delete_design()
 check(not FileAccess.file_exists(L.PATH) and tool.load_error!=OK,"externally removed nonempty library is not recreated by stale delete")
 scene.queue_free();await process_frame;await process_frame
 print("%s: stale library (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
