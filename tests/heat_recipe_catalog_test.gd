extends SceneTree
const Fixture = preload("res://tests/heat_recipe_fixture.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Heat = preload("res://scripts/economy/heat_process.gd")
const Intent = preload("res://scripts/ai/task_intent.gd")
const Policy = preload("res://scripts/economy/production_policy.gd")
var checks := 0
var failures := 0
func check(ok: bool,label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 var data := Fixture.data()
 check(E.valid(data) and Fixture.install(),"heat processing installs beside untouched default work recipes")
 var profile := C.craft_heat_profile(Fixture.STATION,"test.heat_iron")
 check(profile == {"version":1,"units":2,"seconds_per_unit":0.6} and C.craft_work_units(Fixture.STATION,"test.heat_iron") == 0,"heat is separate from manual contact work")
 check(C.craft_inputs(Fixture.STATION,"test.heat_iron").size() == 12 and C.craft_inputs(Fixture.STATION,"test.heat_glass").size() == 15,"normal dependency planning includes all ten cold inputs and two/five real fuel inputs")
 check(C.craft_heat_fuel(Fixture.STATION,"test.heat_iron") == 32 and is_equal_approx(C.craft_seconds(Fixture.STATION,"test.heat_iron"),1.2),"fuel identity and authored fixture time stay explicit")
 check(C.craft_work_text(Fixture.STATION,"test.heat_iron").contains("Ciepło: 2"),"native chooser labels heat without calling it hammer work")
 check(C.craft_work_units(C.BlockType.LOOM,"loom.fabric") == 10 and C.craft_seconds(C.BlockType.FORGE) == 2.0,"existing work-unit and legacy time recipes remain unchanged")
 for field: String in ["kind","fuel_resource","units","seconds_per_unit"]:
  var bad := data.duplicate(true)
  bad.recipes[-1].processing.erase(field)
  check(not E.valid(bad),"missing heat profile field rejects "+field)
 for mutation: Array in [["kind","work"],["fuel_resource","unknown"],["units",0],["units",true],["units",4],["seconds_per_unit",NAN],["seconds_per_unit",true]]:
  var bad := data.duplicate(true)
  bad.recipes[-1].processing[mutation[0]] = mutation[1]
  check(not E.valid(bad),"invalid heat profile cannot silently reprice fuel "+str(mutation))
 var bad := data.duplicate(true)
 bad.recipes[-1].inputs = [{"resource":"test_fuel","quantity":5}]
 check(not E.valid(bad),"fuel-only process rejects unsupported zero-cold-input workflow")
 bad = data.duplicate(true)
 bad.recipes[-1].inputs.append({"resource":"test_fuel","quantity":5})
 check(not E.valid(bad),"duplicate fuel ingredient rejects")
 var heat := Heat.begin_burn(Heat.create(profile),100)
 var task := {"intent_id":10,"type":4,"intent_target_id":11,"target_cell":Vector3i(8,1,8),"intent_material":0,"intent_active":true,"intent_priority":0,"recipe_key":"test.heat_iron","heat_state":heat}
 var record := Intent.snapshot(task)
 check(record.version == 4 and record.work_seconds == 0.0 and Intent.valid(record),"durable heat recipe uses explicit strict version4 snapshot")
 check(record.heat_state == heat and not record.has("work_units"),"heat snapshot never disguises burned fuel as manual work units")
 record.heat_state.spent_fuel_ids.append(101)
 check(not Intent.valid(record) and task.heat_state.spent_fuel_ids == [100],"returned snapshot is isolated and tampered receipt count rejects")
 var policy := Policy.create(Vector3i(8,1,8),11,Policy.Mode.TARGET,1,true,"test.heat_iron")
 policy.version = 4
 policy.heat_state = heat
 check(Policy.valid(policy),"target/continuous policy can preserve exact paid heat progress")
 policy.work_seconds = 1.0
 check(not Policy.valid(policy),"policy cannot combine conflicting time and fuel progress")
 E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
 C.reload_defaults()
 print("%s: heat recipe catalog (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
