import copy,hashlib,json,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
import build_reference_facts as reader
import build_reference_evidence_index as indexer
class ReferenceFactsTests(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory(dir=ROOT/'.godot',prefix='reference-facts-test-');self.addCleanup(self.tmp.cleanup);self.base=Path(self.tmp.name).resolve();self.install=self.base/'installation';self.assembly=self.install/'Managed'/'Assembly-CSharp-firstpass.dll';self.assembly.parent.mkdir(parents=True);self.assembly.write_bytes(b'owned reference dataset fixture');self.output=self.base/'reports';self.output.mkdir();self.spec=reader.SPECS['gear'];self.path=self.output/self.spec[1]
  self.data={'schema_version':1,'origin':self.spec[2],'runtime_observed':False,'source':{'path':str(self.assembly),'sha256':reader.digest(self.assembly)},'equipment':[{'factory_handle':'fy_Sword','raw_power':24},{'factory_handle':'fy_Shield','raw_protection':100}]}
  self.path.write_text(json.dumps(self.data),encoding='utf-8');self.index=indexer.index_reports([(self.spec,self.path)],self.install)
 def build(self,index=None):return reader.build(self.index if index is None else index,self.output)
 def rewrite(self,data):
  self.path.write_text(json.dumps(data),encoding='utf-8');self.index['reports'][0]['report_sha256']=reader.digest(self.path)
 def test_static_values_do_not_populate_runtime_measurements(self):
  value=self.build();self.assertEqual(value['entry_count'],2);self.assertFalse(value['runtime_observed']);self.assertFalse(value['target_game_version_verified']);row=next(row for row in value['entries'] if row['subject']=='fy_Sword');self.assertEqual(row['installed_static']['raw_power'],24);self.assertEqual(row['runtime_measurement'],{'status':'unobserved','value':None,'evidence':[]})
 def test_named_pointers_resolve_exact_original_subtrees(self):
  for entry in self.build()['entries']:
   value=self.data
   for part in entry['locator'].split('/')[1:]:
    token=part.replace('~1','/').replace('~0','~');value=value[int(token)] if isinstance(value,list) else value[token]
   self.assertEqual(value,entry['installed_static']);self.assertEqual(entry['report_sha256'],reader.digest(self.path))
 def test_pointer_escaping_preserves_method_names(self):self.assertEqual(reader.pointer('methods','A/B~C::Step'),'/methods/A~1B~0C::Step')
 def test_deterministic_and_no_mutable_aliases(self):
  first=self.build();saved=copy.deepcopy(first);first['entries'][0]['installed_static']['tamper']=1;self.assertEqual(self.build(),saved)
 def test_changed_installed_source_rejected(self):
  self.assembly.write_bytes(b'changed source')
  with self.assertRaises(ValueError):self.build()
 def test_changed_report_rejected_before_import(self):
  self.path.write_text(json.dumps(self.data)+' ',encoding='utf-8')
  with self.assertRaisesRegex(ValueError,'fingerprint'):self.build()
 def test_index_runtime_promotion_rejected(self):
  for field,value in [('runtime_observed',True),('target_game_version_verified',True),('sources_currently_match',False)]:
   index=copy.deepcopy(self.index);index[field]=value
   with self.subTest(field=field),self.assertRaises(ValueError):self.build(index)
 def test_report_runtime_promotion_rejected_even_with_fresh_hash(self):
  data=copy.deepcopy(self.data);data['runtime_observed']=True;self.rewrite(data)
  with self.assertRaises(ValueError):self.build()
 def test_boolean_schema_or_counts_are_not_numbers(self):
  for field in ('schema_version','report_count','source_count'):
   index=copy.deepcopy(self.index);index[field]=True
   with self.subTest(field=field),self.assertRaises(ValueError):self.build(index)
 def test_report_outside_named_directory_rejected(self):
  outside=self.base/self.path.name;outside.write_bytes(self.path.read_bytes());self.index['reports'][0]['report']=str(outside)
  with self.assertRaisesRegex(ValueError,'directory'):self.build()
 def test_report_cannot_change_its_domain_filename(self):
  other=self.output/'other.json';other.write_bytes(self.path.read_bytes());self.index['reports'][0]['report']=str(other)
  with self.assertRaises(ValueError):self.build()
 def test_unknown_or_duplicate_domains_rejected(self):
  index=copy.deepcopy(self.index);index['reports'][0]['id']='unknown'
  with self.assertRaises(ValueError):self.build(index)
  index=copy.deepcopy(self.index);index['reports'].append(copy.deepcopy(index['reports'][0]));index['report_count']=2
  with self.assertRaises(ValueError):self.build(index)
 def test_subject_index_cannot_be_stale(self):
  self.index['reports'][0]['subjects']=['fy_Changed','fy_Sword']
  with self.assertRaisesRegex(ValueError,'subjects'):self.build()
 def test_duplicate_subjects_rejected(self):
  data=copy.deepcopy(self.data);data['equipment'][1]['factory_handle']='fy_Sword';self.rewrite(data)
  with self.assertRaises(ValueError):self.build()
 def test_missing_collection_rejected(self):
  data=copy.deepcopy(self.data);data.pop('equipment');self.rewrite(data)
  with self.assertRaises(ValueError):self.build()
 def test_missing_report_provenance_rejected(self):
  data=copy.deepcopy(self.data);data.pop('source');self.rewrite(data)
  with self.assertRaises(ValueError):self.build()
 def test_assembly_binding_cannot_be_changed(self):
  self.index['assembly_sha256']='0'*64
  with self.assertRaises(ValueError):self.build()
 def test_missing_or_malformed_source_digest_rejected(self):
  self.index['sources'][0]['sha256']='not-a-hash'
  with self.assertRaises(ValueError):self.build()
 def test_subject_capacity_bound_rejected(self):
  data=copy.deepcopy(self.data);data['equipment']=[{'factory_handle':'fy_'+str(i)} for i in range(4097)];self.rewrite(data);self.index['reports'][0]['subjects']=sorted(item['factory_handle'] for item in data['equipment']);self.index['reports'][0]['subject_count']=4097
  with self.assertRaises(ValueError):self.build()
 def test_markdown_counts_do_not_claim_unique_entities_or_completion(self):
  text=reader.markdown(self.build());self.assertIn('not unique entities or a completion percentage',text);self.assertIn(self.path.name,text)
if __name__=='__main__':unittest.main()
