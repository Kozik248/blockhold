"""Read scalar physical-prefab semantic quantities, never infer consumed build costs."""
from __future__ import annotations
import argparse,hashlib,json,re,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'tools'),str(ROOT/'.godot/reference-tools')]
from read_reference_characters import component_info,component_payload
from read_reference_semantics import unique_object
APPEARANCE='Brix.Game.Semantique.Apparence';BLUEPRINT='Brix.Game.Components.Blueprint';DRIVER='Brix.Lua.LuaDriver'
NAMES={'level9':{'RawIron':'RawIron','RawFiber':'Plant','Rope':'Rope','Fabric':'Fabric','RawGlass':'RawGlass','GlassIngot':'Glass','IronIngot':'Iron','RawOrangeCrystal':'OrangeCrystal','Cog':'Cog','PurifiedBrimstone':'PurifiedBrimstone','RawStone':'Stones'},'level15':{'Stone_Brick':'StoneBlock','Stone_DoubleBrick':'StoneBlock'},'level17':{'Wood_DoublePlank_AA':'PlankBlock','Wood_SinglePlank':'PlankBlock','Wood_SingleLog':'WoodBlock'}}
QUANTIFIED=frozenset(tag for names in NAMES.values() for tag in names.values())
MARKERS=frozenset(('Libre','Granulaire','StoredGeneric'))
def reject_constant(value):raise ValueError('Non-finite semantic JSON')
def descriptor(container):
 if not isinstance(container,dict) or set(container)!={'adjectives','md5'} or not isinstance(container['adjectives'],str) or len(container['adjectives'])>1024*1024:raise ValueError('Invalid descriptor container')
 text=container['adjectives']
 if not isinstance(container['md5'],str) or not re.fullmatch('[0-9a-f]{32}',container['md5']) or hashlib.md5(text.encode('utf-8')).hexdigest()!=container['md5']:raise ValueError('Descriptor digest mismatch')
 rows=json.loads(text,object_pairs_hook=unique_object,parse_constant=reject_constant)
 if not isinstance(rows,list) or not rows or len(rows)>32:raise ValueError('Invalid descriptor array')
 quantities={};markers=[];seen=set()
 for row in rows:
  if not isinstance(row,dict) or not isinstance(row.get('$type'),str):raise ValueError('Missing inert type tag')
  match=re.fullmatch(r'Brix\.Game\.AI\.([A-Za-z]+), Assembly-CSharp-firstpass',row['$type'])
  if not match:raise ValueError('Unexpected semantic namespace')
  tag=match.group(1)
  if tag in seen or tag not in QUANTIFIED|MARKERS|{'Encombrement'}:raise ValueError('Unknown or duplicate descriptor tag')
  seen.add(tag)
  if tag in MARKERS:
   if set(row)!={'$type'}:raise ValueError('Unexpected marker fields')
   markers.append(tag);continue
  expected={'$type','_valeur','valeur'} if tag=='Encombrement' else {'$type','Profile','_valeur','valeur'}
  if set(row)!=expected or tag!='Encombrement' and not isinstance(row['Profile'],dict):raise ValueError('Unexpected quantity fields')
  value=row['_valeur']
  if type(value) is not int or type(row['valeur']) is not int or value!=row['valeur'] or not 1<=value<=10000:raise ValueError('Invalid or conflicting descriptor quantities')
  quantities[tag]=value
 if not QUANTIFIED.intersection(quantities):raise ValueError('No material semantic quantity')
 return {'quantities':quantities,'markers':sorted(markers)}
def summary(source,name,container):
 if source not in NAMES or name not in NAMES[source]:raise ValueError('Unknown physical prefab')
 facts=descriptor(container);wanted=NAMES[source][name]
 if set(facts['quantities']).intersection(QUANTIFIED)!={wanted}:raise ValueError('Unexpected material tag for named prefab')
 return {'source_asset':source,'object_name':name,'material_semantic_tag':wanted,'serialized_material_quantity':facts['quantities'][wanted],'serialized_quantities':facts['quantities'],'markers':facts['markers'],'runtime_item_quantity_observed':False,'runtime_build_consumption':None,'interchangeability_with_same_tag_verified':False}
def physical_components(pairs):
 components={};duplicates=set()
 for typename,value in pairs:
  if typename in components and typename in (APPEARANCE,BLUEPRINT,DRIVER):duplicates.add(typename)
  components[typename]=value
 if BLUEPRINT in components or APPEARANCE not in components or not any(t in components for t in ('Brix.Game.Components.Soulevable','.Grip','Brix.Legacy.BlocLibre')):return {}
 if duplicates:raise ValueError('Duplicate selected component on physical prefab')
 return components
def read_reference(installation):
 import importlib.metadata,UnityPy
 from UnityPy.helpers import TypeTreeHelper
 from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
 base=Path(installation)/'Castle Story_Data'
 sources=[*(base/name for name in NAMES),base/'globalgamemanagers.assets',*sorted((base/'Managed').glob('*.dll'))]
 before={p:hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}
 generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(base/'Managed'))
 previous=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None;records=[]
 try:
  for source,names in NAMES.items():
   for obj in UnityPy.load(str(base/source)).objects:
    if obj.type.name!='GameObject':continue
    go=obj.read()
    if go.m_Name not in names:continue
    pairs=[]
    for entry in go.m_Component:
     comp=entry.component.deref()
     if comp.type.name!='MonoBehaviour':continue
     info=component_info(comp)
     if info:pairs.append((info['typename'],(comp,info)))
    components=physical_components(pairs)
    if not components:continue
    comp,info=components[APPEARANCE];payload=component_payload(comp,generator,info)
    record=summary(source,go.m_Name,payload['description']['_dicoAdjectifs'])
    record.update(game_object_path_id=obj.path_id,component_path_id=comp.path_id,component_byte_size_verified=comp.byte_size,script_path_id=info['script_path_id'])
    record['factory_driver_handle']=component_payload(components[DRIVER][0],generator,components[DRIVER][1]).get('Handle') if DRIVER in components else None
    records.append(record)
  expected={(source,name) for source,names in NAMES.items() for name in names}
  if len(records)!=len(expected) or {(r['source_asset'],r['object_name']) for r in records}!=expected:raise ValueError('Missing or duplicate physical prefabs')
  if any(hashlib.sha256(p.read_bytes()).hexdigest()!=before[p] for p in sources):raise ValueError('Installed source changed during descriptor read')
  return {'schema_version':1,'origin':'installed_serialized_resource_descriptors','runtime_observed':False,'target_game_version_verified':False,'unity_schema_version':'5.6.5f1','sources':[{'path':str(p),'sha256':before[p]} for p in sources],'reader_versions':{name:importlib.metadata.version(name) for name in ('UnityPy','TypeTreeGeneratorAPI')},'resources':records,'notes':['Scalar semantic quantities and locators only; full bytes/header/digest checked. No assets, game code or delegates are exported or executed.','The serialized prefab material quantity is not a runtime observation or a proof that variants with the same tag are interchangeable.','Stone_Brick and Stone_DoubleBrick both carry StoneBlock1; Wood_DoublePlank_AA and Wood_SinglePlank both carry PlankBlock1. Names do not imply twice the semantic quantity.','RawStone uses Stones; a crafted stone block uses StoneBlock. RawIron and Iron remain distinct.','No building costs, recipe timing, stack capacity, carrying capacity or default gameplay values are inferred.']}
 finally:TypeTreeHelper.read_typetree_boost=previous
def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--installation',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
 args=parser.parse_args();result=read_reference(args.installation)
 args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print('Verified',len(result['resources']),'named physical prefab descriptors; runtime quantities/consumption remain unobserved.')
if __name__=='__main__':main()
