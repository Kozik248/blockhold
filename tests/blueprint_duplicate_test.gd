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
 print("%s: duplicate saved project (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
func design(caption:String,rotation:int=0)->Dictionary:return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.STONE),"rotation":rotation}]}
func raw(path:String,text:String)->void:
 var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(text);file.close()
func _initialize()->void:call_deferred("_run")
func _run()->void:
 var service=load("res://scripts/system/blueprint_exchange.gd");var available:=false
 for method:Dictionary in service.get_script_method_list():
  if method.name=="duplicate_saved":available=true
 check(available,"validated saved-project duplicate service exists")
 if not available:finish();return
 var a:=design("Mur");var b:=design("Brama");var c:=design("Most");var existing:Array=[a,b]
 var before:=var_to_bytes(existing);var source:=var_to_bytes(a)
 var result:Dictionary=service.duplicate_saved(existing,a)
 check(result.error==OK and result.index==2 and result.copied_name=="Mur (2)","duplicate appends a uniquely named project")
 check(result.designs[0]==a and result.designs[1]==b and result.designs[2].entries==a.entries,"original projects and copied placement data remain intact")
 check(L.cost(result.designs[2].entries)==L.cost(a.entries),"copy preserves required construction cost")
 check(var_to_bytes(existing)==before and var_to_bytes(a)==source,"duplicate does not mutate callers")
 result.designs[2].entries[0].rotation=2
 check(a.entries[0].rotation==0 and result.designs[0].entries[0].rotation==0,"copied layout is deeply independent of original")
 var prior_copy:=design("Mur (2)")
 result=service.duplicate_saved([a,prior_copy,b],a)
 check(result.error==OK and result.copied_name=="Mur (3)" and result.designs[1]==prior_copy,"existing suffix is skipped without replacement")
 result=service.duplicate_saved([b,a,c],a)
 check(result.error==OK and result.index==3 and result.designs[0]==b and result.designs[2]==c,"external insertion and reorder are preserved")
 check(service.duplicate_saved([b],a).error==ERR_DOES_NOT_EXIST,"missing selected project cannot copy another index")
 check(service.duplicate_saved([design(a.name,1),b],a).error==ERR_DOES_NOT_EXIST,"changed selected content cannot copy stale memory")
 check(service.duplicate_saved([a,a],a).error==ERR_INVALID_DATA,"invalid duplicate collection is not repaired by overwriting")
 var bad:=a.duplicate(true);bad.entity_id=13
 check(service.duplicate_saved(existing,bad).error==ERR_INVALID_DATA,"world authority fields cannot enter copied snapshot")
 var long_name:=design("ą".repeat(64));result=service.duplicate_saved([long_name],long_name)
 check(result.error==OK and result.copied_name.length()==64 and L.valid_name(result.copied_name),"Unicode collision suffix respects existing name limit")
 var full:Array=[a]
 for i:int in range(L.MAX_DESIGNS-1):full.append(design("Projekt "+str(i)))
 var full_before:=var_to_bytes(full)
 check(service.duplicate_saved(full,a).error==ERR_OUT_OF_MEMORY and var_to_bytes(full)==full_before,"full library rejects whole copy without mutation")
 result=service.duplicate_saved(existing,a)
 check(L.decode(L.encode(result.designs)).get("designs")==result.designs,"copy remains portable version1 data")
 var scene:=F.create(self);current_scene=scene
 var world:=scene.get_node("VoxelWorldManager") as VoxelWorldManager;world.enable_controls=true
 scene.get_node("CameraBase").set_process(false);scene.get_node("CameraBase").set_physics_process(false)
 await process_frame;await process_frame
 var tool=scene.get_node("PlayerController/BlueprintLibraryTool")
 check(tool.get("duplicate_button")!=null,"library exposes Duplicate action")
 if tool.get("duplicate_button")==null:scene.queue_free();await process_frame;finish();return
 tool.designs=[a,b];tool.load_error=OK;tool.captured=c.entries.duplicate(true);tool._refresh();tool.names.select(0)
 check(L.write_file([b,a,c])==OK,"external file prepared after UI loaded")
 var world_before:=var_to_bytes(world.serialize());var next_id:=world._entity_registry.next_id
 tool._duplicate_design();var a2:=design("Mur (2)")
 check(L.read_file().get("designs")==[b,a,c,a2] and tool.designs==[b,a,c,a2] and tool.names.selected==3,"actual handler persists latest disk collection before selecting copy")
 check(tool.captured==c.entries,"separate captured layout survives duplication")
 tool.designs=[a,b];tool._refresh();tool.names.select(0);check(L.write_file([a,b])==OK,"write-error fixture prepared")
 var bytes:=FileAccess.get_file_as_bytes(L.PATH);raw(L.PATH+".tmp","test-owned copy recovery");tool._duplicate_design()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and FileAccess.get_file_as_string(L.PATH+".tmp")=="test-owned copy recovery" and tool.designs==[a,b],"failed write preserves library, recovery and memory")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH+".tmp"));tool._duplicate_design()
 check(L.read_file().get("designs")==[a,b,a2],"ordinary retry creates copy once")
 tool.designs=[a,b];tool._refresh();tool.names.select(0);var replacement:=design(a.name,1);check(L.write_file([replacement,b,c])==OK,"external replacement fixture")
 bytes=FileAccess.get_file_as_bytes(L.PATH);tool._duplicate_design()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and tool.designs==[replacement,b,c],"stale target refreshes list without copying obsolete content")
 tool.designs=[a,b];tool._refresh();tool.names.select(0);check(L.write_file(full)==OK,"full external library fixture")
 bytes=FileAccess.get_file_as_bytes(L.PATH);tool._duplicate_design()
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and tool.duplicate_button.disabled and tool.designs==full,"external capacity limit refreshes and disables copy")
 check(var_to_bytes(world.serialize())==world_before and world._entity_registry.next_id==next_id,"copying never changes world, inventory or entity IDs")
 tool.designs=[a,b];tool.load_error=OK;tool._refresh();tool.names.select(0);raw(L.PATH,"{preserved external corrupt library");bytes=FileAccess.get_file_as_bytes(L.PATH);tool._duplicate_design()
 check(tool.load_error!=OK and tool.duplicate_button.disabled and FileAccess.get_file_as_bytes(L.PATH)==bytes,"corrupt external collection disables copy without replacing bytes")
 scene.queue_free();await process_frame;await process_frame;finish()
