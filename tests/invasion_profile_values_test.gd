extends SceneTree
const Session=preload("res://scripts/system/game_session.gd")
const Wave=preload("res://scripts/combat/wave_director.gd")
const Rules=preload("res://scripts/system/mode_rules.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
 return ok
func finish() -> void:
 print("%s: registered invasion profile values (%d checks,%d failures)."%["PASS"if failures==0 else"FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 var training:Dictionary={"version":3,"rules_version":3,"mode":Rules.Mode.INVASION,"seed":42,"elapsed_seconds":0.0,"status":Session.Status.RUNNING,"rule_profile":"training.v1"}
 if not check(Session.valid(training),"registered training profile session3 validates before new option is implemented"):finish();return
 var session=Session.new();session.call("start",Rules.Mode.INVASION,42,"training.v1")
 check(session.serialize()==training and session.uses_waves(),"selected training starts exact seven-field session and enables waves")
 var values:Dictionary=session.call("invasion_profile")
 check(values.preparation==900.0 and values.break_seconds==90.0 and values.wave_counts==[1,2,3],"authored training profile resolves only registered timing and counts")
 values.wave_counts[0]=99
 check(session.call("invasion_profile").wave_counts==[1,2,3],"caller cannot mutate registry through returned values")
 for invalid:Variant in ["unknown.v1",true,1,""]:
  var corrupt:Dictionary=training.duplicate(true);corrupt.rule_profile=invalid
  check(not Session.valid(corrupt),"session rejects unknown or wrong-type profile "+str(invalid))
 var sandbox:Dictionary=training.duplicate(true);sandbox.mode=Rules.Mode.SANDBOX
 check(not Session.valid(sandbox),"profiled wave session cannot masquerade as Sandbox")
 var no_profile:Dictionary=training.duplicate(true);no_profile.erase("rule_profile")
 check(not Session.valid(no_profile),"new session version requires explicit registered profile")
 session.start(Rules.Mode.INVASION,42)
 var standard:Dictionary=session.serialize()
 check(standard.size()==6 and standard.version==2 and standard.rules_version==2 and not standard.has("rule_profile"),"old two-argument start keeps standard six-field v2 serialization unchanged")
 var extra:Dictionary=standard.duplicate(true);extra.rule_profile="training.v1"
 check(not Session.valid(extra),"old version cannot smuggle a new profile field")
 session.restore(training);session.restore(standard)
 check(session.get("rule_profile")=="standard.v1" and session.serialize()==standard,"loading old standard state clears prior training selection")
 var old:Dictionary=standard.duplicate(true);old.version=1;old.rules_version=1
 session.restore(training);session.restore(old)
 check(not session.uses_waves() and session.get("rule_profile")=="standard.v1" and session.serialize()==old,"legacy v1 timer session remains unchanged after training load")
 session.call("start",Rules.Mode.SANDBOX,42,"training.v1")
 check(session.serialize().version==2 and session.get("rule_profile")=="standard.v1","Sandbox normalizes selected wave profile to unchanged standard session")
 var director=Wave.new();director.call("start","training.v1")
 var initial:Dictionary=director.serialize()
 check(initial.version==2 and initial.size()==10 and initial.rule_profile=="training.v1" and initial.remaining==900.0 and Wave.valid(initial),"training director records profile separately from legacy standard9fields")
 var corrupt:Dictionary=initial.duplicate(true);corrupt.rule_profile="unknown.v1"
 check(not Wave.valid(corrupt),"director rejects an unknown profile")
 corrupt=initial.duplicate(true);corrupt.erase("rule_profile")
 check(not Wave.valid(corrupt),"new director version cannot omit profile")
 var clone=Wave.new();clone.restore(initial)
 check(clone.serialize()==initial,"profiled preparation roundtrips exactly")
 var alloc:Dictionary={"next":1}
 var spawn:Callable=func() -> int:
  var id:int=alloc.next;alloc.next+=1;return id
 director.advance(899.0,spawn)
 check(director.phase==Wave.Phase.PREPARATION and director.remaining==1.0 and director.total_spawned==0,"profiled preparation advances ordinary game time without premature spawns")
 director.advance(1.0,spawn)
 check(director.phase==Wave.Phase.SPAWNING and director.total_spawned==0,"boundary changes phase without catch-up spawn burst")
 for number:int in range(1,4):
  if number>1:director.advance(90.0,spawn)
  var count:int=number
  for index:int in range(count):director.advance(0.016 if index==0 else 5.0,spawn)
  check(director.phase==Wave.Phase.CLEARING and director.issued==count and director.active_ids.size()==count,"registered training wave has exact issued population "+str(number))
  var dto:Dictionary=director.serialize();check(Wave.valid(dto),"partially issued training receipts validate "+str(number))
  clone.restore(dto);check(clone.serialize()==dto,"active training receipts roundtrip "+str(number))
  for id:int in director.active_ids.duplicate():director.enemy_removed(id,true)
  director.advance(0.016,spawn)
  check(director.completed_waves==number and director.remaining==(0.0 if number==3 else 90.0),"training result uses own90s breaks "+str(number))
 check(director.phase==Wave.Phase.VICTORY and director.total_spawned==6 and director.total_defeated==6 and Wave.valid(director.serialize()),"unit phase machine completes only six registered training receipts")
 director.start()
 check(director.serialize().version==1 and director.serialize().size()==9 and director.remaining==300.0 and not director.serialize().has("rule_profile"),"default director preserves exact old standard shape and300s")
 director.restore(initial);var original:Dictionary=Wave.new().serialize();director.restore(original)
 check(director.get("rule_profile")=="standard.v1" and director.serialize()==original,"legacy director load clears prior training profile")
 finish()
