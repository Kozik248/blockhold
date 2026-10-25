"""Read serialized factory/template hierarchy links; never claim runtime resolution."""
from __future__ import annotations
import argparse,hashlib,json,re,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'tools'),str(ROOT/'.godot/reference-tools')]
from read_reference_characters import component_info,component_payload,DRIVER
from read_reference_factory_keys import read_reference as factory_keys
FACTORY='Brix.External.Factories.Factory'
TEMPLATE='Brix.External.Factories.Templates.CloneTemplate'
PEEK_TEMPLATE='Brix.External.Factories.Templates.PeekTemplate'
TEMPLATE_BASE='Brix.External.Factories.Templates.FactoryTemplate'
TEMPLATE_TYPES=(TEMPLATE,PEEK_TEMPLATE)
NAME=re.compile(r'[A-Za-z_][A-Za-z0-9_]{0,127}\Z')
def positive(value):
 if type(value) is not int or value<=0:raise ValueError('Invalid local path ID')
 return value
def name(value):
 if not isinstance(value,str) or not NAME.fullmatch(value):raise ValueError('Invalid factory/template name')
 return value
def verify_template_type_bases(rows):
 if not isinstance(rows,list) or len(rows)!=2 or any(not isinstance(row,dict) for row in rows):raise ValueError('Missing concrete template inheritance')
 if {row.get('type') for row in rows}!=set(TEMPLATE_TYPES) or any(row.get('base')!=TEMPLATE_BASE for row in rows):raise ValueError('Unsupported concrete template base')
 return set(TEMPLATE_TYPES)
def read_template_type_bases(path):
 import dnfile
 before=hashlib.sha256(path.read_bytes()).hexdigest();pe=dnfile.dnPE(str(path));rows=[]
 for typ in pe.net.mdtables.TypeDef.rows:
  full=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  if full not in TEMPLATE_TYPES:continue
  base=typ.Extends.row
  rows.append({'type':full,'base':str(base.TypeNamespace)+'.'+str(base.TypeName)})
 verify_template_type_bases(rows)
 if hashlib.sha256(path.read_bytes()).hexdigest()!=before:raise ValueError('Template assembly changed during metadata read')
 return {'source':{'path':str(path),'sha256':before},'types':rows,'runtime_observed':False}

def template_links(keys,factories,templates):
 if not isinstance(keys,list) or not keys or not isinstance(factories,list) or not factories or not isinstance(templates,list):raise ValueError('Missing serialized graph')
 fmap={};fnames=set()
 for row in factories:
  ident=positive(row['game_object_path_id']);factory=name(row['name']);positive(row['component_path_id'])
  if ident in fmap or factory in fnames:raise ValueError('Duplicate factory')
  fmap[ident]=row;fnames.add(factory)
 available={};ids=set()
 for row in templates:
  ident=positive(row['game_object_path_id']);parent=positive(row['parent_game_object_path_id']);positive(row['component_path_id'])
  if ident in ids:raise ValueError('Duplicate template object')
  ids.add(ident)
  # Only direct children of a verified Factory are accepted. Nested templates
  # are unresolved until factory traversal rules are independently established.
  if parent not in fmap:continue
  kind=row.get('template_component_type',TEMPLATE)
  if kind not in TEMPLATE_TYPES:raise ValueError('Foreign component is not a FactoryTemplate')
  key=(fmap[parent]['name'],name(row['name']))
  handle=row.get('lua_handle')
  if handle is not None:name(handle);positive(row['driver_component_path_id'])
  if key in available:raise ValueError('Duplicate factory/template key')
  available[key]=row
 result=[];seen=set()
 for row in keys:
  key=(name(row['factory']),name(row['name']))
  if key in seen:raise ValueError('Duplicate static asset key')
  seen.add(key)
  if key not in available:continue
  template=available[key];factory=fmap[template['parent_game_object_path_id']]
  result.append({'factory':key[0],'name':key[1],'static_symbol':row['symbol'],
   'factory_game_object_path_id':factory['game_object_path_id'],'factory_component_path_id':factory['component_path_id'],
   'template_game_object_path_id':template['game_object_path_id'],'template_component_path_id':template['component_path_id'],'template_component_type':template.get('template_component_type',TEMPLATE),
   'lua_handle':template.get('lua_handle'),'driver_component_path_id':template.get('driver_component_path_id'),
   'evidence_kind':'serialized_direct_factory_child_and_static_key_match','runtime_asset_resolved':False})
 return result

def factory_scene_bindings(settings):
 if not isinstance(settings,dict) or settings.get('m_Version')!='5.6.5f1':raise ValueError('Unsupported Unity BuildSettings schema')
 scenes=settings.get('scenes')
 if not isinstance(scenes,list) or not scenes or len(scenes)>256:raise ValueError('Missing scene index map')
 for scene in scenes:
  if not isinstance(scene,str) or not scene.startswith('Assets/') or not scene.endswith('.unity') or len(scene)>512 or any(ord(c)<32 for c in scene) or '\\' in scene or '..' in Path(scene).parts:raise ValueError('Invalid local scene path')
 if len(set(scenes))!=len(scenes):raise ValueError('Duplicate scene path')
 required=[('Accessories','PropsFactory.unity'),('BuildResources','ResourcesFactory.unity'),('Blocks','StoneBlocksFactory.unity'),('Blocks','TerrainBlocksFactory.unity'),('Blocks','WoodBlocksFactory.unity'),('Blocks','RopeBridgeFactory.unity')]
 result=[]
 for group,leaf in required:
  matches=[i for i,path in enumerate(scenes) if path.endswith('/'+leaf)]
  if len(matches)!=1:raise ValueError('Missing or ambiguous factory scene '+leaf)
  index=matches[0];result.append({'factory':group,'scene_path':scenes[index],'scene_index':index,'source_level':'level'+str(index)})
 return result

def read_reference(installation):
 import importlib.metadata,UnityPy
 from UnityPy.helpers import TypeTreeHelper
 from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
 root=Path(installation)/'Castle Story_Data';settings_source=root/'globalgamemanagers'
 settings_sha=hashlib.sha256(settings_source.read_bytes()).hexdigest()
 settings_objects=[obj for obj in UnityPy.load(str(settings_source)).objects if obj.type.name=='BuildSettings']
 if len(settings_objects)!=1:raise ValueError('Missing or ambiguous BuildSettings object')
 bindings=factory_scene_bindings(settings_objects[0].read_typetree())
 if hashlib.sha256(settings_source.read_bytes()).hexdigest()!=settings_sha:raise ValueError('BuildSettings changed during read')
 inputs=[*(root/b['source_level'] for b in bindings),settings_source,root/'globalgamemanagers.assets',*sorted((root/'Managed').glob('*.dll'))]
 hashes={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs}
 keyproof=factory_keys(installation);keys=keyproof['keys'];typeproof=read_template_type_bases(root/'Managed/Brix.Core.dll')
 gen=TypeTreeGenerator('5.6.5f1');gen.load_local_dll_folder(str(root/'Managed'))
 boost=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None;links=[]
 try:
  for binding in bindings:
   group,level=binding['factory'],binding['source_level']
   factories=[];templates=[];env=UnityPy.load(str(root/level))
   for obj in env.objects:
    if obj.type.name!='GameObject':continue
    go=obj.read();components={};parent=None
    for entry in go.m_Component:
     comp=entry.component.deref()
     if comp.type.name=='Transform':
      tr=comp.read()
      if tr.m_Father.m_PathID:
       if tr.m_Father.m_FileID!=0:raise ValueError('External parent unsupported')
       ptr=tr.m_Father.deref_parse_as_object().m_GameObject
       if ptr.m_FileID!=0:raise ValueError('External parent GameObject unsupported')
       parent=ptr.m_PathID
     if comp.type.name!='MonoBehaviour':continue
     info=component_info(comp)
     if info is None or info['typename'] not in (FACTORY,*TEMPLATE_TYPES,DRIVER):continue
     if info['typename'] in components:raise ValueError('Duplicate selected component')
     tree=component_payload(comp,gen,info)
     if tree['m_GameObject']!={'m_FileID':0,'m_PathID':obj.path_id}:raise ValueError('Foreign component owner')
     components[info['typename']]=(comp.path_id,tree)
    if FACTORY in components and go.m_Name==group:
     factories.append({'name':go.m_Name,'game_object_path_id':obj.path_id,'component_path_id':components[FACTORY][0]})
    kinds=[kind for kind in TEMPLATE_TYPES if kind in components]
    if len(kinds)>1:raise ValueError('Ambiguous concrete template component')
    if not kinds or parent is None:continue
    kind=kinds[0]
    row={'name':go.m_Name,'game_object_path_id':obj.path_id,'parent_game_object_path_id':parent,'component_path_id':components[kind][0],'template_component_type':kind}
    if DRIVER in components:row.update(lua_handle=components[DRIVER][1]['Handle'],driver_component_path_id=components[DRIVER][0])
    templates.append(row)
   if len(factories)!=1:raise ValueError('Missing or ambiguous selected Factory in '+level)
   scene_links=template_links([row for row in keys if row['factory']==group],factories,templates)
   for row in scene_links:row['source_level']=level
   links.extend(scene_links)
 finally:TypeTreeHelper.read_typetree_boost=boost
 if len({row['static_symbol'] for row in links})!=len(links):raise ValueError('Ambiguous cross-scene static symbol')
 if any(hashlib.sha256(Path(p).read_bytes()).hexdigest()!=sha for p,sha in hashes.items()):raise ValueError('Source changed during read')
 return {'schema_version':1,'origin':'installed_serialized_factory_template_links','runtime_observed':False,'target_game_version_verified':False,
  'sources':[{'path':p,'sha256':sha} for p,sha in hashes.items()],
  'reader_versions':{n:importlib.metadata.version(n) for n in ('UnityPy','TypeTreeGeneratorAPI')},
  'unity_schema_version':'5.6.5f1','scene_index_bindings':bindings,'build_settings_path_id':settings_objects[0].path_id,'factory_key_sources':keyproof['sources'],'template_type_proof':typeproof,'links':links,'link_count':len(links),
  'unresolved_static_keys':[r for r in keys if (r['factory'],r['name']) not in {(v['factory'],v['name']) for v in links}],
  'notes':['Direct serialized hierarchy and a verified concrete FactoryTemplate are required; names alone do not establish a link.',
   'CloneTemplate and PeekTemplate inheritance is verified separately. Peek templates are not claimed to clone or spawn a physical world item.',
   'Path IDs are local to source_level; they must never be joined across different serialized files.',
   'Disabled components and inactive template objects are retained as serialized facts; no startup/registration or cloning was executed.',
   'Runtime overrides, recipe output quantities, effective damage and installed target version remain unverified. No assets exported.']}

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--installation',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args()
 result=read_reference(args.installation);args.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf-8')
 print(json.dumps({'serialized_links':result['link_count'],'unresolved_keys':len(result['unresolved_static_keys']),'runtime_observed':False}))
if __name__=='__main__':main()
