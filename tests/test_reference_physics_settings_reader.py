import copy,math,struct,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_physics_settings as reader
class PhysicsSettingsTests(unittest.TestCase):
 def data(self):return {'m_Gravity':{'x':0.0,'y':-9.8100004196167,'z':0.0},'unrelated':'not exported'}
 def test_serialized_default_does_not_become_runtime(self):
  value=reader.settings_summary(self.data(),10);self.assertEqual(value['serialized_project_default_gravity']['y'],-9.8100004196167);self.assertIsNone(value['runtime_gravity']);self.assertFalse(value['runtime_overrides_observed'])
 def test_zero_gravity_is_not_replaced_with_an_assumption(self):
  data=self.data();data['m_Gravity']['y']=0;self.assertEqual(reader.settings_summary(data,10)['serialized_project_default_gravity']['y'],0)
 def test_nonvertical_components_are_preserved(self):
  data=self.data();data['m_Gravity']['x']=2;data['m_Gravity']['z']=-3;self.assertEqual(reader.settings_summary(data,10)['serialized_project_default_gravity'],data['m_Gravity'])
 def test_boolean_components_rejected(self):
  data=self.data();data['m_Gravity']['y']=False
  with self.assertRaises(ValueError):reader.settings_summary(data,10)
 def test_nonnumeric_components_rejected(self):
  for value in ('-9.81',None,[]):
   data=self.data();data['m_Gravity']['y']=value
   with self.assertRaises(ValueError):reader.settings_summary(data,10)
 def test_nonfinite_components_rejected(self):
  for value in (math.nan,math.inf,-math.inf):
   data=self.data();data['m_Gravity']['y']=value
   with self.assertRaises(ValueError):reader.settings_summary(data,10)
 def test_missing_gravity_rejected(self):
  with self.assertRaises(ValueError):reader.settings_summary({},10)
 def test_missing_or_extra_vector_axes_rejected(self):
  for gravity in ({'x':0,'y':-1},{'x':0,'y':-1,'z':0,'w':0}):
   with self.assertRaises(ValueError):reader.settings_summary({'m_Gravity':gravity},10)
 def test_other_unity_class_rejected(self):
  for value in (54,True,55.0):
   with self.assertRaises(ValueError):reader.settings_summary(self.data(),10,value)
 def test_boolean_or_float_path_id_rejected(self):
  for value in (True,10.0,None):
   with self.assertRaises(ValueError):reader.settings_summary(self.data(),value)
 def test_null_or_out_of_range_path_id_rejected(self):
  for value in (0,9223372036854775808):
   with self.assertRaises(ValueError):reader.settings_summary(self.data(),value)
 def test_signed_unity_path_ids_remain_supported(self):self.assertEqual(reader.settings_summary(self.data(),-7)['path_id'],-7)
 def test_output_does_not_mutate_or_alias_input(self):
  data=self.data();saved=copy.deepcopy(data);value=reader.settings_summary(data,10);value['serialized_project_default_gravity']['y']=1;self.assertEqual(data,saved);self.assertNotIn('unrelated',value)
 def test_float32_source_precision_is_not_rounded(self):
  exact=struct.unpack('<f',struct.pack('<f',-9.81))[0];self.assertEqual(reader.settings_summary(self.data(),10)['serialized_project_default_gravity']['y'],exact);self.assertNotEqual(exact,-9.81)
if __name__=='__main__':unittest.main()
