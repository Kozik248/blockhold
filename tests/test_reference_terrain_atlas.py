import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_terrain_atlas as r
def ptr(path=1):return {'m_FileID':1,'m_PathID':path}
def header(name='',asset=False):return {'m_GameObject':{'m_FileID':0,'m_PathID':0 if asset else 29},'m_Enabled':1,'m_Script':ptr(113),'m_Name':name}
def atlas():
 return {**header(),'atlas':{'name':'Terrain_LOD0','deepTypeTex':ptr(6),'deepTypeColors':[{'color':{'r':0.0,'g':0.0,'b':0.0,'a':0.0},'type':6} for _ in range(6)],'mapping':[{'terrainType':kind,'densityLevel':density,'visuals':ptr(i+10)} for i,(kind,density,_) in enumerate(r.ENTRIES)],'crustTypeConversions':[{'lightType':x,'denseType':y} for x,y in r.CONVERSIONS],'paddingSettings':ptr(85),'GrassType':2,'SandType':4,'EarthType':6,'DefaultDeepType':6}}
def visual(name='Grass'):
 return {**header(name,True),'uv':{'x':0.0,'y':0.0},'useTransitions':1,'uvTransition':{'x':0.0,'y':0.0},'layer':3,'useSpecial':0,'uvSpecial':{'x':0.0,'y':0.0},'useWeightedNoise':1,'weightedNoise':{'row0':8,'row1':4,'row2':2,'row3':1}}
def padding():return {**header('UvPaddingSettings',True),'uvAtlasWidth':2048,'uvInnerDecal':8,'uvOuterDecal':0}
def linked():
 ids={name:i+100 for i,name in enumerate(dict.fromkeys(row[2] for row in r.ENTRIES))}
 return [{'source':'fixture.assets','path_id':ids[name],'script':r.VISUAL,'script_path_id':113,'byte_size_verified':96,'summary':r.visual_summary(visual(name))} for _,_,name in r.ENTRIES]
class TerrainAtlasTests(unittest.TestCase):
 def test_complete_selected_atlas(self):
  d=r.atlas_component(atlas());self.assertEqual(len(d['entries']),15);self.assertEqual(d['defaults']['SandType'],4);self.assertEqual(d['entries'][2]['expected_visual_name'],'Mud')
 def test_header_schema_and_static_flags(self):
  for key,value in [('m_Enabled',True),('m_Enabled',0),('m_Name','other'),('m_Script',ptr(0))]:
   bad=atlas();bad[key]=value
   with self.assertRaises(ValueError):r.atlas_component(bad)
  bad=atlas();bad['extra']=True
  with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_mapping_counts_order_and_kind_domains(self):
  for index,key,value in [(0,'terrainType',True),(0,'terrainType',1),(2,'densityLevel',2),(0,'densityLevel',-1)]:
   bad=atlas();bad['atlas']['mapping'][index][key]=value
   with self.assertRaises(ValueError):r.atlas_component(bad)
  for rows in [atlas()['atlas']['mapping'][:-1],list(reversed(atlas()['atlas']['mapping']))]:
   bad=atlas();bad['atlas']['mapping']=rows
   with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_mapping_pointer_and_extra_authority_rejected(self):
  for value in [None,[],{},ptr(0),{'m_FileID':True,'m_PathID':5}]:
   bad=atlas();bad['atlas']['mapping'][0]['visuals']=value
   with self.assertRaises(ValueError):r.atlas_component(bad)
  bad=atlas();bad['atlas']['mapping'][0]['script']='run'
  with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_conversions_are_exact_selected_pairs(self):
  for key,value in [('lightType',True),('lightType',10),('denseType',7)]:
   bad=atlas();bad['atlas']['crustTypeConversions'][0][key]=value
   with self.assertRaises(ValueError):r.atlas_component(bad)
  bad=atlas();bad['atlas']['crustTypeConversions'].pop()
  with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_defaults_are_typed_selected_metadata(self):
  for key in ['GrassType','SandType','EarthType','DefaultDeepType']:
   for value in [True,0,None]:
    bad=atlas();bad['atlas'][key]=value
    with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_color_lookup_values_not_appearance(self):
  d=r.atlas_component(atlas());self.assertEqual(len(d['deep_type_color_lookup_keys']),6);self.assertIn('lookup_key_rgba',d['deep_type_color_lookup_keys'][0]);self.assertNotIn('rendered_color',d['deep_type_color_lookup_keys'][0])
  for value in [True,float('nan'),float('inf')]:
   bad=atlas();bad['atlas']['deepTypeColors'][0]['color']['r']=value
   with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_lookup_and_atlas_schema_cannot_expand_silently(self):
  bad=atlas();bad['atlas']['deepTypeColors'].pop()
  with self.assertRaises(ValueError):r.atlas_component(bad)
  bad=atlas();bad['atlas']['name']='Other'
  with self.assertRaises(ValueError):r.atlas_component(bad)
  bad=atlas();bad['atlas']['script']='execute'
  with self.assertRaises(ValueError):r.atlas_component(bad)
 def test_visual_uvs_and_flags_preserved(self):
  value=visual('Snow');value['uv']={'x':3.0,'y':3.0};value['uvTransition']={'x':3.0,'y':1.0};d=r.visual_summary(value);self.assertEqual(d['uv'],{'x':3.0,'y':3.0});self.assertNotEqual(d['uv'],d['transition_uv']);self.assertIsNone(d['texture_pixels_or_appearance'])
 def test_visual_vectors_are_finite_typed_metadata(self):
  for key in ['uv','uvTransition','uvSpecial']:
   for value in [None,{}, {'x':0.0,'y':True},{'x':float('inf'),'y':0.0},{'x':0.0,'y':float('nan')}]:
    bad=visual();bad[key]=value
    with self.assertRaises(ValueError):r.visual_summary(bad)
 def test_visual_boolean_bits_do_not_accept_python_bool(self):
  for key in ['useTransitions','useSpecial','useWeightedNoise']:
   for value in [True,-1,2]:
    bad=visual();bad[key]=value
    with self.assertRaises(ValueError):r.visual_summary(bad)
 def test_row_weights_raw_not_normalized(self):
  bad=visual();bad['weightedNoise']={key:0 for key in ['row0','row1','row2','row3']};self.assertEqual(sum(r.visual_summary(bad)['row_weights'].values()),0)
  for value in [-1,True,65536]:
   bad=visual();bad['weightedNoise']['row0']=value
   with self.assertRaises(ValueError):r.visual_summary(bad)
 def test_scriptable_descriptor_owner_and_schema(self):
  bad=visual();bad['m_GameObject']={'m_FileID':0,'m_PathID':29}
  with self.assertRaises(ValueError):r.visual_summary(bad)
  bad=visual();bad['m_GameObject']={'m_FileID':False,'m_PathID':0}
  with self.assertRaises(ValueError):r.visual_summary(bad)
  bad=visual();bad['unknown']=1
  with self.assertRaises(ValueError):r.visual_summary(bad)
 def test_padding_is_metadata_not_material_override(self):
  d=r.padding_summary(padding());self.assertEqual((d['uv_atlas_width'],d['uv_inner_decal'],d['uv_outer_decal']),(2048,8,0));self.assertFalse(d['runtime_material_override_checked'])
 def test_padding_invalid_domains_and_identity(self):
  for key,value in [('uvAtlasWidth',0),('uvAtlasWidth',True),('uvInnerDecal',2049),('uvOuterDecal',-1),('m_Name','Other')]:
   bad=padding();bad[key]=value
   with self.assertRaises(ValueError):r.padding_summary(bad)
 def test_linked_rows_have_twelve_actual_descriptors(self):
  d=r.link_visuals(r.atlas_component(atlas())['entries'],linked());self.assertEqual(len(d),15);self.assertEqual(len({(x['source'],x['path_id']) for x in d}),12)
 def test_wrong_link_class_name_or_missing_row_rejected(self):
  entries=r.atlas_component(atlas())['entries']
  for key,value in [('script','Other'),('path_id',True),('byte_size_verified',0),('summary',None),('summary',{'name':'Other'})]:
   bad=linked();bad[0][key]=value
   with self.assertRaises(ValueError):r.link_visuals(entries,bad)
  with self.assertRaises(ValueError):r.link_visuals(entries,linked()[:-1])
 def test_alias_locator_must_be_shared(self):
  bad=linked();index=next(i for i,x in enumerate(r.ENTRIES) if x[0]==55);bad[index]['path_id']=999
  with self.assertRaises(ValueError):r.link_visuals(r.atlas_component(atlas())['entries'],bad)
if __name__=='__main__':unittest.main()
