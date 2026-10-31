"""Read literal editor biome palettes from installed Lua without executing Lua."""
from __future__ import annotations
import argparse,hashlib,json,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BIOMES={'Green':'Summer','Desert':'Desert','Winter':'Winter'}
HEADER='local _t = {} _t.Add = function(k, v) (table.insert(_t, k))[k] = v end'
ROW=re.compile(r'_t\.Add\(\s*(TerrainType\.[A-Za-z]+|[1-6])\s*,\s*\{\s*Name\s*=\s*\|\|"(##[a-z0-9_]+)"\s*,\s*Icon\s*=\s*\|\|IconKeys\.([A-Za-z0-9_]+):Get64\(\)\s*\}\s*\)')
TERRAIN=['TerrainType.Grass','TerrainType.Snow','TerrainType.Pavement','TerrainType.ThickGrass','TerrainType.Clover']
def palette(text,kind):
 if not isinstance(text,str) or len(text)>65536 or kind not in ['Terrain','Plant']:raise ValueError('Unsupported palette input')
 value=text.strip()
 if not value.startswith(HEADER):raise ValueError('Unsupported palette initializer')
 value=value[len(HEADER):];rows=[]
 while value.lstrip().startswith('_t.Add'):
  value=value.lstrip();match=ROW.match(value)
  if not match:raise ValueError('Unsupported palette row')
  token,label,icon=match.groups();rows.append({'key':token if kind=='Terrain' else int(token) if token.isdecimal() else token,'name_key':label,'icon_symbol':icon});value=value[match.end():]
 expected=TERRAIN if kind=='Terrain' else list(range(1,7))
 if value.strip()!='return _t' or [r['key'] for r in rows]!=expected:raise ValueError('Missing, duplicate, reordered or executable palette content')
 return rows

def dispatch(text,kind):
 if kind not in ['Terrain','Plant']:raise ValueError('Unsupported dispatch kind')
 function='GetAppropriateTerrain' if kind=='Terrain' else 'GetAppropriatePlants';destination='_terrainMeta' if kind=='Terrain' else '_plantMeta'
 found=re.findall(r'local\s+'+function+r'\s*=\s*(.*?)\s*local\s+'+destination+r'\s*=\s*'+function+r'\(\)',text,re.S)
 if len(found)!=1:raise ValueError('Missing or duplicate biome dispatch')
 branches=[]
 for index,(biome,prefix) in enumerate(BIOMES.items()):
  branches.append(('if' if index==0 else 'elseif')+r'\s+GetBiomeName\(\)\s*==\s*"'+biome+r'"\s+then\s+return\s+Meta\.'+prefix+kind+r'Type\s*')
 pattern=r'function\(\)\s*'+''.join(branches)+r'end\s+end'
 if not re.fullmatch(pattern,found[0]):raise ValueError('Unsupported biome dispatch flow')
 return {biome:prefix+kind+'Type' for biome,prefix in BIOMES.items()}

def read(installation):
 installation=Path(installation).resolve();lua=installation/'Info/Lua';menu=lua/'LUI/Menus/WorldEditor/WeTerrainBrushSettingsMenu.lua';sources=[]
 def text(path):
  raw=path.read_bytes()
  if len(raw)>512*1024:raise ValueError('Installed source exceeds bound')
  sources.append({'path':str(path.resolve()),'sha256':hashlib.sha256(raw).hexdigest()});return raw.decode('utf-8-sig')
 ui=text(menu);terrain=dispatch(ui,'Terrain');plants=dispatch(ui,'Plant');biomes=[]
 for biome in BIOMES:
  rows={}
  for kind,mapping in [('Terrain',terrain),('Plant',plants)]:
   rows[kind.lower()]=palette(text(lua/('LUI/Meta/Meta_'+mapping[biome]+'.lua')),kind)
  biomes.append({'name':biome,'terrain_palette':terrain[biome],'plant_palette':plants[biome],'terrain':rows['terrain'],'plants':rows['plant']})
 return {'schema_version':1,'origin':'installed_static_editor_biome_palettes','runtime_observed':False,'target_game_version_verified':False,'sources':sources,'biomes':biomes,'terrain_enum_numeric_values':None,'runtime_materials_and_colors':None,'plant_prefab_links_and_resource_yields':None,'notes':['Literal editor Lua dispatch and UI name/icon symbols only. Lua was not executed.','Green dispatches to Summer metadata; Desert and Winter have their own metadata.','TerrainType symbols are surface selections, not proof of equality to Blockhold voxel IDs.','Labels are localization keys, not measured translated UI or runtime behavior. No saves or account data accessed.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);args=p.parse_args();report=read(args.installation);args.output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified3 literal biome dispatches,15 terrain rows,18 plant rows; runtime remains unobserved.')
if __name__=='__main__':main()
