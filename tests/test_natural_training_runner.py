import unittest,tempfile,sys,json,hashlib,copy
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import run_natural_training as runner
from prepare_cpu_snapshot import sources

class NaturalTrainingRunnerTests(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory(dir=ROOT/'.godot',prefix='training-runner-test-');self.addCleanup(self.temp.cleanup);self.source=Path(self.temp.name)
  for name in ('scripts','scenes','data','tests','audio'):(self.source/name).mkdir()
  (self.source/'project.godot').write_text('config_version=5')
  (self.source/'tests/minimal_test.gd').write_text('extends SceneTree')
  (self.source/'tests/run_regression.ps1').write_text("$gpuTests = @('gpu_test.gd')")
  self.baseline={'source_sha256':sources(self.source),'cpu_tests':['minimal_test.gd']}
 def prepare(self,name='new-run',renderer='cpu'):return runner.prepare(self.source,self.baseline,name,renderer)
 def valid(self):return {'checks':187,'failures':0,'active':{'seed':12345,'session_seed':12345,'map_layout':'siege.v1','outcome':'VICTORY','total_spawned':6,'total_defeated':6,'completed_waves':3,'default_preparation':900.0,'default_break':90.0,'default_wave_counts':[1,2,3],'time_scale':1.0}}
 def test_pack_matches_preserved_eight_helpers(self):self.assertEqual(len(runner.scenario_files()['helper_sha256']),8)
 def test_prepare_is_isolated_and_does_not_launch(self):
  original=sources(self.source)
  with patch.object(runner.subprocess,'run',side_effect=AssertionError('prepare launched engine')):
   target,proof=self.prepare()
  self.assertEqual(sources(self.source),original);self.assertTrue(target.is_relative_to(self.source/'.godot'));self.assertFalse((target/'output/result.json').exists());runner.verify(target,proof)
 def test_duplicate_name_preserves_evidence(self):
  target,_=self.prepare();marker=target/'output/original.log';marker.write_text('preserve')
  with self.assertRaises(ValueError):self.prepare()
  self.assertEqual(marker.read_text(),'preserve')
 def test_bad_names_or_renderer_rejected(self):
  for name,renderer in [('../escape','cpu'),('a/b','gpu'),('CAPS','cpu'),('a','mixed')]:
   with self.subTest(name=name),self.assertRaises(ValueError):self.prepare(name,renderer)
 def test_source_drift_rejected(self):
  (self.source/'tests/minimal_test.gd').write_text('changed')
  with self.assertRaises(ValueError):self.prepare()
 def test_private_helper_drift_rejected(self):
  target,proof=self.prepare();name=next(iter(proof['scenario']['helper_sha256']));(target/name).write_text('changed')
  with self.assertRaises(ValueError):runner.verify(target,proof)
 def test_native_source_drift_rejected(self):
  target,proof=self.prepare();(target/'tests/minimal_test.gd').write_text('changed')
  with self.assertRaises(ValueError):runner.verify(target,proof)
 def test_victory_requires_exact_rules_and_outcome(self):
  self.assertTrue(runner.outcome(self.valid(),0));self.assertFalse(runner.outcome(self.valid(),1))
  for key,value in [('outcome','DEFEAT'),('total_defeated',5),('completed_waves',2),('default_preparation',300.0),('default_wave_counts',[2,4,6]),('time_scale',4.0)]:
   native=self.valid();native['active'][key]=value
   with self.subTest(key=key):self.assertFalse(runner.outcome(native,0))
 def test_seed_selection_requires_a_matching_session(self):
  _,proof=runner.prepare(self.source,self.baseline,"seed-42","cpu",seed=42)
  self.assertEqual(proof["seed"],42)
  native=self.valid()
  self.assertFalse(runner.outcome(native,0,42))
  native["active"]["seed"]=42
  self.assertFalse(runner.outcome(native,0,42))
  native["active"]["session_seed"]=42
  self.assertTrue(runner.outcome(native,0,42))
  native["active"]["map_layout"]="single.v1"
  self.assertFalse(runner.outcome(native,0,42))
 def test_invalid_or_random_seed_rejected_before_copy(self):
  for seed in [True,0,-1,2147483648,"42",42.0]:
   with self.subTest(seed=seed),self.assertRaises(ValueError):
    runner.prepare(self.source,self.baseline,"invalid-seed","cpu",seed=seed)
  self.assertFalse((self.source/".godot/natural-training/invalid-seed").exists())
 def test_failure_count_cannot_be_promoted(self):
  native=self.valid();native['failures']=1;self.assertFalse(runner.outcome(native,0))
 def test_boolean_results_are_not_numeric_proof(self):
  native=self.valid();native['failures']=False;self.assertFalse(runner.outcome(native,0))
  native=self.valid();native['active']['time_scale']=True;self.assertFalse(runner.outcome(native,0))
 def test_timeout_releases_gpu_mutex_and_preserves_error(self):
  target,proof=self.prepare(renderer='gpu');engine=self.source/'fake-engine.exe';engine.write_bytes(b'inert fixture');entered=[]
  class Lock:
   def __enter__(self):entered.append('enter')
   def __exit__(self,*args):entered.append('exit')
  with patch.object(runner,'import_runtime',return_value={}),patch.object(runner,'desktop_lock',return_value=Lock()),patch.object(runner.subprocess,'run',side_effect=runner.subprocess.TimeoutExpired('fixture',1500)):
   with self.assertRaises(runner.subprocess.TimeoutExpired):runner.execute(target,proof,engine,1500)
  self.assertEqual(entered,['enter','exit']);self.assertTrue((target/'output/controller-error.json').is_file());self.assertFalse((target/'output/result.json').exists())
 def test_cpu_native_command_private_profiles_and_terminal_report(self):
  target,proof=self.prepare();engine=self.source/'fake-engine.exe';engine.write_bytes(b'inert fixture');seen=[]
  def run(args,**kwargs):
   seen.append((args,kwargs));(target/'output/training-visible-focus-front.json').write_text(json.dumps(self.valid()))
   return type('Result',(),{'returncode':0})()
  with patch.object(runner,'import_runtime',return_value={}),patch.object(runner,'desktop_lock',side_effect=AssertionError('CPU used desktop')),patch.object(runner.subprocess,'run',side_effect=run):result=runner.execute(target,proof,engine)
  self.assertEqual(seen[0][0][-3:],['--','--seed','12345'])
  self.assertTrue(result['passed']);self.assertIn('--headless',seen[0][0]);self.assertNotIn('--audio-driver',seen[0][0]);self.assertTrue(Path(seen[0][1]['env']['APPDATA']).is_relative_to(target));self.assertFalse(result['visual_review_pending'])
if __name__=='__main__':unittest.main()
