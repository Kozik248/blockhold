"""Read the constructor default and direct getter of the reference level field.
These are static IL facts; no game assembly is executed and runtime level is unknown.
"""
from __future__ import annotations
import argparse,json
from pathlib import Path
from read_reference_factory_keys import read_methods
OWNER='Brix.Game.AI.Profession'
FIELD=OWNER+'::_characterLevel'

def constructor_default(rows):
 expected=[('ldarg.0',None),('newobj','Brix.External.Signals.Signal::.ctor'),('stfld',OWNER+'::CapacityChanged'),
 ('ldarg.0',None),('ldc.r4',25.0),('stfld',OWNER+'::BaseAggroRange'),
 ('ldarg.0',None),('ldc.i4.s',75),('stfld',OWNER+'::AttackCooldown'),
 ('ldarg.0',None),('ldc.i4.1',None),('stfld',FIELD),
 ('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::.ctor'),('ret',None)]
 if [(r.get('op'),r.get('value')) for r in rows]!=expected:raise ValueError('Unsupported profession constructor; no default inferred')
 for index,signature in [(1,'200001'),(2,'06128851'),(5,'060c'),(8,'0608'),(11,'0608'),(13,'200001')]:
  if rows[index].get('signature')!=signature:raise ValueError('Constructor field or call signature changed')
 return {'constructor_field':FIELD,'constructor_default':1,'effective_runtime_level':None,
 'scope':'Constructor assignment only; deserialization, setter, initialization and gameplay may override it.'}

def direct_getter(rows):
 if [(r.get('op'),r.get('value')) for r in rows]!=[('ldarg.0',None),('ldfld',FIELD),('ret',None)] or rows[1].get('signature')!='0608':raise ValueError('Unsupported level getter')
 return {'reads_field':FIELD,'field_type':'System.Int32','computed_or_clamped_in_getter':False,'effective_runtime_level':None}

def read_reference(installation):
 path=Path(installation)/'Castle Story_Data/Managed/Assembly-CSharp-firstpass.dll'
 methods,source=read_methods(path,{OWNER+'::.ctor':('200001',constructor_default),OWNER+'::get_CharacterLevel':('200008',direct_getter)})
 return {'schema_version':1,'origin':'installed_static_profession_level_initialization','runtime_observed':False,
 'sources':[source],'methods':methods,'effective_runtime_level':None,'effective_runtime_max_hp':None,
 'notes':['Exact constructor and getter shapes and signatures checked; source SHA verified before and after reading.',
 'A constructor value of one is not proof that a spawned or loaded character has level one.',
 'No prefab fields, setter effects, mode overrides, network state or save state are inferred.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 result=read_reference(a.installation)
 with a.output.open('x',encoding='utf8') as f:json.dump(result,f,ensure_ascii=False,indent=2);f.write('\n')
 print('Verified static level constructor and getter; runtime level remains unknown.')
if __name__=='__main__':main()
