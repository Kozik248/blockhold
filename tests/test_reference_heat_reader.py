import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_heat as H

def rows(ops,values=None,signatures=None,branches=None):
 data=[{"op":op,"value":None,"offset":10+i*7} for i,op in enumerate(ops.split())]
 for i,v in (values or {}).items():data[i]["value"]=v
 for i,v in (signatures or {}).items():data[i]["signature"]=v
 for i,j in (branches or {}).items():data[i]["value"]=data[j]["offset"]
 return data

def samples():
 return {
 "heat":(H.heat_from,rows("ldarg.0 ldarg.1 ldsfld call brfalse ldarg.0 dup ldfld ldc.i4.1 sub stfld ldc.i4.1 ret ldc.i4.0 ret",{2:"Brix.Game.AI.Adjectif::orangeCrystal",3:"Brix.Game.Components.Recipe::ConsumeFrom",7:"Brix.Game.Components.Recipe::heat",10:"Brix.Game.Components.Recipe::heat"},{3:"20020212ad0812ab10"},{4:13})),
 "consume":(H.consume_from,rows("ldarg.1 ldarg.2 ldloca.s callvirt brfalse ldloc.0 call ldc.i4.1 ret ldc.i4.0 ret",{2:0,3:"Brix.Game.Semantique.Recepteur::FirstObjectOf",6:"Brix.Game.Components.Recipe::ReleaseAndTryUnspawn"},{3:"20020212ab10101281d9",6:"0001011281d9"},{4:9})),
 "needs":(H.needs_heat,rows("ldarg.0 ldfld ldc.i4.0 cgt ret",{1:"Brix.Game.Components.Recipe::heat"})),
 "duration":(H.burn_duration,rows("ldarg.0 call callvirt ret",{1:"Brix.Game.Rules.GeneralRules::get_BrimstoneBurnTimeMs",2:"Brix.Game.Components.CraftingInstructions::Process"},{1:"000008",2:"200112c0004d9408"})),
 "wait":(H.process_wait,rows("ldarg.0 ldfld ldarg.1 callvirt call ldarg.1 call call ret",{1:"Brix.Game.Components.CraftingInstructions::station",3:"Brix.Game.Components.CraftingStation::Process",4:"Motus.Behavior.Node::get_WaitFor",6:"Motus.Behavior.IConditionBuilderExtender::Milliseconds",7:"Motus.Behavior.ConditionAppenderBuilder`1::op_Implicit"},{3:"20010108",4:"000011c00050b8",6:"1001021511c0004e80011e001e0008",7:"000112c0004d941511c0004e80011300"})),
 "visual":(H.furnace_visual,rows("ldarg.0 ldfld ldarg.1 ldc.i4 div callvirt ret",{1:"Brix.Game.Components.Furnace::effects",3:1000,5:".FurnaceEffects::BurnForSeconds"},{5:"20010108"}))}

class HeatTests(unittest.TestCase):
 def test_six_method_local_positive_facts(self):
  for name,(fn,data) in samples().items():
   with self.subTest(name=name):self.assertTrue(fn(data))
 def test_fuel_success_decrements_one_heat_without_claiming_seconds(self):
  fn,data=samples()["heat"];out=fn(data);self.assertEqual(out["heat_decrement_per_success"],1);self.assertIsNone(out["elapsed_seconds"])
 def test_one_object_not_promoted_to_unit_quantity(self):
  fn,data=samples()["consume"];out=fn(data);self.assertEqual(out["selected_objects_per_success"],1);self.assertFalse(out["physical_resource_unit_equivalence_observed"])
 def test_mutated_opcodes_reject_in_every_position(self):
  for name,(fn,data) in samples().items():
   for i in range(len(data)):
    with self.subTest(method=name,index=i):
     changed=copy.deepcopy(data);changed[i]["op"]="nop"
     with self.assertRaises(ValueError):fn(changed)
 def test_additional_side_effects_reject(self):
  for fn,data in samples().values():
   with self.assertRaises(ValueError):fn(data+[{"op":"stfld","value":"other"}])
 def test_missing_final_return_rejects(self):
  for fn,data in samples().values():
   with self.assertRaises(ValueError):fn(data[:-1])
 def test_wrong_fuel_adjective_rejects(self):
  fn,data=samples()["heat"];data[2]["value"]="Brix.Game.AI.Adjectif::iron"
  with self.assertRaises(ValueError):fn(data)
 def test_different_heat_read_field_rejects(self):
  fn,data=samples()["heat"];data[7]["value"]="Brix.Game.Components.Recipe::work"
  with self.assertRaises(ValueError):fn(data)
 def test_different_heat_write_field_rejects(self):
  fn,data=samples()["heat"];data[10]["value"]="Brix.Game.Components.Recipe::work"
  with self.assertRaises(ValueError):fn(data)
 def test_heat_failure_cannot_enter_success_branch(self):
  fn,data=samples()["heat"];data[4]["value"]=data[11]["offset"]
  with self.assertRaises(ValueError):fn(data)
 def test_boolean_branch_target_rejects(self):
  fn,data=samples()["heat"];data[4]["value"]=True;data[13]["offset"]=True
  with self.assertRaises(ValueError):fn(data)
 def test_consume_failure_cannot_release_object(self):
  fn,data=samples()["consume"];data[4]["value"]=data[6]["offset"]
  with self.assertRaises(ValueError):fn(data)
 def test_wrong_selected_local_rejects(self):
  fn,data=samples()["consume"];data[2]["value"]=1
  with self.assertRaises(ValueError):fn(data)
 def test_other_object_selector_rejects(self):
  fn,data=samples()["consume"];data[3]["value"]="Brix.Game.Semantique.Recepteur::AllObjectsOf"
  with self.assertRaises(ValueError):fn(data)
 def test_wrong_duration_getter_rejects(self):
  fn,data=samples()["duration"];data[1]["value"]="Brix.Game.Rules.GeneralRules::get_OtherTimeMs"
  with self.assertRaises(ValueError):fn(data)
 def test_wait_must_forward_same_argument(self):
  fn,data=samples()["wait"];data[5]["op"]="ldarg.2"
  with self.assertRaises(ValueError):fn(data)
 def test_wait_seconds_overload_rejects(self):
  fn,data=samples()["wait"];data[6]["value"]="Motus.Behavior.IConditionBuilderExtender::Seconds"
  with self.assertRaises(ValueError):fn(data)
 def test_every_changed_call_signature_rejects(self):
  for name,(fn,data) in samples().items():
   for i,x in enumerate(data):
    if "signature" in x:
     with self.subTest(name=name,index=i):
      changed=copy.deepcopy(data);changed[i]["signature"]="0000"
      with self.assertRaises(ValueError):fn(changed)
 def test_boolean_divisor_not_integer(self):
  fn,data=samples()["visual"];data[3]["value"]=True
  with self.assertRaises(ValueError):fn(data)
 def test_float_divisor_not_integer(self):
  fn,data=samples()["visual"];data[3]["value"]=1000.0
  with self.assertRaises(ValueError):fn(data)
 def test_visual_effect_not_gameplay_heat(self):
  fn,data=samples()["visual"];self.assertFalse(fn(data)["gameplay_fuel_or_work_processed_by_method"])
 def test_source_tables_do_not_mutate_during_decode(self):
  for fn,data in samples().values():
   original=copy.deepcopy(data);fn(data);self.assertEqual(data,original)
if __name__=="__main__":unittest.main()
