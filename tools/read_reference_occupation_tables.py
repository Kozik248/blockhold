"""Read static tool-category-to-occupation/job/animation maps as inert metadata.
No class behavior, equipment loadout, runtime selection priority or statistics are inferred.
"""
from __future__ import annotations
import argparse,hashlib,json,re,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'.godot/reference-tools'))
from read_reference_combat_timing import read_reference as read_il
OWNER='Brix.Game.AI.Occupation';ADJECTIF='Brix.Game.AI.Adjectif'
KEY_TYPE='Brix.Game.AI.CategorieOutil'
DICT='System.Collections.Generic.Dictionary`2'
FIELDS=('OccupationsPerTools','JobPerTools','AnimationArchetypePerTools')
MARKERS=(('knightTool','kikiriTool','archerTool','slingerTool','crossbowTool','alchemistTool','geomancerTool','lancerTool','halbardTool'),('knightTool','archerTool','crossbowTool','alchemistTool','geomancerTool','halbardTool'),('knightTool','archerTool','crossbowTool','alchemistTool','geomancerTool','halbardTool'))

def compressed(data,index):
 if index>=len(data):raise ValueError('Truncated signature integer')
 first=data[index];index+=1
 if first<128:return first,index
 n=1 if first<192 else 3 if first<224 else -1
 if n<0 or index+n>len(data):raise ValueError('Unsupported signature integer')
 value=first&(63 if n==1 else 31)
 for byte in data[index:index+n]:value=(value<<8)|byte
 if value<(128 if n==1 else 16384):raise ValueError('Noncanonical signature integer')
 return value,index+n

def dictionary_signature(data,resolve):
 if not isinstance(data,bytes) or data[:3]!=bytes([6,21,18]):raise ValueError('Expected generic dictionary field')
 token,index=compressed(data,3)
 if token&3>1 or token>>2==0 or resolve(token)!=DICT:raise ValueError('Field generic type is not Dictionary')
 if index>=len(data) or data[index]!=2:raise ValueError('Dictionary must have exactly two arguments')
 index+=1;arguments=[]
 for position in range(2):
  if index>=len(data):raise ValueError('Missing dictionary type argument')
  kind=data[index];index+=1
  if position==0 and kind!=18 or position==1 and kind not in (8,17):raise ValueError('Wrong dictionary argument class/value kind')
  if kind==8:arguments.append('System.Int32')
  elif kind in (17,18):
   token,index=compressed(data,index)
   if token&3>1 or token>>2==0:raise ValueError('Invalid dictionary argument token')
   arguments.append(resolve(token))
  else:raise ValueError('Unsupported dictionary argument kind')
 if index!=len(data) or arguments[0]!=KEY_TYPE:raise ValueError('Foreign key type or trailing signature bytes')
 return {'key_type':arguments[0],'value_type':arguments[1]}

def named_field_signature(data,kind,expected,resolve):
 if not isinstance(data,bytes) or data[:2]!=bytes([6,kind]):raise ValueError('Unexpected named field signature')
 token,index=compressed(data,2)
 if token&3>1 or token>>2==0 or index!=len(data) or resolve(token)!=expected:raise ValueError('Named field refers to wrong type domain')
 return expected

def category_definition(marker,field_type,parent_type):
 if marker not in MARKERS[0] or field_type!='Brix.Game.AI.'+marker[0].upper()+marker[1:] or parent_type!=KEY_TYPE:raise ValueError('Tool category singleton has unexpected concrete type or parent')
 return {'field_type':field_type,'direct_parent_type':parent_type}

def enum_constants(rows):
 if not isinstance(rows,list) or not rows or len(rows)>128:raise ValueError('Invalid enum member list')
 result={};seen=set()
 for row in rows:
  name=row.get('name');raw=row.get('constant_hex')
  if not isinstance(name,str) or re.fullmatch('[A-Za-z_][A-Za-z0-9_]{0,63}',name) is None or name in result or row.get('literal') is not True or row.get('static') is not True or row.get('constant_type')!=8 or type(row.get('constant_type')) is not int or not isinstance(raw,str) or re.fullmatch('[0-9a-f]{8}',raw) is None:raise ValueError('Malformed enum constant')
  value=int.from_bytes(bytes.fromhex(raw),'little',signed=True)
  if value<0 or value in seen:raise ValueError('Negative or ambiguous enum value')
  result[name]=value;seen.add(value)
 return result

def tables(rows):
 if not isinstance(rows,list) or len(rows)!=97:raise ValueError('Unsupported occupation initializer shape')
 index=0;result={}
 def take(op,value=None,signature=None):
  nonlocal index
  if index>=len(rows):raise ValueError('Truncated occupation initializer')
  r=rows[index];index+=1
  if r.get('op')!=op or r.get('value')!=value or signature is not None and r.get('signature')!=signature:raise ValueError('Unsupported occupation initializer dataflow')
  return r
 for local,(field,markers) in enumerate(zip(FIELDS,MARKERS)):
  take('newobj',DICT+'::.ctor');take('stloc.'+str(local));entries=[]
  for marker in markers:
   take('ldloc.'+str(local));key=take('ldsfld',ADJECTIF+'::'+marker)
   r=rows[index];index+=1
   if r.get('op') not in ['ldc.i4.'+str(i) for i in range(1,7)] or r.get('value') is not None:raise ValueError('Expected closed literal Int32 map value')
   value=int(r['op'][-1]);take('callvirt',DICT+'::Add','20020113001301')
   entries.append({'tool_category_field':key['value'],'literal_value':value,'initializer_offset':key.get('offset')})
  take('ldloc.'+str(local));take('stsfld',OWNER+'::'+field);result[field]=entries
 take('ret')
 if index!=len(rows):raise ValueError('Trailing occupation initializer instructions')
 return result

def read_metadata(assembly):
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 pe=dnfile.dnPE(str(assembly));types=pe.net.mdtables.TypeDef.rows;parents={id(x.NestedClass.row):x.EnclosingClass.row for x in pe.net.mdtables.NestedClass.rows}
 def type_name(row):
  if id(row) in parents:return type_name(parents[id(row)])+'+'+str(row.TypeName)
  return (str(row.TypeNamespace)+'.' if str(row.TypeNamespace) else '')+str(row.TypeName)
 def resolve(token):
  table=pe.net.mdtables.TypeDef if token&3==0 else pe.net.mdtables.TypeRef if token&3==1 else None
  rid=token>>2
  if table is None or rid<1 or rid>len(table.rows):raise ValueError('Dictionary type token out of range')
  return type_name(table.rows[rid-1])
 matches=[t for t in types if type_name(t)==OWNER]
 if len(matches)!=1:raise ValueError('Missing or ambiguous occupation type')
 owner=matches[0];fields={};enums={};category_fields={}
 category_owners=[t for t in types if type_name(t)==ADJECTIF]
 if len(category_owners)!=1:raise ValueError('Missing tool category field owner')
 for marker in MARKERS[0]:
  members=[f.row for f in category_owners[0].FieldList if str(f.row.Name)==marker]
  if len(members)!=1 or not bool(members[0].Flags.fdStatic):raise ValueError('Missing static tool category field')
  concrete='Brix.Game.AI.'+marker[0].upper()+marker[1:]
  named_field_signature(members[0].Signature.value,18,concrete,resolve)
  matches=[t for t in types if type_name(t)==concrete]
  if len(matches)!=1:raise ValueError('Missing concrete tool category type')
  category_fields[ADJECTIF+'::'+marker]=dict(category_definition(marker,concrete,type_name(matches[0].Extends.row)),signature=members[0].Signature.value.hex(),static=True)
 for name in FIELDS:
  candidates=[f.row for f in owner.FieldList if str(f.row.Name)==name]
  if len(candidates)!=1:raise ValueError('Missing or ambiguous map field')
  signature=candidates[0].Signature.value;facts=dictionary_signature(signature,resolve);fields[name]=dict(facts,signature=signature.hex())
  value_type=facts['value_type']
  if name==FIELDS[2]:
   if value_type!='System.Int32':raise ValueError('Animation map no longer stores Int32')
   continue
  enum_matches=[t for t in types if type_name(t)==value_type]
  if len(enum_matches)!=1:raise ValueError('Missing map enum')
  typ=enum_matches[0]
  if type_name(typ.Extends.row)!='System.Enum':raise ValueError('Map value is not enum')
  underlying=[f.row for f in typ.FieldList if str(f.row.Name)=='value__']
  if len(underlying)!=1 or underlying[0].Signature.value!=bytes([6,8]):raise ValueError('Enum is not Int32')
  members=[]
  for f in typ.FieldList:
   if f.row is underlying[0]:continue
   named_field_signature(f.row.Signature.value,17,value_type,resolve)
   constant=[c for c in pe.net.mdtables.Constant.rows if c.Parent.row is f.row]
   if len(constant)!=1:raise ValueError('Missing or ambiguous enum constant')
   members.append({'name':str(f.row.Name),'constant_type':constant[0].Type,'constant_hex':constant[0].Value.value.hex(),'literal':bool(f.row.Flags.fdLiteral),'static':bool(f.row.Flags.fdStatic)})
  enums[value_type]=enum_constants(members)
 methods=[x.row for x in owner.MethodList if str(x.row.Name)=='.cctor']
 if len(methods)!=1 or methods[0].Signature.value!=bytes.fromhex('000001'):raise ValueError('Unexpected initializer signature')
 constructors=[]
 for ins in read_method_body_from_bytes(pe.get_data(methods[0].Rva)).instructions:
  if ins.opcode.name!='newobj':continue
  token=ins.operand
  if token.table!=10 or token.rid<1 or token.rid>len(pe.net.mdtables.MemberRef.rows):raise ValueError('Unsupported map constructor token')
  member=pe.net.mdtables.MemberRef.rows[token.rid-1]
  if str(member.Name)!='.ctor' or member.Signature.value.hex()!='200001':raise ValueError('Map constructor is not parameterless instance constructor')
  constructors.append(member.Signature.value.hex())
 if len(constructors)!=3:raise ValueError('Expected exactly three map constructors')
 return fields,enums,constructors,category_fields

def read_reference(installation):
 assembly=Path(installation)/'Castle Story_Data/Managed/Assembly-CSharp-firstpass.dll';before=hashlib.sha256(assembly.read_bytes()).hexdigest();fields,enums,ctors,category_fields=read_metadata(assembly)
 report=read_il(Path(installation),{OWNER+'::.cctor':tables});maps=report['methods'][OWNER+'::.cctor']['facts']
 for name,entries in maps.items():
  value_type=fields[name]['value_type']
  if value_type in enums:
   reverse={v:k for k,v in enums[value_type].items()}
   for entry in entries:
    if entry['literal_value'] not in reverse:raise ValueError('Initializer refers to unknown enum value')
    entry['enum_member']=reverse[entry['literal_value']]
 if report['source']['sha256']!=before or hashlib.sha256(assembly.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during occupation read')
 return {'schema_version':1,'origin':'installed_static_occupation_tool_maps','runtime_observed':False,'sources':[report['source']],'methods':{OWNER+'::.cctor':{'rva':report['methods'][OWNER+'::.cctor']['rva'],'signature':'000001','maps':maps}},'map_field_types':fields,'enum_constants':enums,'constructor_signatures':ctors,'tool_category_field_signatures':category_fields,'runtime_job':None,'runtime_class_stats':None,'notes':['These are three static tool-category maps, not executed selection logic or a physical loadout.','Occupation categories and named jobs are separate enum domains; animation map values remain unlabelled Int32 IDs.','No lookup priority, factory registration, availability of legacy tool markers or live class behavior is inferred.','No game code or assets are executed or exported; effective health, damage and timing remain unmeasured.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read_reference(a.installation)
 with a.output.open('x',encoding='utf8') as f:json.dump(d,f,ensure_ascii=False,indent=2);f.write('\n')
 print('Verified three static tool maps; runtime job and class parameters remain unknown.')
if __name__=='__main__':main()
