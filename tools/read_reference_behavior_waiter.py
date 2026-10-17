"""Verify wait-counter calls as static metadata; real-time tick cadence stays unknown."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import exact,read_reference as checked_metadata
from read_reference_damage_rules import branch_exact
N='Motus.Behavior.Node';W='Motus.Behavior.Waiter';F='.TickWaitNode';R='.TickWaitNodeRun'
def route(rows,callee):
 exact(rows,[('ldarg.0',None),('call',callee),('ret',None)])
 return {'forwards_argument_unchanged_to':callee,'runtime_wait_seconds':None}
def node_wait(rows):return route(rows,W+'::Make')
def factory(rows):return route(rows,F+'::Request')
def spawn(rows):return route(rows,R+'::Request')
def node_request(rows):
 exact(rows,[('call','Motus.Behavior.PooledNode`1::Request'),('stloc.0',None),('ldloc.0',None),('ldarg.0',None),('stfld',F+'::_delay'),('ldloc.0',None),('ret',None)])
 return {'requested_count_stored_as':'_delay','clamps_or_converts_to_seconds':False}
def run_request(rows):
 exact(rows,[('ldarg.0',None),('ldfld',N+'::Label'),('ldarg.0',None),('ldfld',N+'::Context'),('ldarg.0',None),('callvirt',N+'::get_Finalizer'),('callvirt','Brix.Utils.Closures.IClosure`1::get_Delegate'),('call','Motus.Behavior.PooledNodeRun`1::Request'),('stloc.0',None),('ldloc.0',None),('ldarg.0',None),('ldfld',F+'::_delay'),('stfld',R+'::_delay'),('ldloc.0',None),('ret',None)])
 return {'copies_requested_node_delay_to_run':True,'runtime_wait_seconds':None}
def initialize(rows):
 exact(rows,[('ldarg.0',None),('ldarg.0',None),('ldfld',R+'::_delay'),('stfld',R+'::_ticksLeftWaiting'),('ret',None)])
 return {'counter_initialized_from':'_delay'}
def tick(rows):
 branch_exact(rows,[('ldarg.0',None),('call',R+'::IsDelayed'),('brtrue','checked'),('ldarg.0',None),('ldc.i4.2',None),('call','Motus.Behavior.NodeRun::set_State'),('ret',None)],{2:6})
 return {'calls_IsDelayed_once':True,'when_false_sets_state_numeric':2,'when_true_leaves_state_unchanged':True,'state_enum_name_not_interpreted':True}
def is_delayed(rows):
 exact(rows,[('ldarg.0',None),('dup',None),('ldfld',R+'::_ticksLeftWaiting'),('dup',None),('stloc.0',None),('ldc.i4.1',None),('sub',None),('stfld',R+'::_ticksLeftWaiting'),('ldloc.0',None),('ldc.i4.0',None),('cgt',None),('ret',None)])
 return {'test':'old_counter > 0','post_decrement_per_call':1,'nonnegative_delay_checks_until_first_false':'delay + 1','zero_delay_checks_until_first_false':1,'unit':'calls to IsDelayed after checked Init','behavior_ticks_per_second':None,'runtime_wait_seconds':None}
CHECKS={N+'::WaitForTicks':node_wait,W+'::Make':factory,F+'::Request':node_request,F+'::Spawn':spawn,R+'::Request':run_request,R+'::Init':initialize,R+'::Tick':tick,R+'::IsDelayed':is_delayed}
SELECTORS={W+'::Make':'000112c00050a808'}
def read_reference(installation):
 result=checked_metadata(installation,CHECKS,SELECTORS)
 result['origin']='installed_behavior_waiter_metadata'
 result.pop('cooldown_seconds',None)
 result['behavior_ticks_per_second']=None;result['runtime_wait_seconds']=None
 result['notes']=['Only checked scalar dataflow and method locators are exported; no code or delegates are executed.','WaitForTicks forwards its requested integer through checked factory/node/run paths. Init copies the delay; IsDelayed tests the old counter and post-decrements.','For an isolated initialized nonnegative delay, the first false result is on check delay+1. This is not a measured count of game frames or seconds.','Scheduling of Run/Init/Tick, pooling/restart behavior outside these methods, frame frequency and elapsed attack intervals remain unverified.','Numeric state2 is recorded without guessing an enum label. No game timing or balance is changed.']
 return result
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
 args=p.parse_args();result=read_reference(args.installation);args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print('Verified8 behavior-waiter methods; runtime tick frequency remains unknown.')
if __name__=='__main__':main()
