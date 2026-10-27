extends SceneTree
const Layouts=preload("res://scripts/world/world_map_layout.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func finish()->void:
 print("%s: portable generated map preset (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func _initialize()->void:
 var path:="res://scripts/system/map_preset.gd"
 check(FileAccess.file_exists(path),"versioned generated-map preset service exists")
 if failures>0:finish();return
 var service=load(path)
 for layout:String in Layouts.IDS:
  for seed:int in [1,12345,2147483647]:
   var p:Dictionary=service.make(seed,layout)
   check(service.decode(p).error==OK and p.seed==seed and p.layout==layout,"all supported layouts and seed boundaries are portable")
   var parser:=JSON.new();check(parser.parse(JSON.stringify(p))==OK and service.decode(parser.data).preset==p,"real JSON numeric representation roundtrips")
 var valid:Dictionary=service.make(12345,Layouts.SIEGE)
 var before:=var_to_bytes(valid)
 check(service.decode(valid).error==OK and var_to_bytes(valid)==before,"decode does not mutate input")
 for seed:Variant in [true,false,0,-1,2147483648,1.5,NAN,INF,"12345",null]:check(service.make(seed,Layouts.SINGLE).is_empty(),"noninteger/invalid seed rejected")
 for layout:Variant in [null,7,"","siege.v2","res://main.tscn"]:check(service.make(1,layout).is_empty(),"unregistered layout cannot load arbitrary resource")
 for key:String in ["format","version","generator","seed","layout"]:
  var missing:=valid.duplicate(true);missing.erase(key);check(service.decode(missing).error==ERR_INVALID_DATA,"missing field rejected: "+key)
 for pair:Array in [["version",true],["version",2],["generator","other"],["format","save"],["seed",false],["layout","unknown"]]:
  var changed:=valid.duplicate(true);changed[pair[0]]=pair[1];check(service.decode(changed).error==ERR_INVALID_DATA,"unknown format/version/seed/layout rejected")
 for field:String in ["entities","inventory","voxels","mode","script"]:
  var extra:=valid.duplicate(true);extra[field]=[];check(service.decode(extra).error==ERR_INVALID_DATA,"map preset imports no gameplay authority: "+field)
 var folder:=ProjectSettings.globalize_path("res://output/map-preset-fixtures");DirAccess.make_dir_recursive_absolute(folder)
 var file_path:=folder+"/map.json"
 check(service.write_file(valid,file_path)==OK,"valid preset writes to isolated explicit JSON path")
 check(service.read_file(file_path).preset==valid,"disk roundtrip preserves exact generated map identity")
 var original:=FileAccess.get_file_as_bytes(file_path)
 var temp:=FileAccess.open(file_path+".tmp",FileAccess.WRITE);temp.store_string("recovery");temp.close()
 check(service.write_file(service.make(1,Layouts.SINGLE),file_path)==ERR_ALREADY_EXISTS and FileAccess.get_file_as_bytes(file_path)==original and FileAccess.get_file_as_string(file_path+".tmp")=="recovery","existing recovery bytes and map survive failed export")
 check(DirAccess.remove_absolute(file_path+".tmp")==OK and service.write_file(service.make(1,Layouts.SINGLE),file_path)==OK,"retry after removing only owned recovery fixture succeeds")
 check(service.write_file(valid,"user://blueprint-library.json")==ERR_UNAUTHORIZED,"active user-data cannot be overwritten by map export")
 check(service.write_file(valid,folder+"/map.txt")==ERR_INVALID_DATA,"wrong file extension rejected")
 var file:=FileAccess.open(file_path,FileAccess.WRITE);file.store_string("{broken");file.close()
 check(service.read_file(file_path).error==ERR_INVALID_DATA,"malformed JSON rejected quietly")
 file=FileAccess.open(file_path,FileAccess.WRITE);file.store_string(" ".repeat(service.MAX_BYTES+1));file.close()
 check(service.read_file(file_path).error==ERR_INVALID_DATA,"oversized file rejected before parsing")
 check(service.read_file(folder+"/missing.json").error==ERR_FILE_NOT_FOUND,"missing preset is not an empty map")
 finish()
