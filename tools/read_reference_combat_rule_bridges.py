"""Verify mutable combat-rule property bridges; no effective rule value is inferred."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import instruction,offsets
OWNER='Brix.Game.Rules.CombatRules'
PROPERTIES={name:'float32' for name in ['UnitToUnitDamageMultiplier','UnitToObjectDamageMultiplier','UnitToVoxelDamageMultiplier','BiftronToObjectDamageMultiplier','ArrowDamageMultiplier','ArrowSpeedMultiplier','ArrowInaccuracy','ArrowAimTime']}
PROPERTIES.update({name:'bool' for name in ['UseMagicArrows','ArrowShootThroughAllies','StoneKnockback']})
def bridge(rows,name,setter=False):
 if name not in PROPERTIES:raise ValueError('Unknown combat property')
 offsets(rows);field=OWNER+'::<'+name+'>k__BackingField'
 if setter:
  if len(rows)!=3:raise ValueError('Setter is not a complete direct write')
  instruction(rows[0],'ldarg.0');instruction(rows[1],'stsfld',field);instruction(rows[2],'ret')
 else:
  if len(rows)!=2:raise ValueError('Getter is not a complete direct read')
  instruction(rows[0],'ldsfld',field);instruction(rows[1],'ret')
 return {'backing_field':field,'declared_kind':PROPERTIES[name],'operation':'direct_static_write_of_argument' if setter else 'direct_static_read','clamping_in_this_accessor':False,'effective_runtime_value':None,'units':None}
def validate_metadata(rows,fields):
 expected={OWNER+'::'+prefix+name:('000101'+('0c' if kind=='float32' else '02') if prefix=='set_' else '0000'+('0c' if kind=='float32' else '02')) for name,kind in PROPERTIES.items() for prefix in ['get_','set_']}
 if not isinstance(rows,list) or len(rows)!=22 or not isinstance(fields,list) or len(fields)!=11:raise ValueError('Incomplete property declarations')
 found={};backings={}
 for row in rows:
  name=row.get('name')
  if name not in expected or name in found or row.get('signature')!=expected[name] or type(row.get('rva')) is not int or row['rva']<=0 or row.get('static') is not True or row.get('virtual') is not False:raise ValueError('Unsupported accessor declaration')
  found[name]=row
 for row in fields:
  name=row.get('property');kind=PROPERTIES.get(name)
  if kind is None or name in backings or row.get('name')!=OWNER+'::<'+name+'>k__BackingField' or row.get('signature')!=('060c' if kind=='float32' else '0602') or row.get('static') is not True or row.get('literal') is not False or row.get('init_only') is not False:raise ValueError('Backing field is not independently typed mutable static storage')
  backings[name]=row
 return found,backings
def read_metadata(assembly):
 import dnfile
 pe=dnfile.dnPE(str(assembly));methods=[];fields=[]
 for t in pe.net.mdtables.TypeDef.rows:
  if str(t.TypeNamespace)+'.'+str(t.TypeName)!=OWNER:continue
  for x in t.MethodList:
   m=x.row;name=str(m.Name)
   if name[4:] in PROPERTIES and name[:4] in ['get_','set_']:methods.append(dict(name=OWNER+'::'+name,rva=m.Rva,signature=m.Signature.value.hex(),static=bool(m.Flags.mdStatic),virtual=bool(m.Flags.mdVirtual)))
  for x in t.FieldList:
   f=x.row;name=str(f.Name)
   for prop in PROPERTIES:
    if name=='<'+prop+'>k__BackingField':fields.append(dict(property=prop,name=OWNER+'::'+name,signature=f.Signature.value.hex(),static=bool(f.Flags.fdStatic),literal=bool(f.Flags.fdLiteral),init_only=bool(f.Flags.fdInitOnly)))
 return validate_metadata(methods,fields)
def read_reference(installation):
 installation=Path(installation);assembly=installation/'Castle Story_Data/Managed/Assembly-CSharp-firstpass.dll';before=hashlib.sha256(assembly.read_bytes()).hexdigest();decl,fields=read_metadata(assembly)
 checks={OWNER+'::'+prefix+name:(lambda rows,n=name,s=prefix=='set_':bridge(rows,n,s)) for name in PROPERTIES for prefix in ['get_','set_']}
 report=read_il(installation,checks=checks)
 if before!=report['source']['sha256'] or hashlib.sha256(assembly.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during rule bridge read')
 for name,row in report['methods'].items():
  if row['rva']!=decl[name]['rva']:raise ValueError('Accessor locator mismatch')
  row['signature']=decl[name]['signature']
 return dict(schema_version=1,origin='installed_mutable_combat_rule_bridges',runtime_observed=False,sources=[report['source']],methods=report['methods'],backing_fields=fields,effective_rule_values=None,notes=['Eleven getter/setter pairs directly bridge independently typed mutable static fields. No method is executed.','No literal initial values, active mode configuration, callers, legal value domains, elapsed units or actual combat outcomes are established.','Unclamped assignment in one setter does not prove arbitrary values are reachable through normal gameplay.','Builder Archer-category speed delegates to this mutable ArrowSpeedMultiplier bridge; the base Profession1.0 is not a universal effective multiplier.','No prototype configuration or gameplay parameters are changed.'])
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf-8') as f:json.dump(d,f,ensure_ascii=False,indent=2);f.write('\n')
 print('Verified eleven mutable static property pairs; effective values and units remain unmeasured.')
if __name__=='__main__':main()
