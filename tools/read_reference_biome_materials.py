"""Read biome shader declarations and Texture2D metadata, without exporting shader programs or pixels."""
from __future__ import annotations
import argparse,hashlib,importlib.metadata,json,math
from pathlib import Path
from read_reference_biome_assets import read as read_index,pointer,BIOMES
SHADER='Castle Story/Terrain/Terrain 2 MultiTrans'
PROPERTIES=(('_Color',0),('_MainTex',4),('_NormalTex',4),('_TransTex',4),('_TransNormalTex',4),('_SpecularTex',4),('_SpecColor',0),('_SpecularLevel',3),('_Gloss',3),('_Offset',2))
TEXTURES={name for name,kind in PROPERTIES if kind==4}
def integer(value,low,high):
 if type(value) is not int or not low<=value<=high:raise ValueError('Invalid bounded integer metadata')
 return value
def number(value):
 if type(value) not in (int,float) or not math.isfinite(value):raise ValueError('Invalid finite numeric metadata')
 return value
def text(value,maximum=256,empty=False):
 if not isinstance(value,str) or (not value and not empty) or len(value)>maximum:raise ValueError('Invalid text metadata')
 return value
def vector2(value):
 if not isinstance(value,dict) or set(value)!={'x','y'}:raise ValueError('Invalid serialized Vector2')
 return {k:number(value[k]) for k in ('x','y')}
def texture_summary(value):
 if not isinstance(value,dict) or set(value)!={'name','width','height','format','mip_count','dimension','image_count'}:raise ValueError('Invalid Texture2D metadata schema')
 result={'name':text(value['name']),'width':integer(value['width'],1,32768),'height':integer(value['height'],1,32768),'format':integer(value['format'],0,1024),'mip_count':integer(value['mip_count'],1,32),'dimension':integer(value['dimension'],2,2),'image_count':integer(value['image_count'],1,1)}
 return result

def property_from_tree(prop):
 expected={'m_Name','m_Description','m_Attributes','m_Type','m_Flags','m_DefTexture'}|{'m_DefValue['+str(i)+']' for i in range(4)}
 if not isinstance(prop,dict) or set(prop)!=expected:raise ValueError('Unexpected raw serialized shader property fields')
 default=prop['m_DefTexture']
 if not isinstance(default,dict) or set(default)!={'m_DefaultName','m_TexDim'}:raise ValueError('Unexpected raw texture-default fields')
 return {'name':prop['m_Name'],'description':prop['m_Description'],'type':prop['m_Type'],'flags':prop['m_Flags'],'attributes':prop['m_Attributes'],'defaults':[prop['m_DefValue['+str(i)+']'] for i in range(4)],'texture_default':{'name':default['m_DefaultName'],'dimension':default['m_TexDim']}}

def shader_summary(name,rows):
 if name!=SHADER or not isinstance(rows,list) or len(rows)!=len(PROPERTIES):raise ValueError('Unsupported biome shader declaration')
 result=[]
 for row,(expected,kind) in zip(rows,PROPERTIES):
  if not isinstance(row,dict) or set(row)!={'name','description','type','flags','attributes','defaults','texture_default'} or row['name']!=expected or type(row['type']) is not int or row['type']!=kind:raise ValueError('Missing, reordered or mistyped shader property')
  defaults=row['defaults'];attrs=row['attributes'];default=row['texture_default']
  if not isinstance(defaults,list) or len(defaults)!=4 or not isinstance(attrs,list) or len(attrs)>64:raise ValueError('Invalid shader property payload')
  if not isinstance(default,dict) or set(default)!={'name','dimension'}:raise ValueError('Invalid shader texture default')
  dimension=integer(default['dimension'],1,4)
  if kind==4 and dimension!=2:raise ValueError('Expected declared 2D texture slot')
  result.append({'name':expected,'description':text(row['description'],empty=True),'type':kind,'flags':integer(row['flags'],0,2**32-1),'attributes':[text(x) for x in attrs],'defaults':[number(x) for x in defaults],'texture_default':{'name':text(default['name'],64,True),'dimension':dimension}})
 return {'name':name,'declared_properties':result,'atlas_layout':None,'effective_rendered_colors':None}

def binding_summary(rows):
 if not isinstance(rows,list) or len(rows)!=5 or {row.get('property') for row in rows if isinstance(row,dict)}!=TEXTURES:raise ValueError('Expected five distinct material texture bindings')
 result=[]
 for row in rows:
  if not isinstance(row,dict) or set(row)!={'property','scale','offset','texture'}:raise ValueError('Invalid texture binding schema')
  texture=row['texture']
  if texture is not None:
   if not isinstance(texture,dict) or set(texture)!={'source','path_id','metadata'}:raise ValueError('Invalid texture locator')
   texture={'source':text(texture['source'],1024),'path_id':integer(texture['path_id'],1,2**63-1),'metadata':texture_summary(texture['metadata'])}
  result.append({'property':row['property'],'serialized_scale':vector2(row['scale']),'serialized_offset':vector2(row['offset']),'texture':texture,'runtime_binding_observed':False})
 return result

def identity_summary(value):
 if not isinstance(value,dict) or set(value)!={'company','product','bundle_version','unity_version'} or value['product']!='Castle Story':raise ValueError('Unexpected serialized build identity')
 return {'company':text(value['company']),'product':value['product'],'serialized_bundle_version':text(value['bundle_version']),'unity_version':text(value['unity_version']),'game_version':None,'target_game_version_verified':False}

def read(installation):
 import UnityPy
 from UnityPy.classes import PPtr
 from UnityPy.enums import TextureFormat
 B=(Path(installation)/'Castle Story_Data').resolve();index=read_index(installation);before={Path(x['path']).resolve():x['sha256'] for x in index['sources']};environments={}
 def touch(path):
  path=Path(path).resolve();path.relative_to(B)
  if not path.is_file():raise ValueError('Resolved asset file unavailable')
  if path not in before:before[path]=hashlib.sha256(path.read_bytes()).hexdigest()
  return path
 def resolve(owner,value):
  value=pointer(value);target=PPtr(m_FileID=value['m_FileID'],m_PathID=value['m_PathID'],assetsfile=owner.assets_file).deref();path=touch(B/Path(target.assets_file.name).name)
  return target,path
 biomes=[]
 for row in index['biomes']:
  path=touch(row['material']['source'])
  if path not in environments:environments[path]=UnityPy.load(str(path))
  matches=[obj for obj in environments[path].objects if obj.path_id==row['material']['path_id'] and obj.type.name=='Material']
  if len(matches)!=1:raise ValueError('Missing or ambiguous indexed material')
  obj=matches[0];mat=obj.read();obj.read_typetree(check_read=True)
  if mat.m_Name!=row['material']['name']:raise ValueError('Material name changed from verified index')
  shader,shader_path=resolve(obj,{'m_FileID':mat.m_Shader.m_FileID,'m_PathID':mat.m_Shader.m_PathID})
  if shader.type.name!='Shader':raise ValueError('Material shader pointer has wrong type')
  parsed=shader.read_typetree(check_read=True)['m_ParsedForm'];properties=[]
  for prop in parsed['m_PropInfo']['m_Props']:
   properties.append(property_from_tree(prop))
  summary=shader_summary(parsed['m_Name'],properties);summary.update(source=str(shader_path),path_id=shader.path_id)
  links=[]
  for key,env in mat.m_SavedProperties.m_TexEnvs:
   ref={'m_FileID':env.m_Texture.m_FileID,'m_PathID':env.m_Texture.m_PathID};texture=None
   if ref['m_PathID']==0:
    if ref!={'m_FileID':0,'m_PathID':0}:raise ValueError('Malformed null texture pointer')
   else:
    target,target_path=resolve(obj,ref)
    if target.type.name!='Texture2D':raise ValueError('Material texture pointer has wrong type')
    tree=target.read_typetree(check_read=True);metadata={'name':tree['m_Name'],'width':tree['m_Width'],'height':tree['m_Height'],'format':tree['m_TextureFormat'],'mip_count':tree['m_MipCount'],'dimension':tree['m_TextureDimension'],'image_count':tree['m_ImageCount']}
    texture={'source':str(target_path),'path_id':target.path_id,'metadata':metadata}
   links.append({'property':str(key),'scale':{'x':env.m_Scale.x,'y':env.m_Scale.y},'offset':{'x':env.m_Offset.x,'y':env.m_Offset.y},'texture':texture})
  links=binding_summary(links)
  for link in links:
   if link['texture'] is not None:
    code=link['texture']['metadata']['format']
    try:link['texture']['metadata']['format_name']=TextureFormat(code).name
    except ValueError:link['texture']['metadata']['format_name']=None
  biomes.append({'name':row['name'],'material':{'source':str(path),'path_id':obj.path_id,'name':str(mat.m_Name)},'shader':summary,'texture_bindings':links})
 if [x['name'] for x in biomes]!=list(BIOMES):raise ValueError('Biome order mismatch')
 settings=touch(B/'globalgamemanagers');environment=UnityPy.load(str(settings));identities={}
 for obj in environment.objects:
  if obj.type.name in ['PlayerSettings','BuildSettings']:
   if obj.type.name in identities:raise ValueError('Ambiguous serialized settings')
   identities[obj.type.name]=obj.read_typetree(check_read=True)
 player=identities['PlayerSettings'];build=identities['BuildSettings'];identity=identity_summary({'company':player['companyName'],'product':player['productName'],'bundle_version':player['bundleVersion'],'unity_version':build['m_Version']})
 for path,sha in before.items():
  if hashlib.sha256(path.read_bytes()).hexdigest()!=sha:raise ValueError('Reference input changed during read')
 return {'schema_version':1,'origin':'installed_serialized_biome_material_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':[{'path':str(p),'sha256':sha} for p,sha in sorted(before.items(),key=lambda x:str(x[0]))],'reader_versions':index['reader_versions'],'biomes':biomes,'serialized_build_identity':identity,'texture_pixels_exported':False,'shader_programs_exported':False,'notes':['Complete native asset type-tree reads checked; pointers resolve to Shader and Texture2D before interpretation.','Shader property declarations and saved texture bindings are static metadata, not observed runtime overrides.','Texture dimensions/formats/mips and raw Vector2 scale/offset do not prove atlas tile coordinates or effective perceived colors.','PlayerSettings bundleVersion and BuildSettings engine version are not independently verified game build/version; target1.1.10a remains unverified.','No texture pixels, shader programs, prefab meshes or user saves are exported.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);args=p.parse_args();report=read(args.installation);args.output.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8');print('Verified3 biome materials, shared shader declarations and15 texture metadata links; runtime unobserved.')
if __name__=='__main__':main()
