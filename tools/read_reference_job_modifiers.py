"""Verify conditional profession job modifiers as inert installed metadata.
No methods/delegates are executed; consumers and effective runtime units remain unknown.
"""
from __future__ import annotations
import argparse,hashlib,json,math,struct
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_occupation_tables import read_metadata as read_occupation_metadata
OWNER='Brix.Game.AI.Profession';BUILDER='Brix.Game.AI.Builder';MAGITRON='Brix.Game.AI.Magitron';OCC='Brix.Game.AI.Occupation'
JOBS={'Builder':0,'Halberdier':1,'Knight':2,'Archer':3,'Arbalist':4,'Alchemist':5,'Artificer':6}
SPECS={OWNER+'::get_JobSpeedBonus':('200008',False,False),OWNER+'::get_JobRangedCooldown':('20000c',False,False),OWNER+'::get_ProjectileSpeedMultiplier':('20000c',True,True),BUILDER+'::get_ProjectileSpeedMultiplier':('20000c',True,False),OWNER+'::WillPursueWithRangeAttack':('200002',True,True),MAGITRON+'::WillPursueWithRangeAttack':('200002',True,False)}

def instruction(row,op,value=None,signature=None):
 if not isinstance(row,dict) or row.get('op')!=op or row.get('value')!=value or type(value) in (int,float,bool) and type(row.get('value')) is not type(value) or signature is not None and row.get('signature')!=signature:raise ValueError('Unexpected job modifier instruction or symbol/signature')

def offsets(rows):
 if not isinstance(rows,list) or not rows or any(not isinstance(r,dict) or type(r.get('offset')) is not int or not 0<=r['offset']<=0xffffffff for r in rows):raise ValueError('Missing or invalid instruction offsets')
 values=[r['offset'] for r in rows]
 if values!=sorted(set(values)):raise ValueError('Instruction offsets must be distinct and increasing')

def literal(row,kind):
 op=row.get('op');v=row.get('value')
 if kind=='float32':
  if op!='ldc.r4' or type(v) is not float or not math.isfinite(v):raise ValueError('Expected finite Float32 literal')
  try:roundtrip=struct.unpack('<f',struct.pack('<f',v))[0]
  except (OverflowError,struct.error) as error:raise ValueError('Unrepresentable Float32') from error
  if roundtrip!=v:raise ValueError('Value is not an exact decoded Float32')
  return v
 if op=='ldc.i4.m1' and v is None:return -1
 if op in ['ldc.i4.'+str(i) for i in range(9)] and v is None:return int(op[-1])
 if op in ('ldc.i4','ldc.i4.s') and type(v) is int and -2147483648<=v<=2147483647 and (op!='ldc.i4.s' or -128<=v<=127):return v
 raise ValueError('Expected signed Int32 literal')

def job_table(rows,ranged=False):
 offsets(rows);count=25 if ranged else 29;start=13 if ranged else 11;cases=4 if ranged else 7
 if len(rows)!=count:raise ValueError('Unsupported complete job modifier body')
 for i,op,value,sig in [(0,'ldarg.0',None,None),(1,'isinst',BUILDER,None),(3,'ldarg.0',None,None),(4,'ldfld',OWNER+'::labor',None),(5,'callvirt','Brix.Game.AI.Labor::get_Occupation','2000129c98'),(6,'callvirt',OCC+'::get_CurrentJob','2000119ca0'),(7,'stloc.0',None,None),(8,'ldloc.0',None,None)]:instruction(rows[i],op,value,sig)
 if ranged:instruction(rows[9],'ldc.i4.3');instruction(rows[10],'sub')
 si=11 if ranged else 9;bi=si+1;targets=rows[si].get('value')
 if rows[si].get('op')!='switch' or not isinstance(targets,list) or len(targets)!=cases or any(type(v) is not int for v in targets):raise ValueError('Invalid switch domain')
 if rows[2].get('op')!='brfalse' or rows[bi].get('op')!='br' or type(rows[2].get('value')) is not int or type(rows[bi].get('value')) is not int:raise ValueError('Unexpected type/default branch')
 returns={}
 for i in range(start,len(rows),2):
  value=literal(rows[i],'float32' if ranged else 'int32');instruction(rows[i+1],'ret');returns[rows[i]['offset']]=value
 destinations=[*targets,rows[bi]['value'],rows[2]['value']]
 if len(set(destinations))!=len(destinations) or set(destinations)!=set(returns):raise ValueError('Switch/default/type branches must reach distinct complete literal returns')
 first=3 if ranged else 0
 return {'applies_when_instance_of':BUILDER,'job_enum_domain':OCC+'+Job','values_by_job_id':{str(first+i):returns[target] for i,target in enumerate(targets)},'other_job_value':returns[rows[bi]['value']],'non_builder_value':returns[rows[2]['value']],'value_kind':'Float32_return_literal' if ranged else 'Int32_return_literal','effective_units':None}

def constant_return(rows,kind):
 offsets(rows)
 if len(rows)!=2:raise ValueError('Constant getter has unexpected effects')
 instruction(rows[1],'ret');value=literal(rows[0],'float32' if kind=='float32' else 'int32')
 if kind=='bool':
  if value not in (0,1):raise ValueError('Boolean getter does not return0or1')
  value=bool(value)
 return {'declared_return_value':value,'effective_runtime_value':None}

def builder_projectile(rows):
 offsets(rows)
 if len(rows)!=9:raise ValueError('Unexpected complete Builder projectile getter')
 for i,op,value,sig in [(0,'ldarg.0',None,None),(1,'call',OWNER+'::get_OccupationType','2000119c9c'),(2,'ldc.i4.2',None,None),(4,'call','Brix.Game.Rules.CombatRules::get_ArrowSpeedMultiplier','00000c'),(6,'ldarg.0',None,None),(7,'call',OWNER+'::get_ProjectileSpeedMultiplier','20000c'),(8,'ret',None,None)]:instruction(rows[i],op,value,sig)
 instruction(rows[3],'bne.un',rows[6]['offset']);instruction(rows[5],'br',rows[8]['offset'])
 return {'occupation_enum_domain':OCC+'+Type','equal_to_literal':2,'equal_branch_source':'Brix.Game.Rules.CombatRules::get_ArrowSpeedMultiplier','other_branch_source':OWNER+'::get_ProjectileSpeedMultiplier','rule_getter_value':None,'effective_runtime_value':None}

def declarations(rows):
 if not isinstance(rows,list) or len(rows)!=len(SPECS):raise ValueError('Incomplete method declaration set')
 found={}
 for row in rows:
  name=row.get('name');expected=SPECS.get(name)
  if expected is None or name in found or type(row.get('rva')) is not int or row['rva']<=0:raise ValueError('Missing/ambiguous declaration locator')
  sig,virtual,new=expected
  if row.get('signature')!=sig or any(type(row.get(k)) is not bool for k in ['virtual','new_slot','final','static']) or (row['virtual'],row['new_slot'],row['final'],row['static'])!=(virtual,new,False,False):raise ValueError('Unsupported method signature/dispatch flags')
  found[name]=row
 if set(found)!=set(SPECS):raise ValueError('Wrong method owners')
 return found

def validate_enums(fields,enums):
 if enums.get(OCC+'+Job')!=JOBS or enums.get(OCC+'+Type',{}).get('Archer')!=2 or fields.get('JobPerTools',{}).get('value_type')!=OCC+'+Job' or fields.get('OccupationsPerTools',{}).get('value_type')!=OCC+'+Type':raise ValueError('Job/category enum domains differ from getter domains')
 return enums[OCC+'+Job']

def read_declarations(assembly):
 import dnfile
 pe=dnfile.dnPE(str(assembly));rows=[]
 for typ in pe.net.mdtables.TypeDef.rows:
  owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  for item in typ.MethodList:
   m=item.row;name=owner+'::'+str(m.Name)
   if name in SPECS:rows.append({'name':name,'rva':m.Rva,'signature':m.Signature.value.hex(),'virtual':bool(m.Flags.mdVirtual),'new_slot':bool(m.Flags.mdNewSlot),'final':bool(m.Flags.mdFinal),'static':bool(m.Flags.mdStatic)})
 return declarations(rows)

def read_reference(installation):
 installation=Path(installation);assembly=installation/'Castle Story_Data/Managed/Assembly-CSharp-firstpass.dll';before=hashlib.sha256(assembly.read_bytes()).hexdigest();decl=read_declarations(assembly);fields,enums,_,_=read_occupation_metadata(assembly);jobs=validate_enums(fields,enums)
 checks={OWNER+'::get_JobSpeedBonus':lambda rows:job_table(rows),OWNER+'::get_JobRangedCooldown':lambda rows:job_table(rows,True),OWNER+'::get_ProjectileSpeedMultiplier':lambda rows:constant_return(rows,'float32'),BUILDER+'::get_ProjectileSpeedMultiplier':builder_projectile,OWNER+'::WillPursueWithRangeAttack':lambda rows:constant_return(rows,'bool'),MAGITRON+'::WillPursueWithRangeAttack':lambda rows:constant_return(rows,'bool')}
 report=read_il(installation,checks=checks)
 if report['source']['sha256']!=before or hashlib.sha256(assembly.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during job modifier read')
 methods=report['methods']
 for name,row in methods.items():
  if row['rva']!=decl[name]['rva']:raise ValueError('Metadata and instruction locators disagree')
  row.update(signature=decl[name]['signature'],dispatch={k:decl[name][k] for k in ['virtual','new_slot','final','static']})
  facts=row['facts']
  if 'values_by_job_id' in facts:
   facts['named_job_returns']={label:facts['values_by_job_id'].get(str(value),facts['other_job_value']) for label,value in jobs.items()}
 return {'schema_version':1,'origin':'installed_profession_job_modifiers','runtime_observed':False,'sources':[report['source']],'methods':methods,'enum_constants':{OCC+'+Job':jobs,OCC+'+Type':enums[OCC+'+Type']},'effective_projectile_speed':None,'effective_attack_interval_seconds':None,'notes':['Only complete verified getter flows and declaration flags are interpreted; no game methods or delegates are executed.','Job Int32 speed bonus is not converted to metres/second; ranged cooldown getter literals are not asserted to be seconds without consumer verification.','Builder overrides projectile speed: category Archer2 delegates to an unmeasured rule getter, not the base1.0. Named jobs and occupation categories remain separate domains.','Base ranged pursuit returnsfalse while Magitron override returnstrue; declared methods are not a universal runtime pursuit policy.','No prototype stats, rules, equipment, motion or enabled classes are changed.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf-8') as f:json.dump(d,f,ensure_ascii=False,indent=2);f.write('\n')
 print('Verified six profession getter flows; effective runtime units and delegated rule value remain unmeasured.')
if __name__=='__main__':main()
