"""Verify LuaTimer constructor argument wiring; do not infer missing Lua arguments."""
from __future__ import annotations
import argparse,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
O='Brix.Lua.LuaTimer';A='MoonSharp.Interpreter.CallbackArguments'
def f(n):return O+'::'+n
CTOR=[]
for field in ['evenCachedString','oddCachedString']:
 CTOR += [('ldarg.0',None),('ldc.i4.0',None),('ldc.i4.s',10),('newobj','System.String::.ctor'),('stfld',f(field))]
CTOR += [('ldarg.0',None),('call','System.Object::.ctor'),('ldarg.0',None),('ldarg.2',None),('stfld',f('_useUnscaledTime')),('ldarg.0',None),('ldarg.1',None),('stfld',f('_delay')),('ldarg.0',None),('ldc.r4',0.0),('stfld',f('_startTime')),('ret',None)]
NEW=[('ldarga.s',1),('ldc.i4.0',None),('ldstr','Timer.New'),('call',A+'::AsFloat'),('stloc.0',None),('ldarga.s',1),('ldc.i4.1',None),('ldstr','Timer.New'),('call',A+'::AsBool'),('stloc.1',None),('ldloc.0',None),('ldloc.1',None),('newobj',f('.ctor')),('ldsfld',f('desc')),('call','MoonSharp.Interpreter.UserData::CreateWithDescriptor'),('ret',None)]
SHAPES={'.ctor':CTOR,'New':NEW}
SIG={'System.String::.ctor':'2002010308','System.Object::.ctor':'200001',A+'::AsFloat':'20020c080e',A+'::AsBool':'200202080e',f('.ctor'):'2002010c02','MoonSharp.Interpreter.UserData::CreateWithDescriptor':'1001021188091e00128c01'}
SELECTORS={f('.ctor'):'2002010c02',f('New'):'00021188091188cd1188c9'}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete LuaTimer construction flow')
 for row,(op,value) in zip(rows,SHAPES[name]):instruction(row,op,value,SIG.get(value) if op in ['call','newobj'] else None)
 if name=='New' and (rows[14].get('generic_signature')!='0a0112b494' or rows[14].get('generic_type')!=O):raise ValueError('LuaTimer descriptor generic type mismatch')
 return {'runtime_observed':False,'actual_mode_clock':None,'missing_second_argument_default':None,**({ 'delay_field_from_constructor_argument':1,'use_unscaled_time_field_from_constructor_argument':2,'initial_start_time':0.0} if name=='.ctor' else {'delay_read':'CallbackArguments.AsFloat(0, Timer.New)','clock_flag_read':'CallbackArguments.AsBool(1, Timer.New)','constructor_signature':'instance void .ctor(Float32, Boolean)','return_bridge':'UserData.CreateWithDescriptor(timer, LuaTimer.desc)'})}
def read_reference(installation):
 d=read_il(Path(installation),checks={f(n):(lambda rows,n=n:verify_flow(rows,n)) for n in SHAPES},selectors=SELECTORS)
 d['origin']='installed_lua_timer_construction';d['sources']=[d.pop('source')];d.pop('cooldown_seconds',None);d.pop('behavior_ticks_per_second',None)
 d['actual_mode_clock']=None;d['missing_second_argument_default']=None
 d['notes']=['Two complete method-local flows, including constructor overload signatures. Metadata only; no game methods or Lua executed.','The explicit Boolean constructor argument is stored without inversion. The argument reader semantics, missing-argument default and global Timer registration are not established by this report.','Neither active-mode clock nor measured scheduling is established. No prototype timers, waves or saves changed.']
 return d
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf-8') as file:json.dump(d,file,ensure_ascii=False,indent=2);file.write('\n')
 print('Verified LuaTimer explicit constructor wiring; missing argument and active mode remain unknown.')
if __name__=='__main__':main()
