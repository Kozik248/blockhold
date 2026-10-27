extends SceneTree
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const PATH="res://output/recovery-library.json"
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func raw(path:String,text:String)->void:
 var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(text);f.close()
func design(caption:String)->Dictionary:return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.LARGE_BLOCK),"rotation":0}]}
func _initialize()->void:call_deferred("_run")
func _run()->void:
 var old:Array=[design("Stary")];var fresh:Array=[design("Nowy")]
 check(L.write_file(old,PATH)==OK,"existing library created")
 var original:=FileAccess.get_file_as_bytes(PATH)
 var recovery:=JSON.stringify(L.encode(old))+" ";raw(PATH+".tmp",recovery)
 check(L.write_file(fresh,PATH)==ERR_ALREADY_EXISTS,"existing recovery sidecar refuses replacement")
 check(FileAccess.get_file_as_bytes(PATH)==original,"previous library exact bytes survive blocked replacement")
 check(FileAccess.get_file_as_string(PATH+".tmp")==recovery,"existing recovery sidecar exact bytes survive blocked replacement")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH));raw(PATH+".tmp",recovery)
 check(L.write_file(fresh,PATH)==ERR_ALREADY_EXISTS,"fresh library also preserves preexisting recovery sidecar")
 check(not FileAccess.file_exists(PATH),"blocked new write does not create destination")
 check(FileAccess.get_file_as_string(PATH+".tmp")==recovery,"new library cannot consume recovery bytes")
 raw(PATH+".tmp","{partial-recovery")
 check(L.write_file(fresh,PATH)==ERR_ALREADY_EXISTS and FileAccess.get_file_as_string(PATH+".tmp")=="{partial-recovery","incomplete recovery bytes are preserved too")
 check(L.write_file([{"invalid":true}],PATH)==ERR_INVALID_DATA and FileAccess.get_file_as_string(PATH+".tmp")=="{partial-recovery","invalid requested data cannot alter recovery bytes")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH+".tmp"))
 check(L.write_file(fresh,PATH)==OK and L.read_file(PATH).get("designs")==fresh,"explicitly removed test recovery permits ordinary retry")
 check(not FileAccess.file_exists(PATH+".tmp"),"successful rename leaves no sidecar")
 var unicode:Array=[design("Wieża żółta")]
 check(L.write_file(unicode,PATH)==OK and L.read_file(PATH).get("designs")==unicode,"ordinary Unicode replacement still works")
 print("%s: library recovery (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
