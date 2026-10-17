import copy,math,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_structures as reader
def components():
 data={key:0.0 for key in (*reader.NUMBERS,*reader.RESISTANCES)}
 data.update(_maxHP=480.0,_hp=3.0,_regenPerSecond=2.0,_delayBeforeRegenPops=30.0,_piercingResistance=0.75,Invincible=0,_corruptronDmgReductionEnabled=1,m_Enabled=1)
 return {reader.DRIVER:{'Handle':reader.FACTORIES['Loom']},reader.DAMAGE:data}
class StructureReaderTests(unittest.TestCase):
 def test_factory_and_raw_values(self):
  result=reader.structure_summary('Loom',components());self.assertEqual(result['factory_handle'],'fy_Loom');self.assertEqual(result['serialized_damage_receiver']['_maxHP'],480.0)
 def test_serialized_hp_is_not_observed_hp(self):
  result=reader.structure_summary('Loom',components());self.assertEqual(result['serialized_damage_receiver']['_hp'],3.0);self.assertIsNone(result['effective_initial_hp'])
 def test_raw_resistance_not_formula(self):
  result=reader.structure_summary('Loom',components());self.assertEqual(result['serialized_resistance_fields']['_piercingResistance'],0.75);self.assertIsNone(result['effective_damage_reduction'])
 def test_unknown_object_rejected(self):
  with self.assertRaises(ValueError):reader.structure_summary('SoulStone',components())
 def test_wrong_blueprint_handle_rejected(self):
  data=components();data[reader.DRIVER]['Handle']='fy_WorkbenchBlueprint'
  with self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_missing_driver_rejected(self):
  data=components();del data[reader.DRIVER]
  with self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_missing_receiver_rejected(self):
  data=components();del data[reader.DAMAGE]
  with self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_nonfinite_fields_rejected(self):
  for field in (*reader.NUMBERS,*reader.RESISTANCES):
   for bad in (math.nan,math.inf,-math.inf):
    data=components();data[reader.DAMAGE][field]=bad
    with self.subTest(field=field,bad=bad),self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_negative_fields_rejected(self):
  for field in (*reader.NUMBERS,*reader.RESISTANCES):
   data=components();data[reader.DAMAGE][field]=-0.1
   with self.subTest(field=field),self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_zero_maximum_rejected(self):
  data=components();data[reader.DAMAGE]['_maxHP']=0
  with self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_non_numeric_hp_rejected(self):
  for bad in (True,'480',None):
   data=components();data[reader.DAMAGE]['_maxHP']=bad
   with self.subTest(bad=bad),self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_resistance_out_of_range_rejected(self):
  data=components();data[reader.DAMAGE]['_magicResistance']=1.1
  with self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_flags_are_strict(self):
  for key in ('Invincible','_corruptronDmgReductionEnabled','m_Enabled'):
   for bad in (2,'true',0.5):
    data=components();data[reader.DAMAGE][key]=bad
    with self.subTest(key=key,bad=bad),self.assertRaises(ValueError):reader.structure_summary('Loom',data)
 def test_shared_factory_handles_do_not_collapse_variants(self):
  self.assertEqual(reader.FACTORIES['PylonGround'],reader.FACTORIES['PylonWard']);self.assertEqual(len(set(reader.FACTORIES.values())),35)
 def test_result_does_not_mutate_input(self):
  data=components();before=copy.deepcopy(data);result=reader.structure_summary('Loom',data);result['serialized_damage_receiver']['_maxHP']=1
  self.assertEqual(data,before);self.assertEqual(len(reader.FACTORIES),37)
if __name__=='__main__':unittest.main()
