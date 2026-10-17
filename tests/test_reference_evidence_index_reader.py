import copy,hashlib,json,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
import build_reference_evidence_index as reader
SPEC=('gear','fixture.json','installed_test_metadata','equipment','factory_handle','runtime_observed')
class EvidenceIndexTests(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory(dir=ROOT/'.godot',prefix='evidence-index-test-')
  self.base=Path(self.tmp.name).resolve()
  if ROOT.resolve() not in self.base.parents:raise RuntimeError('Fixture path escapes workspace')
  self.addCleanup(self.tmp.cleanup)
  self.install=self.base/'installation';self.assembly=self.install/'Managed'/'Assembly-CSharp-firstpass.dll';self.assembly.parent.mkdir(parents=True);self.assembly.write_bytes(b'owned metadata fixture')
  self.data={'schema_version':1,'origin':'installed_test_metadata','runtime_observed':False,'source':{'path':str(self.assembly),'sha256':hashlib.sha256(self.assembly.read_bytes()).hexdigest()},'equipment':[{'factory_handle':'fy_Sword'},{'factory_handle':'fy_Bow'}]}
 def write(self,data=None,name='fixture.json'):
  path=self.base/name;path.write_text(json.dumps(self.data if data is None else data),encoding='utf-8');return path
 def index(self,data=None):return reader.index_reports([(SPEC,self.write(data))],self.install)
 def test_valid_sources_and_unobserved_runtime(self):
  result=self.index();self.assertEqual(result['report_count'],1);self.assertEqual(result['source_count'],1);self.assertEqual(result['reports'][0]['subjects'],['fy_Bow','fy_Sword']);self.assertFalse(result['runtime_observed']);self.assertFalse(result['target_game_version_verified'])
 def test_deterministic_index(self):self.assertEqual(self.index(),self.index())
 def test_current_source_drift_rejects(self):
  path=self.write();self.assembly.write_bytes(b'changed after report')
  with self.assertRaisesRegex(ValueError,'source changed'):reader.index_reports([(SPEC,path)],self.install)
 def test_conflicting_report_hashes_reject(self):
  other=copy.deepcopy(self.data);other['source']['sha256']='0'*64;second=('second',*SPEC[1:])
  with self.assertRaisesRegex(ValueError,'Conflicting'):reader.index_reports([(SPEC,self.write()),(second,self.write(other,'other.json'))],self.install)
 def test_source_outside_named_installation_rejects(self):
  data=copy.deepcopy(self.data);data['source']['path']=str(self.base/'outside.dll')
  with self.assertRaisesRegex(ValueError,'escapes'):self.index(data)
 def test_missing_provenance_rejects(self):
  data=copy.deepcopy(self.data);del data['source']
  with self.assertRaises(ValueError):self.index(data)
 def test_malformed_hash_rejects(self):
  data=copy.deepcopy(self.data);data['source']['sha256']='not-a-digest'
  with self.assertRaises(ValueError):self.index(data)
 def test_runtime_promotion_rejects(self):
  for value in (True,0,None):
   data=copy.deepcopy(self.data);data['runtime_observed']=value
   with self.subTest(value=value),self.assertRaises(ValueError):self.index(data)
 def test_missing_runtime_flag_rejects(self):
  data=copy.deepcopy(self.data);del data['runtime_observed']
  with self.assertRaises(ValueError):self.index(data)
 def test_bad_schema_and_origin_reject(self):
  for field,value in [('schema_version',True),('schema_version',2),('origin','runtime_observation')]:
   data=copy.deepcopy(self.data);data[field]=value
   with self.subTest(field=field,value=value),self.assertRaises(ValueError):self.index(data)
 def test_duplicate_subject_rejects(self):
  data=copy.deepcopy(self.data);data['equipment'].append(data['equipment'][0])
  with self.assertRaises(ValueError):self.index(data)
 def test_duplicate_report_id_rejects(self):
  path=self.write()
  with self.assertRaises(ValueError):reader.index_reports([(SPEC,path),(SPEC,path)],self.install)
 def test_primary_assembly_required(self):
  other=self.install/'other.dll';other.write_bytes(self.assembly.read_bytes());data=copy.deepcopy(self.data);data['source']['path']=str(other)
  with self.assertRaisesRegex(ValueError,'authoritative'):self.index(data)
 def test_report_content_has_own_hash(self):
  first=self.index();data=copy.deepcopy(self.data);data['scope_note']='metadata only';second=self.index(data)
  self.assertNotEqual(first['reports'][0]['report_sha256'],second['reports'][0]['report_sha256']);self.assertEqual(first['assembly_sha256'],second['assembly_sha256'])
 def test_nonfinite_json_rejects(self):
  data=copy.deepcopy(self.data);data['unobserved_stat']=float('nan')
  with self.assertRaises(ValueError):self.index(data)
 def test_duplicate_json_properties_reject(self):
  path=self.write();text=path.read_text(encoding='utf-8').replace('"schema_version": 1','"schema_version": 1, "schema_version": 1');path.write_text(text,encoding='utf-8')
  with self.assertRaisesRegex(ValueError,'Duplicate JSON'):reader.index_reports([(SPEC,path)],self.install)
if __name__=='__main__':unittest.main()
