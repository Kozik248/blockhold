"""Bounded static furnace fuel facts; no game assembly execution or runtime timing claim."""
from pathlib import Path
import argparse,json
from read_reference_combat_timing import read_reference

def exact(rows,ops,values=None,signatures=None,branches=None):
 if [x.get("op") for x in rows]!=ops.split():raise ValueError("Unsupported furnace instruction sequence")
 for i,v in (values or {}).items():
  if rows[i].get("value")!=v or type(rows[i].get("value")) is not type(v):raise ValueError("Unexpected furnace operand")
 for i,v in (signatures or {}).items():
  if rows[i].get("signature")!=v:raise ValueError("Unexpected furnace call signature")
 for i,j in (branches or {}).items():
  target=rows[i].get("value");offset=rows[j].get("offset")
  if type(target) is not int or type(offset) is not int or target!=offset:raise ValueError("Unsupported furnace branch")

def heat_from(rows):
 exact(rows,"ldarg.0 ldarg.1 ldsfld call brfalse ldarg.0 dup ldfld ldc.i4.1 sub stfld ldc.i4.1 ret ldc.i4.0 ret",{2:"Brix.Game.AI.Adjectif::orangeCrystal",3:"Brix.Game.Components.Recipe::ConsumeFrom",7:"Brix.Game.Components.Recipe::heat",10:"Brix.Game.Components.Recipe::heat"},{3:"20020212ad0812ab10"},{4:13})
 return {"fuel_adjective":"orangeCrystal","consumes_via":"Recipe.ConsumeFrom","heat_decrement_per_success":1,"missing_fuel_returns":False,"elapsed_seconds":None}

def consume_from(rows):
 exact(rows,"ldarg.1 ldarg.2 ldloca.s callvirt brfalse ldloc.0 call ldc.i4.1 ret ldc.i4.0 ret",{2:0,3:"Brix.Game.Semantique.Recepteur::FirstObjectOf",6:"Brix.Game.Components.Recipe::ReleaseAndTryUnspawn"},{3:"20020212ab10101281d9",6:"0001011281d9"},{4:9})
 return {"lookup":"Recepteur.FirstObjectOf","selected_objects_per_success":1,"release":"Recipe.ReleaseAndTryUnspawn","physical_resource_unit_equivalence_observed":False}

def needs_heat(rows):
 exact(rows,"ldarg.0 ldfld ldc.i4.0 cgt ret",{1:"Brix.Game.Components.Recipe::heat"})
 return {"predicate":"remaining_heat > 0"}

def burn_duration(rows):
 exact(rows,"ldarg.0 call callvirt ret",{1:"Brix.Game.Rules.GeneralRules::get_BrimstoneBurnTimeMs",2:"Brix.Game.Components.CraftingInstructions::Process"},{1:"000008",2:"200112c0004d9408"})
 return {"duration_getter":"GeneralRules.get_BrimstoneBurnTimeMs","forwarded_to":"CraftingInstructions.Process","runtime_duration_ms":None}

def process_wait(rows):
 exact(rows,"ldarg.0 ldfld ldarg.1 callvirt call ldarg.1 call call ret",{1:"Brix.Game.Components.CraftingInstructions::station",3:"Brix.Game.Components.CraftingStation::Process",4:"Motus.Behavior.Node::get_WaitFor",6:"Motus.Behavior.IConditionBuilderExtender::Milliseconds",7:"Motus.Behavior.ConditionAppenderBuilder`1::op_Implicit"},{3:"20010108",4:"000011c00050b8",6:"1001021511c0004e80011e001e0008",7:"000112c0004d941511c0004e80011300"})
 return {"same_argument_forwarded_to_station_and_wait":True,"wait_unit":"milliseconds","runtime_elapsed_seconds":None}

def furnace_visual(rows):
 exact(rows,"ldarg.0 ldfld ldarg.1 ldc.i4 div callvirt ret",{1:"Brix.Game.Components.Furnace::effects",3:1000,5:".FurnaceEffects::BurnForSeconds"},{5:"20010108"})
 return {"effect_duration":"integer milliseconds / 1000","gameplay_fuel_or_work_processed_by_method":False}

CHECKS={"Brix.Game.Components.Recipe::HeatFrom":heat_from,"Brix.Game.Components.Recipe::ConsumeFrom":consume_from,"Brix.Game.Components.Recipe::get_NeedsHeat":needs_heat,"Brix.Game.Components.CraftingInstructions::<CookRecipeNode>m__3":burn_duration,"Brix.Game.Components.CraftingInstructions::Process":process_wait,"Brix.Game.Components.Furnace::OnProcess":furnace_visual}
def read_heat(installation):
 data=read_reference(installation,checks=CHECKS)
 data.update(origin="installed_furnace_fuel_method_local_metadata",runtime_observed=False,whole_cook_loop_callback_binding_verified=False)
 data["notes"]=["Static method-local facts only; no game method was executed.","One selected object is not a verified resource quantity or inventory identity.","CookRecipeNode delegate construction and rule initialization/runtime overrides remain separate checks.","No numeric burn duration or complete furnace recipe execution was observed."]
 return data

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--installation",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args()
 data=read_heat(a.installation);a.output.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf-8");print("PASS: six bounded static furnace methods; runtime duration remains unknown.")
if __name__=="__main__":main()
