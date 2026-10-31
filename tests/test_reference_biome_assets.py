import copy,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_biome_assets as r
def ptr(n=1):return {'m_FileID':0,'m_PathID':n}
def tree():return {'m_GameObject':ptr(),'m_Enabled':1,'m_Script':ptr(2),'m_Name':'','Biomes':[{'Name':n,'BiomeMat':ptr(3),'Plants':[ptr(i) for i in range(10,16)],'Trees':ptr(20),'Boulders':ptr(21)} for n in r.BIOMES]}
class BiomeAssetTests(unittest.TestCase):
 def test_valid_three_biomes_and_six_ordered_slots(self):
  rows=r.validate_index(tree());self.assertEqual([x['name'] for x in rows],list(r.BIOMES));self.assertEqual(rows[0]['plants'],[ptr(i) for i in range(10,16)])
 def test_missing_or_extra_field_rejected(self):
  for level in ['header','biome']:
   value=tree();target=value if level=='header' else value['Biomes'][0];target['unknown']=1
   with self.assertRaises(ValueError):r.validate_index(value)
 def test_disabled_component_rejected(self):
  value=tree();value['m_Enabled']=0
  with self.assertRaises(ValueError):r.validate_index(value)
 def test_duplicate_biome_rejected(self):
  value=tree();value['Biomes'][1]['Name']='Green'
  with self.assertRaises(ValueError):r.validate_index(value)
 def test_wrong_plant_count_rejected(self):
  value=tree();value['Biomes'][0]['Plants'].pop()
  with self.assertRaises(ValueError):r.validate_index(value)
 def test_duplicate_plant_reference_rejected(self):
  value=tree();value['Biomes'][0]['Plants'][1]=ptr(10)
  with self.assertRaises(ValueError):r.validate_index(value)
 def test_null_or_bool_pointer_rejected(self):
  for value in [{'m_FileID':0,'m_PathID':0},{'m_FileID':True,'m_PathID':1},{'m_FileID':0,'m_PathID':True},{'m_FileID':-1,'m_PathID':1},{'m_FileID':0,'m_PathID':2**63}]:
   with self.assertRaises(ValueError):r.pointer(value)
 def test_material_vectors_are_not_effective_colors(self):
  value=r.material_properties([('_XRayFocus',[493.5,139.5,476.5,0])],[('_Gloss',1.142857)]);self.assertIsNone(value['effective_rendered_colors']);self.assertEqual(value['serialized_vector4_properties']['_XRayFocus'][0],493.5)
 def test_nonfinite_material_property_rejected(self):
  for n in [float('nan'),float('inf'),True]:
   with self.assertRaises(ValueError):r.material_properties([('_Color',[1,1,1,n])],[])
 def test_duplicate_material_property_rejected(self):
  with self.assertRaises(ValueError):r.material_properties([('_Color',[1]*4),('_Color',[1]*4)],[])
if __name__=='__main__':unittest.main()
