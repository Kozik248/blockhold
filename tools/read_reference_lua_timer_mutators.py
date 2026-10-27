"""Verify complete local timer mutators and named serialization methods, never execute DLLs."""
from __future__ import annotations
import argparse,json,hashlib
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
O='Brix.Lua.LuaTimer'
# Frozen observed instruction shapes. Branch operands are instruction indices.
SHAPES={'get_delay': [('ldarg.0', None),
               ('ldfld', 'Brix.Lua.LuaTimer::_delay'),
               ('conv.r8', None),
               ('call', 'MoonSharp.Interpreter.DynValue::NewNumber'),
               ('ret', None)],
 'get_useUnscaledTime': [('ldarg.0', None),
                         ('ldfld', 'Brix.Lua.LuaTimer::_useUnscaledTime'),
                         ('brfalse', 5),
                         ('call', 'MoonSharp.Interpreter.DynValue::get_True'),
                         ('br', 6),
                         ('call', 'MoonSharp.Interpreter.DynValue::get_False'),
                         ('ret', None)],
 'set_useUnscaledTime': [('ldarg.0', None),
                         ('ldarga.s', 1),
                         ('call', 'MoonSharp.Interpreter.DynValue::get_Boolean'),
                         ('stfld', 'Brix.Lua.LuaTimer::_useUnscaledTime'),
                         ('ret', None)],
 'Set': [('ldarga.s', 1),
         ('ldc.i4.0', None),
         ('ldstr', 'Timer:Set'),
         ('ldc.i4.0', None),
         ('call', 'MoonSharp.Interpreter.CallbackArguments::AsUserData'),
         ('stloc.0', None),
         ('ldloc.0', None),
         ('ldarga.s', 1),
         ('ldc.i4.1', None),
         ('ldstr', 'Timer:Set'),
         ('call', 'MoonSharp.Interpreter.CallbackArguments::AsFloat'),
         ('stfld', 'Brix.Lua.LuaTimer::_delay'),
         ('ldloc.0', None),
         ('ldc.r4', 0.0),
         ('stfld', 'Brix.Lua.LuaTimer::_startTime'),
         ('call', 'MoonSharp.Interpreter.DynValue::get_Void'),
         ('ret', None)],
 'Reset': [('ldarga.s', 1),
           ('ldc.i4.0', None),
           ('ldstr', 'Timer:Reset'),
           ('ldc.i4.0', None),
           ('call', 'MoonSharp.Interpreter.CallbackArguments::AsUserData'),
           ('stloc.0', None),
           ('ldloc.0', None),
           ('ldfld', 'Brix.Lua.LuaTimer::_useUnscaledTime'),
           ('brfalse', 13),
           ('ldloc.0', None),
           ('call', 'UnityEngine.Time::get_unscaledTime'),
           ('stfld', 'Brix.Lua.LuaTimer::_startTime'),
           ('br', 16),
           ('ldloc.0', None),
           ('call', 'UnityEngine.Time::get_time'),
           ('stfld', 'Brix.Lua.LuaTimer::_startTime'),
           ('call', 'MoonSharp.Interpreter.DynValue::get_Void'),
           ('ret', None)],
 'OnSerializing': [('ldarg.0', None),
                   ('ldfld', 'Brix.Lua.LuaTimer::_running'),
                   ('brfalse', 7),
                   ('ldarg.0', None),
                   ('ldarg.0', None),
                   ('call', 'Brix.Lua.LuaTimer::clr_ElapsedSeconds'),
                   ('stfld', 'Brix.Lua.LuaTimer::_elapsedTime'),
                   ('ret', None)],
 'OnDeserialized': [('ldarg.0', None),
                    ('ldfld', 'Brix.Lua.LuaTimer::_useUnscaledTime'),
                    ('brfalse', 10),
                    ('ldarg.0', None),
                    ('call', 'UnityEngine.Time::get_unscaledTime'),
                    ('ldarg.0', None),
                    ('ldfld', 'Brix.Lua.LuaTimer::_elapsedTime'),
                    ('sub', None),
                    ('stfld', 'Brix.Lua.LuaTimer::_startTime'),
                    ('br', 16),
                    ('ldarg.0', None),
                    ('call', 'UnityEngine.Time::get_time'),
                    ('ldarg.0', None),
                    ('ldfld', 'Brix.Lua.LuaTimer::_elapsedTime'),
                    ('sub', None),
                    ('stfld', 'Brix.Lua.LuaTimer::_startTime'),
                    ('ret', None)]}
SIG={'MoonSharp.Interpreter.DynValue::NewNumber': '00011188090d', 'MoonSharp.Interpreter.DynValue::get_True': '0000118809', 'MoonSharp.Interpreter.DynValue::get_False': '0000118809', 'MoonSharp.Interpreter.DynValue::get_Boolean': '200002', 'MoonSharp.Interpreter.CallbackArguments::AsUserData': '3001031e00080e02', 'MoonSharp.Interpreter.CallbackArguments::AsFloat': '20020c080e', 'MoonSharp.Interpreter.DynValue::get_Void': '0000118809', 'UnityEngine.Time::get_unscaledTime': '00000c', 'UnityEngine.Time::get_time': '00000c', 'Brix.Lua.LuaTimer::clr_ElapsedSeconds': '00010c12b494'}
FACTS={
 'get_delay':{'returns':'stored _delay widened to Float64 then DynValue.NewNumber'},
 'get_useUnscaledTime':{'returns':'DynValue.True/False selected by stored _useUnscaledTime'},
 'set_useUnscaledTime':{'writes':'requested DynValue Boolean to _useUnscaledTime only','rebases_start_time':False},
 'Set':{'writes_delay':'AsFloat argument1 of Timer:Set','writes_start_time':0.0,'writes_running':False,'writes_initialized':False,'clears_stored_elapsed':False},
 'Reset':{'writes_start_time':'selected Unity clock','writes_running':False,'writes_initialized':False,'clears_stored_elapsed':False},
 'OnSerializing':{'if_running':'store clr_ElapsedSeconds(timer) in _elapsedTime','if_stopped':'no state write','writes_running':False},
 'OnDeserialized':{'writes_start_time':'selected Unity clock minus stored _elapsedTime','checks_running':False,'writes_initialized':False,'hook_registration_verified':False}}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete timer mutator flow')
 for i,(op,value) in enumerate(SHAPES[name]):
  if op.startswith('br'):value=rows[value]['offset']
  instruction(rows[i],op,value,SIG.get(value) if op in ('call','callvirt') else None)
 if name in ('Set','Reset') and (rows[4].get('generic_signature')!='0a0112b494' or rows[4].get('generic_type')!=O):raise ValueError('Timer userdata type mismatch')
 return {'runtime_observed':False,'actual_mode_clock':None,**FACTS[name]}
ATTRIBUTES={name:'System.Runtime.Serialization.'+name+'Attribute::.ctor' for name in ('OnSerializing','OnDeserialized')}
def verify_attributes(rows):
 if not isinstance(rows,list) or len(rows)!=2:raise ValueError('Expected exactly two timer serialization attributes')
 found={}
 for row in rows:
  if not isinstance(row,dict):raise ValueError('Invalid attribute record')
  name=row.get('method')
  if name not in ATTRIBUTES or name in found or row.get('parent_table')!='MethodDef' or row.get('parent_owner')!=O or row.get('parent_signature')!='200101118af9' or row.get('attribute_constructor')!=ATTRIBUTES[name] or row.get('signature')!='200001' or row.get('value')!='01000000':raise ValueError('Timer serialization attribute mismatch')
  found[name]=ATTRIBUTES[name]
 return found

def read_attributes(installation):
 import dnfile
 path=Path(installation)/'Castle Story_Data/Managed/Assembly-CSharp-firstpass.dll';before=hashlib.sha256(path.read_bytes()).hexdigest()
 pe=dnfile.dnPE(str(path));owners={};selected={}
 for typ in pe.net.mdtables.TypeDef.rows:
  owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  for entry in typ.MethodList:
   owners[id(entry.row)]=owner
   if owner==O and str(entry.row.Name) in ATTRIBUTES:selected[id(entry.row)]=str(entry.row.Name)
 if sorted(selected.values())!=sorted(ATTRIBUTES):raise ValueError('Missing or ambiguous serialization methods')
 rows=[]
 for attr in pe.net.mdtables.CustomAttribute.rows:
  name=selected.get(id(attr.Parent.row))
  if name is None:continue
  constructor=attr.Type.row;owner=owners.get(id(constructor))
  if owner is None:
   cls=constructor.Class.row;owner=str(cls.TypeNamespace)+'.'+str(cls.TypeName)
  rows.append({'method':name,'parent_table':attr.Parent.table.name,'parent_owner':owners[id(attr.Parent.row)],'parent_signature':attr.Parent.row.Signature.value.hex(),'attribute_constructor':owner+'::'+str(constructor.Name),'signature':constructor.Signature.value.hex(),'value':attr.Value.value.hex()})
 result=verify_attributes(rows)
 if hashlib.sha256(path.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during attribute read')
 return before,result

def read_reference(installation):
 d=read_il(Path(installation),checks={O+'::'+n:(lambda rows,n=n:verify_flow(rows,n)) for n in SHAPES})
 d.update(origin='installed_lua_timer_mutators',sources=[d.pop('source')],actual_mode_clock=None)
 d.pop('cooldown_seconds',None);d.pop('behavior_ticks_per_second',None)
 sha,attributes=read_attributes(installation)
 if sha!=d['sources'][0]['sha256']:raise ValueError('Assembly changed between flow and attribute reads')
 d['serialization_attributes']=attributes
 d['serialization_attribute_registration_verified']=True
 for name,attribute in attributes.items():
  d['methods'][O+'::'+name]['facts'].update(hook_registration_verified=True,serialization_attribute=attribute)
 d['actual_serializer_invocation_observed']=False
 d['notes']=['Seven complete method-local static flows. No DLL, Lua or game code executed.','Set writes delay and zero start, Reset writes selected clock. Neither method initializes or changes running or stored elapsed. Do not infer unconditional restart semantics.','Named bodies and exact System.Runtime.Serialization attributes verified statically. Actual serializer invocation is not observed.','Active-mode clock, argument defaults, call ordering and pause policy remain unobserved. No Blockhold timing changed.']
 return d
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf-8') as f:json.dump(d,f,ensure_ascii=False,indent=2);f.write('\n')
 print('Verified seven local timer flows; runtime scheduling remains unknown.')
if __name__=='__main__':main()
