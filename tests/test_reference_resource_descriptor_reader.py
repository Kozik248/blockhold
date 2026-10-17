import copy,hashlib,json,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_resource_descriptors as reader
def row(tag='PlankBlock',quantity=1):return {'$type':'Brix.Game.AI.'+tag+', Assembly-CSharp-firstpass','Profile':{'inert':{'$type':'System.DelegateSerializationHolder, mscorlib'}},'_valeur':quantity,'valeur':quantity}
def container(rows=None,text=None):
 text=json.dumps([row()] if rows is None else rows) if text is None else text
 return {'adjectives':text,'md5':hashlib.md5(text.encode()).hexdigest()}
class ResourceDescriptorTests(unittest.TestCase):
 def test_material_quantity_is_scalar_without_nested_profiles(self):
  result=reader.descriptor(container());self.assertEqual(result['quantities'],{'PlankBlock':1});self.assertNotIn('Delegate',json.dumps(result));self.assertNotIn('Profile',json.dumps(result))
 def test_double_name_is_not_guessed_double_quantity(self):
  result=reader.summary('level17','Wood_DoublePlank_AA',container());self.assertEqual(result['serialized_material_quantity'],1);self.assertIsNone(result['runtime_build_consumption']);self.assertFalse(result['interchangeability_with_same_tag_verified'])
 def test_physical_raw_fiber_uses_plant_tag(self):self.assertEqual(reader.summary('level9','RawFiber',container([row('Plant')]))['material_semantic_tag'],'Plant')
 def test_raw_stone_is_not_a_crafted_block(self):
  with self.assertRaises(ValueError):reader.summary('level9','RawStone',container([row('StoneBlock')]))
 def test_unknown_object_name_rejects(self):
  with self.assertRaises(ValueError):reader.summary('level17','Other',container())
 def test_wrong_digest_rejects(self):
  data=container();data['md5']='0'*32
  with self.assertRaises(ValueError):reader.descriptor(data)
 def test_missing_digest_rejects(self):
  data=container();data.pop('md5')
  with self.assertRaises(ValueError):reader.descriptor(data)
 def test_duplicate_semantic_tag_rejects(self):
  with self.assertRaises(ValueError):reader.descriptor(container([row(),row()]))
 def test_bool_fraction_nonfinite_and_bounds_reject(self):
  for value in (True,1.5,-1,0,10001,float('nan'),float('inf')):
   with self.subTest(value=value),self.assertRaises(ValueError):reader.descriptor(container([row(quantity=value)]))
 def test_disagreeing_public_quantity_rejects(self):
  data=row();data['valeur']=2
  with self.assertRaises(ValueError):reader.descriptor(container([data]))
 def test_wrong_namespace_rejects(self):
  data=row();data['$type']='Other.PlankBlock, Other'
  with self.assertRaises(ValueError):reader.descriptor(container([data]))
 def test_unknown_semantic_tag_rejects(self):
  with self.assertRaises(ValueError):reader.descriptor(container([row('Unknown')]))
 def test_marker_cannot_claim_a_quantity(self):
  with self.assertRaises(ValueError):reader.descriptor(container([row(),row('Libre')]))
 def test_markers_and_encumbrance_preserve_scalar_meaning(self):
  data=[row(),{'$type':'Brix.Game.AI.Libre, Assembly-CSharp-firstpass'},{'$type':'Brix.Game.AI.Encombrement, Assembly-CSharp-firstpass','_valeur':6,'valeur':6}]
  result=reader.descriptor(container(data));self.assertEqual(result['markers'],['Libre']);self.assertEqual(result['quantities']['Encombrement'],6)
 def test_nested_profile_must_be_inert_object(self):
  data=row();data['Profile']=[]
  with self.assertRaises(ValueError):reader.descriptor(container([data]))
 def test_unknown_quantity_field_rejects(self):
  data=row();data['extra']=1
  with self.assertRaises(ValueError):reader.descriptor(container([data]))
 def test_duplicate_json_property_rejects(self):
  text=json.dumps([row()]).replace('"_valeur": 1','"_valeur": 1, "_valeur": 2')
  with self.assertRaises(ValueError):reader.descriptor(container(text=text))
 def test_two_grips_are_valid_on_one_physical_prefab(self):
  pairs=[(reader.APPEARANCE,1),('.Grip',2),('.Grip',3)]
  self.assertEqual(reader.physical_components(pairs)[reader.APPEARANCE],1)
 def test_blueprint_with_multiple_appearances_is_not_a_physical_resource(self):
  pairs=[(reader.APPEARANCE,1),(reader.APPEARANCE,2),(reader.BLUEPRINT,3),('.Grip',4)]
  self.assertEqual(reader.physical_components(pairs),{})
 def test_two_physical_descriptors_are_ambiguous(self):
  pairs=[(reader.APPEARANCE,1),(reader.APPEARANCE,2),('.Grip',3)]
  with self.assertRaises(ValueError):reader.physical_components(pairs)
