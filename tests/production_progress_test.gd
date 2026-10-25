extends SceneTree
const Heat = preload("res://scripts/economy/heat_process.gd")
const Progress = preload("res://scripts/economy/production_progress.gd")
var checks := 0
var failures := 0
func check(ok:bool,message:String) -> void:
 checks += 1
 if not ok:failures += 1;printerr("FAIL: "+message)
func _initialize() -> void:
 var state := Heat.create({"version":1,"units":2,"seconds_per_unit":2.0})
 var burning := Heat.advance(Heat.begin_burn(state,101),1.0)
 var before := burning.duplicate(true)
 for iteration in range(100):Progress.describe({"heat_state":burning})
 check(burning == before,"presentation cannot burn, complete or modify an actual paid ledger")
 var text := Progress.describe({"heat_state":burning})
 check(text.short.contains("0/2") and text.short.contains("50%") and text.detail.contains("Zużyte paliwo: 1"),"half-burn distinguishes completed heat from already consumed fuel")
 var almost := Heat.advance(Heat.begin_burn(state,101),1.99999)
 check(Progress.describe({"heat_state":almost}).short.contains("99%"),"unfinished burn never reports a prematurely complete100percent stage")
 var once := Heat.advance(Heat.begin_burn(state,101),2.0)
 var twice := Heat.advance(Heat.begin_burn(once,102),2.0)
 text = Progress.describe({"heat_state":twice})
 check(text.short.contains("2/2") and not text.short.contains("%") and text.detail.contains("Zużyte paliwo: 2"),"finished ledger counts both paid units without a fictional active burn")
 for invalid:Variant in [null,{},true,{"version":1}]:check(Progress.describe({"heat_state":invalid}).short.is_empty(),"malformed or absent state creates no invented progress")
 for kind in range(4):
  text = Progress.describe({"heat_state":burning,"heat_dependency":{"kind":kind}})
  check(text.dependent and not text.detail.is_empty() and not text.detail.contains("101"),"each automatic demand has human guidance without exposing resource identity")
 check(Progress.describe({"policy":{"heat_state":burning,"active":false}}).short == Progress.describe({"heat_state":burning}).short,"paused policy without a live derived job retains exact paid progress")
 check(not Progress.describe({"heat_state":burning}).dependent,"manual production retains ordinary controls")
 print("%s: production progress model (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
