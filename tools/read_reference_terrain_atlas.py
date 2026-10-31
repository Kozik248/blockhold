"""Read one built-in serialized terrain atlas and linked UV descriptors; no pixels/shaders/runtime."""
from __future__ import annotations
import argparse,hashlib,json,math
from pathlib import Path
from read_reference_characters import component_info,component_payload
from read_reference_biome_assets import pointer
OWNER='Brix.Engine.MondeAtlasComponent'
VISUAL='Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry'
PADDING='Brix.Engine.TerrainAtlas.TerrainAtlasPaddingSettings'
ENTRIES=[(0,0,'Empty'),(2,1,'Grass'),(4,1,'Mud'),(6,2,'Earth'),(8,3,'Rocks'),(38,3,'BlueCrystal'),(44,3,'OrangeCrystal'),(54,3,'Iron'),(55,1,'BlueCrystal'),(57,1,'OrangeCrystal'),(59,1,'Iron'),(3,1,'Snow'),(5,1,'Cobblestone'),(7,1,'ThickGrass'),(9,1,'Clover')]
CONVERSIONS=[(2,6),(4,6),(3,6),(5,6),(7,6),(9,6),(55,38),(57,44),(59,54)]
HEADER={'m_GameObject','m_Enabled','m_Script','m_Name'}
def integer(value,low=0,high=255):
 if type(value) is not int or not low<=value<=high:raise ValueError('Invalid serialized integer')
 return value
def finite(value):
 if type(value) not in (int,float) or not math.isfinite(value):raise ValueError('Invalid finite serialized number')
 return value
def vector(value,keys):
 if not isinstance(value,dict) or set(value)!=set(keys):raise ValueError('Wrong serialized vector fields')
 return {k:finite(value[k]) for k in keys}
def header(value,fields,asset=False):
 if not isinstance(value,dict) or set(value)!=HEADER|set(fields) or type(value['m_Enabled']) is not int or value['m_Enabled']!=1 or not isinstance(value['m_Name'],str):raise ValueError('Invalid complete component schema/header')
 pointer(value['m_Script'])
 if asset:
  if value['m_GameObject']!={'m_FileID':0,'m_PathID':0} or any(type(x) is not int for x in value['m_GameObject'].values()):raise ValueError('Scriptable descriptor has a scene owner')
 else:pointer(value['m_GameObject'])
def atlas_component(value):
 header(value,['atlas'])
 if value['m_Name']!='':raise ValueError('Unexpected atlas component name')
 a=value['atlas'];keys={'name','deepTypeTex','deepTypeColors','mapping','crustTypeConversions','paddingSettings','GrassType','SandType','EarthType','DefaultDeepType'}
 if not isinstance(a,dict) or set(a)!=keys or a['name']!='Terrain_LOD0':raise ValueError('Unsupported selected atlas schema/identity')
 pointer(a['deepTypeTex']);pointer(a['paddingSettings']);rows=a['mapping']
 if not isinstance(rows,list) or len(rows)!=len(ENTRIES):raise ValueError('Expected fifteen selected atlas mappings')
 result=[]
 for row,(kind,density,name) in zip(rows,ENTRIES):
  if not isinstance(row,dict) or set(row)!={'terrainType','densityLevel','visuals'} or integer(row['terrainType'])!=kind or integer(row['densityLevel'],0,3)!=density:raise ValueError('Missing/reordered atlas kind or density')
  result.append({'terrain_type':kind,'density_level':density,'expected_visual_name':name,'visual_pointer':pointer(row['visuals'])})
 c=a['crustTypeConversions']
 if not isinstance(c,list) or len(c)!=len(CONVERSIONS):raise ValueError('Wrong selected conversion count')
 for row,(light,dense) in zip(c,CONVERSIONS):
  if not isinstance(row,dict) or set(row)!={'lightType','denseType'} or integer(row['lightType'])!=light or integer(row['denseType'])!=dense:raise ValueError('Wrong selected light/dense conversion')
 defaults={key:integer(a[key]) for key in ['GrassType','SandType','EarthType','DefaultDeepType']}
 if defaults!={'GrassType':2,'SandType':4,'EarthType':6,'DefaultDeepType':6}:raise ValueError('Unsupported selected atlas defaults')
 colors=a['deepTypeColors']
 if not isinstance(colors,list) or len(colors)!=6:raise ValueError('Wrong selected deep-type color-key count')
 color_keys=[]
 for row in colors:
  if not isinstance(row,dict) or set(row)!={'color','type'}:raise ValueError('Wrong color lookup metadata')
  color_keys.append({'lookup_key_rgba':vector(row['color'],'rgba'),'terrain_type':integer(row['type'])})
 return {'name':a['name'],'entries':result,'light_dense_conversions':[{'light_type':x,'dense_type':y} for x,y in CONVERSIONS],'defaults':defaults,'deep_type_color_lookup_keys':color_keys,'deep_type_texture_pointer':pointer(a['deepTypeTex']),'padding_pointer':pointer(a['paddingSettings'])}
def visual_summary(value):
 header(value,['uv','useTransitions','uvTransition','layer','useSpecial','uvSpecial','useWeightedNoise','weightedNoise'],True)
 if not value['m_Name'] or len(value['m_Name'])>128:raise ValueError('Invalid descriptor name')
 noise=value['weightedNoise'];rows=['row0','row1','row2','row3']
 if not isinstance(noise,dict) or set(noise)!=set(rows):raise ValueError('Invalid selected weighted noise metadata')
 return {'name':value['m_Name'],'uv':vector(value['uv'],'xy'),'use_transitions':bool(integer(value['useTransitions'],0,1)),'transition_uv':vector(value['uvTransition'],'xy'),'layer':integer(value['layer'],0,255),'use_special':bool(integer(value['useSpecial'],0,1)),'special_uv':vector(value['uvSpecial'],'xy'),'use_weighted_noise':bool(integer(value['useWeightedNoise'],0,1)),'row_weights':{k:integer(noise[k],0,65535) for k in rows},'texture_pixels_or_appearance':None}
def padding_summary(value):
 header(value,['uvAtlasWidth','uvInnerDecal','uvOuterDecal'],True)
 if value['m_Name']!='UvPaddingSettings':raise ValueError('Wrong selected padding descriptor')
 width=integer(value['uvAtlasWidth'],1,32768);inner=integer(value['uvInnerDecal'],0,width);outer=integer(value['uvOuterDecal'],0,width)
 return {'name':value['m_Name'],'uv_atlas_width':width,'uv_inner_decal':inner,'uv_outer_decal':outer,'runtime_material_override_checked':False}
def link_visuals(entries,visuals):
 if not isinstance(visuals,list) or len(visuals)!=len(entries):raise ValueError('Missing selected visual descriptor')
 result=[]
 for entry,item in zip(entries,visuals):
  if not isinstance(item,dict) or set(item)!={'source','path_id','script','script_path_id','byte_size_verified','summary'} or item['script']!=VISUAL or not isinstance(item['source'],str) or not item['source']:raise ValueError('Wrong typed visual locator')
  integer(item['path_id'],1,2**63-1);integer(item['script_path_id'],1,2**63-1);integer(item['byte_size_verified'],1,2**31-1)
  if not isinstance(item['summary'],dict) or item['summary'].get('name')!=entry['expected_visual_name']:raise ValueError('Atlas kind points to unexpected named descriptor')
  result.append({'id':'terrain-type-'+str(entry['terrain_type']),'terrain_type':entry['terrain_type'],'density_level':entry['density_level'],**item})
 by={x['terrain_type']:x for x in result}
 for alias,base in [(55,38),(57,44),(59,54)]:
  if (by[alias]['source'],by[alias]['path_id'])!=(by[base]['source'],by[base]['path_id']):raise ValueError('Expected shared light/dense visual locator')
 if len({(x['source'],x['path_id']) for x in result})!=12:raise ValueError('Unexpected selected visual sharing')
 return result
def read(installation):
 import importlib.metadata,UnityPy
 from UnityPy.helpers import TypeTreeHelper
 from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
 from UnityPy.classes import PPtr
 B=Path(installation)/'Castle Story_Data';source=B/'level20';generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(B/'Managed'));env=UnityPy.load(str(source));original=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
 inputs={source,B/'globalgamemanagers.assets',*sorted((B/'Managed').glob('*.dll'))};before={p:hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs}
 try:
  matches=[]
  for obj in list(env.objects):
   if obj.type.name!='MonoBehaviour':continue
   info=component_info(obj)
   if info is not None and info['typename']==OWNER:matches.append((obj,info))
  if len(matches)!=1:raise ValueError('Missing or ambiguous atlas component in selected built-in scene')
  comp,info=matches[0];tree=component_payload(comp,generator,info);atlas=atlas_component(tree)
  game=PPtr(m_FileID=tree['m_GameObject']['m_FileID'],m_PathID=tree['m_GameObject']['m_PathID'],assetsfile=comp.assets_file).deref()
  if game.type.name!='GameObject':raise ValueError('Atlas component owner is not GameObject')
  def resolve(pointer_value):
   p=pointer(pointer_value);target=PPtr(m_FileID=p['m_FileID'],m_PathID=p['m_PathID'],assetsfile=comp.assets_file).deref();file=B/Path(target.assets_file.name).name
   if not file.is_file():raise ValueError('Resolved metadata source unavailable')
   if file not in before:before[file]=hashlib.sha256(file.read_bytes()).hexdigest()
   return target,file
  visuals=[]
  for row in atlas['entries']:
   target,file=resolve(row['visual_pointer'])
   if target.type.name!='MonoBehaviour':raise ValueError('Visual pointer is not typed descriptor')
   ti=component_info(target)
   if ti is None or ti['typename']!=VISUAL:raise ValueError('Visual descriptor has wrong script')
   summary=visual_summary(component_payload(target,generator,ti));visuals.append({'source':str(file),'path_id':target.path_id,'script':VISUAL,'script_path_id':ti['script_path_id'],'byte_size_verified':target.byte_size,'summary':summary})
  target,file=resolve(atlas['padding_pointer'])
  if target.type.name!='MonoBehaviour':raise ValueError('Padding pointer is not typed descriptor')
  ti=component_info(target)
  if ti is None or ti['typename']!=PADDING:raise ValueError('Padding descriptor has wrong script')
  padding={'source':str(file),'path_id':target.path_id,'script_path_id':ti['script_path_id'],'byte_size_verified':target.byte_size,**padding_summary(component_payload(target,generator,ti))}
  target,file=resolve(atlas['deep_type_texture_pointer'])
  if target.type.name!='Texture2D':raise ValueError('Deep-type pointer is not Texture2D')
  deep_texture={'source':str(file),'path_id':target.path_id,'asset_type':'Texture2D','pixels_read':False}
  linked=link_visuals(atlas['entries'],visuals)
  for p,sha in before.items():
   if hashlib.sha256(p.read_bytes()).hexdigest()!=sha:raise ValueError('Reference input changed during metadata read')
  return {'schema_version':1,'origin':'installed_serialized_terrain_atlas_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':[{'path':str(p),'sha256':sha} for p,sha in sorted(before.items(),key=lambda x:str(x[0]))],'reader_versions':{n:importlib.metadata.version(n) for n in ['UnityPy','TypeTreeGeneratorAPI']},'component':{'owner':OWNER,'source':str(source),'game_object_name':str(game.read().m_Name),'game_object_path_id':game.path_id,'component_path_id':comp.path_id,'script_path_id':info['script_path_id'],'byte_size_verified':comp.byte_size},'atlas_name':atlas['name'],'entries':linked,'light_dense_conversions':atlas['light_dense_conversions'],'defaults':atlas['defaults'],'deep_type_color_lookup_keys':atlas['deep_type_color_lookup_keys'],'deep_type_texture':deep_texture,'padding':padding,'entry_count':15,'unique_visual_descriptors':12,'active_runtime_atlas':None,'uv_coordinate_unit':None,'effective_rendered_colors':None,'notes':['One selected built-in level20 component, not proof every game/editor instance uses it or that runtime overrides are absent. Complete serialized component/descriptor byte consumption verified.','Terrain type values are serialized lookup keys, not direct four-bit VoxelMeshInfo tile indices. Their active renderer connection is not established here.','Visual names, UVs, transitions, layers, special coordinates and row weights are typed metadata only. No texture pixels or shader programs interpreted/exported.','Snow and Empty share base uv(3,3) while transition metadata differ. Do not infer appearance solely from one coordinate or descriptor name.','Deep-type color tuples are lookup keys, not final terrain colors; density/conversion fields are recorded without inventing gameplay drops. No Blockhold material or map schema changed.']}
 finally:TypeTreeHelper.read_typetree_boost=original
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified15 serialized atlas rows,12visual descriptors and padding; active rendering remains unobserved.')
if __name__=='__main__':main()
