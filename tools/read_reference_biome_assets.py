"""Resolve serialized BiomeIndex links as metadata; never export textures/models or run the game."""
from __future__ import annotations
import argparse,hashlib,json,math,sys
from pathlib import Path
from read_reference_characters import component_info,component_payload
ROOT=Path(__file__).resolve().parents[1]
OWNER='Brix.Engine.Environment.BiomeIndex'
BIOMES=('Green','Desert','Winter')
def pointer(value):
 if not isinstance(value,dict) or set(value)!={'m_FileID','m_PathID'} or type(value['m_FileID']) is not int or type(value['m_PathID']) is not int or not 0<=value['m_FileID']<=2147483647 or not 0<value['m_PathID']<=9223372036854775807:raise ValueError('Invalid non-null serialized pointer')
 return dict(value)
def validate_index(tree):
 if not isinstance(tree,dict) or set(tree)!={'m_GameObject','m_Enabled','m_Script','m_Name','Biomes'} or tree['m_Enabled']!=1 or tree['m_Name']!='':raise ValueError('Unsupported biome component header')
 pointer(tree['m_GameObject']);pointer(tree['m_Script'])
 rows=tree['Biomes']
 if not isinstance(rows,list) or len(rows)!=3:raise ValueError('Expected three biome declarations')
 result=[]
 for expected,row in zip(BIOMES,rows):
  if not isinstance(row,dict) or set(row)!={'Name','BiomeMat','Plants','Trees','Boulders'} or row['Name']!=expected:raise ValueError('Missing, duplicate or reordered biome declaration')
  for key in ['BiomeMat','Trees','Boulders']:pointer(row[key])
  plants=row['Plants']
  if not isinstance(plants,list) or len(plants)!=6:raise ValueError('Expected six biome plant slots')
  pairs=[]
  for plant in plants:
   value=pointer(plant);pairs.append((value['m_FileID'],value['m_PathID']))
  if len(set(pairs))!=6:raise ValueError('Duplicate plant slot reference')
  result.append({'name':expected,'material':pointer(row['BiomeMat']),'plants':[pointer(x) for x in plants],'trees':pointer(row['Trees']),'boulders':pointer(row['Boulders'])})
 return result

def material_properties(colors,floats):
 def number(x):
  if type(x) not in [int,float] or not math.isfinite(x):raise ValueError('Non-finite serialized material number')
  return x
 vectors={};scalars={}
 for name,vector in colors:
  if not isinstance(name,str) or not name or name in vectors or not isinstance(vector,list) or len(vector)!=4:raise ValueError('Invalid material vector property')
  vectors[name]=[number(x) for x in vector]
 for name,value in floats:
  if not isinstance(name,str) or not name or name in scalars:raise ValueError('Invalid material scalar property')
  scalars[name]=number(value)
 return {'serialized_vector4_properties':vectors,'serialized_float_properties':scalars,'effective_rendered_colors':None}

def read(installation):
 import importlib.metadata,UnityPy
 from UnityPy.helpers import TypeTreeHelper
 from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
 from UnityPy.classes import PPtr
 B=Path(installation)/'Castle Story_Data';source=B/'level8';generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(B/'Managed'));env=UnityPy.load(str(source));original=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
 inputs={source,B/'globalgamemanagers.assets',*sorted((B/'Managed').glob('*.dll'))};before={p:hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs}
 try:
  matches=[]
  for obj in list(env.objects):
   if obj.type.name!='GameObject' or str(obj.read().m_Name)!='BiomeIndex':continue
   for entry in obj.read().m_Component:
    comp=entry.component.deref()
    if comp.type.name!='MonoBehaviour':continue
    info=component_info(comp)
    if info['typename']==OWNER:
     tree=component_payload(comp,generator,info)
     if tree['m_GameObject']!={'m_FileID':0,'m_PathID':obj.path_id}:raise ValueError('Biome component owner mismatch')
     matches.append((obj,comp,info,tree))
  if len(matches)!=1:raise ValueError('Missing or ambiguous BiomeIndex')
  obj,comp,info,tree=matches[0];biomes=[]
  def resolve(value):
   value=pointer(value);target=PPtr(m_FileID=value['m_FileID'],m_PathID=value['m_PathID'],assetsfile=comp.assets_file).deref();file=B/Path(target.assets_file.name).name
   if not file.is_file():raise ValueError('Resolved source unavailable')
   if file not in before:before[file]=hashlib.sha256(file.read_bytes()).hexdigest()
   return target,file
  def transform(value):
   target,file=resolve(value)
   if target.type.name!='Transform':raise ValueError('Biome prefab link is not Transform')
   game=target.read().m_GameObject.deref()
   if game.type.name!='GameObject':raise ValueError('Prefab transform owner is not GameObject')
   return {'source':str(file),'transform_path_id':target.path_id,'game_object_path_id':game.path_id,'name':str(game.read().m_Name)}
  for row in validate_index(tree):
   target,file=resolve(row['material'])
   if target.type.name!='Material':raise ValueError('Biome material pointer has wrong asset type')
   mat=target.read();properties=material_properties([(str(k),[float(v.r),float(v.g),float(v.b),float(v.a)]) for k,v in mat.m_SavedProperties.m_Colors],[(str(k),float(v)) for k,v in mat.m_SavedProperties.m_Floats])
   textures=[]
   for key,texture in mat.m_SavedProperties.m_TexEnvs:
    textures.append({'property':str(key),'pointer':{'m_FileID':texture.m_Texture.m_FileID,'m_PathID':texture.m_Texture.m_PathID}})
   biomes.append({'name':row['name'],'material':{'source':str(file),'path_id':target.path_id,'name':str(mat.m_Name),**properties,'serialized_texture_links':textures},'plants':[{'slot':index+1,**transform(p)} for index,p in enumerate(row['plants'])],'trees':transform(row['trees']),'boulders':transform(row['boulders'])})
  for p,sha in before.items():
   if hashlib.sha256(p.read_bytes()).hexdigest()!=sha:raise ValueError('Reference input changed during read')
  return {'schema_version':1,'origin':'installed_serialized_biome_index','runtime_observed':False,'target_game_version_verified':False,'sources':[{'path':str(p),'sha256':sha} for p,sha in sorted(before.items(),key=lambda item:str(item[0]))],'reader_versions':{n:importlib.metadata.version(n) for n in ['UnityPy','TypeTreeGeneratorAPI']},'component':{'owner':OWNER,'game_object_path_id':obj.path_id,'component_path_id':comp.path_id,'script_path_id':info['script_path_id'],'byte_size_verified':comp.byte_size},'biomes':biomes,'notes':['Complete component byte consumption and independent Unity header verified.','Prefab links resolve to Transform and owning GameObject; slot order is serialized, not an observed plant population.','Material Vector4 and scalar properties are raw shader inputs, not effective perceived biome colors. Texture links remain unresolved; no texture/model content exported.','No prefab yields, Lua slot binding, runtime chosen biome, renderer equivalence or1.1.10a version claim. No user saves read.']}
 finally:TypeTreeHelper.read_typetree_boost=original

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();a.output.write_text(json.dumps(read(a.installation),indent=2)+'\n',encoding='utf-8');print('Resolved3 biome materials,18 plant slots and6 tree/boulder links; runtime unobserved.')
if __name__=='__main__':main()
