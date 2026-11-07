import copy,json,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_version_identity as r

def rows(name):
 result=[{"op":op,"value":v,"offset":17+i*13,**attrs} for i,(op,v,attrs) in enumerate(r.SHAPES[name])]
 for row in result:
  if r.branch(row["op"]):row["value"]=result[row["value"]]["offset"]
 return result

def data():return {"data":"17","major":"1","minor":"10a","protocol_version":"2","release":"1","release_name":"Internal","rev":"98ca","save_version":"14"}
def tracker():return {"m_GameObject":{"m_FileID":0,"m_PathID":27},"m_Enabled":1,"m_Script":{"m_FileID":1,"m_PathID":1716},"m_Name":"","textAsset":{"m_FileID":3,"m_PathID":37}}
class VersionIdentityTests(unittest.TestCase):
 def test_ten_complete_method_flows(self):
  self.assertEqual(len(r.SHAPES),10)
  for name in r.SHAPES:self.assertFalse(r.verify_flow(rows(name),name)["runtime_observed"])
 def test_every_opcode_is_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]["op"]="nop"
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_every_operand_is_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]["value"]="changed"
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_all_call_and_generic_metadata_are_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    for key in set(row)-{"op","value","offset"}:
     for remove in [False,True]:
      bad=rows(name)
      if remove:bad[i].pop(key)
      else:bad[i][key]="changed"
      with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_branch_cannot_enter_another_instruction(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if not r.branch(row["op"]):continue
    bad=rows(name);bad[i]["value"]=bad[0]["offset"]
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_strict_offsets(self):
  name=next(iter(r.SHAPES))
  for value in [True,-1,None,1.5]:
   bad=rows(name);bad[0]["offset"]=value
   with self.assertRaises(ValueError):r.verify_flow(bad,name)
  bad=rows(name);bad[1]["offset"]=bad[0]["offset"]
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_no_truncated_or_extended_bodies(self):
  for name in r.SHAPES:
   for bad in [rows(name)[:-1],rows(name)+[{"op":"nop","value":None,"offset":99999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_extra_instruction_metadata_rejected(self):
  name=next(iter(r.SHAPES));bad=rows(name);bad[0]["unverified"]=True
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_selected_twelve_fields_and_parent(self):
  self.assertEqual(r.verify_declarations(copy.deepcopy(r.DECLARATIONS))["selected_fields"],12)
  bad=copy.deepcopy(r.DECLARATIONS);bad["version_parents"]=["Other.VersionTracker"]
  with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_field_type_signature_storage_drift_rejected(self):
  for name in r.DECLARATIONS["fields"]:
   for key,value in [("type",{}),("signature","0608"),("static",1),("static",None)]:
    bad=copy.deepcopy(r.DECLARATIONS);bad["fields"][name][key]=value
    with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_method_locator_signature_drift_rejected(self):
  for name in r.DECLARATIONS["methods"]:
   for key,value in [("signature","00"),("rva",0)]:
    bad=copy.deepcopy(r.DECLARATIONS);bad["methods"][name][key]=value
    with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_complete_tracker_binding(self):
  self.assertEqual(r.tracker(tracker())["text_asset"],{"m_FileID":3,"m_PathID":37})
  for key in tracker():
   bad=tracker();bad.pop(key)
   with self.assertRaises(ValueError):r.tracker(bad)
 def test_tracker_pointer_header_and_unknown_fields_rejected(self):
  for key in ["m_GameObject","m_Script","textAsset"]:
   for field,value in [("m_FileID",True),("m_PathID",True),("m_PathID",0),("m_FileID",9)]:
    bad=tracker();bad[key][field]=value
    with self.assertRaises(ValueError):r.tracker(bad)
  for key,value in [("m_Enabled",True),("m_Name","Other"),("extra",0)]:
   bad=tracker();bad[key]=value
   with self.assertRaises(ValueError):r.tracker(bad)
 def test_literal_identity_is_separate_from_runtime(self):
  value=r.identity(json.dumps(data()));self.assertEqual(value["computed_static_semantic_label"],"1.1.10a.98ca");self.assertEqual(value["release_major_minor_label"],"1.1.10a");self.assertTrue(value["target_release_static_fields_match"]);self.assertFalse(value["runtime_observed"]);self.assertFalse(value["target_game_version_runtime_confirmed"]);self.assertIsNone(value["revision_interpretation"])
 def test_missing_date_uses_verified_empty_string_default(self):
  self.assertTrue(r.identity(json.dumps(data()))["constructor_default_date_used"])
  value=data();value["date"]="2018-12-21";self.assertFalse(r.identity(json.dumps(value))["constructor_default_date_used"])
 def test_duplicate_json_properties_rejected(self):
  text=json.dumps(data())
  for key in data():
   with self.assertRaises(ValueError):r.identity(text[:-1]+',"'+key+'":"changed"}')
 def test_required_fields_cannot_disappear(self):
  for key in data():
   value=data();value.pop(key)
   with self.assertRaises(ValueError):r.identity(json.dumps(value))
 def test_unknown_keys_and_nonstring_values_rejected(self):
  value=data();value["extra"]="x"
  with self.assertRaises(ValueError):r.identity(json.dumps(value))
  for key in [*data(),"date"]:
   for wrong in [0,True,None,[],{}]:
    value=data();value[key]=wrong
    with self.assertRaises(ValueError):r.identity(json.dumps(value))
 def test_bounds_and_nonfinite_json_rejected(self):
  for text in [None,""," "*4097,"NaN","[]","{}","{bad",'{"data":NaN}']:
   with self.assertRaises(ValueError):r.identity(text)
  for key,value in [("release","x"),("major","1.0"),("minor","10.a"),("rev",""),("save_version","-1"),("date","x\u0000"),("release_name","x"*129)]:
   d=data();d[key]=value
   with self.assertRaises(ValueError):r.identity(json.dumps(d))
 def test_another_release_is_not_renamed_to_target(self):
  d=data();d["minor"]="11";v=r.identity(json.dumps(d));self.assertFalse(v["target_release_static_fields_match"]);self.assertEqual(v["computed_static_semantic_label"],"1.1.11.98ca");self.assertFalse(v["target_game_version_runtime_confirmed"])
 def test_input_values_are_not_mutated_or_aliased(self):
  d=data();text=json.dumps(d);v=r.identity(text);v["serialized_fields"]["minor"]="x";self.assertEqual(r.identity(text)["serialized_fields"],d);t=tracker();v=r.tracker(t);v["text_asset"]["m_PathID"]=99;self.assertEqual(t,tracker())
 def test_complete_three_field_text_asset(self):
  text=json.dumps(data());v={"m_Name":"version","m_Script":text,"m_PathName":""};self.assertEqual(r.text_asset(v,"version",text),text);self.assertEqual(r.text_asset(v,"version",text.encode()),text)
 def test_text_asset_full_schema_and_path_checked(self):
  text=json.dumps(data());valid={"m_Name":"version","m_Script":text,"m_PathName":""}
  for key in valid:
   bad=dict(valid);bad.pop(key)
   with self.assertRaises(ValueError):r.text_asset(bad,"version",text)
  for key,value in [("extra",0),("m_Name","other"),("m_PathName","other"),("m_Script",True)]:
   bad=dict(valid);bad[key]=value
   with self.assertRaises(ValueError):r.text_asset(bad,"version",text)
 def test_independent_text_asset_read_must_agree(self):
  text=json.dumps(data());v={"m_Name":"version","m_Script":text,"m_PathName":""}
  for name,body in [("other",text),("version",text+" "),("version",None)]:
   with self.assertRaises(ValueError):r.text_asset(v,name,body)
 def test_index_domain_is_explicit_and_unobserved(self):
  import build_reference_evidence_index as e
  spec=next(x for x in e.SPECS if x[0]=="release-identity");self.assertEqual(spec,("release-identity","m0-installed-release-identity.json","installed_serialized_release_identity","methods",None,"runtime_observed"))
if __name__=="__main__":unittest.main()
