"""Verify selected atlas lookup/cache/getter CIL; no active renderer or texture pixels inferred."""
from __future__ import annotations
import argparse,hashlib,json
from pathlib import Path
from read_reference_combat_timing import read_reference as read_il,type_token_row
from read_reference_occupation_tables import compressed
from read_reference_job_modifiers import offsets,instruction
from read_reference_column_surfaces import branch
SHAPES={'Brix.Engine.MondeAtlas::GetEntry': [('ldarg.0', None, {}),
                                      ('call', 'Brix.Engine.MondeAtlas::Init', {'signature': '200001'}),
                                      ('ldarg.0', None, {}),
                                      ('ldfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                      ('ldarg.1', None, {}),
                                      ('call',
                                       '.Donnees::GetValueOrDefault',
                                       {'signature': '1002021e01151280a1021e001e011e00',
                                        'generic_signature': '0a0208128844'}),
                                      ('dup', None, {}),
                                      ('brtrue.s', 13, {}),
                                      ('pop', None, {}),
                                      ('ldarg.0', None, {}),
                                      ('ldfld', 'Brix.Engine.MondeAtlas::mapping', {}),
                                      ('ldc.i4.0', None, {}),
                                      ('ldelem.ref', None, {}),
                                      ('stloc.0', None, {}),
                                      ('br.s', 15, {}),
                                      ('ldloc.0', None, {}),
                                      ('ret', None, {})],
 'Brix.Engine.MondeAtlas::GetVisuals': [('ldarg.0', None, {}),
                                        ('ldarg.1', None, {}),
                                        ('call', 'Brix.Engine.MondeAtlas::GetEntry', {'signature': '200112884408'}),
                                        ('ldfld', 'Brix.Engine.MondeAtlasEntry::visuals', {}),
                                        ('stloc.0', None, {}),
                                        ('br.s', 6, {}),
                                        ('ldloc.0', None, {}),
                                        ('ret', None, {})],
 'Brix.Engine.MondeAtlas::GetUv': [('ldarg.0', None, {}),
                                   ('ldarg.1', None, {}),
                                   ('call', 'Brix.Engine.MondeAtlas::GetVisuals', {'signature': '20011288d808'}),
                                   ('ldfld', 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::uv', {}),
                                   ('stloc.0', None, {}),
                                   ('br.s', 6, {}),
                                   ('ldloc.0', None, {}),
                                   ('ret', None, {})],
 'Brix.Engine.MondeAtlas::get_uvAtlasWidth': [('ldarg.0', None, {}),
                                              ('ldfld', 'Brix.Engine.MondeAtlas::paddingSettings', {}),
                                              ('ldnull', None, {}),
                                              ('call',
                                               'UnityEngine.Object::op_Inequality',
                                               {'signature': '00020212814d12814d'}),
                                              ('brtrue.s', 7, {}),
                                              ('ldc.i4', 1024, {}),
                                              ('br.s', 10, {}),
                                              ('ldarg.0', None, {}),
                                              ('ldfld', 'Brix.Engine.MondeAtlas::paddingSettings', {}),
                                              ('ldfld',
                                               'Brix.Engine.TerrainAtlas.TerrainAtlasPaddingSettings::uvAtlasWidth',
                                               {}),
                                              ('stloc.0', None, {}),
                                              ('br.s', 12, {}),
                                              ('ldloc.0', None, {}),
                                              ('ret', None, {})],
 'Brix.Engine.MondeAtlas::Init': [('ldarg.0', None, {}),
                                  ('ldfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                  ('ldnull', None, {}),
                                  ('ceq', None, {}),
                                  ('stloc.0', None, {}),
                                  ('ldloc.0', None, {}),
                                  ('brfalse.s', 35, {}),
                                  ('ldarg.0', None, {}),
                                  ('newobj', 'System.Collections.Generic.Dictionary`2::.ctor', {'signature': '200001'}),
                                  ('stfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', 'Brix.Engine.MondeAtlas::mapping', {}),
                                  ('stloc.1', None, {}),
                                  ('ldc.i4.0', None, {}),
                                  ('stloc.2', None, {}),
                                  ('br.s', 30, {}),
                                  ('ldloc.1', None, {}),
                                  ('ldloc.2', None, {}),
                                  ('ldelem.ref', None, {}),
                                  ('stloc.3', None, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                  ('ldloc.3', None, {}),
                                  ('ldfld', 'Brix.Engine.MondeAtlasEntry::terrainType', {}),
                                  ('ldloc.3', None, {}),
                                  ('callvirt',
                                   'System.Collections.Generic.Dictionary`2::set_Item',
                                   {'signature': '20020113001301'}),
                                  ('ldloc.2', None, {}),
                                  ('ldc.i4.1', None, {}),
                                  ('add', None, {}),
                                  ('stloc.2', None, {}),
                                  ('ldloc.2', None, {}),
                                  ('ldloc.1', None, {}),
                                  ('ldlen', None, {}),
                                  ('conv.i4', None, {}),
                                  ('blt.s', 16, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', 'Brix.Engine.MondeAtlas::crustToPackedTypeDico', {}),
                                  ('ldnull', None, {}),
                                  ('ceq', None, {}),
                                  ('stloc.s', 4, {}),
                                  ('ldloc.s', 4, {}),
                                  ('brfalse.s', 65, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldarg.0', None, {}),
                                  ('ldfld', 'Brix.Engine.MondeAtlas::crustTypeConversions', {}),
                                  ('ldsfld', '.<>c::<>9__19_0', {}),
                                  ('dup', None, {}),
                                  ('brtrue.s', 54, {}),
                                  ('pop', None, {}),
                                  ('ldsfld', '.<>c::<>9', {}),
                                  ('ldftn', '.<>c::<Init>b__19_0', {'signature': '20010812884c', 'target_rva': 634756}),
                                  ('newobj', 'System.Func`2::.ctor', {'signature': '2002011c18'}),
                                  ('dup', None, {}),
                                  ('stsfld', '.<>c::<>9__19_0', {}),
                                  ('ldsfld', '.<>c::<>9__19_1', {}),
                                  ('dup', None, {}),
                                  ('brtrue.s', 63, {}),
                                  ('pop', None, {}),
                                  ('ldsfld', '.<>c::<>9', {}),
                                  ('ldftn', '.<>c::<Init>b__19_1', {'signature': '20010812884c', 'target_rva': 634764}),
                                  ('newobj', 'System.Func`2::.ctor', {'signature': '2002011c18'}),
                                  ('dup', None, {}),
                                  ('stsfld', '.<>c::<>9__19_1', {}),
                                  ('call',
                                   'System.Linq.Enumerable::ToDictionary',
                                   {'signature': '100303151280a1021e011e02151280c1011e00151280c9021e001e01151280c9021e001e02',
                                    'generic_signature': '0a0312884c0808'}),
                                  ('stfld', 'Brix.Engine.MondeAtlas::crustToPackedTypeDico', {}),
                                  ('ret', None, {})],
 'Brix.Engine.MondeAtlasComponent::Init': [('ldsfld', 'Brix.Engine.MondeAtlasComponent::dicoAtlas', {}),
                                           ('ldarg.0', None, {}),
                                           ('ldfld', 'Brix.Engine.MondeAtlasComponent::atlas', {}),
                                           ('ldfld', 'Brix.Engine.MondeAtlas::name', {}),
                                           ('ldarg.0', None, {}),
                                           ('ldfld', 'Brix.Engine.MondeAtlasComponent::atlas', {}),
                                           ('callvirt',
                                            'System.Collections.Generic.Dictionary`2::set_Item',
                                            {'signature': '20020113001301'}),
                                           ('ret', None, {})],
 'Brix.Engine.MondeAtlas::Clear': [('ldarg.0', None, {}),
                                   ('ldfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                   ('ldnull', None, {}),
                                   ('cgt.un', None, {}),
                                   ('stloc.0', None, {}),
                                   ('ldloc.0', None, {}),
                                   ('brfalse.s', 10, {}),
                                   ('ldarg.0', None, {}),
                                   ('ldfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                   ('callvirt',
                                    'System.Collections.Generic.Dictionary`2::Clear',
                                    {'signature': '200001'}),
                                   ('ldarg.0', None, {}),
                                   ('ldnull', None, {}),
                                   ('stfld', 'Brix.Engine.MondeAtlas::terrainType2entry', {}),
                                   ('ret', None, {})],
 'Brix.Engine.MondeAtlas::GetLayer': [('ldarg.0', None, {}),
                                      ('ldarg.1', None, {}),
                                      ('call', 'Brix.Engine.MondeAtlas::GetVisuals', {'signature': '20011288d808'}),
                                      ('stloc.0', None, {}),
                                      ('ldloc.0', None, {}),
                                      ('ldfld', 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useTransitions', {}),
                                      ('brtrue.s', 9, {}),
                                      ('ldc.i4.0', None, {}),
                                      ('br.s', 11, {}),
                                      ('ldloc.0', None, {}),
                                      ('ldfld', 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::layer', {}),
                                      ('stloc.1', None, {}),
                                      ('br.s', 13, {}),
                                      ('ldloc.1', None, {}),
                                      ('ret', None, {})],
 'Brix.Engine.MondeAtlas::HasUvTransition': [('ldarg.0', None, {}),
                                             ('ldarg.1', None, {}),
                                             ('call',
                                              'Brix.Engine.MondeAtlas::GetVisuals',
                                              {'signature': '20011288d808'}),
                                             ('stloc.0', None, {}),
                                             ('ldloc.0', None, {}),
                                             ('ldfld',
                                              'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useTransitions',
                                              {}),
                                             ('stloc.1', None, {}),
                                             ('br.s', 8, {}),
                                             ('ldloc.1', None, {}),
                                             ('ret', None, {})],
 'Brix.Engine.MondeAtlas::GetUvTransition': [('ldarg.0', None, {}),
                                             ('ldarg.1', None, {}),
                                             ('call',
                                              'Brix.Engine.MondeAtlas::GetVisuals',
                                              {'signature': '20011288d808'}),
                                             ('stloc.0', None, {}),
                                             ('ldloc.0', None, {}),
                                             ('ldfld',
                                              'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useTransitions',
                                              {}),
                                             ('brtrue.s', 9, {}),
                                             ('call', 'UnityEngine.Vector2::get_one', {'signature': '0000118099'}),
                                             ('br.s', 11, {}),
                                             ('ldloc.0', None, {}),
                                             ('ldfld',
                                              'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::uvTransition',
                                              {}),
                                             ('stloc.1', None, {}),
                                             ('br.s', 13, {}),
                                             ('ldloc.1', None, {}),
                                             ('ret', None, {})],
 'Brix.Engine.MondeAtlas::HasUvSpecial': [('ldarg.0', None, {}),
                                          ('ldarg.1', None, {}),
                                          ('call', 'Brix.Engine.MondeAtlas::GetVisuals', {'signature': '20011288d808'}),
                                          ('stloc.0', None, {}),
                                          ('ldloc.0', None, {}),
                                          ('ldfld', 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useSpecial', {}),
                                          ('stloc.1', None, {}),
                                          ('br.s', 8, {}),
                                          ('ldloc.1', None, {}),
                                          ('ret', None, {})],
 'Brix.Engine.MondeAtlas::GetUvSpecial': [('ldarg.0', None, {}),
                                          ('ldarg.1', None, {}),
                                          ('call', 'Brix.Engine.MondeAtlas::GetVisuals', {'signature': '20011288d808'}),
                                          ('stloc.0', None, {}),
                                          ('ldloc.0', None, {}),
                                          ('ldfld', 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useSpecial', {}),
                                          ('brtrue.s', 9, {}),
                                          ('call', 'UnityEngine.Vector2::get_one', {'signature': '0000118099'}),
                                          ('br.s', 11, {}),
                                          ('ldloc.0', None, {}),
                                          ('ldfld', 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::uvSpecial', {}),
                                          ('stloc.1', None, {}),
                                          ('br.s', 13, {}),
                                          ('ldloc.1', None, {}),
                                          ('ret', None, {})],
 '.Donnees::GetValueOrDefault': [('ldarg.0', None, {}),
                                 ('ldarg.1', None, {}),
                                 ('ldloca.s', 0, {}),
                                 ('callvirt',
                                  'System.Collections.Generic.Dictionary`2::TryGetValue',
                                  {'signature': '2002021300101301'}),
                                 ('brtrue.s', 9, {}),
                                 ('ldloca.s', 1, {}),
                                 ('initobj', '!!1', {}),
                                 ('ldloc.1', None, {}),
                                 ('br.s', 10, {}),
                                 ('ldloc.0', None, {}),
                                 ('stloc.2', None, {}),
                                 ('br.s', 12, {}),
                                 ('ldloc.2', None, {}),
                                 ('ret', None, {})],
 '.<>c::<Init>b__19_0': [('ldarg.1', None, {}),
                         ('ldfld', 'Brix.Engine.CrustTypeConversion::lightType', {}),
                         ('ret', None, {})],
 '.<>c::<Init>b__19_1': [('ldarg.1', None, {}),
                         ('ldfld', 'Brix.Engine.CrustTypeConversion::denseType', {}),
                         ('ret', None, {})]}
SELECTORS={'Brix.Engine.MondeAtlas::GetEntry': {'signature': '200112884408', 'rva': 402644},
 'Brix.Engine.MondeAtlas::GetVisuals': {'signature': '20011288d808', 'rva': 402696},
 'Brix.Engine.MondeAtlas::GetUv': {'signature': '200111809908', 'rva': 402728},
 'Brix.Engine.MondeAtlas::get_uvAtlasWidth': {'signature': '200008', 'rva': 402192},
 'Brix.Engine.MondeAtlas::Init': {'signature': '200001', 'rva': 402340},
 'Brix.Engine.MondeAtlasComponent::Init': {'signature': '200001', 'rva': 403991},
 'Brix.Engine.MondeAtlas::Clear': {'signature': '200001', 'rva': 402524},
 'Brix.Engine.MondeAtlas::GetLayer': {'signature': '20010808', 'rva': 402984},
 'Brix.Engine.MondeAtlas::HasUvTransition': {'signature': '20010208', 'rva': 402760},
 'Brix.Engine.MondeAtlas::GetUvTransition': {'signature': '200111809908', 'rva': 402792},
 'Brix.Engine.MondeAtlas::HasUvSpecial': {'signature': '20010208', 'rva': 402840},
 'Brix.Engine.MondeAtlas::GetUvSpecial': {'signature': '200111809908', 'rva': 402872},
 '.Donnees::GetValueOrDefault': {'signature': '1002021e01151280a1021e001e011e00', 'rva': 180672},
 '.<>c::<Init>b__19_0': {'signature': '20010812884c', 'rva': 634756},
 '.<>c::<Init>b__19_1': {'signature': '20010812884c', 'rva': 634764}}
A='Brix.Engine.MondeAtlas';E='Brix.Engine.MondeAtlasEntry';C='Brix.Engine.CrustTypeConversion';V='Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry';P='Brix.Engine.TerrainAtlas.TerrainAtlasPaddingSettings';AC='Brix.Engine.MondeAtlasComponent'
FIELD_NAMES={A:['name','mapping','terrainType2entry','crustTypeConversions','crustToPackedTypeDico','paddingSettings'],E:['terrainType','visuals'],C:['lightType','denseType'],V:['uv','useTransitions','uvTransition','layer','useSpecial','uvSpecial'],P:['uvAtlasWidth'],AC:['atlas','dicoAtlas']}
DECLARATIONS={'bases': {'.Donnees': 'System.Object',
           'Brix.Engine.CrustTypeConversion': 'System.Object',
           'Brix.Engine.MondeAtlas': 'System.Object',
           'Brix.Engine.MondeAtlasComponent': 'UnityEngine.MonoBehaviour',
           'Brix.Engine.MondeAtlasEntry': 'System.Object',
           'Brix.Engine.TerrainAtlas.TerrainAtlasPaddingSettings': 'UnityEngine.ScriptableObject',
           'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry': 'UnityEngine.ScriptableObject'},
 'closure_parent': 'Brix.Engine.MondeAtlas',
 'fields': {'Brix.Engine.CrustTypeConversion::denseType': {'signature': '0608',
                                                           'static': False,
                                                           'type': {'kind': 'primitive', 'type': 'System.Int32'}},
            'Brix.Engine.CrustTypeConversion::lightType': {'signature': '0608',
                                                           'static': False,
                                                           'type': {'kind': 'primitive', 'type': 'System.Int32'}},
            'Brix.Engine.MondeAtlas::crustToPackedTypeDico': {'signature': '06151280a1020808',
                                                              'static': False,
                                                              'type': {'arguments': [{'kind': 'primitive',
                                                                                      'type': 'System.Int32'},
                                                                                     {'kind': 'primitive',
                                                                                      'type': 'System.Int32'}],
                                                                       'definition': {'kind': 'class',
                                                                                      'type': 'System.Collections.Generic.Dictionary`2'},
                                                                       'kind': 'generic'}},
            'Brix.Engine.MondeAtlas::crustTypeConversions': {'signature': '061d12884c',
                                                             'static': False,
                                                             'type': {'element': {'kind': 'class',
                                                                                  'type': 'Brix.Engine.CrustTypeConversion'},
                                                                      'kind': 'array'}},
            'Brix.Engine.MondeAtlas::mapping': {'signature': '061d128844',
                                                'static': False,
                                                'type': {'element': {'kind': 'class',
                                                                     'type': 'Brix.Engine.MondeAtlasEntry'},
                                                         'kind': 'array'}},
            'Brix.Engine.MondeAtlas::name': {'signature': '060e',
                                             'static': False,
                                             'type': {'kind': 'primitive', 'type': 'System.String'}},
            'Brix.Engine.MondeAtlas::paddingSettings': {'signature': '061288d4',
                                                        'static': False,
                                                        'type': {'kind': 'class',
                                                                 'type': 'Brix.Engine.TerrainAtlas.TerrainAtlasPaddingSettings'}},
            'Brix.Engine.MondeAtlas::terrainType2entry': {'signature': '06151280a10208128844',
                                                          'static': False,
                                                          'type': {'arguments': [{'kind': 'primitive',
                                                                                  'type': 'System.Int32'},
                                                                                 {'kind': 'class',
                                                                                  'type': 'Brix.Engine.MondeAtlasEntry'}],
                                                                   'definition': {'kind': 'class',
                                                                                  'type': 'System.Collections.Generic.Dictionary`2'},
                                                                   'kind': 'generic'}},
            'Brix.Engine.MondeAtlasComponent::atlas': {'signature': '0612883c',
                                                       'static': False,
                                                       'type': {'kind': 'class', 'type': 'Brix.Engine.MondeAtlas'}},
            'Brix.Engine.MondeAtlasComponent::dicoAtlas': {'signature': '06151280a1020e12883c',
                                                           'static': True,
                                                           'type': {'arguments': [{'kind': 'primitive',
                                                                                   'type': 'System.String'},
                                                                                  {'kind': 'class',
                                                                                   'type': 'Brix.Engine.MondeAtlas'}],
                                                                    'definition': {'kind': 'class',
                                                                                   'type': 'System.Collections.Generic.Dictionary`2'},
                                                                    'kind': 'generic'}},
            'Brix.Engine.MondeAtlasEntry::terrainType': {'signature': '0608',
                                                         'static': False,
                                                         'type': {'kind': 'primitive', 'type': 'System.Int32'}},
            'Brix.Engine.MondeAtlasEntry::visuals': {'signature': '061288d8',
                                                     'static': False,
                                                     'type': {'kind': 'class',
                                                              'type': 'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasPaddingSettings::uvAtlasWidth': {'signature': '0608',
                                                                                   'static': False,
                                                                                   'type': {'kind': 'primitive',
                                                                                            'type': 'System.Int32'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::layer': {'signature': '0608',
                                                                        'static': False,
                                                                        'type': {'kind': 'primitive',
                                                                                 'type': 'System.Int32'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useSpecial': {'signature': '0602',
                                                                             'static': False,
                                                                             'type': {'kind': 'primitive',
                                                                                      'type': 'System.Boolean'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::useTransitions': {'signature': '0602',
                                                                                 'static': False,
                                                                                 'type': {'kind': 'primitive',
                                                                                          'type': 'System.Boolean'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::uv': {'signature': '06118099',
                                                                     'static': False,
                                                                     'type': {'kind': 'value',
                                                                              'type': 'UnityEngine.Vector2'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::uvSpecial': {'signature': '06118099',
                                                                            'static': False,
                                                                            'type': {'kind': 'value',
                                                                                     'type': 'UnityEngine.Vector2'}},
            'Brix.Engine.TerrainAtlas.TerrainAtlasVisualEntry::uvTransition': {'signature': '06118099',
                                                                               'static': False,
                                                                               'type': {'kind': 'value',
                                                                                        'type': 'UnityEngine.Vector2'}},
            'atlas-closure::<>9': {'signature': '06128fac', 'static': True, 'type': {'kind': 'class', 'type': '.<>c'}},
            'atlas-closure::<>9__19_0': {'signature': '06151280c90212884c08',
                                         'static': True,
                                         'type': {'arguments': [{'kind': 'class',
                                                                 'type': 'Brix.Engine.CrustTypeConversion'},
                                                                {'kind': 'primitive', 'type': 'System.Int32'}],
                                                  'definition': {'kind': 'class', 'type': 'System.Func`2'},
                                                  'kind': 'generic'}},
            'atlas-closure::<>9__19_1': {'signature': '06151280c90212884c08',
                                         'static': True,
                                         'type': {'arguments': [{'kind': 'class',
                                                                 'type': 'Brix.Engine.CrustTypeConversion'},
                                                                {'kind': 'primitive', 'type': 'System.Int32'}],
                                                  'definition': {'kind': 'class', 'type': 'System.Func`2'},
                                                  'kind': 'generic'}}}}
def signature_type(data,index,resolve,depth=0):
 if depth>4 or index>=len(data):raise ValueError('Truncated/deep field type')
 kind=data[index];index+=1;primitives={2:'System.Boolean',8:'System.Int32',14:'System.String'}
 if kind in primitives:return {'kind':'primitive','type':primitives[kind]},index
 if kind in (17,18):
  token,index=compressed(data,index)
  if token&3 not in (0,1) or token>>2==0:raise ValueError('Invalid concrete type token')
  name=resolve(token)
  if not isinstance(name,str) or not name:raise ValueError('Invalid concrete type name')
  return {'kind':'value' if kind==17 else 'class','type':name},index
 if kind==29:
  element,index=signature_type(data,index,resolve,depth+1);return {'kind':'array','element':element},index
 if kind==21:
  base,index=signature_type(data,index,resolve,depth+1)
  if base['kind'] not in ('class','value'):raise ValueError('Invalid generic definition kind')
  count,index=compressed(data,index)
  if not 1<=count<=16:raise ValueError('Unsupported generic arity')
  args=[]
  for _ in range(count):arg,index=signature_type(data,index,resolve,depth+1);args.append(arg)
  return {'kind':'generic','definition':base,'arguments':args},index
 raise ValueError('Unsupported selected field type')
def field_type(data,resolve):
 if not isinstance(data,bytes) or not 2<=len(data)<=2048 or data[0]!=6:raise ValueError('Invalid field signature')
 result,end=signature_type(data,1,resolve)
 if end!=len(data):raise ValueError('Trailing field signature bytes')
 return result
def instantiation(data,resolve):
 if not isinstance(data,bytes) or not 3<=len(data)<=2048 or data[0]!=10:raise ValueError('Invalid method instantiation')
 count,index=compressed(data,1)
 if not 1<=count<=16:raise ValueError('Unsupported method arity')
 result=[]
 for _ in range(count):value,index=signature_type(data,index,resolve);result.append(value)
 if index!=len(data):raise ValueError('Trailing method instantiation')
 return result
def verify_instantiations(value):
 integer={'kind':'primitive','type':'System.Int32'}
 expected={'lookup':[integer,{'kind':'class','type':E}],'conversions':[{'kind':'class','type':C},integer,integer]}
 if value!=expected:raise ValueError('Wrong concrete lookup/conversion generic arguments')
 return {'lookup_key_type':'System.Int32','lookup_value_type':E,'missing_value_default_is_reference_null':True,'conversion_key_and_value':'System.Int32'}
def verify_declarations(value):
 if not isinstance(value,dict) or set(value)!=set(DECLARATIONS):raise ValueError('Missing/extra selected declaration domain')
 if not isinstance(value.get('fields'),dict):raise ValueError('Missing interpreted fields')
 for row in value['fields'].values():
  if not isinstance(row,dict) or type(row.get('static')) is not bool:raise ValueError('Field storage flag must be Boolean')
 if value!=DECLARATIONS:raise ValueError('Selected types, fields, storage or closure parent changed')
 return {'selected_fields':len(value['fields']),'closure_parent':A,'generic_dictionary_and_delegate_types_verified':True}
def verify_flow(rows,name):
 offsets(rows)
 if name not in SHAPES or len(rows)!=len(SHAPES[name]):raise ValueError('Unsupported complete atlas lookup flow')
 for i,(op,value,attributes) in enumerate(SHAPES[name]):
  if branch(op):value=rows[value]['offset']
  instruction(rows[i],op,value)
  if set(rows[i])!={'op','value','offset'}|set(attributes) or any(rows[i].get(k)!=v for k,v in attributes.items()):raise ValueError('Atlas call signature, generic arguments or callback RVA changed')
 suffix=name.split('::')[-1];facts={'scope':'complete normal instruction flow; no exception handlers','generic_signatures':[x.get('generic_signature') for x in rows if 'generic_signature' in x]}
 meanings={'Init':'Lazily build terrainType2entry from mapping keys; independently build lightType-to-denseType dictionary through verified delegates. Component Init instead assigns static dicoAtlas[atlas.name]=atlas.','Clear':'Clear and null terrainType2entry only; conversion dictionary is not cleared.','GetEntry':'Call Init; lookup integer key through verified GetValueOrDefault; null result falls back to mapping[0].','GetVisuals':'GetEntry(type).visuals','GetUv':'GetVisuals(type).uv','get_uvAtlasWidth':'Return paddingSettings.uvAtlasWidth when UnityEngine.Object.op_Inequality(paddingSettings,null) returns true; otherwise literal1024.','GetLayer':'GetVisuals(type).layer only when useTransitions; otherwise0.','HasUvTransition':'Read selected visual useTransitions.','GetUvTransition':'Return selected transition_uv when enabled, otherwise UnityEngine.Vector2.one.','HasUvSpecial':'Read selected visual useSpecial.','GetUvSpecial':'Return selected special_uv when enabled, otherwise UnityEngine.Vector2.one.','GetValueOrDefault':'Dictionary.TryGetValue returns found value; otherwise initobj method generic parameter !!1 then return default(TValue).','<Init>b__19_0':'Read CrustTypeConversion.lightType.','<Init>b__19_1':'Read CrustTypeConversion.denseType.'}
 facts['flow']=meanings[suffix]
 if name==AC+'::Init':facts['flow']='Assign static dicoAtlas[atlas.name] = atlas.'
 if suffix=='Clear':facts['conversion_cache_cleared']=False
 if suffix=='Init' and name.startswith(A+'::'):facts['entry_cache_built_only_when_null']=True;facts['conversion_cache_built_only_when_null']=True
 return facts
def read_declarations(pe):
 from dncil.clr.token import Token
 def name(row):return str(row.TypeNamespace)+'.'+str(row.TypeName)
 def resolve(token):return name(type_token_row(pe,Token(({0:2,1:1}[token&3]<<24)|(token>>2))))
 fields={};bases={};closure=None
 for typ in pe.net.mdtables.TypeDef.rows:
  owner=name(typ)
  if owner in FIELD_NAMES or owner=='.Donnees':
   bases[owner]=name(typ.Extends.row)
   for e in typ.FieldList:
    if str(e.row.Name) not in FIELD_NAMES.get(owner,[]):continue
    full=owner+'::'+str(e.row.Name)
    if full in fields:raise ValueError('Duplicate selected field')
    data=e.row.Signature.value;fields[full]={'signature':data.hex(),'type':field_type(data,resolve),'static':bool(e.row.Flags.fdStatic)}
  rvas={e.row.Rva for e in typ.MethodList}
  if {SELECTORS['.<>c::<Init>b__19_0']['rva'],SELECTORS['.<>c::<Init>b__19_1']['rva']}<=rvas:
   if closure is not None:raise ValueError('Ambiguous delegate owner')
   closure=typ
 if closure is None:raise ValueError('Missing verified closure type')
 parents=[e.EnclosingClass.row for e in pe.net.mdtables.NestedClass.rows if e.NestedClass.row is closure]
 if len(parents)!=1 or name(parents[0])!=A:raise ValueError('Delegate closure is not nested in MondeAtlas')
 for e in closure.FieldList:
  if str(e.row.Name) not in ['<>9','<>9__19_0','<>9__19_1']:continue
  data=e.row.Signature.value;fields['atlas-closure::'+str(e.row.Name)]={'signature':data.hex(),'type':field_type(data,resolve),'static':bool(e.row.Flags.fdStatic)}
 return {'bases':bases,'fields':fields,'closure_parent':name(parents[0])}
def read(installation):
 installation=Path(installation);d=read_il(installation,checks={name:(lambda rows,name=name:verify_flow(rows,name)) for name in SHAPES},selectors=SELECTORS,assembly_name='Brix.Core.dll')
 import dnfile
 from dncil.cil.body.reader import read_method_body_from_bytes
 from dncil.clr.token import Token
 source=d['source'];path=Path(source['path']);pe=dnfile.dnPE(str(path));declarations=read_declarations(pe);decl=verify_declarations(declarations)
 def resolve(token):
  row=type_token_row(pe,Token(({0:2,1:1}[token&3]<<24)|(token>>2)));return str(row.TypeNamespace)+'.'+str(row.TypeName)
 gs={'lookup':d['methods'][A+'::GetEntry']['facts']['generic_signatures'][0],'conversions':d['methods'][A+'::Init']['facts']['generic_signatures'][0]};generics={key:instantiation(bytes.fromhex(value),resolve) for key,value in gs.items()};generic_facts=verify_instantiations(generics)
 wanted={v['rva'] for v in d['methods'].values()};seen=set()
 for m in pe.net.mdtables.MethodDef.rows:
  if m.Rva in wanted:
   if read_method_body_from_bytes(pe.get_data(m.Rva)).exception_handlers:raise ValueError('Unexpected exception handler in complete atlas lookup')
   seen.add(m.Rva)
 if seen!=wanted or hashlib.sha256(path.read_bytes()).hexdigest()!=source['sha256']:raise ValueError('Assembly changed during metadata read')
 return {'schema_version':1,'origin':'installed_atlas_lookup_metadata','runtime_observed':False,'target_game_version_verified':False,'sources':[source],'methods':d['methods'],'complete_methods_verified':len(SHAPES),'selected_declarations':declarations,'declaration_facts':decl,'concrete_generic_arguments':generics,'generic_facts':generic_facts,'active_runtime_atlas':None,'shader_program_interpreted':False,'effective_rendered_colors':None,'notes':['Complete selected CIL paths and typed dictionaries/delegates are verified, including null fallback, cache initialization, typed missing default and callback owners.','Clear resets only the entry cache. It does not prove every mapping/conversion update is reflected or that runtime overrides are absent.','GetUv, transition/special getters and layer flags return selected descriptor metadata, not final shader coordinates, pixels or rendered colors.','Static dicoAtlas[atlas.name] assignment is a method-level registration proof, not evidence the level20 component or any particular method was executed in the observed game.','The old VoxelMeshInfo four-bit packing is not connected to this renderer by this report. No reference methods/assets executed/exported and no Blockhold biome parameters changed.']}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();d=read(a.installation);a.output.write_text(json.dumps(d,indent=2)+'\n',encoding='utf-8');print('Verified15 complete atlas lookup/cache/getter flows and typed delegates; runtime/shader still unobserved.')
if __name__=='__main__':main()
