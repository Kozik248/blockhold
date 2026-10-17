import hashlib,importlib.util,json,tempfile,unittest,wave
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SPEC=importlib.util.spec_from_file_location('blockhold_score',ROOT/'tools/generate_blockhold_music.py')
score=importlib.util.module_from_spec(SPEC);SPEC.loader.exec_module(score)
class MusicAssetTests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.temporary=tempfile.TemporaryDirectory(prefix='blockhold-music-',dir=ROOT/'.godot')
  cls.folder=Path(cls.temporary.name)
  cls.regenerated=score.generate(cls.folder)
  cls.expected=json.loads((ROOT/'audio/music_manifest.json').read_text(encoding='utf-8'))
 @classmethod
 def tearDownClass(cls):cls.temporary.cleanup()
 def test_regeneration_matches_committed_manifest(self):self.assertEqual(self.regenerated,self.expected)
 def test_all_five_waves_have_correct_format_and_duration(self):
  for row in self.regenerated['tracks']:
   with wave.open(str(self.folder/row['file']),'rb') as audio:
    self.assertEqual((audio.getnchannels(),audio.getsampwidth(),audio.getframerate(),audio.getnframes()),(2,2,22050,row['frames']))
    self.assertAlmostEqual(audio.getnframes()/audio.getframerate(),row['duration_seconds'])
 def test_samples_remain_finite_audible_with_headroom(self):
  for row in self.regenerated['tracks']:
   self.assertTrue(.1<row['peak']<.5);self.assertTrue(.02<row['rms']<.2)
   self.assertTrue(all(abs(value)<1 for value in row['dc']))
 def test_loop_seams_are_quiet_and_endings_are_silent(self):
  for row in self.regenerated['tracks']:
   self.assertTrue(max(row['seam_delta'])<128)
   if not row['loop']:
    with wave.open(str(self.folder/row['file']),'rb') as audio:
     frames=audio.readframes(audio.getnframes())
    self.assertEqual(frames[:4],b'\0'*4);self.assertEqual(frames[-4:],b'\0'*4)
 def test_file_hashes_and_generator_provenance_are_exact(self):
  self.assertEqual(self.regenerated['generator_sha256'],hashlib.sha256((ROOT/'tools/generate_blockhold_music.py').read_bytes()).hexdigest())
  for row in self.regenerated['tracks']:self.assertEqual(row['sha256'],hashlib.sha256((self.folder/row['file']).read_bytes()).hexdigest())
 def test_no_reference_or_third_party_samples_claimed(self):
  self.assertIs(self.regenerated['reference_audio_used'],False);self.assertIs(self.regenerated['third_party_samples_used'],False)
