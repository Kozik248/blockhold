"""Read scalar blueprint target/capacity facts; never execute serialized type metadata."""
from __future__ import annotations
import argparse,hashlib,json,re,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'tools'),str(ROOT/'.godot/reference-tools')]
from read_reference_characters import component_info,component_payload,flag
from read_reference_semantics import unique_object
BLUEPRINT='Brix.Game.Components.Blueprint'
RECEIVER='Brix.Game.Semantique.Recepteur'
DRIVER='Brix.Lua.LuaDriver'
NAMES=('Lab','SoulWard','PaintingTall','Chest','Altar','Pallet','HeavyDoor','LanternWard','ShakyDoor','SentinelWard','Loom','ChoppingBlock','Toolrack','LanternWall','Forge','Door','Catapult','BearTrap','PylonGround','DoubleWindow','Workbench','PaintingBig','PylonWard','Furnace','PylonWall','PaintingWide','KnightStatue','Barrel','SingleToolrack','CaptureWard','BanishingWard','PaintingSmall','Window','MachineShop','HealingWard')
ALIASES={'Pallet':'Palette','Door':'Porte','Catapult':'Catapulte','Barrel':'Baril'}
DRIVERS={'Lab': 'fy_WorkbenchBlueprint', 'SoulWard': 'fy_SoulWardBlueprint', 'PaintingTall': 'fy_PaintingTallBlueprint', 'Chest': 'fy_ChestBlueprint', 'Altar': 'fy_WorkbenchBlueprint', 'Pallet': 'fy_StockpileBlueprint', 'HeavyDoor': 'fy_HeavyDoorBlueprint', 'LanternWard': 'fy_LanternWardBlueprint', 'ShakyDoor': 'fy_ShakyDoorBlueprint', 'SentinelWard': 'fy_SentinelWardBlueprint', 'Loom': 'fy_WorkbenchBlueprint', 'ChoppingBlock': 'fy_WorkbenchBlueprint', 'Toolrack': 'fy_ToolrackBlueprint', 'LanternWall': 'fy_LanternWallWardBlueprint', 'Forge': 'fy_WorkbenchBlueprint', 'Door': 'fy_DoorBlueprint', 'Catapult': 'fy_CatapultBlueprint', 'BearTrap': 'fy_BearTrapBlueprint', 'PylonGround': 'fy_PylonBlueprint', 'DoubleWindow': 'fy_DoubleWindow', 'Workbench': 'fy_WorkbenchBlueprint', 'PaintingBig': 'fy_PaintingBigBlueprint', 'Furnace': 'fy_FurnaceBlueprint', 'PylonWall': 'fy_PylonWallBlueprint', 'PaintingWide': 'fy_PaintingWideBlueprint', 'KnightStatue': 'fy_KnightStatueBlueprint', 'Barrel': 'fy_BarrelBlueprint', 'SingleToolrack': 'fy_ToolrackBlueprint', 'CaptureWard': 'fy_CaptureWardBlueprint', 'BanishingWard': 'fy_BanishingWardBlueprint', 'PaintingSmall': 'fy_PaintingSmallBlueprint', 'Window': 'fy_WindowBlueprint', 'MachineShop': 'fy_WorkbenchBlueprint', 'HealingWard': 'fy_HealingWardBlueprint', 'PylonWard': None}
TAGS=frozenset(('BearTrap','CaptureWardAdj','Cog','ExplosiveBarrel','Fabric','Glass','HealingWardAdj','Iron','LanternWardAdj','OrangeCrystal','PlankBlock','PylonWardAdj','RawIron','SentinelWardAdj','StoneBlock','WoodBlock'))

def nonfinite(value):raise ValueError('Non-finite JSON number')
def capacities(container):
 if not isinstance(container,dict) or set(container)!= {'adjectives','md5'} or not isinstance(container['adjectives'],str) or len(container['adjectives'])>1024*1024:raise ValueError('Invalid capacity container')
 text=container['adjectives']
 if not isinstance(container['md5'],str) or not re.fullmatch(r'[0-9a-f]{32}',container['md5']) or hashlib.md5(text.encode('utf-8')).hexdigest()!=container['md5']:raise ValueError('Capacity digest mismatch')
 rows=json.loads(text,object_pairs_hook=unique_object,parse_constant=nonfinite)
 if not isinstance(rows,list) or not rows or len(rows)>32:raise ValueError('Invalid capacity array')
 result=[];seen=set()
 for row in rows:
  if not isinstance(row,dict) or set(row)!= {'$type','Profile','_valeur','valeur'}:raise ValueError('Unsupported capacity adjective shape')
  typename=row['$type']
  if not isinstance(typename,str):raise ValueError('Invalid capacity type tag')
  match=re.fullmatch(r'Brix\.Game\.AI\.([A-Za-z]+), Assembly-CSharp-firstpass',typename)
  if not match or match.group(1) not in TAGS or typename in seen:raise ValueError('Unknown or duplicate capacity type')
  seen.add(typename)
  amount=row['_valeur'];alias=row['valeur']
  if type(amount) is not int or type(alias) is not int or amount!=alias or not 1<=amount<=10000:raise ValueError('Invalid or conflicting capacity quantity')
  if not isinstance(row['Profile'],dict):raise ValueError('Invalid inert semantic profile')
  # Profile can contain delegate descriptors. It is inert JSON and is never loaded or executed.
  result.append({'semantic_tag':match.group(1),'serialized_quantity':amount})
 return result

def blueprint_summary(name,components):
 if name not in NAMES or BLUEPRINT not in components or RECEIVER not in components:raise ValueError('Missing or unknown blueprint components')
 target=components[BLUEPRINT].get('BlueprintResult')
 if target != {'Factory':'ObjetsDynamiques','Name':ALIASES.get(name,name)}:raise ValueError('Unexpected blueprint target')
 handle=components.get(DRIVER,{}).get('Handle')
 if handle!=DRIVERS[name] or (DRIVERS[name] is None and DRIVER in components):raise ValueError('Unexpected blueprint driver: '+name+' / '+str(handle))
 receiver=components[RECEIVER]
 if not isinstance(receiver.get('_baseCapacity'),dict) or set(receiver['_baseCapacity'])!= {'_dicoAdjectifs'}:raise ValueError('Unsupported receiver capacity wrapper')
 required=capacities(receiver['_baseCapacity']['_dicoAdjectifs'])
 return {'object_name':name,'blueprint_driver_handle':handle,'target_asset_key':target.copy(),'serialized_receiver_capacity':required,'serialized_quantity_total':sum(row['serialized_quantity'] for row in required),'component_enabled':{'blueprint':flag(components[BLUEPRINT]['m_Enabled']),'receiver':flag(receiver['m_Enabled'])},'runtime_consumed_materials':None,'runtime_build_seconds':None,'runtime_dimensions':None}

def read_reference(installation):
 import importlib.metadata,UnityPy
 from UnityPy.helpers import TypeTreeHelper
 from UnityPy.helpers.TypeTreeGenerator import TypeTreeGenerator
 base=Path(installation)/'Castle Story_Data';source=base/'level6'
 sources=[source,base/'globalgamemanagers.assets',*sorted((base/'Managed').glob('*.dll'))]
 before={path:hashlib.sha256(path.read_bytes()).hexdigest() for path in sources}
 generator=TypeTreeGenerator('5.6.5f1');generator.load_local_dll_folder(str(base/'Managed'))
 env=UnityPy.load(str(source));previous=TypeTreeHelper.read_typetree_boost;TypeTreeHelper.read_typetree_boost=None
 records=[]
 try:
  for obj in env.objects:
   if obj.type.name!='GameObject':continue
   go=obj.read()
   if go.m_Name not in NAMES:continue
   components={};locators={}
   for entry in go.m_Component:
    comp=entry.component.deref()
    if comp.type.name!='MonoBehaviour':continue
    info=component_info(comp)
    if info is None or info['typename'] not in (BLUEPRINT,RECEIVER,DRIVER):continue
    typename=info['typename']
    if typename in components:raise ValueError('Duplicate blueprint component')
    components[typename]=component_payload(comp,generator,info)
    locators[typename]={'object_path_id':comp.path_id,'byte_size_verified':comp.byte_size,'script_path_id':info['script_path_id'],'script_assembly':info['script'].m_AssemblyName}
   if BLUEPRINT not in components:continue
   record=blueprint_summary(go.m_Name,components);record.update(game_object_path_id=obj.path_id,component_locators=locators);records.append(record)
  if len(records)!=len(NAMES) or {row['object_name'] for row in records}!=set(NAMES):raise ValueError('Missing or duplicate named blueprints')
  if any(hashlib.sha256(path.read_bytes()).hexdigest()!=before[path] for path in sources):raise ValueError('Installed source changed while reading blueprint metadata')
  return {'schema_version':1,'origin':'installed_serialized_blueprint_capacities','runtime_observed':False,'target_game_version_verified':False,'unity_schema_version':'5.6.5f1','sources':[{'path':str(path),'sha256':before[path]} for path in sources],'reader_versions':{name:importlib.metadata.version(name) for name in ('UnityPy','TypeTreeGeneratorAPI')},'header_validation':'independent header, corrected Enabled alignment, complete byte consumption; inert capacity JSON digest and aliases verified','blueprints':records,'notes':['Only scalar semantic tags, quantities, factory target keys, hashes and locators are exported. No game assets or code execution.','Serialized receiver capacity is not observed material consumption, build duration or footprint. No semantic tag is guessed to be an interchangeable physical item.','Blueprint object names can differ from target asset names; aliases preserve Pallet/Palette, Door/Porte, Catapult/Catapulte and Barrel/Baril.','The driver handle can be shared or absent (PylonWard); DoubleWindow uses fy_DoubleWindow. Target asset key and object locator remain necessary to identify the recorded component container.']}
 finally:TypeTreeHelper.read_typetree_boost=previous

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--installation',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
 args=parser.parse_args();result=read_reference(args.installation)
 args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print('Verified',len(result['blueprints']),'named blueprint capacities; runtime cost/time/geometry remain unobserved.')
if __name__=='__main__':main()
