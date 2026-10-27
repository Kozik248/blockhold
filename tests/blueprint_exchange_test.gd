extends SceneTree
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const F=preload("res://tests/task_marker_fixture.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("_run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func finish()->void:
 print("%s: blueprint exchange (%d checks,%d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func _write(path:String,text:String)->void:
 var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(text);f.close()
func _run()->void:
 var available:bool=ResourceLoader.exists("res://scripts/system/blueprint_exchange.gd")
 check(available,"single-project import/export service exists")
 if not available:finish();return
 var X=load("res://scripts/system/blueprint_exchange.gd")
 var design:Dictionary={"name":"Brama żółwi", "entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.STONE),"rotation":0},{"cell":Vector3i.UP,"block":int(C.BlockType.STAIRS),"rotation":1}]}
 var source_bytes:PackedByteArray=var_to_bytes(design)
 var path:String="res://output/exchanged-design.json"
 check(X.write_file(design,path)==OK,"export selected design as versioned JSON")
 check(var_to_bytes(design)==source_bytes,"export does not alter source design")
 var imported:Dictionary=X.read_file(path)
 check(imported.error==OK and imported.get("design")==design,"read independent exported project with Unicode name and exact rotations")
 var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 check(parsed is Dictionary and parsed.size()==2 and parsed.designs.size()==1,"export contains only one design in existing versioned portable format")
 check(not FileAccess.get_file_as_string(path).contains("resource_id") and not FileAccess.get_file_as_string(path).contains("construction_id"),"project does not transport paid resources or world identities")
 check(X.read_file("res://output/nonexistent-design.json").error==ERR_FILE_NOT_FOUND,"missing import is an error rather than an empty library")
 _write("res://output/bad-design.json","{broken")
 check(X.read_file("res://output/bad-design.json").error!=OK,"malformed JSON rejected")
 var invalid:Dictionary=L.encode([design]);invalid.version=2
 _write("res://output/bad-design.json",JSON.stringify(invalid))
 check(X.read_file("res://output/bad-design.json").error!=OK,"unknown format version rejected")
 invalid=L.encode([design]);invalid.designs[0].entries[0].paid=true
 _write("res://output/bad-design.json",JSON.stringify(invalid))
 check(X.read_file("res://output/bad-design.json").error!=OK,"authority or material fields cannot be smuggled through entries")
 invalid=L.encode([design]);invalid.designs[0].entries[0].cell[0]=0.5
 _write("res://output/bad-design.json",JSON.stringify(invalid))
 check(X.read_file("res://output/bad-design.json").error!=OK,"fractional placement offsets rejected")
 invalid=L.encode([design]);invalid.designs[0].entries[1]=invalid.designs[0].entries[0].duplicate(true)
 _write("res://output/bad-design.json",JSON.stringify(invalid))
 check(X.read_file("res://output/bad-design.json").error!=OK,"overlapping footprints rejected")
 invalid=L.encode([design]);invalid.designs[0].entries[0].block=int(C.BlockType.DIRT)
 _write("res://output/bad-design.json",JSON.stringify(invalid))
 check(X.read_file("res://output/bad-design.json").error!=OK,"terrain cannot be imported as a constructible project")
 _write("res://output/bad-design.json",JSON.stringify(L.encode([])))
 check(X.read_file("res://output/bad-design.json").error!=OK,"empty exchange cannot silently succeed")
 var other:Dictionary=design.duplicate(true);other.name="Drugi"
 _write("res://output/bad-design.json",JSON.stringify(L.encode([design,other])))
 check(X.read_file("res://output/bad-design.json").error!=OK,"whole unrelated library cannot replace user collection through single-project import")
 _write("res://output/oversized-design.json"," ".repeat(L.MAX_BYTES+1))
 check(X.read_file("res://output/oversized-design.json").error!=OK,"byte limit checked before parsing")
 var existing:Array=[design.duplicate(true)];var before:PackedByteArray=var_to_bytes(existing)
 var merged:Dictionary=X.merge(existing,design)
 check(merged.error==OK and merged.designs.size()==2 and merged.imported_name==design.name+" (2)","name collision gets deterministic suffix without replacing existing project")
 check(var_to_bytes(existing)==before and var_to_bytes(design)==source_bytes,"merge preserves both caller objects")
 merged.designs[1].entries[0].rotation=3
 check(existing[0].entries[0].rotation==0 and design.entries[0].rotation==0,"merged data is deeply independent of callers")
 var long_design:Dictionary=design.duplicate(true);long_design.name="Ż".repeat(64)
 var long_merge:Dictionary=X.merge([long_design],long_design)
 check(long_merge.error==OK and L.valid_name(long_merge.imported_name) and long_merge.imported_name.length()==64,"collision suffix keeps maximum Unicode name valid")
 var full:Array=[]
 for i:int in range(L.MAX_DESIGNS):
  var item:Dictionary=design.duplicate(true);item.name="Projekt "+str(i);full.append(item)
 check(X.merge(full,design).error==ERR_OUT_OF_MEMORY and full.size()==L.MAX_DESIGNS,"full library rejects entire import with no partial mutation")
 check(X.merge([{"name":"invalid"}],design).error!=OK,"invalid existing collection cannot be repaired by overwriting it during merge")
 var corrupt_design:Dictionary=design.duplicate(true);corrupt_design.entries[0].rotation=4
 check(X.merge(existing,corrupt_design).error!=OK,"invalid imported project cannot enter library")
 _write("res://output/exchanged-design.json.tmp","recover me")
 var old_text:String=FileAccess.get_file_as_string(path)
 check(X.write_file(other,path)!=OK and FileAccess.get_file_as_string(path)==old_text and FileAccess.get_file_as_string(path+".tmp")=="recover me","existing sidecar and previous export survive unsuccessful write")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".tmp"))
 check(X.write_file(other,path)==OK and X.read_file(path).get("design")==other,"confirmed destination can atomically replace an earlier exported project")
 check(L.write_file(existing)==OK,"own library exists before export path protection")
 var library_bytes:PackedByteArray=FileAccess.get_file_as_bytes(L.PATH)
 check(X.write_file(other,L.PATH)!=OK and FileAccess.get_file_as_bytes(L.PATH)==library_bytes,"cannot overwrite active library by choosing its filename")
 check(X.write_file(other,ProjectSettings.globalize_path(L.PATH))!=OK and FileAccess.get_file_as_bytes(L.PATH)==library_bytes,"absolute path alias to library is protected")
 check(X.write_file(corrupt_design,path)!=OK and X.read_file(path).get("design")==other,"invalid export leaves existing destination intact")
 var scene:Node3D=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var world_bytes:PackedByteArray=var_to_bytes(world.serialize());var next_id:int=world._entity_registry.next_id
 check(X.read_file(path).error==OK and var_to_bytes(world.serialize())==world_bytes and world._entity_registry.next_id==next_id,"reading and merging project leaves live world and IDs untouched")
 var entries:Array=imported.design.entries
 check(world.place_blueprint_design(Vector3i(7,1,7),entries)==2,"imported layout is submitted through ordinary whole-project planning on another map")
 check(world.get_task_manager().tasks.size()>0 and world.blueprint_states.size()==2,"import creates ordinary unpaid construction work, not completed free structures")
 scene.free();finish()
