"""Verify biome selection IL and enum metadata without executing game methods."""
from __future__ import annotations
import argparse,hashlib,json,sys
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
ROOT=Path(__file__).resolve().parents[1]
MAP='Brix.Assets.Asset_Map::biomeName';GET='.GameParam::get_Map';EQ='System.String::op_Equality';BIOME='Brix.Engine.Environment.Biome'
NAME=[('call',GET),('ldfld',MAP),('ret',None)]
TYPE=[]
for n,(biome,op) in enumerate([('Green','ldc.i4.0'),('Desert','ldc.i4.1'),('Winter','ldc.i4.2')]):TYPE += [('call',GET),('ldfld',MAP),('ldstr',biome),('call',EQ),('brfalse',(n+1)*7),(op,None),('ret',None)]
TYPE += [('ldc.i4.0',None),('ret',None)]
PREDICATE=[('ldarg.0',None),('ldfld',BIOME+'::Name'),('call',GET),('ldfld',MAP),('call',EQ),('ret',None)]
LOAD=[('ldsfld','Brix.External.Factories.Environment::BiomeIndex'),('call','Brix.External.Factories.Factory::Peek'),('callvirt','UnityEngine.GameObject::GetComponent'),('stloc.0',None),('ldloc.0',None),('ldfld','Brix.Engine.Environment.BiomeIndex::Biomes'),('call','Smooth.Slinq.Slinqable::Slinq'),('stloc.2',None),('ldloca.s',2),('ldsfld','.GameParam::<>f__am$cache0'),('brtrue.s',16),('ldnull',None),('ldftn','.GameParam::<BiomeToLoad>m__0'),('newobj','Smooth.Delegates.DelegateFunc`2::.ctor'),('stsfld','.GameParam::<>f__am$cache0'),('ldsfld','.GameParam::<>f__am$cache0'),('call','Smooth.Slinq.Slinq`2::First'),('stloc.1',None),('ldloc.1',None),('ret',None)]
# The cache branch jumps to the field load, before First.
LOAD[10]=('brtrue.s',15)
SHAPES={'GetBiomeName':NAME,'GetBiomeType':TYPE,'BiomeToLoad':LOAD,'<BiomeToLoad>m__0':PREDICATE}
SIG={GET:'00001292c0',EQ:'0002020e0e','Brix.External.Factories.Factory::Peek':'00011281d9128819','UnityEngine.GameObject::GetComponent':'3001001e00','Smooth.Slinq.Slinqable::Slinq':'100101151187b5021e00151187b9011e00151284b5011e00','.GameParam::<BiomeToLoad>m__0':'00010212945c','Smooth.Delegates.DelegateFunc`2::.ctor':'2002011c18','Smooth.Slinq.Slinq`2::First':'20011300151287c102130002'}
ENUMS={'Brix.Engine.Environment.BiomeType':{'Green':0,'Desert':1,'Winter':2},'Brix.Engine.FlatWorld.TerrainType':{'Empty':0,'Grass':2,'Snow':3,'Sand':4,'Pavement':5,'Earth':6,'ThickGrass':7,'Stone':8,'Clover':9,'BlueCrystal':38,'OrangeCrystal':44,'Internal':255},'Brix.Engine.VoxelTerrainType':{'Empty':0,'Grass':2,'Snow':3,'Sand':4,'Pavement':5,'Earth':6,'ThickGrass':7,'Stone':8,'Clover':9,'Internal':255,'Brick':1,'BlueCrystal':38,'OrangeCrystal':44,'Iron':54,'BlueCrystalCrust':55,'OrangeCrystalCrust':57,'IronCrust':59}}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete biome flow')
 for index,(op,value) in enumerate(SHAPES[name]):
  if op.startswith('br'):value=rows[value]['offset']
  instruction(rows[index],op,value,SIG.get(value) if op in ['call','callvirt','newobj','ldftn'] else None)
 if name=='BiomeToLoad':
  for index,signature,typ in [(2,'0a01129458','Brix.Engine.Environment.BiomeIndex'),(6,'0a0112945c',BIOME)]:
   if rows[index].get('generic_signature')!=signature or rows[index].get('generic_type')!=typ:raise ValueError('Biome generic target mismatch')
 return {'GetBiomeName':{'source_field':MAP},'GetBiomeType':{'exact_name_codes':{'Green':0,'Desert':1,'Winter':2},'unmatched_code':0,'proves_renderer_fallback':False},'<BiomeToLoad>m__0':{'predicate':'Biome.Name == GameParam.Map.biomeName','comparison':EQ},'BiomeToLoad':{'source':'Environment.BiomeIndex -> BiomeIndex.Biomes','selection':'First using verified exact-name predicate','missing_name_behavior_verified':False}}[name]
def verify_enum(rows,owner):
 if owner not in ENUMS or not isinstance(rows,list):raise ValueError('Unsupported enum')
 result={}
 for row in rows:
  if not isinstance(row,dict) or set(row)!={'name','type','blob'} or row['type']!=8 or not isinstance(row['blob'],str) or len(row['blob'])!=8:raise ValueError('Invalid enum constant shape')
  try:raw=bytes.fromhex(row['blob'])
  except ValueError:raise ValueError('Invalid enum constant bytes') from None
  if len(raw)!=4 or row['name'] in result:raise ValueError('Duplicate or malformed enum constant')
  result[row['name']]=int.from_bytes(raw,'little',signed=True)
 if result!=ENUMS[owner]:raise ValueError('Unexpected enum values')
 return result

def read(installation):
 installation=Path(installation);report=read_il(installation,checks={'.GameParam::'+n:(lambda rows,name=n:verify_flow(rows,name)) for n in SHAPES});source=report.pop('source');report['sources']=[source];report['origin']='installed_biome_selection_metadata';report.pop('cooldown_seconds',None);report.pop('behavior_ticks_per_second',None)
 import dnfile
 enums={}
 for filename in ['Assembly-CSharp-firstpass.dll','Brix.Core.dll']:
  path=installation/'Castle Story_Data/Managed'/filename;before=hashlib.sha256(path.read_bytes()).hexdigest();pe=dnfile.dnPE(str(path));constants={id(c.Parent.row):c for c in pe.net.mdtables.Constant.rows}
  for typ in pe.net.mdtables.TypeDef.rows:
   owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
   if owner not in ENUMS:continue
   backing=[x.row for x in typ.FieldList if str(x.row.Name)=='value__']
   if len(backing)!=1 or backing[0].Signature.value.hex()!='0608':raise ValueError('Enum backing type changed')
   rows=[]
   for x in typ.FieldList:
    if x.row is backing[0]:continue
    c=constants.get(id(x.row))
    if c is None:raise ValueError('Missing enum constant')
    rows.append({'name':str(x.row.Name),'type':c.Type,'blob':c.Value.value.hex()})
   if owner in enums:raise ValueError('Duplicate enum owner')
   enums[owner]=verify_enum(rows,owner)
  if hashlib.sha256(path.read_bytes()).hexdigest()!=before:raise ValueError('Assembly changed during read')
  if filename=='Brix.Core.dll':report['sources'].append({'path':str(path),'sha256':before})
 if set(enums)!=set(ENUMS):raise ValueError('Missing enum metadata')
 report.update(enums=enums,target_game_version_verified=False,lua_global_TerrainType_binding_verified=False,runtime_material_colors=None,notes=['Four complete method-local flows and three enum declarations verified; no game methods executed.','GetBiomeType unmatched code0 does not prove missing-name fallback of BiomeToLoad or renderer.','Named enum values do not prove Lua global TerrainType registration or equality to Blockhold voxel IDs.','Biome materials, prefab lists, actual chosen biome and runtime colors remain unobserved.'])
 return report
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();a.output.write_text(json.dumps(read(a.installation),indent=2)+'\n',encoding='utf-8');print('Verified4 biome selection flows and3 enum declarations; runtime unobserved.')
if __name__=='__main__':main()
