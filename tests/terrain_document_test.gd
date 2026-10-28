extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func sha(data:PackedByteArray)->String:
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(data);return hash.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func run()->void:
 var path:String="res://scripts/system/terrain_document.gd"
 check(ResourceLoader.exists(path),"versioned full terrain draft document service exists")
 if not ResourceLoader.exists(path):finish();return
 var service:Script=load(path)
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME);raw[0]=1;raw[127]=2;raw[Grid.VOLUME-1]=225
 var data:Dictionary=service.make(raw)
 check(data.get("format")=="blockhold.terrain-draft" and data.get("version")==1 and data.get("dimensions")==[128,64,128] and data.get("encoding")=="base64","document names actual terrain dimensions and version separately from game saves")
 check(data.get("sha256")==sha(raw),"document fingerprints exact raw terrain bytes")
 var result:Dictionary=service.decode(data)
 check(result.error==OK and result.voxels==raw,"full terrain roundtrip preserves remote and boundary voxels")
 result.voxels[0]=3
 check(service.decode(data).voxels==raw,"decoded terrain does not share caller mutation")
 for field:String in ["format","version","dimensions","encoding","voxels","sha256"]:
  var invalid:Dictionary=data.duplicate(true);invalid.erase(field)
  check(service.decode(invalid).error!=OK,"every required document field is validated")
 for pair:Array in [["format","blockhold.save"],["version",2],["version",true],["dimensions",[64,64,64]],["encoding","object"],["voxels","not base64"],["sha256","f".repeat(64)]]:
  var invalid:Dictionary=data.duplicate(true);invalid[pair[0]]=pair[1]
  check(service.decode(invalid).error!=OK,"incompatible or corrupt document is rejected")
 for field:String in ["workers","inventory","script"]:
  var invalid:Dictionary=data.duplicate(true);invalid[field]=[]
  check(service.decode(invalid).error!=OK,"unexpected runtime authority cannot enter terrain document")
 var bad:PackedByteArray=raw.duplicate();bad[0]=10
 var invalid:Dictionary=data.duplicate(true);invalid.voxels=Marshalls.raw_to_base64(bad);invalid.sha256=sha(bad)
 check(service.make(bad).is_empty() and service.decode(invalid).error!=OK,"valid hash cannot authorize station bytes inside terrain-only document")
 check(service.make(PackedByteArray([1,2])).is_empty(),"short terrain buffer cannot be exported")
 var folder:String=ProjectSettings.globalize_path("res://output/terrain-document-fixtures");DirAccess.make_dir_recursive_absolute(folder)
 var target:String=folder+"/terrain.json"
 check(service.write_file(raw,target)==OK and service.read_file(target).voxels==raw,"actual disk document preserves all terrain bytes")
 var original:String=FileAccess.get_file_as_string(target)
 var recovery:=FileAccess.open(target+".tmp",FileAccess.WRITE);recovery.store_string("preserve recovery");recovery.close()
 check(service.write_file(raw,target)==ERR_ALREADY_EXISTS and FileAccess.get_file_as_string(target)==original and FileAccess.get_file_as_string(target+".tmp")=="preserve recovery","existing recovery and valid document survive refused overwrite")
 check(service.write_file(raw,"user://terrain-document.json")==ERR_UNAUTHORIZED,"document writer cannot overwrite active user profile")
 var malformed:String=folder+"/bad.json";var file:=FileAccess.open(malformed,FileAccess.WRITE);file.store_string("{bad");file.close()
 check(service.read_file(malformed).error!=OK,"malformed JSON is a normal import failure")
 file=FileAccess.open(malformed,FileAccess.WRITE);file.store_string(" ".repeat(2097153));file.close()
 check(service.read_file(malformed).error!=OK,"oversized draft is bounded before decoding")
 check(service.read_file(folder+"/missing.json").error==ERR_FILE_NOT_FOUND,"missing terrain file is reported without modifying draft")
 var directory_target:String=folder+"/directory.json"
 DirAccess.make_dir_recursive_absolute(directory_target+".tmp")
 check(service.write_file(raw,directory_target)==ERR_ALREADY_EXISTS and DirAccess.dir_exists_absolute(directory_target+".tmp"),"recovery directory is preserved as an occupied sidecar")
 check(service.write_file(raw,folder+"/wrong.txt")==ERR_INVALID_DATA and not FileAccess.file_exists(folder+"/wrong.txt.tmp"),"wrong extension creates no sidecar")
 check(service.write_file(raw,folder+"/missing-parent/terrain.json")!=OK,"missing parent directory is an ordinary write failure")
 var profile_path:String=ProjectSettings.globalize_path("user://")+"child/../terrain.json"
 check(service.write_file(raw,profile_path)==ERR_UNAUTHORIZED,"normalized profile child traversal cannot bypass profile protection")
 if OS.has_feature("windows"):
  check(service.write_file(raw,profile_path.to_upper())==ERR_UNAUTHORIZED,"Windows case folding protects the active profile")
 for dimension:Variant in [true,"128",128.5]:
  invalid=data.duplicate(true);invalid.dimensions[0]=dimension
  check(service.decode(invalid).error!=OK,"dimension type and exact size are required")
 invalid=data.duplicate(true);invalid.voxels=data.voxels.substr(0,data.voxels.length()-1)+"A"
 check(service.decode(invalid).error!=OK,"same-length malformed padding cannot decode as terrain")
 invalid=data.duplicate(true);invalid.sha256=sha(raw).to_upper()
 check(service.decode(invalid).error!=OK,"digest encoding is canonical lowercase")
 check(service.decode([]).error!=OK and service.decode(null).error!=OK,"non-object documents fail normally")
 finish()
func finish()->void:
 print("%s: full terrain draft document (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
