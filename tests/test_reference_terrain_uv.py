import copy,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_terrain_uv as r

def rows(name):
 value=[{'op':op,'value':v,'offset':7+index*5} for index,(op,v) in enumerate(r.SHAPES[name])]
 for row in value:
  if row['op'].startswith('br'):row['value']=value[row['value']]['offset']
 return value
class TerrainUvTests(unittest.TestCase):
 def test_all_complete_flows(self):
  for name in r.SHAPES:self.assertIsInstance(r.verify_flow(rows(name),name),dict)
 def test_all_opcodes_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    value=rows(name);value[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(value,name)
 def test_all_values_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    value=rows(name);value[i]['value']='changed'
    with self.assertRaises(ValueError):r.verify_flow(value,name)
 def test_branch_targets_checked(self):
  for i,row in enumerate(rows('GetUv')):
   if row['op'].startswith('br'):
    value=rows('GetUv');value[i]['value']=value[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(value,'GetUv')
 def test_truncated_or_extra_body_rejected(self):
  for name in r.SHAPES:
   for value in [rows(name)[:-1],rows(name)+[{'op':'ret','value':None,'offset':9999}]]:
    with self.assertRaises(ValueError):r.verify_flow(value,name)
 def test_invalid_offsets_rejected(self):
  for offset in [False,-1,2**32,1.5]:
   value=rows('GetUv');value[0]['offset']=offset
   with self.assertRaises(ValueError):r.verify_flow(value,'GetUv')
 def test_duplicate_offsets_rejected(self):
  value=rows('GetUv');value[1]['offset']=value[0]['offset']
  with self.assertRaises(ValueError):r.verify_flow(value,'GetUv')
 def test_integer_mask_not_bool(self):
  value=rows('GetUv');value[6]['value']=True
  with self.assertRaises(ValueError):r.verify_flow(value,'GetUv')
 def test_field_owner_and_byte_signature_required(self):
  good=[{'owner':r.OWNER,'field':'typeVariante','signature':'0605'}];self.assertEqual(r.verify_storage(good)['maximum'],255)
  for key,value in [('owner','Wrong'),('field','other'),('signature','0608')]:
   bad=copy.deepcopy(good);bad[0][key]=value
   with self.assertRaises(ValueError):r.verify_storage(bad)
 def test_missing_or_duplicate_storage_rejected(self):
  good=[{'owner':r.OWNER,'field':'typeVariante','signature':'0605'}]
  for bad in [[],good+good]:
   with self.assertRaises(ValueError):r.verify_storage(bad)
 def test_mode_semantics_and_pixel_layout_remain_unverified(self):
  facts=r.verify_flow(rows('GetUv'),'GetUv')
  for key in ['mode_semantic_name','actual_runtime_mode','enum_to_packed_type_mapping','texture_pixel_layout']:self.assertIsNone(facts[key])
 def test_getter_nibbles_and_mode_branch_are_distinct(self):
  self.assertNotEqual(r.verify_flow(rows('get_type'),'get_type'),r.verify_flow(rows('get_variante'),'get_variante'))
  self.assertNotEqual(r.verify_flow(rows('GetUv'),'GetUv')['mode_zero'],r.verify_flow(rows('GetUv'),'GetUv')['mode_nonzero'])
if __name__=='__main__':unittest.main()
