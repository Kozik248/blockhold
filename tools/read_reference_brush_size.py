"""Verify base brush-size normalization and the declared Lua slider; no game/Lua execution."""
from __future__ import annotations
import argparse,hashlib,json,re
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il
from read_reference_job_modifiers import offsets,instruction
from read_reference_column_surfaces import verify_flow as verify_column,SETTINGS,branch
BASE='Brix.Input.WorldEditor.BrushSettings'
SHAPES={'Brix.Input.WorldEditor.BrushSettings::.ctor': [('ldarg.0', None, None),
                                                 ('ldc.r4', -1.0, None),
                                                 ('stfld', 'Brix.Input.WorldEditor.BrushSettings::sizeRatio', None),
                                                 ('ldarg.0', None, None),
                                                 ('call', 'System.Object::.ctor', '200001'),
                                                 ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::get_defaultSizeRatio': [('ldc.r4', 0.4000000059604645, None),
                                                                ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::get_maxSize': [('ldc.i4.s', 20, None), ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::get_minSize': [('ldc.i4.1', None, None), ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::get_Size': [('ldarg.0', None, None),
                                                    ('ldfld', 'Brix.Input.WorldEditor.BrushSettings::sizeRatio', None),
                                                    ('ldc.r4', 0.0, None),
                                                    ('bge.un', 8, None),
                                                    ('ldarg.0', None, None),
                                                    ('ldarg.0', None, None),
                                                    ('callvirt',
                                                     'Brix.Input.WorldEditor.BrushSettings::get_defaultSizeRatio',
                                                     '20000c'),
                                                    ('stfld', 'Brix.Input.WorldEditor.BrushSettings::sizeRatio', None),
                                                    ('ldarg.0', None, None),
                                                    ('ldfld', 'Brix.Input.WorldEditor.BrushSettings::sizeRatio', None),
                                                    ('call', 'UnityEngine.Mathf::Clamp01', '00010c0c'),
                                                    ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::set_Size': [('ldarg.0', None, None),
                                                    ('ldarg.1', None, None),
                                                    ('stfld', 'Brix.Input.WorldEditor.BrushSettings::sizeRatio', None),
                                                    ('ldsfld', 'Brix.Input.Picking::Instance', None),
                                                    ('ldfld', 'Brix.Input.Picking::BrushHighlight', None),
                                                    ('ldarg.0', None, None),
                                                    ('callvirt',
                                                     'Brix.Input.WorldEditor.BrushSettings::get_ConvertedSize',
                                                     '200008'),
                                                    ('conv.r4', None, None),
                                                    ('callvirt',
                                                     'Brix.Input.WorldEditor.BrushHighlight::set_Size',
                                                     '2001010c'),
                                                    ('ldsfld', 'Brix.Input.Picking::Instance', None),
                                                    ('ldfld', 'Brix.Input.Picking::WorldEditorGrid', None),
                                                    ('ldarg.0', None, None),
                                                    ('callvirt',
                                                     'Brix.Input.WorldEditor.BrushSettings::get_ConvertedSize',
                                                     '200008'),
                                                    ('conv.r4', None, None),
                                                    ('callvirt',
                                                     'Brix.Input.WorldEditor.WorldGridController::set_Size',
                                                     '2001010c'),
                                                    ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::get_ConvertedSize': [('ldarg.0', None, None),
                                                             ('callvirt',
                                                              'Brix.Input.WorldEditor.BrushSettings::get_maxSize',
                                                              '200008'),
                                                             ('ldarg.0', None, None),
                                                             ('callvirt',
                                                              'Brix.Input.WorldEditor.BrushSettings::get_minSize',
                                                              '200008'),
                                                             ('sub', None, None),
                                                             ('conv.r4', None, None),
                                                             ('ldarg.0', None, None),
                                                             ('callvirt',
                                                              'Brix.Input.WorldEditor.BrushSettings::get_Size',
                                                              '20000c'),
                                                             ('mul', None, None),
                                                             ('call', 'UnityEngine.Mathf::RoundToInt', '0001080c'),
                                                             ('ldarg.0', None, None),
                                                             ('callvirt',
                                                              'Brix.Input.WorldEditor.BrushSettings::get_minSize',
                                                              '200008'),
                                                             ('add', None, None),
                                                             ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushSettings::get_SliderString': [('ldarg.0', None, None),
                                                            ('callvirt',
                                                             'Brix.Input.WorldEditor.BrushSettings::get_ConvertedSize',
                                                             '200008'),
                                                            ('stloc.0', None, None),
                                                            ('ldloca.s', 0, None),
                                                            ('constrained.', 'System.Int32', None),
                                                            ('callvirt', 'System.Object::ToString', '20000e'),
                                                            ('ret', None, None)]}
DECLARATIONS={'Brix.Input.WorldEditor.BrushSettings': {'base': 'System.Object',
                                          'fields': [{'name': 'sizeRatio', 'signature': '060c'}],
                                          'methods': [{'name': '.ctor',
                                                       'signature': '200001',
                                                       'virtual': False,
                                                       'new_slot': False,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'get_defaultSizeRatio',
                                                       'signature': '20000c',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'get_maxSize',
                                                       'signature': '200008',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'get_minSize',
                                                       'signature': '200008',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'get_Size',
                                                       'signature': '20000c',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'set_Size',
                                                       'signature': '2001010c',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'get_ConvertedSize',
                                                       'signature': '200008',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False},
                                                      {'name': 'get_SliderString',
                                                       'signature': '20000e',
                                                       'virtual': True,
                                                       'new_slot': True,
                                                       'final': False,
                                                       'static': False}]},
 'Brix.Input.WorldEditor.GrassBrushSettings': {'base': 'Brix.Input.WorldEditor.BrushSettings',
                                               'fields': [{'name': 'terrainType', 'signature': '0608'}],
                                               'methods': [{'name': '.ctor',
                                                            'signature': '200001',
                                                            'virtual': False,
                                                            'new_slot': False,
                                                            'final': False,
                                                            'static': False},
                                                           {'name': 'get_TerrainType',
                                                            'signature': '200008',
                                                            'virtual': True,
                                                            'new_slot': True,
                                                            'final': True,
                                                            'static': False},
                                                           {'name': 'set_TerrainType',
                                                            'signature': '20010108',
                                                            'virtual': True,
                                                            'new_slot': True,
                                                            'final': True,
                                                            'static': False}]}}
LUA_SIZE='do local _s = {} _s.Visible = ||not(_settings.size == nil) _s.WholeNumbers = ||false _s.MinValue = ||0 _s.MaxValue = ||1 _s.Value = function() if(_s.Visible()) then return _settings.size.size else return 0 end end _s.SetValue = function(v) _settings.size.size = v _SendSettings() end _s.KeyLabel = ||GetLocalized("##mode_worldeditor_terrain_brush_size") _s.ValueLabel = ||_settings.size and _settings.size.sizeString _s.ValueSuffixLabel = ||"px" local _p = dofile("LUI/Panels/SliderInputPanel.lua") .ApplySettings(_s) _lyt.AddPanel(_p) end'

def verify_flow(rows,name):
 offsets(rows)
 if name==SETTINGS+'::.ctor':return verify_column(rows,name)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete brush size flow')
 for i,(op,value,sig) in enumerate(SHAPES[name]):
  if branch(op):value=rows[value]['offset']
  instruction(rows[i],op,value,sig)
 facts={'.ctor':{'initial_size_ratio':-1.0},'get_defaultSizeRatio':{'base_float32_literal':0.4000000059604645},'get_minSize':{'base_literal':1},'get_maxSize':{'base_literal':20},'get_Size':{'flow':'if sizeRatio is ordered below0, store virtual defaultSizeRatio; return Mathf.Clamp01(sizeRatio)','may_mutate_stored_ratio':True,'unordered_branch_is_preserved':True},'set_Size':{'flow':'store raw Single ratio, then set Picking.BrushHighlight.Size and Picking.WorldEditorGrid.Size from virtual ConvertedSize','stored_value_is_clamped_in_this_method':False},'get_ConvertedSize':{'flow':'Mathf.RoundToInt(Single(maxSize-minSize) * virtual Size) + virtual minSize','rounding_tie_rule_interpreted':False},'get_SliderString':{'flow':'virtual ConvertedSize Int32.ToString()'}}
 return {'scope':'complete normal instruction flow; no exception handlers',**facts[name.split('::')[-1]]}

def verify_declarations(value):
 if not isinstance(value,dict) or set(value)!=set(DECLARATIONS):raise ValueError('Unknown brush size declarations')
 for row in value.values():
  if not isinstance(row,dict) or not isinstance(row.get('methods'),list):raise ValueError('Malformed brush declarations')
  for m in row['methods']:
   if not isinstance(m,dict) or any(type(m.get(k)) is not bool for k in ['virtual','new_slot','final','static']):raise ValueError('Dispatch flags must be Boolean')
 if value!=DECLARATIONS:raise ValueError('Brush inheritance, field type, method signature or virtual dispatch changed')
 return {'base':BASE,'field_type':'Single','grass_settings_direct_base':BASE,'grass_settings_declares_size_override':False,'other_runtime_subclasses_checked':False,'size_getters_and_setter_virtual':True}

def verify_lua(text):
 marker='---Size---------------'
 if text.count(marker)!=1:raise ValueError('Missing or repeated size slider section')
 tail=text.split(marker,1)[1]
 if '----------------------' not in tail:raise ValueError('Unclosed size slider section')
 block=tail.split('----------------------',1)[0]
 if ' '.join(block.split())!=LUA_SIZE:raise ValueError('Unsupported complete declarative size slider')
 return {'scope':'complete declarative size section only','normalized_min':0,'normalized_max':1,'whole_numbers':False,'value_path':['size','size'],'label_path':['size','sizeString'],'literal_suffix':'px','suffix_proves_voxel_diameter':False,'world_space_unit':None}

def declarations_from_pe(pe):
 result={}
 for typ in pe.net.mdtables.TypeDef.rows:
  name=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  if name not in DECLARATIONS:continue
  base=typ.Extends.row
  result[name]={'base':str(base.TypeNamespace)+'.'+str(base.TypeName),'fields':[{'name':str(e.row.Name),'signature':e.row.Signature.value.hex()} for e in typ.FieldList],'methods':[{'name':str(e.row.Name),'signature':e.row.Signature.value.hex(),'virtual':bool(e.row.Flags.mdVirtual),'new_slot':bool(e.row.Flags.mdNewSlot),'final':bool(e.row.Flags.mdFinal),'static':bool(e.row.Flags.mdStatic)} for e in typ.MethodList]}
 return result

def read(installation):
 installation=Path(installation);names=[*SHAPES,SETTINGS+'::.ctor'];d=read_il(installation,checks={n:(lambda rows,n=n:verify_flow(rows,n)) for n in names});source=d['source'];path=Path(source['path'])
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 pe=dnfile.dnPE(str(path));decl=declarations_from_pe(pe);flags=verify_declarations(decl);wanted={v['rva'] for v in d['methods'].values()};seen=set()
 for m in pe.net.mdtables.MethodDef.rows:
  if m.Rva in wanted:
   if read_method_body_from_bytes(pe.get_data(m.Rva)).exception_handlers:raise ValueError('Unexpected exception handler in size normalization')
   seen.add(m.Rva)
 if seen!=wanted or hashlib.sha256(path.read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Brush size assembly changed during declaration read')
 lua_path=installation/'Info/Lua/LUI/Menus/WorldEditor/WeTerrainBrushSettingsMenu.lua';raw=lua_path.read_bytes();widget=verify_lua(raw.decode('utf-8-sig'))
 return {'schema_version':1,'origin':'installed_base_brush_size_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':[source,{'path':str(lua_path),'sha256':hashlib.sha256(raw).hexdigest()}],'methods':d['methods'],'declarations':decl,'dispatch_and_inheritance':flags,'lua_size_widget':widget,'complete_methods_verified':9,'all_brushes_share_base_range':None,'active_runtime_brush':None,'converted_size_is_radius_or_diameter':None,'world_space_unit':None,'notes':['Base min1,max20 and Float32 default ratio0.4000000059604645 are virtual getter bodies, not universal tool limits. GrassBrushSettings directly inherits BrushSettings and declares no size overrides; other runtime subclasses are not surveyed here.','Size getter lazily mutates a negative stored ratio and calls Clamp01; setter first stores the raw Single and updates highlight/grid with converted values. No reference methods are executed.','ConvertedSize calls RoundToInt on (max-min)*Size then adds min; rounding ties and actual footprint/world units are not inferred. Lua normalized slider0..1 displays a literal px suffix, which is not a voxel-diameter proof.','No runtime appearance, active brush, shader, atlas or target1.1.10a version claim. Existing Blockhold brush sizes remain explicitly authored, unchanged by this metadata report.']}

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified9 brush size flows, virtual declarations and normalized Lua slider; footprint units remain unknown.')
if __name__=='__main__':main()
