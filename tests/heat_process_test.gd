extends SceneTree
const Heat = preload("res://scripts/economy/heat_process.gd")
var checks := 0
var failures := 0
func check(ok: bool,label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var profile := {"version":1,"units":2,"seconds_per_unit":1.0}
 var initial := Heat.create(profile)
 check(Heat.valid(initial) and Heat.remaining_fuel(initial) == 2 and not Heat.finished(initial),"new process needs two individually paid fuel objects")
 check(Heat.advance(initial,1000.0) == initial,"time alone never creates heat before paid fuel")
 check(Heat.begin_burn(initial,0).is_empty() and Heat.begin_burn(initial,Heat.MAX_ID).is_empty(),"invalid fuel IDs reject without progress")
 check(Heat.begin_burn(initial,true).is_empty() and Heat.begin_burn(initial,1.0).is_empty(),"boolean and coerced floating fuel identities reject")
 var first := Heat.begin_burn(initial,100)
 check(Heat.valid(first) and Heat.remaining_fuel(first) == 1 and first.burning_fuel_id == 100,"starting first burn records exact paid identity immediately")
 check(initial.spent_fuel_ids.is_empty() and Heat.begin_burn(first,101).is_empty(),"planning is immutable and cannot start a second concurrent unit")
 var halfway := Heat.advance(first,0.4)
 check(Heat.valid(halfway) and halfway.completed_units == 0 and is_equal_approx(halfway.burn_elapsed,0.4),"partial heat keeps precise finite progress")
 var loaded: Dictionary = bytes_to_var(var_to_bytes(halfway))
 check(Heat.valid_for_profile(loaded,profile) and loaded == halfway,"native value serialization restores the already paid in-flight unit")
 check(Heat.remaining_fuel(loaded) == 1 and Heat.begin_burn(loaded,100).is_empty(),"load never charges active fuel a second time")
 check(not Heat.disjoint_from(loaded,[4,100]) and Heat.disjoint_from(loaded,[4,101]),"spent fuel cannot also appear in live cargo or refundable escrow")
 check(Heat.advance(loaded,-0.1).is_empty() and Heat.advance(loaded,NAN).is_empty() and Heat.advance(loaded,INF).is_empty(),"invalid time cannot rewind or complete heat")
 var complete_first := Heat.advance(loaded,1000.0)
 check(Heat.valid(complete_first) and complete_first.completed_units == 1 and complete_first.burning_fuel_id == 0 and not Heat.finished(complete_first),"arbitrary excess delta only completes the one authorized paid unit")
 check(Heat.remaining_fuel(complete_first) == 1 and Heat.begin_burn(complete_first,100).is_empty(),"completed fuel never becomes refundable or reusable")
 var second := Heat.begin_burn(complete_first,101)
 check(Heat.valid(second) and Heat.remaining_fuel(second) == 0,"second distinct fuel is charged once")
 var complete := Heat.advance(second,1.0)
 check(Heat.valid(complete) and Heat.finished(complete) and complete.spent_fuel_ids == [100,101],"two separate paid fuel units finish exactly two heat units")
 check(Heat.advance(complete,10.0) == complete and Heat.begin_burn(complete,102).is_empty(),"finished process cannot burn extra fuel or duplicate progress")
 check(not Heat.valid_for_profile(halfway,{"version":1,"units":3,"seconds_per_unit":1.0}) and not Heat.valid_for_profile(halfway,{"version":1,"units":2,"seconds_per_unit":2.0}),"changed recipe requirements reject stale saved progress")
 for mutation: Array in [["version",true],["version",2],["units",0],["units",65],["units",2.5],["seconds_per_unit",0],["seconds_per_unit",INF],["seconds_per_unit",NAN],["seconds_per_unit",true],["seconds_per_unit",301.0]]:
  var bad := profile.duplicate(true)
  bad[mutation[0]] = mutation[1]
  check(not Heat.valid_profile(bad) and Heat.create(bad).is_empty(),"malformed processing profile rejects "+str(mutation))
 check(Heat.valid_profile({"version":1,"units":64,"seconds_per_unit":300.0}),"explicit finite capacity boundary is supported")
 for mutation: Array in [["version",true],["units",true],["completed_units",-1],["completed_units",3],["completed_units",0.5],["burning_fuel_id",true],["burning_fuel_id",-1],["burn_elapsed",-0.1],["burn_elapsed",1.0],["burn_elapsed",INF],["burn_elapsed",NAN],["spent_fuel_ids",[100,100]],["spent_fuel_ids",[0]],["spent_fuel_ids",[Heat.MAX_ID]],["spent_fuel_ids",[true]],["spent_fuel_ids",[]]]:
  var bad := halfway.duplicate(true)
  bad[mutation[0]] = mutation[1]
  check(not Heat.valid(bad),"malformed saved processing rejects "+str(mutation))
 var bad := halfway.duplicate(true)
 bad.extra = true
 check(not Heat.valid(bad),"undeclared save fields reject")
 bad = halfway.duplicate(true)
 bad.burning_fuel_id = 101
 check(not Heat.valid(bad),"active fuel must be the most recently spent receipt")
 bad = initial.duplicate(true)
 bad.burn_elapsed = 0.2
 check(not Heat.valid(bad),"a process cannot retain unowned residual heat time")
 check(first.burn_elapsed == 0.0 and loaded == halfway,"advancing never mutates source or deserialized state")
 print("%s: persistent heat accounting (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
