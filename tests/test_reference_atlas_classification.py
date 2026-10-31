import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import read_reference_atlas_classification as r
def rows(key):
 result=[{"op":op,"value":value,"offset":19+i*11,**attributes} for i,(op,value,attributes) in enumerate(r.SHAPES[key])]
 for row in result:
  if r.branch(row["op"]):row["value"]=result[row["value"]]["offset"]
 return result
class AtlasClassificationTests(unittest.TestCase):
 def test_six_complete_contracts(self):
  self.assertEqual(len(r.SHAPES),6)
  for key in r.SHAPES:self.assertFalse(r.verify_flow(rows(key),key)["active_runtime_observed"])
 def test_every_opcode_checked(self):
  for key in r.SHAPES:
   for index in range(len(rows(key))):
    bad=rows(key);bad[index]["op"]="nop"
    with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_every_operand_checked(self):
  for key in r.SHAPES:
   for index in range(len(rows(key))):
    bad=rows(key);bad[index]["value"]="changed"
    with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_call_signatures_required_and_checked(self):
  for key in r.SHAPES:
   for index,row in enumerate(rows(key)):
    for field in set(row)-{"offset","op","value"}:
     for remove in [False,True]:
      bad=rows(key)
      if remove:bad[index].pop(field)
      else:bad[index][field]="changed"
      with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_extra_metadata_rejected(self):
  for key in r.SHAPES:
   bad=rows(key);bad[0]["guessed"]=True
   with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_incomplete_or_extended_body_rejected(self):
  for key in r.SHAPES:
   for bad in [rows(key)[:-1],rows(key)+[{"op":"nop","value":None,"offset":9999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_offsets_are_strict(self):
  key=next(iter(r.SHAPES))
  for value in [True,-1,0.5,None]:
   bad=rows(key);bad[0]["offset"]=value
   with self.assertRaises(ValueError):r.verify_flow(bad,key)
  bad=rows(key);bad[1]["offset"]=bad[0]["offset"]
  with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_changed_branch_target_rejected(self):
  for key in r.SHAPES:
   for index,row in enumerate(rows(key)):
    if not r.branch(row["op"]):continue
    bad=rows(key);bad[index]["value"]=bad[0]["offset"]
    with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_boolean_cannot_replace_numeric_operand(self):
  for key in r.SHAPES:
   index=next(i for i,row in enumerate(rows(key)) if r.branch(row["op"]));bad=rows(key);bad[index]["value"]=True
   with self.assertRaises(ValueError):r.verify_flow(bad,key)
 def test_declarations_checked(self):
  facts=r.verify_declarations(copy.deepcopy(r.DECLARATIONS));self.assertEqual(facts["selected_fields"],3);self.assertFalse(facts["complete_density_value_domain_known"])
 def test_changed_selected_field_rejected(self):
  for key in r.DECLARATIONS:
   for field,value in [("signature","06ff"),("type",{"kind":"primitive","type":"System.Boolean"}),("static",True)]:
    bad=copy.deepcopy(r.DECLARATIONS);bad[key][field]=value
    with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_storage_flag_must_be_boolean(self):
  bad=copy.deepcopy(r.DECLARATIONS);bad[r.E+"::densityLevel"]["static"]=0
  with self.assertRaises(ValueError):r.verify_declarations(bad)
 def test_missing_or_extra_domains_rejected(self):
  for bad in [{},dict(r.DECLARATIONS,unknown={})]:
   with self.assertRaises(ValueError):r.verify_declarations(bad)
  with self.assertRaises(ValueError):r.verify_flow(rows(next(iter(r.SHAPES))),"unknown")
 def test_distinct_overloads_not_conflated(self):
  self.assertEqual(len(set(r.MEANINGS.values())),4)
  self.assertEqual(r.MEANINGS["20010208"],"densityLevel == 1")
  self.assertIn("arg2 > 0 AND densityLevel <= 3",r.MEANINGS["2002020808"])
  self.assertIn("arg2 AND densityLevel <= 2",r.MEANINGS["2002020802"])
  self.assertIn("arg3 > 0 AND densityLevel <= 3",r.MEANINGS["200302080208"])
 def test_empty_and_name_follow_visual_object_calls(self):
  empty=next(k for k in r.SHAPES if "::IsEmpty#" in k);name=next(k for k in r.SHAPES if "::GetTypeName#" in k)
  self.assertIn("UnityEngine.Object.op_Equality",r.verify_flow(rows(empty),empty)["flow"])
  self.assertIn("UnityEngine.Object.get_name",r.verify_flow(rows(name),name)["flow"])
 def test_selectors_anchor_every_distinct_overload(self):
  self.assertEqual(set(r.SELECTORS),set(r.SHAPES));self.assertEqual(len({x["rva"] for x in r.SELECTORS.values()}),6)
  for key,value in r.SELECTORS.items():self.assertEqual(key,value["name"]+"#"+value["signature"]);self.assertIs(type(value["rva"]),int)
 def test_density_enum_constants_and_underlying(self):
  facts=r.verify_enum(copy.deepcopy(r.ENUM_DECLARATION));self.assertEqual(facts["declared_values"],{"Empty":0,"Crust":1,"Packed":2,"Solid":3,"Core":4});self.assertEqual(facts["underlying"],"System.Int32");self.assertFalse(facts["runtime_values_range_validated"])
 def test_each_enum_constant_checked(self):
  for index,row in enumerate(r.ENUM_DECLARATION["fields"]):
   if not row["literal"]:continue
   bad=copy.deepcopy(r.ENUM_DECLARATION);bad["fields"][index]["constants"][0]["hex"]="ffffffff"
   with self.assertRaises(ValueError):r.verify_enum(bad)
 def test_enum_base_and_underlying_checked(self):
  bad=copy.deepcopy(r.ENUM_DECLARATION);bad["base"]="System.Object"
  with self.assertRaises(ValueError):r.verify_enum(bad)
  bad=copy.deepcopy(r.ENUM_DECLARATION);bad["fields"][0]["signature"]="0609"
  with self.assertRaises(ValueError):r.verify_enum(bad)
 def test_enum_storage_flags_strict_boolean(self):
  bad=copy.deepcopy(r.ENUM_DECLARATION);bad["fields"][0]["static"]=0
  with self.assertRaises(ValueError):r.verify_enum(bad)
 def test_enum_complete_declared_domain_checked(self):
  for value in [None,{},dict(r.ENUM_DECLARATION,unknown=True)]:
   with self.assertRaises(ValueError):r.verify_enum(value)
  bad=copy.deepcopy(r.ENUM_DECLARATION);bad["fields"].pop()
  with self.assertRaises(ValueError):r.verify_enum(bad)
if __name__=="__main__":unittest.main()
