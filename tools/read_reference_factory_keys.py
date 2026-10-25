"""Resolve recipe product factory symbols into verified static AssetKey pairs.
No assembly execution, asset loading or runtime/item equivalence inference.
"""
from __future__ import annotations
import argparse,hashlib,json,re,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.godot/reference-tools'))
GROUPS=('BuildResources','Accessories','Blocks')
PREFIX='Brix.External.Factories.'
NAME=re.compile(r'[A-Za-z_][A-Za-z0-9_]{0,127}\Z')
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def decode_keys(rows,group):
 if group not in GROUPS or not isinstance(rows,list) or not rows or len(rows)>4097 or rows[-1].get('op')!='ret' or rows[-1].get('value') is not None or (len(rows)-1)%4:raise ValueError('Unsupported factory initializer')
 owner=PREFIX+group;keys=[];seen=set()
 for index in range(0,len(rows)-1,4):
  a,b,c,d=rows[index:index+4]
  if [a.get('op'),b.get('op'),c.get('op'),d.get('op')]!=['ldstr','ldstr','newobj','stsfld'] or a.get('value')!=group or not isinstance(b.get('value'),str) or not NAME.fullmatch(b['value']) or c.get('value')!='.AssetKey::.ctor' or c.get('signature')!='2002010e0e':raise ValueError('Factory key does not use verified two-string constructor')
  field=d.get('value')
  if not isinstance(field,str) or not field.startswith(owner+'::') or not NAME.fullmatch(field[len(owner)+2:]) or field in seen:raise ValueError('Foreign or duplicate factory symbol')
  seen.add(field);keys.append({'symbol':field,'factory':group,'name':b['value'],'constructor_signature':'2002010e0e','initializer_offset':a.get('offset')})
 if not keys:raise ValueError('Empty factory group')
 return {'keys':keys,'runtime_asset_resolved':False,'prefab_or_material_equivalence_verified':False}
def constructor(rows):
 expected=[('ldarg.0',None),('call','System.Object::.ctor'),('ldarg.0',None),('ldarg.1',None),('stfld','.AssetKey::Factory'),('ldarg.0',None),('ldarg.2',None),('stfld','.AssetKey::Name'),('ret',None)]
 if [(r.get('op'),r.get('value')) for r in rows]!=expected or rows[1].get('signature')!='200001':raise ValueError('Unsupported AssetKey constructor dataflow')
 return {'argument1_stored_in':'AssetKey.Factory','argument2_stored_in':'AssetKey.Name','string_normalization_in_body':False,'runtime_asset_loaded':False}
def read_methods(path,requests):
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 from dncil.clr.token import Token
 before=digest(path);pe=dnfile.dnPE(str(path));owners={};methods={}
 for typ in pe.net.mdtables.TypeDef.rows:
  owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  for item in [*typ.FieldList,*typ.MethodList]:owners[id(item.row)]=owner
  for item in typ.MethodList:methods.setdefault(owner+'::'+str(item.row.Name),[]).append(item.row)
 def symbol(token):
  if token.table==0x70:return pe.net.user_strings.get(token.rid).value,None
  table={4:'Field',6:'MethodDef',10:'MemberRef'}.get(token.table)
  if table is None:raise ValueError('Unsupported constructor metadata token')
  values=getattr(pe.net.mdtables,table).rows
  if token.rid<1 or token.rid>len(values):raise ValueError('Invalid metadata token index')
  row=values[token.rid-1];owner=owners.get(id(row))
  if owner is None:
   cls=row.Class.row
   if not hasattr(cls,'TypeName'):raise ValueError('Unsupported constructor owner')
   owner=str(cls.TypeNamespace)+'.'+str(cls.TypeName)
  return owner+'::'+str(row.Name),row.Signature.value.hex() if hasattr(row,'Signature') else None
 result={}
 for name,(signature,decoder) in requests.items():
  candidates=[m for m in methods.get(name,[]) if m.Signature.value.hex()==signature]
  if len(candidates)!=1:raise ValueError('Missing or ambiguous selected method: '+name)
  method=candidates[0];rows=[]
  for ins in read_method_body_from_bytes(pe.get_data(method.Rva)).instructions:
   if ins.opcode.name=='nop':continue
   value=ins.operand;sig=None
   if isinstance(value,Token):value,sig=symbol(value)
   row={'op':ins.opcode.name,'value':value,'offset':ins.offset}
   if sig is not None:row['signature']=sig
   rows.append(row)
  result[name]={'rva':method.Rva,'signature':signature,'facts':decoder(rows)}
 if digest(path)!=before:raise ValueError('Assembly changed during read')
 return result,{'path':str(path),'sha256':before}
def read_reference(installation):
 managed=Path(installation)/'Castle Story_Data/Managed'
 factories,source=read_methods(managed/'Assembly-CSharp-firstpass.dll',{PREFIX+group+'::.cctor':('000001',lambda rows,group=group:decode_keys(rows,group)) for group in GROUPS})
 core,core_source=read_methods(managed/'Brix.Core.dll',{'.AssetKey::.ctor':('2002010e0e',constructor)})
 entries=[entry for group in factories.values() for entry in group['facts']['keys']]
 return {'schema_version':1,'origin':'installed_static_factory_asset_keys','runtime_observed':False,'target_game_version_verified':False,'sources':[source,core_source],'methods':{**factories,**core},'keys':entries,'key_count':len(entries),'notes':['No game assemblies executed or assets copied.','AssetKey strings are static constructor values, not proof of a resolved prefab, item quantity, runtime override or material interchangeability.','Gameplay catalogs are unchanged.']}
def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--installation',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args();result=read_reference(args.installation);args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified',result['key_count'],'static factory asset keys; runtime resolution unobserved.')
if __name__=='__main__':main()
