"""Verify local LuaTimer running transitions without asserting global mode scheduling."""
from __future__ import annotations
import argparse,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
from read_reference_lua_timer import O,A,D,T,f,c,SIG as CLOCK_SIG,PREFIX
GET=[('ldarg.0',None),('ldfld',f('_running')),('brfalse',5),('call',c(D,'get_True')),('br',6),('call',c(D,'get_False')),('ret',None)]
STOP=[(op,'Timer:Stop' if op=='ldstr' else value) for op,value in PREFIX]+[('ldloc.0',None),('call',c(D,'get_False')),('callvirt',f('set_running')),('call',c(D,'get_Void')),('ret',None)]
SET=[('ldarga.s',1),('call',c(D,'get_Boolean')),('stloc.0',None),('ldarg.0',None),('ldfld',f('_running')),('brfalse',13),('ldloc.0',None),('brtrue',13),('ldarg.0',None),('ldarg.0',None),('call',f('clr_ElapsedSeconds')),('stfld',f('_elapsedTime')),('br',34),('ldarg.0',None),('ldfld',f('_running')),('brtrue',34),('ldloc.0',None),('brfalse',34),('ldarg.0',None),('ldfld',f('_useUnscaledTime')),('brfalse',28),('ldarg.0',None),('call',c(T,'get_unscaledTime')),('ldarg.0',None),('ldfld',f('_elapsedTime')),('sub',None),('stfld',f('_startTime')),('br',34),('ldarg.0',None),('call',c(T,'get_time')),('ldarg.0',None),('ldfld',f('_elapsedTime')),('sub',None),('stfld',f('_startTime')),('ldarg.0',None),('ldloc.0',None),('stfld',f('_running')),('ret',None)]
SHAPES={'get_running':GET,'set_running':SET,'Stop':STOP}
SIG={**CLOCK_SIG,c(D,'get_Boolean'):'200002'}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete LuaTimer running flow')
 for i,(op,value) in enumerate(SHAPES[name]):
  if op.startswith('br'):value=rows[value]['offset']
  instruction(rows[i],op,value,SIG.get(value) if op in ['call','callvirt'] else None)
 if name=='Stop' and (rows[4].get('generic_signature')!='0a0112b494' or rows[4].get('generic_type')!=O):raise ValueError('LuaTimer stop generic type mismatch')
 return {'runtime_observed':False,'actual_mode_clock':None,**{'get_running':{'return':'DynValue true/false chosen from stored _running'},'Stop':{'requests_running':False,'returns':'DynValue.Void','direct_delay_or_elapsed_reset':False},'set_running':{'reads_requested_boolean':'DynValue.get_Boolean','running_to_stopped':'store clr_ElapsedSeconds(timer) in _elapsedTime before clearing _running','stopped_to_running':'set _startTime = selected_clock - stored _elapsedTime before setting _running','unchanged_running_state':'write requested _running only; no clock or elapsed update','clock_true':c(T,'get_unscaledTime'),'clock_false':c(T,'get_time'),'clears_stored_elapsed':False}}[name]}
def read_reference(installation):
 d=read_il(Path(installation),checks={f(n):(lambda rows,n=n:verify_flow(rows,n)) for n in SHAPES});d['origin']='installed_lua_timer_running_transitions';d['sources']=[d.pop('source')];d.pop('cooldown_seconds',None);d.pop('behavior_ticks_per_second',None);d['actual_mode_clock']=None
 d['notes']=['Three complete method-local flows verified as metadata only. No callbacks, Lua or game code executed.','Start was separately verified to request running=true after assigning its clock. The setter can then replace that assignment with selected_clock minus stored elapsed when transitioning from stopped. Do not treat Start as a proven unconditional reset.','Clock selection, actual Lua mode callers, serialization and pause scheduling remain unobserved. Check itself does not read running, so a stopped timer is not a proof that every caller stops spawning.','No prototype timers, waves, difficulty or saves changed.'];return d
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf-8') as file:json.dump(d,file,ensure_ascii=False,indent=2);file.write('\n')
 print('Verified LuaTimer running transitions; current mode clock remains unknown.')
if __name__=='__main__':main()
