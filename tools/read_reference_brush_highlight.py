"""Verify complete brush highlight/size consumers as inert metadata; no geometry units inferred."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il,type_token_row
from read_reference_job_modifiers import offsets,instruction
from read_reference_occupation_tables import compressed
from read_reference_column_surfaces import branch
from read_reference_brush_size import declarations_from_pe,verify_declarations
SHAPES={'Brix.Input.WorldEditor.BrushHighlight::get_Size': [('ldarg.0', None, None),
                                                     ('ldfld',
                                                      'Brix.Input.WorldEditor.BrushHighlight::_size',
                                                      None),
                                                     ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushHighlight::set_Size': [('ldarg.0', None, None),
                                                     ('ldarg.1', None, None),
                                                     ('stfld',
                                                      'Brix.Input.WorldEditor.BrushHighlight::_size',
                                                      None),
                                                     ('ldloca.s', 0, None),
                                                     ('ldarg.1', None, None),
                                                     ('ldarg.1', None, None),
                                                     ('ldarg.1', None, None),
                                                     ('call', 'UnityEngine.Vector3::.ctor', '2003010c0c0c'),
                                                     ('ldarg.0', None, None),
                                                     ('ldfld',
                                                      'Brix.Input.WorldEditor.BrushHighlight::CircleHighlight',
                                                      None),
                                                     ('callvirt',
                                                      'UnityEngine.GameObject::get_transform',
                                                      '2000128139'),
                                                     ('ldloc.0', None, None),
                                                     ('callvirt',
                                                      'UnityEngine.Transform::set_localScale',
                                                      '200101118095'),
                                                     ('ldarg.0', None, None),
                                                     ('ldfld',
                                                      'Brix.Input.WorldEditor.BrushHighlight::SquareHighlight',
                                                      None),
                                                     ('callvirt',
                                                      'UnityEngine.GameObject::get_transform',
                                                      '2000128139'),
                                                     ('ldloc.0', None, None),
                                                     ('callvirt',
                                                      'UnityEngine.Transform::set_localScale',
                                                      '200101118095'),
                                                     ('ret', None, None)],
 'Brix.Input.WorldEditor.WorldGridController::get_Size': [('ldarg.0', None, None),
                                                          ('ldfld',
                                                           'Brix.Input.WorldEditor.WorldGridController::_renderer',
                                                           None),
                                                          ('callvirt',
                                                           'UnityEngine.Renderer::get_material',
                                                           '20001265'),
                                                          ('ldstr', '_Radius', None),
                                                          ('callvirt',
                                                           'UnityEngine.Material::GetFloat',
                                                           '20010c0e'),
                                                          ('ldc.r4', 2.0, None),
                                                          ('mul', None, None),
                                                          ('ret', None, None)],
 'Brix.Input.WorldEditor.WorldGridController::set_Size': [('ldarg.0', None, None),
                                                          ('ldfld',
                                                           'Brix.Input.WorldEditor.WorldGridController::_renderer',
                                                           None),
                                                          ('callvirt',
                                                           'UnityEngine.Renderer::get_material',
                                                           '20001265'),
                                                          ('ldstr', '_Radius', None),
                                                          ('ldarg.1', None, None),
                                                          ('ldc.r4', 2.0, None),
                                                          ('div', None, None),
                                                          ('callvirt',
                                                           'UnityEngine.Material::SetFloat',
                                                           '2002010e0c'),
                                                          ('ret', None, None)],
 'Brix.Input.WorldEditor.GrassBrush::UpdateBrushHighlight': [('ldarg.0', None, None),
                                                             ('call',
                                                              'Brix.Input.WorldEditor.BrushComponent::UpdateBrushHighlight',
                                                              '200001'),
                                                             ('ldarg.0', None, None),
                                                             ('call',
                                                              'Brix.Input.PickerComponent::get_Active',
                                                              '200002'),
                                                             ('brfalse', 14, None),
                                                             ('ldarg.0', None, None),
                                                             ('call',
                                                              'Brix.Input.PickerComponent::get_StandBy',
                                                              '200002'),
                                                             ('brtrue', 14, None),
                                                             ('ldsfld', 'Brix.Input.Picking::Instance', None),
                                                             ('ldfld', 'Brix.Input.Picking::BrushHighlight', None),
                                                             ('ldsfld', 'Brix.Input.Picking::Instance', None),
                                                             ('ldfld', 'Brix.Input.Picking::BrushHighlight', None),
                                                             ('ldfld',
                                                              'Brix.Input.WorldEditor.BrushHighlight::DefaultBrushColor',
                                                              None),
                                                             ('callvirt',
                                                              'Brix.Input.WorldEditor.BrushHighlight::set_BrushColor',
                                                              '200101115d'),
                                                             ('ret', None, None)],
 'Brix.Input.WorldEditor.RemoveGrassBrush::UpdateBrushHighlight': [('ldarg.0', None, None),
                                                                   ('call',
                                                                    'Brix.Input.WorldEditor.BrushComponent::UpdateBrushHighlight',
                                                                    '200001'),
                                                                   ('ldarg.0', None, None),
                                                                   ('call',
                                                                    'Brix.Input.PickerComponent::get_Active',
                                                                    '200002'),
                                                                   ('brfalse', 14, None),
                                                                   ('ldarg.0', None, None),
                                                                   ('call',
                                                                    'Brix.Input.PickerComponent::get_StandBy',
                                                                    '200002'),
                                                                   ('brtrue', 14, None),
                                                                   ('ldsfld',
                                                                    'Brix.Input.Picking::Instance',
                                                                    None),
                                                                   ('ldfld',
                                                                    'Brix.Input.Picking::BrushHighlight',
                                                                    None),
                                                                   ('ldsfld',
                                                                    'Brix.Input.Picking::Instance',
                                                                    None),
                                                                   ('ldfld',
                                                                    'Brix.Input.Picking::BrushHighlight',
                                                                    None),
                                                                   ('ldfld',
                                                                    'Brix.Input.WorldEditor.BrushHighlight::DefaultRemoverColor',
                                                                    None),
                                                                   ('callvirt',
                                                                    'Brix.Input.WorldEditor.BrushHighlight::set_BrushColor',
                                                                    '200101115d'),
                                                                   ('ret', None, None)],
 'Brix.Input.WorldEditor.BrushComponent::UpdateBrushHighlight': [('ldsfld', 'Brix.Input.Picking::Instance', None),
                                                                 ('ldfld',
                                                                  'Brix.Input.Picking::BrushHighlight',
                                                                  None),
                                                                 ('ldarg.0', None, None),
                                                                 ('call',
                                                                  'Brix.Input.PickerComponent::get_Active',
                                                                  '200002'),
                                                                 ('brfalse', 10, None),
                                                                 ('ldarg.0', None, None),
                                                                 ('call',
                                                                  'Brix.Input.PickerComponent::get_StandBy',
                                                                  '200002'),
                                                                 ('ldc.i4.0', None, None),
                                                                 ('ceq', None, None),
                                                                 ('br.s', 11, None),
                                                                 ('ldc.i4.0', None, None),
                                                                 ('stfld',
                                                                  'Brix.Input.WorldEditor.BrushHighlight::active',
                                                                  None),
                                                                 ('ldsfld', 'Brix.Input.Picking::Instance', None),
                                                                 ('ldfld',
                                                                  'Brix.Input.Picking::BrushHighlight',
                                                                  None),
                                                                 ('ldarg.0', None, None),
                                                                 ('call',
                                                                  'Brix.Input.WorldEditor.BrushComponent::get_brushSettings',
                                                                  '200012b024'),
                                                                 ('callvirt',
                                                                  'Brix.Input.WorldEditor.BrushSettings::get_ConvertedSize',
                                                                  '200008'),
                                                                 ('conv.r4', None, None),
                                                                 ('callvirt',
                                                                  'Brix.Input.WorldEditor.BrushHighlight::set_Size',
                                                                  '2001010c'),
                                                                 ('ret', None, None)]}
SIGNATURES={name:('20000c' if name.endswith('get_Size') else '2001010c' if name.endswith('set_Size') else '200001') for name in SHAPES}
H='Brix.Input.WorldEditor.BrushHighlight';G='Brix.Input.WorldEditor.WorldGridController';P='Brix.Input.Picking'
FIELDS={H+'::active':{'kind':'primitive','type':'System.Boolean','static':False},H+'::_size':{'kind':'primitive','type':'System.Single','static':False},H+'::CircleHighlight':{'kind':'class','type':'UnityEngine.GameObject','static':False},H+'::SquareHighlight':{'kind':'class','type':'UnityEngine.GameObject','static':False},H+'::DefaultBrushColor':{'kind':'value','type':'UnityEngine.Color','static':False},H+'::DefaultRemoverColor':{'kind':'value','type':'UnityEngine.Color','static':False},G+'::_renderer':{'kind':'class','type':'UnityEngine.Renderer','static':False},P+'::Instance':{'kind':'class','type':P,'static':True},P+'::BrushHighlight':{'kind':'class','type':H,'static':False},P+'::WorldEditorGrid':{'kind':'class','type':G,'static':False}}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete highlight consumer')
 for i,(op,value,sig) in enumerate(SHAPES[name]):
  if branch(op):value=rows[value]['offset']
  instruction(rows[i],op,value,sig)
 scope='complete normal instruction flow; no exception handlers'
 if name==H+'::get_Size':return {'scope':scope,'flow':'read stored Single _size'}
 if name==H+'::set_Size':return {'scope':scope,'flow':'store Single _size; assign Vector3(value,value,value) to CircleHighlight and SquareHighlight localScale','transform_space':'localScale','world_space_extent_proven':False}
 if name==G+'::get_Size':return {'scope':scope,'flow':'renderer.material.GetFloat("_Radius") * Single(2.0)','shader_parameter':'_Radius'}
 if name==G+'::set_Size':return {'scope':scope,'flow':'renderer.material.SetFloat("_Radius", value / Single(2.0))','shader_parameter':'_Radius','shader_interpretation_proven':False}
 if name=='Brix.Input.WorldEditor.BrushComponent::UpdateBrushHighlight':return {'scope':scope,'flow':'set highlight.active from Active && !StandBy; always set highlight.Size from virtual brushSettings.ConvertedSize','size_assignment_conditional_on_active':False}
 return {'scope':scope,'flow':'call base UpdateBrushHighlight; when Active && !StandBy set highlight.BrushColor from selected field','selected_color_field':H+('::DefaultRemoverColor' if name.startswith('Brix.Input.WorldEditor.RemoveGrassBrush::') else '::DefaultBrushColor'),'literal_color_or_biome_appearance_proven':False}
def field_signature(data,resolve):
 if not isinstance(data,bytes) or len(data)<2 or data[0]!=6:raise ValueError('Expected field signature')
 primitives={2:'System.Boolean',12:'System.Single'}
 if data[1] in primitives:
  if len(data)!=2:raise ValueError('Trailing primitive field signature')
  return {'kind':'primitive','type':primitives[data[1]]}
 if data[1] not in (17,18):raise ValueError('Unsupported highlight field kind')
 token,end=compressed(data,2)
 if end!=len(data) or token>>2==0 or token&3 not in (0,1):raise ValueError('Invalid field type token')
 name=resolve(token)
 if not isinstance(name,str) or not name:raise ValueError('Invalid field type name')
 return {'kind':'value' if data[1]==17 else 'class','type':name}
def verify_fields(value):
 if not isinstance(value,dict) or set(value)!=set(FIELDS):raise ValueError('Missing or unexpected interpreted highlight fields')
 for row in value.values():
  if not isinstance(row,dict) or type(row.get('static')) is not bool:raise ValueError('Static field flag is not Boolean')
 if value!=FIELDS:raise ValueError('Interpreted field kind, type or storage changed')
 return {'scope':'ten selected fields only; other fields not constrained','single_size_storage':True,'uniform_local_transform':True,'active_and_color_types_verified':True}
def read(installation):
 installation=Path(installation);d=read_il(installation,checks={name:(lambda rows,name=name:verify_flow(rows,name)) for name in SHAPES},selectors=SIGNATURES)
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 from dncil.clr.token import Token
 source=d['source'];path=Path(source['path']);pe=dnfile.dnPE(str(path));fields={};wanted={v['rva'] for v in d['methods'].values()};seen=set()
 def resolve(token):
  row=type_token_row(pe,Token(({0:2,1:1}[token&3]<<24)|(token>>2)));return str(row.TypeNamespace)+'.'+str(row.TypeName)
 for typ in pe.net.mdtables.TypeDef.rows:
  owner=str(typ.TypeNamespace)+'.'+str(typ.TypeName)
  for entry in typ.FieldList:
   name=owner+'::'+str(entry.row.Name)
   if name not in FIELDS:continue
   if name in fields:raise ValueError('Duplicate interpreted field')
   fields[name]={**field_signature(entry.row.Signature.value,resolve),'static':bool(entry.row.Flags.fdStatic)}
  for entry in typ.MethodList:
   method=entry.row
   if method.Rva in wanted:
    if read_method_body_from_bytes(pe.get_data(method.Rva)).exception_handlers:raise ValueError('Unexpected handler in complete highlight consumer')
    seen.add(method.Rva)
 dispatch=verify_declarations(declarations_from_pe(pe))
 facts=verify_fields(fields)
 if seen!=wanted or hashlib.sha256(path.read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Reference assembly changed during metadata read')
 return {'schema_version':1,'origin':'installed_brush_highlight_consumers_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':[source],'methods':d['methods'],'complete_methods_verified':7,'selected_fields':fields,'field_facts':facts,'dispatch_and_grass_inheritance':dispatch,'world_space_unit':None,'actual_brush_footprint':None,'shader_program_interpreted':False,'notes':['The base update forwards virtual ConvertedSize to highlight even when inactive; active controls the separate visibility flag.','Circle and square child localScale are uniformly assigned. This does not prove world-space radius/diameter without prefab geometry, ancestry transforms and the active renderer.','Grid getter and setter are an inverse numeric pair around the shader parameter named _Radius. No shader interpretation or rendered footprint claim.','Grass and removal updates use typed default color fields under Active && !StandBy, not measured literal colors or biome appearance.','No reference methods, Lua, shaders, pixels, models or saves executed/exported. Installed target1.1.10a remains unverified; Blockhold brush sizes unchanged.']}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified7 complete highlight consumers and10 field types; actual brush footprint remains unmeasured.')
if __name__=='__main__':main()
