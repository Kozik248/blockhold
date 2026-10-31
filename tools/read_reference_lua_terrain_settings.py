"""Read only verified Lua terrain-settings bridges; never execute the installed game or Lua."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
from read_reference_column_surfaces import branch
OWNER='Brix.UI.Builder.Menu.WeTerrain'
WRAPPERS={'.UIGameObserver::lua_GetTerrainBrushSettings': [('call',
                                                   'Brix.UI.Builder.Menu.WeTerrain::GetLuaBrushSettings',
                                                   '0000118809'),
                                                  ('ret', None, None)],
 '.UIGameObserver::lua_SetTerrainBrushSettings': [('ldarga.s', 1, None),
                                                  ('ldc.i4.0', None, None),
                                                  ('ldc.i4.1', None, None),
                                                  ('call',
                                                   'MoonSharp.Interpreter.CallbackArguments::RawGet',
                                                   '20021188090802'),
                                                  ('stloc.0', None, None),
                                                  ('ldloc.0', None, None),
                                                  ('call',
                                                   'Brix.UI.Builder.Menu.WeTerrain::SetLuaBrushSettings',
                                                   '000101118809'),
                                                  ('call', 'MoonSharp.Interpreter.DynValue::get_Void', '0000118809'),
                                                  ('ret', None, None)]}
PREFIXES={'Brix.UI.Builder.Menu.WeTerrain::GetLuaBrushSettings': [('call',
                                                          'MoonSharp.Interpreter.DynValue::NewPrimeTable',
                                                          '0000118809'),
                                                         ('stloc.0', None, None),
                                                         ('ldloca.s', 0, None),
                                                         ('call', 'MoonSharp.Interpreter.DynValue::get_Table', '2000128801'),
                                                         ('stloc.1', None, None),
                                                         ('call',
                                                          'Brix.UI.Builder.Menu.WeTerrain::GetBrushSettings',
                                                          '000012b024'),
                                                         ('stloc.2', None, None),
                                                         ('ldloc.2', None, None),
                                                         ('brtrue', 'END', None),
                                                         ('ldloc.0', None, None),
                                                         ('ret', None, None)],
 'Brix.UI.Builder.Menu.WeTerrain::SetLuaBrushSettings': [('call',
                                                          'Brix.UI.Builder.Menu.WeTerrain::GetBrushSettings',
                                                          '000012b024'),
                                                         ('stloc.0', None, None),
                                                         ('ldloc.0', None, None),
                                                         ('brtrue', 5, None),
                                                         ('ret', None, None),
                                                         ('ldarga.s', 0, None),
                                                         ('call', 'MoonSharp.Interpreter.DynValue::get_Table', '2000128801'),
                                                         ('stloc.1', None, None)]}
BLOCKS={'Brix.UI.Builder.Menu.WeTerrain::GetLuaBrushSettings': [('ldloc.2', None, None),
                                                         ('isinst', 'Brix.Input.WorldEditor.ITerrainType', None),
                                                         ('brfalse', 'END', None),
                                                         ('ldloc.2', None, None),
                                                         ('isinst', 'Brix.Input.WorldEditor.ITerrainType', None),
                                                         ('stloc.s', 15, None),
                                                         ('call',
                                                          'MoonSharp.Interpreter.DynValue::NewPrimeTable',
                                                          '0000118809'),
                                                         ('stloc.s', 17, None),
                                                         ('ldloca.s', 17, None),
                                                         ('call', 'MoonSharp.Interpreter.DynValue::get_Table', '2000128801'),
                                                         ('stloc.s', 16, None),
                                                         ('ldloc.1', None, None),
                                                         ('ldstr', 'terrainType', None),
                                                         ('ldloc.s', 16, None),
                                                         ('callvirt', 'MoonSharp.Interpreter.Table::set_Item', '2002011c1c'),
                                                         ('ldloc.s', 16, None),
                                                         ('ldstr', 'terrainType', None),
                                                         ('ldloc.s', 15, None),
                                                         ('callvirt',
                                                          'Brix.Input.WorldEditor.ITerrainType::get_TerrainType',
                                                          '200008'),
                                                         ('box', 'System.Int32', None),
                                                         ('callvirt',
                                                          'MoonSharp.Interpreter.Table::set_Item',
                                                          '2002011c1c')],
 'Brix.UI.Builder.Menu.WeTerrain::SetLuaBrushSettings': [('ldloc.0', None, None),
                                                         ('isinst', 'Brix.Input.WorldEditor.ITerrainType', None),
                                                         ('brfalse', 'END', None),
                                                         ('ldloc.0', None, None),
                                                         ('isinst', 'Brix.Input.WorldEditor.ITerrainType', None),
                                                         ('stloc.s', 18, None),
                                                         ('ldloc.s', 18, None),
                                                         ('ldloc.1', None, None),
                                                         ('ldstr', 'terrainType', None),
                                                         ('callvirt', 'MoonSharp.Interpreter.Table::Get', '20011188090e'),
                                                         ('stloc.s', 19, None),
                                                         ('ldloca.s', 19, None),
                                                         ('call', 'MoonSharp.Interpreter.DynValue::get_Table', '2000128801'),
                                                         ('ldstr', 'terrainType', None),
                                                         ('callvirt', 'MoonSharp.Interpreter.Table::Get', '20011188090e'),
                                                         ('stloc.s', 20, None),
                                                         ('ldloca.s', 20, None),
                                                         ('call', 'MoonSharp.Interpreter.DynValue::get_Number', '20000d'),
                                                         ('conv.i4', None, None),
                                                         ('callvirt',
                                                          'Brix.Input.WorldEditor.ITerrainType::set_TerrainType',
                                                          '20010108')]}
TAILS={'Brix.UI.Builder.Menu.WeTerrain::GetLuaBrushSettings': [('ldloc.0', None, None), ('ret', None, None)],
 'Brix.UI.Builder.Menu.WeTerrain::SetLuaBrushSettings': [('ldsfld',
                                                          'Brix.UI.Builder.Menu.WeTerrain::AfterChangeBrushSettingsSignal',
                                                          None),
                                                         ('callvirt', 'Brix.External.Signals.Signal::Invoke', '200001'),
                                                         ('ret', None, None)]}

def check_shape(rows,start,shape):
 for index,(op,value,sig) in enumerate(shape):
  if branch(op):value=rows[start+len(shape)]['offset'] if value=='END' else rows[start+value]['offset']
  instruction(rows[start+index],op,value,sig)

def closed(rows,start,end):
 low=rows[start]['offset'];high=rows[end]['offset'] if end<len(rows) else rows[-1]['offset']+1
 for i,row in enumerate(rows):
  if start<=i<end:continue
  targets=row.get('value') if row['op']=='switch' else [row.get('value')] if branch(row['op']) else []
  if not isinstance(targets,list) or any(type(t) is not int or not 0<=t<=0xffffffff or low<t<high for t in targets):raise ValueError('Outside control flow enters a verified bridge block midway')
 return {'start_offset':low,'end_offset_exclusive':high}

def local_write_or_address(row):
 op=row.get('op','')
 for stem in ['stloc','ldloca']:
  if op==stem or op==stem+'.s':return row.get('value')
  if op.startswith(stem+'.') and op[len(stem)+1:].isdigit():return int(op[len(stem)+1:])
 return None

def verify(rows,name):
 offsets(rows)
 if any(not isinstance(r.get('op'),str) for r in rows):raise ValueError('Missing bridge opcode')
 if name in WRAPPERS:
  if len(rows)!=len(WRAPPERS[name]):raise ValueError('Unsupported complete UI observer bridge')
  check_shape(rows,0,WRAPPERS[name]);return {'scope':'complete normal UI observer wrapper; no exception handlers','forwards_to':OWNER+('::SetLuaBrushSettings' if 'SetTerrain' in name else '::GetLuaBrushSettings')}
 if name not in BLOCKS:raise ValueError('Unknown settings bridge method')
 setter=name.endswith('SetLuaBrushSettings');call='Brix.Input.WorldEditor.ITerrainType::'+('set_TerrainType' if setter else 'get_TerrainType')
 calls=[i for i,r in enumerate(rows) if r.get('value')==call]
 if len(calls)!=1:raise ValueError('Missing or repeated terrain type bridge')
 start=calls[0]-(19 if setter else 18);end=start+len(BLOCKS[name]);plen=len(PREFIXES[name]);tail=len(rows)-len(TAILS[name])
 if not plen<start<end<=tail or len(rows)<plen+len(BLOCKS[name])+len(TAILS[name]):raise ValueError('Overlapping or incomplete bridge blocks')
 check_shape(rows,0,PREFIXES[name]);check_shape(rows,start,BLOCKS[name]);check_shape(rows,tail,TAILS[name])
 roots={0,1} if setter else {0,1,2}
 if any(local_write_or_address(r) in roots for r in rows[plen:]):raise ValueError('Settings or table root local changed/exposed after verified prefix')
 ret=[i for i,r in enumerate(rows) if r['op']=='ret']
 if ret!=([4,len(rows)-1] if setter else [10,len(rows)-1]):raise ValueError('Unexpected return outside verified prefix/tail')
 blocks=[closed(rows,0,plen),closed(rows,start,end),closed(rows,tail,len(rows))]
 return {'scope':'closed prefix, guarded terrain-type branch and return/signal tail; other settings branches not interpreted','verified_blocks':blocks,'settings_source':'WeTerrain.GetBrushSettings()','settings_test':'implements ITerrainType','table_path':['terrainType','terrainType'],'flow':'Int32(table.terrainType.terrainType Number) -> ITerrainType.set_TerrainType' if setter else 'ITerrainType.get_TerrainType Int32 -> table.terrainType.terrainType','numeric_opcode':'conv.i4' if setter else 'box System.Int32','root_local_identity_preserved':True,'whole_settings_method_interpreted':False}

def read(installation):
 names=[*WRAPPERS,*BLOCKS];d=read_il(Path(installation),checks={n:(lambda rows,n=n:verify(rows,n)) for n in names});source=d['source'];p=Path(source['path'])
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 pe=dnfile.dnPE(str(p));wanted={m['rva'] for m in d['methods'].values()};seen=set()
 for row in pe.net.mdtables.MethodDef.rows:
  if row.Rva in wanted:
   if read_method_body_from_bytes(pe.get_data(row.Rva)).exception_handlers:raise ValueError('Exception flow in terrain settings bridge')
   seen.add(row.Rva)
 if seen!=wanted or hashlib.sha256(p.read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Bridge metadata changed during independent handler verification')
 return {'schema_version':1,'origin':'installed_lua_terrain_settings_bridge_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':[source],'methods':d['methods'],'complete_ui_wrappers':2,'closed_settings_branches':2,'registered_global_ui_functions':None,'active_brush_implementation':None,'range_validation_outside_branch':None,'rendered_atlas_mapping':None,'notes':['Verified wrapper bodies and closed prefix/ITerrainType/return blocks with all external branches/switches and exception flow checked. Other settings fields are not interpreted.','The table has a nested terrainType.terrainType Number read with conv.i4 or Int32 boxed write, conditional on ITerrainType. Root locals are never replaced or exposed by address after the checked prefix.','No claim of global Lua registration, active brush instance, complete setter validation, runtime values or rendered biome appearance. No methods, Lua, game assets or user saves executed/exported.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified2 complete UI wrappers and2 guarded terrain settings branches; runtime unobserved.')
if __name__=='__main__':main()
