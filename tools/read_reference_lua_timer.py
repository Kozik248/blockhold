"""Check LuaTimer clock branches without asserting a mode's chosen clock or runtime timing."""
from __future__ import annotations
import argparse,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
O='Brix.Lua.LuaTimer';A='MoonSharp.Interpreter.CallbackArguments';D='MoonSharp.Interpreter.DynValue';T='UnityEngine.Time'
def f(name):return O+'::'+name
def c(owner,name):return owner+'::'+name
# Complete normalized flows; branch targets are checked by instruction index, not raw byte offset.
ELAPSED=[('ldarg.0',None),('ldfld',f('_running')),('brfalse',16),('ldarg.0',None),('ldfld',f('_useUnscaledTime')),('brfalse',11),('call',c(T,'get_unscaledTime')),('ldarg.0',None),('ldfld',f('_startTime')),('sub',None),('ret',None),('call',c(T,'get_time')),('ldarg.0',None),('ldfld',f('_startTime')),('sub',None),('ret',None),('ldarg.0',None),('ldfld',f('_elapsedTime')),('ret',None)]
REMAINING=[('ldc.r4',0.0),('ldarg.0',None),('ldfld',f('_delay')),('ldarg.0',None),('call',f('clr_ElapsedSeconds')),('sub',None),('call','UnityEngine.Mathf::Max'),('ret',None)]
PREFIX=[('ldarga.s',1),('ldc.i4.0',None),('ldstr','Timer:Check'),('ldc.i4.0',None),('call',c(A,'AsUserData')),('stloc.0',None)]
CHECK=PREFIX+[('ldloc.0',None),('ldfld',f('_initialized')),('brtrue',11),('call',c(D,'get_False')),('ret',None),('ldloc.0',None),('ldfld',f('_useUnscaledTime')),('brfalse',25)]
for clock in ['get_unscaledTime','get_time']:
 start=len(CHECK);CHECK += [('call',c(T,clock)),('ldloc.0',None),('ldfld',f('_startTime')),('ldloc.0',None),('ldfld',f('_delay')),('add',None),('blt.un',start+9),('call',c(D,'get_True')),('ret',None),('call',c(D,'get_False')),('ret',None)]
START=[(op,'Timer:Start' if op=='ldstr' else v) for op,v in PREFIX]+[('ldarga.s',1),('call',c(A,'get_Count')),('ldc.i4.1',None),('ble',16),('ldloc.0',None),('ldarga.s',1),('ldc.i4.1',None),('ldstr','Timer:Start'),('call',c(A,'AsFloat')),('stfld',f('_delay')),('ldloc.0',None),('ldfld',f('_useUnscaledTime')),('brfalse',23),('ldloc.0',None),('call',c(T,'get_unscaledTime')),('stfld',f('_startTime')),('br',26),('ldloc.0',None),('call',c(T,'get_time')),('stfld',f('_startTime')),('ldloc.0',None),('ldc.i4.1',None),('stfld',f('_initialized')),('ldloc.0',None),('call',c(D,'get_True')),('callvirt',f('set_running')),('call',c(D,'get_Void')),('ret',None)]
SHAPES={'clr_ElapsedSeconds':ELAPSED,'clr_RemainingSeconds':REMAINING,'Check':CHECK,'Start':START}
SIG={c(T,'get_unscaledTime'):'00000c',c(T,'get_time'):'00000c',c(D,'get_True'):'0000118809',c(D,'get_False'):'0000118809',c(D,'get_Void'):'0000118809',c(A,'AsUserData'):'3001031e00080e02',c(A,'AsFloat'):'20020c080e',c(A,'get_Count'):'200008',f('set_running'):'200101118809',f('clr_ElapsedSeconds'):'00010c12b494','UnityEngine.Mathf::Max':'00020c0c0c'}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete LuaTimer flow')
 for i,(op,value) in enumerate(SHAPES[name]):
  if op.startswith('br') or op in ['ble','blt.un']:value=rows[value]['offset']
  instruction(rows[i],op,value,SIG.get(value) if op in ['call','callvirt'] else None)
 if name in ['Start','Check'] and (rows[4].get('generic_signature')!='0a0112b494' or rows[4].get('generic_type')!=O):raise ValueError('LuaTimer userdata generic type mismatch')
 return {'clock_when_use_unscaled_time_true':c(T,'get_unscaledTime'),'clock_when_use_unscaled_time_false':c(T,'get_time'),'actual_mode_clock':None,'runtime_observed':False,**{'clr_ElapsedSeconds':{'while_running':'selected_clock - _startTime','while_stopped':'stored _elapsedTime'},'clr_RemainingSeconds':{'formula':'max(0, _delay - clr_ElapsedSeconds(timer))'},'Check':{'uninitialized_return':False,'finite_initialized_predicate':'selected_clock >= _startTime + _delay','reads_running_in_this_method':False,'writes_or_resets_in_this_method':False},'Start':{'optional_delay_override':'argument1 only when CallbackArguments.Count > 1','sets_start_time':'selected_clock','sets_initialized':True,'requests_running':True}}[name]}
def read_reference(installation):
 d=read_il(Path(installation),checks={f(name):(lambda rows,n=name:verify_flow(rows,n)) for name in SHAPES});d['origin']='installed_lua_timer_clock_flows';d.pop('cooldown_seconds',None);d.pop('behavior_ticks_per_second',None);d['sources']=[d.pop('source')];d['actual_mode_clock']=None;d['notes']=['Only four complete LuaTimer method-local flows are verified. No game methods, Lua or callbacks are executed.','Clock branches are distinct; the selected mode flag and Timer.New optional argument defaults are not established here.','Check does not consult running, but callers may guard it. This is not a claim that paused/stopped game modes continue spawning.','LuaTimer is not the unrelated .Timer, Brix.Utils.Timer or BrixTimer. Initial construction, callback registration, Stop, serialization and runtime mode scheduling remain separate.','No prototype timers, waves, balance or saves are changed.'];return d
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf-8') as file:json.dump(d,file,ensure_ascii=False,indent=2);file.write('\n')
 print('Verified four LuaTimer clock flows; active mode clock remains unmeasured.')
if __name__=='__main__':main()
