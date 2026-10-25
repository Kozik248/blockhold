import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_factory_keys as reader
def key(group='BuildResources',name='Rope',field='Rope'):
 return [{'op':'ldstr','value':group,'offset':12},{'op':'ldstr','value':name,'offset':17},{'op':'newobj','value':'.AssetKey::.ctor','signature':'2002010e0e','offset':22},{'op':'stsfld','value':reader.PREFIX+group+'::'+field,'offset':27},{'op':'ret','value':None,'offset':32}]
def ctor():
 pairs=[('ldarg.0',None),('call','System.Object::.ctor'),('ldarg.0',None),('ldarg.1',None),('stfld','.AssetKey::Factory'),('ldarg.0',None),('ldarg.2',None),('stfld','.AssetKey::Name'),('ret',None)]
 rows=[{'op':op,'value':value} for op,value in pairs];rows[1]['signature']='200001';return rows
class FactoryKeys(unittest.TestCase):
 def test_valid(self):
  d=reader.decode_keys(key(),'BuildResources');self.assertEqual(d['keys'][0]['name'],'Rope');self.assertFalse(d['runtime_asset_resolved']);self.assertFalse(d['prefab_or_material_equivalence_verified'])
 def test_alias_is_explicit_not_assumed(self):
  d=reader.decode_keys(key(name='DifferentAsset',field='Rope'),'BuildResources');self.assertEqual(d['keys'][0]['symbol'],'Brix.External.Factories.BuildResources::Rope');self.assertEqual(d['keys'][0]['name'],'DifferentAsset')
 def test_all_groups(self):
  for group in reader.GROUPS:self.assertEqual(reader.decode_keys(key(group),'%s'%group)['keys'][0]['factory'],group)
 def test_reject_each_changed_opcode(self):
  for index in range(5):
   with self.subTest(index=index):
    rows=key();rows[index]['op']='call';self.assertRaises(ValueError,reader.decode_keys,rows,'BuildResources')
 def test_reject_wrong_overload(self):
  for sig in [None,'2001010e','2002010808','0002010e0e']:
   rows=key();rows[2]['signature']=sig;self.assertRaises(ValueError,reader.decode_keys,rows,'BuildResources')
 def test_reject_other_owner(self):
  rows=key();rows[3]['value']='Brix.External.Factories.Accessories::Rope';self.assertRaises(ValueError,reader.decode_keys,rows,'BuildResources')
 def test_reject_duplicate_fields(self):
  rows=key()[:-1]+key();self.assertRaises(ValueError,reader.decode_keys,rows,'BuildResources')
 def test_reject_wrong_group(self):
  for group in ['Other',None,7]:self.assertRaises(ValueError,reader.decode_keys,key(),group)
 def test_reject_bad_names(self):
  for value in ['',None,7,'a/b','a.b','A'*129]:self.assertRaises(ValueError,reader.decode_keys,key(name=value),'BuildResources')
 def test_reject_missing_return(self):self.assertRaises(ValueError,reader.decode_keys,key()[:-1],'BuildResources')
 def test_reject_extra_instruction(self):self.assertRaises(ValueError,reader.decode_keys,key()+[{'op':'ret','value':None}],'BuildResources')
 def test_reject_empty(self):self.assertRaises(ValueError,reader.decode_keys,[{'op':'ret','value':None}],'BuildResources')
 def test_constructor_stores_exact_arguments(self):
  d=reader.constructor(ctor());self.assertFalse(d['runtime_asset_loaded']);self.assertEqual(d['argument1_stored_in'],'AssetKey.Factory');self.assertEqual(d['argument2_stored_in'],'AssetKey.Name')
 def test_constructor_rejects_each_dataflow_mutation(self):
  for index in range(9):
   rows=ctor();rows[index]['op']='nop';self.assertRaises(ValueError,reader.constructor,rows)
 def test_constructor_rejects_field_swap(self):
  rows=ctor();rows[4]['value']='.AssetKey::Name';self.assertRaises(ValueError,reader.constructor,rows)
 def test_constructor_rejects_base_overload(self):
  rows=ctor();rows[1]['signature']='2001010e';self.assertRaises(ValueError,reader.constructor,rows)
 def test_no_mutation(self):
  rows=key();before=copy.deepcopy(rows);reader.decode_keys(rows,'BuildResources');self.assertEqual(rows,before)
if __name__=='__main__':unittest.main()
