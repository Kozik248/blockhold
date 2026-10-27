extends SceneTree
const P=preload("res://scripts/system/map_preset.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:
 var valid:Dictionary=P.make(12345,"siege.v1")
 check(P.decode(valid).error==OK,"supported map remains valid")
 for data:Variant in [null,[],1,"map"]:check(P.decode(data).get("reason")=="SCHEMA","non-object input has explicit schema reason")
 for field:String in ["format","version","generator","seed","layout"]:
  var missing:=valid.duplicate(true);missing.erase(field);var result:Dictionary=P.decode(missing)
  check(result.error==ERR_INVALID_DATA and result.get("reason")=="FIELD_MISSING" and result.get("field")==field,"missing required field has a distinct stable diagnostic")
 for field:String in ["entities","inventory","script"]:
  var extra:=valid.duplicate(true);extra[field]=[];var result:Dictionary=P.decode(extra)
  check(result.error==ERR_INVALID_DATA and result.get("reason")=="FIELD_UNEXPECTED","unexpected authority field has a distinct stable diagnostic")
 for item:Array in [["format","wrong","FORMAT"],["version",2,"VERSION"],["version",true,"VERSION"],["generator","other.v2","GENERATOR"],["seed",0,"SEED"],["seed",true,"SEED"],["seed",1.5,"SEED"],["layout","other","LAYOUT"]]:
  var invalid:=valid.duplicate(true);invalid[item[0]]=item[1];var result:Dictionary=P.decode(invalid)
  check(result.error==ERR_INVALID_DATA and result.get("reason")==item[2],"specific format/version/generator/seed/layout reason remains machine readable")
 var folder:String=ProjectSettings.globalize_path("res://output/reason-fixtures");DirAccess.make_dir_recursive_absolute(folder)
 check(P.read_file(folder+"/missing.json").get("reason")=="NOT_FOUND","missing file differs from malformed JSON")
 var path:String=folder+"/bad.json";var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string("{bad");file.close()
 check(P.read_file(path).get("reason")=="JSON","malformed JSON has explicit reason")
 file=FileAccess.open(path,FileAccess.WRITE);file.store_string(" ".repeat(P.MAX_BYTES+1));file.close()
 check(P.read_file(path).get("reason")=="TOO_LARGE","oversized file differs from JSON syntax error")
 check(P.write_file(valid,folder+"/valid.json")==OK and P.read_file(folder+"/valid.json").preset==valid,"specific diagnostics preserve real successful roundtrip")
 print("%s: generated map preset reasons (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
