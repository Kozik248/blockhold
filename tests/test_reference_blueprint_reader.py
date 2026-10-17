import copy,hashlib,json,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
import read_reference_blueprints as reader
class BlueprintReaderTests(unittest.TestCase):
 def row(self,tag='PlankBlock',quantity=6):return {'$type':'Brix.Game.AI.'+tag+', Assembly-CSharp-firstpass','Profile':{'description':{'Delegate':{'$type':'untrusted inert descriptor'}}},'_valeur':quantity,'valeur':quantity}
 def container(self,rows=None,text=None):
  text=json.dumps([self.row()] if rows is None else rows) if text is None else text
  return {'adjectives':text,'md5':hashlib.md5(text.encode('utf-8')).hexdigest()}
 def components(self,name='Loom'):
  data={reader.BLUEPRINT:{'m_Enabled':1,'BlueprintResult':{'Factory':'ObjetsDynamiques','Name':reader.ALIASES.get(name,name)}},reader.RECEIVER:{'m_Enabled':1,'_baseCapacity':{'_dicoAdjectifs':self.container()}}}
  if reader.DRIVERS[name] is not None:data[reader.DRIVER]={'Handle':reader.DRIVERS[name]}
  return data
 def test_scalar_capacity_only(self):self.assertEqual(reader.capacities(self.container()),[{'semantic_tag':'PlankBlock','serialized_quantity':6}])
 def test_inert_profile_not_exported_or_executed(self):
  result=reader.capacities(self.container());self.assertNotIn('Delegate',json.dumps(result));self.assertNotIn('Profile',json.dumps(result))
 def test_all_installed_semantic_tags_remain_distinct(self):
  rows=[self.row(tag,1) for tag in sorted(reader.TAGS)];result=reader.capacities(self.container(rows));self.assertEqual(len(result),16);self.assertNotEqual(result.index({'semantic_tag':'Iron','serialized_quantity':1}),result.index({'semantic_tag':'RawIron','serialized_quantity':1}))
 def test_digest_mismatch_rejects(self):
  data=self.container();data['md5']='0'*32
  with self.assertRaises(ValueError):reader.capacities(data)
 def test_unknown_or_wrong_assembly_tag_rejects(self):
  for tag in ['Unknown','System.DelegateSerializationHolder','PlankBlock, OtherAssembly']:
   with self.subTest(tag=tag),self.assertRaises(ValueError):reader.capacities(self.container([self.row(tag)]))
 def test_duplicate_semantic_type_rejects(self):
  with self.assertRaises(ValueError):reader.capacities(self.container([self.row(),self.row()]))
 def test_quantity_types_and_bounds_reject(self):
  for value in [True,False,0,-1,6.0,0.5,10001,'6',None]:
   with self.subTest(value=value),self.assertRaises(ValueError):reader.capacities(self.container([self.row(quantity=value)]))
 def test_conflicting_quantity_alias_rejects(self):
  row=self.row();row['valeur']=7
  with self.assertRaises(ValueError):reader.capacities(self.container([row]))
 def test_unknown_fields_and_bad_profile_reject(self):
  for mutation in ({'extra':0},{'Profile':None},{'Profile':'delegate code'}):
   row=self.row();row.update(mutation)
   with self.subTest(mutation=mutation),self.assertRaises(ValueError):reader.capacities(self.container([row]))
 def test_empty_or_nonarray_reject(self):
  for text in ['[]','{}','null','true']:
   with self.subTest(text=text),self.assertRaises(ValueError):reader.capacities(self.container(text=text))
 def test_duplicate_json_key_rejects(self):
  text=json.dumps([self.row()]).replace('"_valeur": 6','"_valeur": 6, "_valeur": 6')
  with self.assertRaises(ValueError):reader.capacities(self.container(text=text))
 def test_nonfinite_json_rejects(self):
  for token in ['NaN','Infinity','-Infinity']:
   text=json.dumps([self.row()]).replace('"_valeur": 6','"_valeur": '+token)
   with self.subTest(token=token),self.assertRaises(ValueError):reader.capacities(self.container(text=text))
 def test_bound_and_container_shape(self):
  for data in [{'adjectives':'x'*(1024*1024+1),'md5':'0'*32},{'adjectives':'[]','md5':False},{**self.container(),'extra':True}]:
   with self.subTest(shape=list(data)),self.assertRaises(ValueError):reader.capacities(data)
 def test_loom_target_and_runtime_unknowns(self):
  row=reader.blueprint_summary('Loom',self.components());self.assertEqual(row['target_asset_key'],{'Factory':'ObjetsDynamiques','Name':'Loom'});self.assertEqual(row['serialized_quantity_total'],6);self.assertIsNone(row['runtime_consumed_materials']);self.assertIsNone(row['runtime_build_seconds']);self.assertIsNone(row['runtime_dimensions'])
 def test_blueprint_target_aliases_are_explicit(self):
  for name,target in reader.ALIASES.items():self.assertEqual(reader.blueprint_summary(name,self.components(name))['target_asset_key']['Name'],target)
 def test_pylon_missing_driver_is_not_invented(self):
  self.assertIsNone(reader.blueprint_summary('PylonWard',self.components('PylonWard'))['blueprint_driver_handle'])
 def test_double_window_driver_is_not_assumed_blueprint_suffix(self):self.assertEqual(reader.blueprint_summary('DoubleWindow',self.components('DoubleWindow'))['blueprint_driver_handle'],'fy_DoubleWindow')
 def test_wrong_target_or_driver_rejects(self):
  for part,key,value in [(reader.BLUEPRINT,'BlueprintResult',{'Factory':'ObjetsDynamiques','Name':'Forge'}),(reader.DRIVER,'Handle','fy_LoomBlueprint')]:
   data=self.components();data[part][key]=value
   with self.subTest(part=part),self.assertRaises(ValueError):reader.blueprint_summary('Loom',data)
 def test_missing_components_and_unknown_subject(self):
  for part in [reader.BLUEPRINT,reader.RECEIVER,reader.DRIVER]:
   data=self.components();del data[part]
   with self.subTest(part=part),self.assertRaises(ValueError):reader.blueprint_summary('Loom',data)
  with self.assertRaises(ValueError):reader.blueprint_summary('Unknown',self.components())
 def test_ambiguous_driver_on_driverless_variant_rejects(self):
  data=self.components('PylonWard');data[reader.DRIVER]={'Handle':None}
  with self.assertRaises(ValueError):reader.blueprint_summary('PylonWard',data)
if __name__=='__main__':unittest.main()
