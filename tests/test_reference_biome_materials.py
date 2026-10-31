import copy,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_biome_materials as r

def texture():return {'name':'Diffuse','width':2048,'height':2048,'format':12,'mip_count':12,'dimension':2,'image_count':1}
def shader():return [{'name':name,'description':name,'type':kind,'flags':0,'attributes':[],'defaults':[0.5,0,4,0],'texture_default':{'name':'white' if kind==4 else '', 'dimension':2 if kind==4 else 1}} for name,kind in r.PROPERTIES]
def bindings():return [{'property':name,'scale':{'x':1.0,'y':1.0},'offset':{'x':0.0,'y':0.0},'texture':{'source':'D:/reference/shared.assets','path_id':i+1,'metadata':texture()}} for i,name in enumerate(sorted(r.TEXTURES))]
def raw_property():return {'m_Name':'_Color','m_Description':'Main Color','m_Attributes':[],'m_Type':0,'m_Flags':0,**{'m_DefValue['+str(i)+']':float(i) for i in range(4)},'m_DefTexture':{'m_DefaultName':'','m_TexDim':1}}
class BiomeMaterialTests(unittest.TestCase):
 def test_raw_bracketed_default_fields_decode_without_identifier_renaming(self):self.assertEqual(r.property_from_tree(raw_property())['defaults'],[0.0,1.0,2.0,3.0])
 def test_misnamed_or_extra_raw_property_field_rejected(self):
  row=raw_property();row['m_DefValue_0_']=row.pop('m_DefValue[0]')
  with self.assertRaises(ValueError):r.property_from_tree(row)
  row=raw_property();row['program']='not property metadata'
  with self.assertRaises(ValueError):r.property_from_tree(row)
 def test_texture_dimensions_and_format_are_metadata(self):self.assertEqual(r.texture_summary(texture()),texture())
 def test_invalid_dimensions_rejected(self):
  for value in [0,-1,32769,True,float('nan')]:
   row=texture();row['width']=value
   with self.assertRaises(ValueError):r.texture_summary(row)
 def test_wrong_texture_dimension_or_array_rejected(self):
  for key,value in [('dimension',3),('image_count',6),('mip_count',0),('format',True)]:
   row=texture();row[key]=value
   with self.assertRaises(ValueError):r.texture_summary(row)
 def test_pixel_payload_or_missing_field_rejected(self):
  row=texture();row['pixels']='not metadata'
  with self.assertRaises(ValueError):r.texture_summary(row)
  row=texture();del row['name']
  with self.assertRaises(ValueError):r.texture_summary(row)
 def test_shader_declarations_preserve_range_without_color_claim(self):
  row=r.shader_summary(r.SHADER,shader());self.assertEqual(row['declared_properties'][-1]['defaults'][2],4);self.assertIsNone(row['effective_rendered_colors']);self.assertIsNone(row['atlas_layout'])
 def test_reordered_or_duplicate_shader_property_rejected(self):
  for mode in ['reorder','duplicate']:
   rows=shader()
   if mode=='reorder':rows[0],rows[1]=rows[1],rows[0]
   else:rows[1]['name']=rows[0]['name']
   with self.assertRaises(ValueError):r.shader_summary(r.SHADER,rows)
 def test_changed_shader_name_or_property_type_rejected(self):
  with self.assertRaises(ValueError):r.shader_summary('Other/Shader',shader())
  rows=shader();rows[1]['type']=True
  with self.assertRaises(ValueError):r.shader_summary(r.SHADER,rows)
 def test_nonfinite_shader_default_rejected(self):
  rows=shader();rows[0]['defaults'][1]=float('inf')
  with self.assertRaises(ValueError):r.shader_summary(r.SHADER,rows)
 def test_wrong_declared_texture_dimension_rejected(self):
  rows=shader();rows[1]['texture_default']['dimension']=3
  with self.assertRaises(ValueError):r.shader_summary(r.SHADER,rows)
 def test_five_bindings_allow_raw_uv_beyond_unit_interval(self):
  rows=bindings();rows[0]['scale']['x']=-2.5;rows[0]['offset']['y']=4.0;result=r.binding_summary(rows);self.assertEqual(result[0]['serialized_scale']['x'],-2.5);self.assertEqual(result[0]['serialized_offset']['y'],4.0);self.assertFalse(result[0]['runtime_binding_observed'])
 def test_duplicate_or_missing_binding_rejected(self):
  rows=bindings();rows[1]['property']=rows[0]['property']
  with self.assertRaises(ValueError):r.binding_summary(rows)
  with self.assertRaises(ValueError):r.binding_summary(bindings()[:-1])
 def test_unbound_texture_remains_unknown_not_a_color(self):
  rows=bindings();rows[0]['texture']=None;self.assertIsNone(r.binding_summary(rows)[0]['texture'])
 def test_invalid_locator_or_vector_rejected(self):
  rows=bindings();rows[0]['texture']['path_id']=True
  with self.assertRaises(ValueError):r.binding_summary(rows)
  rows=bindings();rows[0]['offset']['x']=float('nan')
  with self.assertRaises(ValueError):r.binding_summary(rows)
 def test_serialized_bundle_and_engine_do_not_become_game_version(self):
  row=r.identity_summary({'company':'Sauropod Studio','product':'Castle Story','bundle_version':'1.0','unity_version':'5.6.5f1'});self.assertEqual(row['serialized_bundle_version'],'1.0');self.assertIsNone(row['game_version']);self.assertFalse(row['target_game_version_verified'])
if __name__=='__main__':unittest.main()
