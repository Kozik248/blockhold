extends SceneTree
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const F=preload("res://tests/task_marker_fixture.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func finish()->void:
 print("%s: blueprint rename (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
func design(caption:String,rotation:int=0)->Dictionary:
 return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.STONE),"rotation":rotation}]}
func raw(path:String,text:String)->void:
 var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(text);file.close()
func _initialize()->void:call_deferred("_run")
func _run()->void:
 var service=load("res://scripts/system/blueprint_library.gd")
 var available:=false
 for method:Dictionary in service.get_script_method_list():
  if method.name=="renamed":available=true
 check(available,"validated saved-project rename service exists")
 if not available:finish();return
 var a:=design("Mur");var b:=design("Brama");var c:=design("Most");var existing:Array=[a,b]
 var original:=var_to_bytes(existing);var expected_bytes:=var_to_bytes(a)
 var changed:Dictionary=service.renamed(existing,a,"Wieża żółwi")
 check(changed.error==OK and changed.index==0 and not changed.unchanged,"valid Unicode rename selects the same project index")
 check(changed.designs[0].name=="Wieża żółwi" and changed.designs[1]==b,"rename preserves other project and list order")
 check(changed.designs[0].entries==a.entries and L.cost(changed.designs[0].entries)==L.cost(a.entries),"rename preserves every placement and material cost")
 check(var_to_bytes(existing)==original and var_to_bytes(a)==expected_bytes,"rename does not mutate collection or expected snapshot")
 changed.designs[0].entries[0].rotation=2
 check(a.entries[0].rotation==0,"renamed result is deeply independent of caller")
 changed=service.renamed(existing,a,a.name)
 check(changed.error==OK and changed.unchanged and changed.designs==existing,"unchanged name is an explicit no-op")
 check(service.renamed(existing,a,b.name).error==ERR_ALREADY_EXISTS,"existing name is rejected without replacement")
 for caption:String in [""," "," padded ","a\tb",String.chr(127),"ą".repeat(65)]:
  check(service.renamed(existing,a,caption).error==ERR_INVALID_DATA,"invalid caption is rejected")
 check(service.renamed(existing,a,"ą".repeat(64)).error==OK,"maximum Unicode caption remains valid")
 check(service.renamed([b],a,"Nowy").error==ERR_DOES_NOT_EXIST,"externally removed expected project cannot rename another")
 check(service.renamed([design(a.name,1),b],a,"Nowy").error==ERR_DOES_NOT_EXIST,"externally changed expected project cannot be silently replaced")
 changed=service.renamed([b,a,c],a,"Nowy")
 check(changed.error==OK and changed.index==1 and changed.designs[0]==b and changed.designs[2]==c,"external reorder resolves selected content rather than stale index")
 check(service.renamed([a,a],a,"Nowy").error==ERR_INVALID_DATA,"invalid duplicate collection cannot be repaired by overwrite")
 var bad:=a.duplicate(true);bad.entity_id=55
 check(service.renamed(existing,bad,"Nowy").error==ERR_INVALID_DATA,"expected snapshot cannot carry world authority fields")
 var full:Array=[]
 for i:int in range(L.MAX_DESIGNS):full.append(design("Projekt "+str(i)))
 changed=service.renamed(full,full[32],"Nowy")
 check(changed.error==OK and changed.designs.size()==L.MAX_DESIGNS and changed.index==32,"full library can rename without changing its capacity")
 check(L.decode(L.encode(changed.designs)).get("designs")==changed.designs,"renamed data remains version1 portable library")
 var scene:=F.create(self);current_scene=scene
 var world:=scene.get_node("VoxelWorldManager") as VoxelWorldManager;world.enable_controls=true
 scene.get_node("CameraBase").set_process(false);scene.get_node("CameraBase").set_physics_process(false)
 await process_frame;await process_frame
 var tool=scene.get_node("PlayerController/BlueprintLibraryTool")
 var rename=tool.get_node_or_null("BlueprintRenameTool")
 check(rename!=null,"library exposes isolated rename dialog tool")
 if rename==null:scene.queue_free();await process_frame;finish();return
 tool.designs=[a,b];tool.load_error=OK;tool.captured=c.entries.duplicate(true);tool._refresh();tool.names.select(0)
 check(L.write_file([a,b])==OK,"private library prepared")
 var world_bytes:=var_to_bytes(world.serialize());var next_id:=world._entity_registry.next_id
 rename.open_rename()
 check(rename.dialog.visible and rename.editor.text==a.name,"rename opens with selected name prefilled")
 check(L.write_file([b,a,c])==OK,"external insertion and reorder while dialog open")
 rename.editor.text="Wieża";rename._confirmed()
 var renamed_a:=design("Wieża")
 check(L.read_file().get("designs")==[b,renamed_a,c] and tool.names.selected==1,"confirmation merges current disk collection before UI success")
 check(not rename.dialog.visible and tool.captured==c.entries,"successful rename closes dialog and preserves unrelated capture")
 var bytes:=FileAccess.get_file_as_bytes(L.PATH)
 rename.open_rename();rename.editor.text="Anulowane";rename.cancel()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and rename.selected.is_empty(),"cancel writes nothing and clears pending snapshot")
 rename.open_rename();rename.editor.text=b.name;rename._confirmed()
 check(rename.dialog.visible and FileAccess.get_file_as_bytes(L.PATH)==bytes,"duplicate retains draft and file bytes")
 rename.cancel();rename.open_rename();rename.editor.text=""
 rename._confirmed();check(rename.dialog.visible and FileAccess.get_file_as_bytes(L.PATH)==bytes,"invalid confirmation leaves file unchanged")
 rename.cancel();rename.open_rename();raw(L.PATH+".tmp","test-owned recovery")
 rename._confirmed()
 check(not rename.dialog.visible and FileAccess.get_file_as_string(L.PATH+".tmp")=="test-owned recovery","unchanged caption closes without attempting to write or consuming recovery")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH+".tmp"))
 rename.open_rename();rename.editor.text="Nowa Wieża";raw(L.PATH+".tmp","test-owned recovery");rename._confirmed()
 check(rename.dialog.visible and rename.editor.text=="Nowa Wieża" and FileAccess.get_file_as_bytes(L.PATH)==bytes,"failed write keeps draft and original project")
 check(FileAccess.get_file_as_string(L.PATH+".tmp")=="test-owned recovery","rename preserves recovery bytes")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH+".tmp"));rename.cancel()
 rename.open_rename();var replacement:=design("Wieża",1);check(L.write_file([b,replacement,c])==OK,"external replacement while draft open")
 bytes=FileAccess.get_file_as_bytes(L.PATH);rename.editor.text="Stara kopia";rename._confirmed()
 check(not rename.dialog.visible and FileAccess.get_file_as_bytes(L.PATH)==bytes and tool.designs==[b,replacement,c],"stale target conflict refreshes UI without replacing external project")
 check(var_to_bytes(world.serialize())==world_bytes and world._entity_registry.next_id==next_id,"rename actions preserve exact world and entity IDs")
 rename.open_rename();var snapshot:=world.serialize();check(world.deserialize(snapshot)==OK,"ordinary Save/Load reset fixture")
 check(not rename.dialog.visible and rename.selected.is_empty() and FileAccess.get_file_as_bytes(L.PATH)==bytes,"world reset cancels draft with no library write")
 rename.open_rename();raw(L.PATH,"{broken outside");var corrupt:=FileAccess.get_file_as_bytes(L.PATH);rename.editor.text="Nie nadpisuj";rename._confirmed()
 check(not rename.dialog.visible and tool.load_error!=OK and tool.rename_button.disabled and FileAccess.get_file_as_bytes(L.PATH)==corrupt,"corrupt external library disables rename and preserves exact bytes")
 scene.queue_free();await process_frame;await process_frame;finish()
