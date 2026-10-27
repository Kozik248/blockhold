import importlib.util,json,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('reference_identity',ROOT/'tools/read_reference_installation_identity.py');reader=importlib.util.module_from_spec(spec);spec.loader.exec_module(reader)
class IdentityTests(unittest.TestCase):
    def manifest(self,extra=''):
        return '"AppState" { "appid" "227860" "name" "Castle Story" "installdir" "Castle Story" "buildid" "3418235" "LastUpdated" "1792041797" '+extra+' }'
    def test_selected_fields_redact_owner_and_nested_values(self):
        value=reader.selected_fields(self.manifest('"LastOwner" "private-owner-value" "InstalledDepots" { "227861" { "manifest" "123456" } }'))
        self.assertEqual(value,{'appid':'227860','name':'Castle Story','installdir':'Castle Story','buildid':'3418235','LastUpdated':'1792041797'})
        self.assertNotIn('private-owner-value',json.dumps(value))
    def test_nested_numeric_fields_do_not_override_top_level(self):
        self.assertEqual(reader.selected_fields(self.manifest('"nested" { "buildid" "999" }'))['buildid'],'3418235')
    def test_duplicate_and_case_ambiguous_keys_rejected(self):
        for extra in ['"buildid" "1"','"BuildID" "1"','"nested" { "id" "1" "ID" "2" }']:
            with self.subTest(extra=extra),self.assertRaises(ValueError):reader.selected_fields(self.manifest(extra))
    def test_wrong_app_or_installation_rejected(self):
        for old,new in [('227860','123'),('Castle Story','Other Game')]:
            with self.subTest(old=old),self.assertRaises(ValueError):reader.selected_fields(self.manifest().replace(old,new))
    def test_missing_and_non_numeric_build_rejected(self):
        for text in [self.manifest().replace('"buildid" "3418235"',''),self.manifest().replace('3418235','x')]:
            with self.subTest(text=text),self.assertRaises(ValueError):reader.selected_fields(text)
    def test_malformed_manifest_rejected(self):
        for text in ['',self.manifest()[:-1],self.manifest()+' garbage',self.manifest()+' }','"AppState" { appid "227860" }','"AppState" { "appid" }']:
            with self.subTest(text=text),self.assertRaises(ValueError):reader.selected_fields(text)
    def test_valid_loose_target_label_never_confirms_game_release(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);manifest=root/'appmanifest_227860.acf';manifest.write_text(self.manifest('"LastOwner" "private-owner-value"'));version=root/'version';version.write_text('1.1.10a');before={p.name:p.read_bytes() for p in [manifest,version]}
            result=reader.read_identity(root,manifest)
            self.assertFalse(result['target_release_directly_confirmed']);self.assertEqual(result['loose_version_label']['value'],'1.1.10a');self.assertNotIn('private-owner-value',json.dumps(result));self.assertEqual(before,{p.name:p.read_bytes() for p in [manifest,version]})
    def test_observed_loose_label_stays_uninterpreted(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);manifest=root/'appmanifest_227860.acf';manifest.write_text(self.manifest());(root/'version').write_text('v1.8.8')
            result=reader.read_identity(root,manifest);self.assertEqual(result['loose_version_label']['value'],'v1.8.8');self.assertFalse(result['target_release_directly_confirmed'])
    def test_invalid_loose_labels_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);manifest=root/'appmanifest_227860.acf';manifest.write_text(self.manifest())
            for text in ['', 'version 1.1.10a', '1.1.10a\x00', '1.1.10a\nother', 'x'*129]:
                (root/'version').write_text(text)
                with self.subTest(text=text),self.assertRaises(ValueError):reader.read_identity(root,manifest)
if __name__=='__main__':unittest.main()
