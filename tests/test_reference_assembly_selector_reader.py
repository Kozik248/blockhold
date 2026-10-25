import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from read_reference_combat_timing import read_reference
class AssemblySelector(unittest.TestCase):
 def test_rejects_paths_and_unknown_assemblies_before_io(self):
  for name in ['Other.dll','../Brix.Core.dll',r'..\Brix.Core.dll','/Brix.Core.dll','',None,7,True]:
   with self.subTest(name=name):self.assertRaisesRegex(ValueError,'Unsupported metadata assembly',read_reference,Path('does-not-exist'),{},None,name)
 def test_unhashable_selectors_reject_before_io(self):
  for name in [[],{},['Brix.Core.dll']]:self.assertRaises(ValueError,read_reference,Path('does-not-exist'),{},None,name)
if __name__=='__main__':unittest.main()
