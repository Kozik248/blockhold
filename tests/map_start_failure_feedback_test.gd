extends SceneTree
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var validator:Variant=load("res://scripts/system/map_start_validator.gd");var found:bool=false
 for method:Dictionary in validator.get_script_method_list():
  if method.name=="failure_message":found=true
 check(found,"authored-map runtime failures explain concrete repair actions")
 if not found:finish();return
 var wood:String=validator.failure_message({"valid":false,"issues":["NO_WOOD_ACCESS"]})
 check(wood.contains("drzewo") and not wood.contains("NO_WOOD_ACCESS"),"inaccessible wood gives actionable wording without internal codes")
 var stone:String=validator.failure_message({"valid":false,"issues":["NO_STONE_ACCESS"]})
 check(stone.contains("kamienia") and not stone.contains("drzewo"),"missing stone is distinguished from wood access")
 var split:String=validator.failure_message({"valid":false,"issues":["DISCONNECTED_SPAWN"]})
 check(split.contains("Połącz") and split.contains("cywilów"),"separated starts request a traversable connection")
 var duplicate:String=validator.failure_message({"valid":false,"issues":["DUPLICATE_SPAWN"]})
 check(duplicate.contains("Rozsuń"),"overlapping starts have a different repair instruction")
 var count:String=validator.failure_message({"valid":false,"issues":["WORKER_COUNT","NO_WORKERS"]})
 check(count.count("cztery")==1,"equivalent count problems are deduplicated")
 var unsupported:String=validator.failure_message({"valid":false,"issues":["UNSUPPORTED_SPAWN","NO_START_NODE"]})
 check(unsupported.count("podpartym")==1,"equivalent support problems are deduplicated")
 var together:String=validator.failure_message({"valid":false,"issues":["NO_WOOD_ACCESS","DISCONNECTED_SPAWN","NO_STONE_ACCESS","NO_WOOD_ACCESS"]})
 check(together.count("drzewo")==1 and together.contains("Połącz") and together.contains("kamienia"),"every distinct repair is retained exactly once")
 check(validator.failure_message({"valid":true,"issues":[],"warnings":["NO_FIBER_ACCESS"]}).is_empty(),"nonblocking warning never becomes a start failure")
 check(validator.failure_message({"valid":false,"issues":["WORLD_BUSY"]}).contains("nawigacji"),"unfinished navigation has separate explanation")
 check(not validator.failure_message({"valid":false,"issues":["UNRECOGNIZED"]}).contains("UNRECOGNIZED"),"unknown technical details stay out of user-facing text")
 check(not validator.failure_message({"valid":false,"issues":[]}).is_empty(),"invalid empty report still gives a meaningful fallback")
 finish()
func finish()->void:
 print("%s: map start repair feedback (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
