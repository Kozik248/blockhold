"""Verify column-surface settings and storage metadata; no reference methods or assets executed/exported."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
SETTINGS='Brix.Input.WorldEditor.GrassBrushSettings'
API='Brix.Engine.VoxelEngine';LAYER='Brix.Engine.FlatWorld.Layers.LayerVoxelEngine'
PAINT='Brix.Input.WorldEditor.GrassBrush::OnActionTerrain'
SHAPES={'Brix.Input.WorldEditor.GrassBrushSettings::.ctor': [('ldarg.0', None, None),
                                                      ('ldc.i4.2', None, None),
                                                      ('stfld', 'Brix.Input.WorldEditor.GrassBrushSettings::terrainType', None),
                                                      ('ldarg.0', None, None),
                                                      ('call', 'Brix.Input.WorldEditor.BrushSettings::.ctor', '200001'),
                                                      ('ret', None, None)],
 'Brix.Input.WorldEditor.GrassBrushSettings::get_TerrainType': [('ldarg.0', None, None),
                                                                ('ldfld', 'Brix.Input.WorldEditor.GrassBrushSettings::terrainType', None),
                                                                ('ret', None, None)],
 'Brix.Input.WorldEditor.GrassBrushSettings::set_TerrainType': [('ldarg.0', None, None),
                                                                ('ldarg.1', None, None),
                                                                ('stfld', 'Brix.Input.WorldEditor.GrassBrushSettings::terrainType', None),
                                                                ('ret', None, None)],
 'Brix.Engine.VoxelEngine::GetColumnType': [('ldsfld', 'Brix.Engine.VoxelEngine::Impl', None),
                                            ('ldarg.0', None, None),
                                            ('ldarg.1', None, None),
                                            ('callvirt', 'Brix.Engine.VoxelEngineImpl::GetColumnCrustType', '2002080808'),
                                            ('ret', None, None)],
 'Brix.Engine.VoxelEngine::SetColumnType': [('ldsfld', 'Brix.Engine.VoxelEngine::Impl', None),
                                            ('ldarg.0', None, None),
                                            ('ldarg.1', None, None),
                                            ('ldarg.2', None, None),
                                            ('callvirt', 'Brix.Engine.VoxelEngineImpl::SetColumnCrustType', '200301080808'),
                                            ('ret', None, None)],
 'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::GetColumnCrustType': [('ldarg.0', None, None),
                                                                       ('ldarg.1', None, None),
                                                                       ('ldarg.2', None, None),
                                                                       ('call',
                                                                        'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::IsOutside',
                                                                        '2002020808'),
                                                                       ('stloc.0', None, None),
                                                                       ('ldloc.0', None, None),
                                                                       ('brfalse.s', 10, None),
                                                                       ('ldc.i4.0', None, None),
                                                                       ('stloc.1', None, None),
                                                                       ('br.s', 17, None),
                                                                       ('ldarg.0', None, None),
                                                                       ('ldarg.1', None, None),
                                                                       ('ldarg.2', None, None),
                                                                       ('call',
                                                                        'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::HeightData',
                                                                        '20021181890808'),
                                                                       ('ldfld', 'UnityEngine.Color32::b', None),
                                                                       ('stloc.1', None, None),
                                                                       ('br.s', 17, None),
                                                                       ('ldloc.1', None, None),
                                                                       ('ret', None, None)],
 'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::SetColumnCrustType': [('ldarg.0', None, None),
                                                                       ('ldarg.1', None, None),
                                                                       ('ldarg.2', None, None),
                                                                       ('call',
                                                                        'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::IsOutside',
                                                                        '2002020808'),
                                                                       ('stloc.2', None, None),
                                                                       ('ldloc.2', None, None),
                                                                       ('brfalse.s', 8, None),
                                                                       ('br.s', 28, None),
                                                                       ('ldarg.0', None, None),
                                                                       ('ldarg.1', None, None),
                                                                       ('ldarg.2', None, None),
                                                                       ('call',
                                                                        'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::HeightData',
                                                                        '20021181890808'),
                                                                       ('stloc.0', None, None),
                                                                       ('ldarg.1', None, None),
                                                                       ('ldarg.2', None, None),
                                                                       ('ldc.i4.s', 16, None),
                                                                       ('shl', None, None),
                                                                       ('or', None, None),
                                                                       ('stloc.1', None, None),
                                                                       ('ldloca.s', 0, None),
                                                                       ('ldarg.3', None, None),
                                                                       ('conv.u1', None, None),
                                                                       ('stfld', 'UnityEngine.Color32::b', None),
                                                                       ('ldarg.0', None, None),
                                                                       ('ldfld',
                                                                        'Brix.Engine.FlatWorld.Layers.LayerVoxelEngine::c2i',
                                                                        None),
                                                                       ('ldloc.1', None, None),
                                                                       ('ldloc.0', None, None),
                                                                       ('callvirt',
                                                                        'System.Collections.Generic.Dictionary`2::set_Item',
                                                                        '20020113001301'),
                                                                       ('ret', None, None)]}
PAINT_BLOCK=[('ldloca.s', 6, None),
 ('ldfld', 'Brix.Engine.XYZ::x', None),
 ('ldloca.s', 6, None),
 ('ldfld', 'Brix.Engine.XYZ::z', None),
 ('ldarg.0', None, None),
 ('call', 'Brix.Input.WorldEditor.GrassBrush::get_brushSettings', '200012b03c'),
 ('callvirt', 'Brix.Input.WorldEditor.GrassBrushSettings::get_TerrainType', '200008'),
 ('call', 'Brix.Engine.VoxelEngine::SetColumnType', '0003010808119798')]

def branch(op):return op.startswith(('br','bge','bgt','ble','blt','beq','bne','leave'))
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete column surface flow')
 for index,(op,value,sig) in enumerate(SHAPES[name]):
  if branch(op):value=rows[value]['offset']
  instruction(rows[index],op,value,sig)
 facts={SETTINGS+'::.ctor':{'initial_terrain_type_int':2},SETTINGS+'::get_TerrainType':{'reads':SETTINGS+'::terrainType'},SETTINGS+'::set_TerrainType':{'stores_argument':1,'range_validation_in_this_method':False},API+'::GetColumnType':{'delegates_to':'Impl.GetColumnCrustType(x,z)'},API+'::SetColumnType':{'delegates_to':'Impl.SetColumnCrustType(x,z,type)'},LAYER+'::GetColumnCrustType':{'when_IsOutside_returns_true':0,'otherwise_reads':'HeightData(x,z).b'},LAYER+'::SetColumnCrustType':{'when_IsOutside_returns_true':'no write','key_formula':'x | (z << 16)','value_change':'HeightData(x,z).b = unchecked byte(type)','write':'c2i[key] = changed Color32','other_color_channels_changed_in_this_method':False}}
 return {'scope':'complete normal instruction flow; no exception handlers',**facts[name]}

def verify_callsite(rows,handler_entries=()):
 offsets(rows)
 if any(not isinstance(r.get('op'),str) for r in rows):raise ValueError('Missing opcode')
 calls=[i for i,r in enumerate(rows) if r.get('value')==API+'::SetColumnType']
 if len(calls)!=1 or calls[0]<7 or calls[0]+1>=len(rows):raise ValueError('Missing or ambiguous column setter callsite')
 end=calls[0];start=end-7
 for row,(op,value,sig) in zip(rows[start:end+1],PAINT_BLOCK):instruction(row,op,value,sig)
 low=rows[start]['offset'];high=rows[end+1]['offset']
 for index,row in enumerate(rows):
  if start<=index<=end:continue
  targets=row.get('value') if row['op']=='switch' else [row.get('value')] if branch(row['op']) else []
  if not isinstance(targets,list) or any(type(t) is not int or not 0<=t<=0xffffffff or low<t<high for t in targets):raise ValueError('External branch enters closed setter arguments')
 if any(type(t) is not int or not 0<=t<=0xffffffff or low<t<high for t in handler_entries):raise ValueError('Exception/filter enters closed setter arguments')
 return {'scope':'one closed argument-producing block, not interpretation of whole brush method','start_offset':low,'end_offset_exclusive':high,'call':'VoxelEngine.SetColumnType(candidate.x,candidate.z,brushSettings.TerrainType)','all_trigger_conditions_interpreted':False,'exception_entries_checked':True}

def verify_field(rows):
 if rows!=[{'owner':SETTINGS,'name':'terrainType','signature':'0608'}]:raise ValueError('Grass brush terrainType is not expected Int32 storage')
 return {'owner':SETTINGS,'name':'terrainType','cli_type':'Int32'}

def read(installation):
 installation=Path(installation);captured={}
 def paint_check(rows):captured['paint']=rows;return verify_callsite(rows)
 first={name:(lambda rows,name=name:verify_flow(rows,name)) for name in SHAPES if not name.startswith(LAYER+'::')};first[PAINT]=paint_check
 a=read_il(installation,checks=first);b=read_il(installation,checks={name:(lambda rows,name=name:verify_flow(rows,name)) for name in SHAPES if name.startswith(LAYER+'::')},assembly_name='Brix.Core.dll')
 sources=[a.pop('source'),b.pop('source')];methods={**a['methods'],**b['methods']};field_rows=[];handler_entries=[]
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 for source in sources:
  path=Path(source['path'])
  if hashlib.sha256(path.read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Assembly changed between reads')
  pe=dnfile.dnPE(str(path));method_rvas={v['rva']:k for k,v in methods.items() if k.startswith(LAYER+'::') == (path.name=='Brix.Core.dll')}
  for typ in pe.net.mdtables.TypeDef.rows:
   owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
   if owner==SETTINGS:
    for field in typ.FieldList:
     if str(field.row.Name)=='terrainType':field_rows.append({'owner':owner,'name':'terrainType','signature':field.row.Signature.value.hex()})
   for entry in typ.MethodList:
    if entry.row.Rva not in method_rvas:continue
    name=method_rvas[entry.row.Rva];body=read_method_body_from_bytes(pe.get_data(entry.row.Rva))
    if name!=PAINT and body.exception_handlers:raise ValueError('Unexpected exception handlers in complete column flow')
    if name==PAINT:
     for eh in body.exception_handlers:
      handler_entries.append(eh.handler_start+body.header_size)
      if eh.is_filter():handler_entries.append(eh.filter_start+body.header_size)
  if hashlib.sha256(path.read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Assembly changed during field/handler read')
 methods[PAINT]['facts']=verify_callsite(captured['paint'],handler_entries);field=verify_field(field_rows)
 return {'schema_version':1,'origin':'installed_column_surface_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':sources,'methods':methods,'settings_field':field,'complete_methods_verified':7,'closed_paint_callsite_verified':True,'active_impl_instance':None,'rendered_atlas_mapping':None,'serialization_format':None,'coordinate_dimensions_and_limits':None,'notes':['Seven complete method instruction flows, no exception handlers, plus one closed brush argument-producing block checked against every outside branch and exception/filter entry.','The column API has x,z and type, not a voxel y coordinate; LayerVoxelEngine stores its type as Color32.b under x | (z << 16).','Color32.b is packed metadata storage, not evidence of a blue rendered color.','No brush-size units, active engine instance, save serialization, atlas tile or rendered biome appearance inferred. No game methods, Lua, assets or user saves executed/exported.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified7 complete column flows and one closed paint setter callsite; runtime unobserved.')
if __name__=='__main__':main()
