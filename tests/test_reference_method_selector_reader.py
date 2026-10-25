import copy,sys,unittest
from pathlib import Path
from types import SimpleNamespace
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from read_reference_combat_timing import select_method
class MethodSelectorTests(unittest.TestCase):
 def methods(self):return [SimpleNamespace(Signature=SimpleNamespace(value=bytes.fromhex('2001011298a0')),Rva=rva) for rva in [123,655584,999]]
 def test_existing_signature_selector_remains_compatible(self):self.assertEqual(len(select_method(self.methods(),'2001011298a0')),3)
 def test_rva_resolves_same_name_same_signature_closures(self):self.assertEqual([m.Rva for m in select_method(self.methods(),{'signature':'2001011298a0','rva':655584})],[655584])
 def test_signature_still_required_with_matching_rva(self):self.assertEqual(select_method(self.methods(),{'signature':'000001','rva':655584}),[])
 def test_missing_anchor_matches_nothing(self):self.assertEqual(select_method(self.methods(),{'signature':'2001011298a0','rva':1000}),[])
 def test_selector_must_have_exact_keys(self):
  for bad in [None,1,{}, {'rva':123},{'signature':'2001011298a0'},{'signature':'2001011298a0','rva':123,'other':1}]:
   with self.subTest(bad=bad),self.assertRaises(ValueError):select_method(self.methods(),bad)
 def test_invalid_rva_rejects_bool_float_nonpositive_overflow(self):
  for bad in [True,1.0,0,-1,2**32,'655584']:
   with self.subTest(bad=bad),self.assertRaises(ValueError):select_method(self.methods(),{'signature':'2001011298a0','rva':bad})
 def test_signature_is_bounded_lowercase_hex(self):
  for bad in ['',None,1,'xyz','A0','a','00'*1025]:
   with self.subTest(bad=bad),self.assertRaises(ValueError):select_method(self.methods(),{'signature':bad,'rva':655584})
 def test_selector_is_not_mutated(self):
  value={'signature':'2001011298a0','rva':655584};before=copy.deepcopy(value);select_method(self.methods(),value);self.assertEqual(value,before)
 def test_candidates_are_not_reordered_or_changed(self):
  value=self.methods();before=[id(m) for m in value];select_method(value,{'signature':'2001011298a0','rva':655584});self.assertEqual([id(m) for m in value],before)
if __name__=='__main__':unittest.main()
