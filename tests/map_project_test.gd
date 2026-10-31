extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Draft=preload("res://scripts/system/map_draft.gd")
const Terrain=preload("res://scripts/system/terrain_document.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var path:String="res://scripts/system/map_project.gd"
 check(ResourceLoader.exists(path),"portable full authoring project file service exists")
 if not ResourceLoader.exists(path):finish();return
 var service:Script=load(path)
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);raw[0]=1;raw[Grid.VOLUME-1]=225
 var definition:Dictionary=Draft.blank_definition();definition.title="Mapa – Łódź 🌲";definition.trees=[[50,20,50]]
 var data:Dictionary=service.make(raw,definition)
 check(data.get("format")=="blockhold.map-project" and data.get("version")==1 and data.size()==4,"project has distinct strict format/version and terrain plus metadata")
 var decoded:Dictionary=service.decode(data)
 check(decoded.error==OK and decoded.terrain==raw and decoded.definition==definition,"unfinished marker project roundtrips exact terrain and Unicode metadata")
 check(decoded.definition.crystal==null and decoded.definition.spawns==[null,null,null,null],"unfinished positions are preserved instead of invented")
 decoded.terrain[0]=3;decoded.definition.trees[0][0]=1
 check(service.decode(data).terrain==raw and service.decode(data).definition==definition,"decoded project owns independent terrain and metadata copies")
 for field:String in ["format","version","terrain","definition"]:
  var bad:Dictionary=data.duplicate(true);bad.erase(field)
  check(service.decode(bad).error!=OK,"every project envelope field is required")
 for pair:Array in [["format","blockhold.save"],["version",true],["version",2],["terrain",{}],["definition",{}],["workers",[]],["inventory",{}],["script","evil"]]:
  var bad:Dictionary=data.duplicate(true);bad[pair[0]]=pair[1]
  check(service.decode(bad).error!=OK,"incompatible project or runtime authority is rejected")
 for pair:Array in [["title",true],["title","a".repeat(65)],["spawns",[null,null]],["crystal",[4294967348,20,52]],["trees",[[true,20,50]]],["workers",[]]]:
  var bad:Dictionary=data.duplicate(true);bad.definition[pair[0]]=pair[1]
  check(service.decode(bad).error!=OK,"malformed unfinished metadata cannot enter project")
 var bad:Dictionary=data.duplicate(true);bad.terrain.sha256="f".repeat(64)
 check(service.decode(bad).error!=OK,"terrain checksum remains validated inside full project")
 var invalid:PackedByteArray=raw.duplicate();invalid[0]=10
 check(service.make(invalid,definition).is_empty(),"station bytes cannot enter portable authoring project")
 var folder:String=ProjectSettings.globalize_path("res://output/map-project-fixtures");DirAccess.make_dir_recursive_absolute(folder)
 var target:String=folder+"/project.json"
 var written:Error=service.write_file(raw,definition,target)
 var loaded:Dictionary=service.read_file(target)
 print("PROJECT_DISK_DIAGNOSTIC write=",written," read=",loaded.get("error")," reason=",loaded.get("reason")," metadata_equal=",loaded.get("definition")==definition," terrain_equal=",loaded.get("terrain")==raw)
 print("PROJECT_METADATA loaded=",loaded.get("definition")," original=",definition)
 check(written==OK and loaded.get("definition")==definition and loaded.get("terrain")==raw,"real project file preserves full terrain and unfinished markers")
 var coordinates:Dictionary=definition.duplicate(true);coordinates.crystal=[2,3,4];coordinates.enemy_spawn=[5,6,7];coordinates.spawns[0]=[8,9,10];coordinates.anchors=[[4,0,4]];coordinates.fiber_plants=[[2,0,2]]
 var parsed:Dictionary=service.decode(JSON.parse_string(JSON.stringify(service.make(raw,coordinates))))
 check(parsed.error==OK and parsed.definition==coordinates,"all marker categories regain canonical integer coordinates after real JSON serialization")
 check(typeof(parsed.definition.crystal[0])==TYPE_INT and typeof(parsed.definition.spawns[0][0])==TYPE_INT and typeof(parsed.definition.trees[0][0])==TYPE_INT,"project decoder returns integer marker cells rather than JSON floating values")
 var original:String=FileAccess.get_file_as_string(target);var recovery:=FileAccess.open(target+".tmp",FileAccess.WRITE);recovery.store_string("retain recovery");recovery.close()
 check(service.write_file(raw,definition,target)==ERR_ALREADY_EXISTS and FileAccess.get_file_as_string(target)==original and FileAccess.get_file_as_string(target+".tmp")=="retain recovery","project writer preserves existing target and recovery sidecar")
 DirAccess.make_dir_recursive_absolute(folder+"/directory.json.tmp")
 check(service.write_file(raw,definition,folder+"/directory.json")==ERR_ALREADY_EXISTS,"recovery directory is never overwritten")
 check(service.write_file(raw,definition,"user://project.json")==ERR_UNAUTHORIZED,"project writer cannot overwrite active user profile")
 check(service.write_file(raw,definition,folder+"/wrong.txt")==ERR_INVALID_DATA,"project export requires json extension")
 check(Terrain.write_file(raw,folder+"/legacy-terrain.json")==OK,"actual previous terrain-only file prepared")
 var legacy:Dictionary=service.read_file(folder+"/legacy-terrain.json")
 check(legacy.error==OK and legacy.terrain==raw and legacy.definition==Draft.blank_definition() and legacy.get("legacy",false),"previous terrain-only files import with explicit blank metadata")
 var file:=FileAccess.open(folder+"/bad.json",FileAccess.WRITE);file.store_string("{bad");file.close()
 check(service.read_file(folder+"/bad.json").error!=OK,"malformed project JSON is an ordinary import failure")
 file=FileAccess.open(folder+"/large.json",FileAccess.WRITE);file.store_string(" ".repeat(3145729));file.close()
 check(service.read_file(folder+"/large.json").error!=OK,"project input is bounded before JSON parsing")
 check(service.read_file(folder+"/missing.json").error==ERR_FILE_NOT_FOUND,"missing project is reported without mutation")
 finish()
func finish()->void:
 print("%s: portable map project (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
