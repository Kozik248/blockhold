import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_brush_size as r
from read_reference_column_surfaces import SHAPES as COLUMN_SHAPES
NAMES=[*r.SHAPES,r.SETTINGS+'::.ctor']
def rows(name):
 shape=r.SHAPES.get(name,COLUMN_SHAPES.get(name));result=[{'op':op,'value':value,'offset':1+i*5,**({'signature':sig} if sig is not None else {})} for i,(op,value,sig) in enumerate(shape)]
 for row in result:
  if r.branch(row['op']):row['value']=result[row['value']]['offset']
 return result
def lua():return 'prefix outside interpreted scope\n---Size---------------\n'+r.LUA_SIZE+'\n----------------------\nsuffix outside interpreted scope'
class BrushSizeTests(unittest.TestCase):
 def test_nine_complete_flows(self):
  self.assertEqual(len(NAMES),9)
  for name in NAMES:self.assertIn('scope',r.verify_flow(rows(name),name))
 def test_all_opcodes_verified(self):
  for name in NAMES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_all_operands_verified(self):
  for name in NAMES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['value']='changed'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_all_call_signatures_verified(self):
  for name in NAMES:
   for i,row in enumerate(rows(name)):
    if 'signature' not in row:continue
    bad=rows(name);bad[i]['signature']='000001'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_unordered_branch_destination_verified(self):
  name=r.BASE+'::get_Size';bad=rows(name);i=next(i for i,row in enumerate(bad) if row['op']=='bge.un');bad[i]['value']=bad[0]['offset']
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_truncated_or_extra_flow_rejected(self):
  for name in NAMES:
   for bad in [rows(name)[:-1],rows(name)+[{'op':'ret','value':None,'offset':99999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_nonfinite_or_retyped_float_literal_rejected(self):
  name=r.BASE+'::get_defaultSizeRatio'
  for value in [float('nan'),float('inf'),0,True]:
   bad=rows(name);bad[0]['value']=value
   with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_getter_mutation_and_setter_storage_distinguished(self):
  self.assertTrue(r.verify_flow(rows(r.BASE+'::get_Size'),r.BASE+'::get_Size')['may_mutate_stored_ratio']);self.assertFalse(r.verify_flow(rows(r.BASE+'::set_Size'),r.BASE+'::set_Size')['stored_value_is_clamped_in_this_method']);self.assertFalse(r.verify_flow(rows(r.BASE+'::get_ConvertedSize'),r.BASE+'::get_ConvertedSize')['rounding_tie_rule_interpreted'])
 def test_virtual_dispatch_flags_and_types_verified(self):
  self.assertTrue(r.verify_declarations(copy.deepcopy(r.DECLARATIONS))['size_getters_and_setter_virtual'])
  for value in [False,1,'true']:
   bad=copy.deepcopy(r.DECLARATIONS);bad[r.BASE]['methods'][1]['virtual']=value
   with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_inheritance_and_additional_override_rejected(self):
  bad=copy.deepcopy(r.DECLARATIONS);bad[r.SETTINGS]['base']='Unknown'
  with self.assertRaises(ValueError):r.verify_declarations(bad)
  bad=copy.deepcopy(r.DECLARATIONS);bad[r.SETTINGS]['methods'].append(copy.deepcopy(bad[r.BASE]['methods'][4]))
  with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_single_field_storage_verified(self):
  bad=copy.deepcopy(r.DECLARATIONS);bad[r.BASE]['fields'][0]['signature']='060d'
  with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_lua_normalized_slider_suffix_not_geometry(self):
  d=r.verify_lua(lua());self.assertEqual((d['normalized_min'],d['normalized_max']),(0,1));self.assertEqual(d['literal_suffix'],'px');self.assertFalse(d['suffix_proves_voxel_diameter']);self.assertIsNone(d['world_space_unit'])
 def test_lua_dynamic_or_changed_settings_rejected(self):
  for before,after in [('_s.MinValue = ||0','_s.MinValue = ||-1'),('_s.MaxValue = ||1','_s.MaxValue = ||20'),('||false','||true'),('_settings.size.sizeString','_settings.other.sizeString'),('||"px"','||"m"'),('_s.MinValue = ||0','_s.MinValue = ||Compute()')]:
   self.assertIn(before,lua())
   with self.assertRaises(ValueError):r.verify_lua(lua().replace(before,after))
 def test_lua_duplicate_missing_or_extra_section_rejected(self):
  for bad in [lua().replace('---Size---------------',''),lua()+'---Size---------------',lua().replace('----------------------',''),lua().replace('end\n----------------------','end Other()\n----------------------')]:
   with self.assertRaises(ValueError):r.verify_lua(bad)
if __name__=='__main__':unittest.main()
