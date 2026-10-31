import copy,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_biome_selection as r
def rows(name):
 result=[{'op':op,'value':value,'offset':1+i*5} for i,(op,value) in enumerate(r.SHAPES[name])]
 for row in result:
  if row['op'].startswith('br'):row['value']=result[row['value']]['offset']
  if row['op'] in ['call','callvirt','newobj','ldftn'] and row['value'] in r.SIG:row['signature']=r.SIG[row['value']]
 if name=='BiomeToLoad':
  for index,signature,typ in [(2,'0a01129458','Brix.Engine.Environment.BiomeIndex'),(6,'0a0112945c',r.BIOME)]:result[index].update(generic_signature=signature,generic_type=typ)
 return result
def enum(owner):return [{'name':n,'type':8,'blob':v.to_bytes(4,'little',signed=True).hex()} for n,v in r.ENUMS[owner].items()]
class BiomeSelectionTests(unittest.TestCase):
 def test_all_complete_flows(self):
  for name in r.SHAPES:self.assertIsInstance(r.verify_flow(rows(name),name),dict)
 def test_name_uses_map_asset_field(self):self.assertEqual(r.verify_flow(rows('GetBiomeName'),'GetBiomeName')['source_field'],r.MAP)
 def test_integer_default_is_not_renderer_fallback(self):self.assertFalse(r.verify_flow(rows('GetBiomeType'),'GetBiomeType')['proves_renderer_fallback'])
 def test_every_opcode_checked(self):
  for name in r.SHAPES:
   for index in range(len(r.SHAPES[name])):
    value=rows(name);value[index]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(value,name)
 def test_branch_target_checked(self):
  value=rows('GetBiomeType');value[4]['value']=value[-1]['offset']
  with self.assertRaises(ValueError):r.verify_flow(value,'GetBiomeType')
 def test_call_signature_checked(self):
  value=rows('GetBiomeName');value[0]['signature']='000002'
  with self.assertRaises(ValueError):r.verify_flow(value,'GetBiomeName')
 def test_wrong_generic_type_checked(self):
  value=rows('BiomeToLoad');value[2]['generic_type']=r.BIOME
  with self.assertRaises(ValueError):r.verify_flow(value,'BiomeToLoad')
 def test_truncated_flow_checked(self):
  with self.assertRaises(ValueError):r.verify_flow(rows('BiomeToLoad')[:-1],'BiomeToLoad')
 def test_enums_exact(self):
  for owner in r.ENUMS:self.assertEqual(r.verify_enum(enum(owner),owner),r.ENUMS[owner])
 def test_constant_numeric_type_checked(self):
  owner=next(iter(r.ENUMS));value=enum(owner);value[0]['type']=4
  with self.assertRaises(ValueError):r.verify_enum(value,owner)
 def test_duplicate_or_missing_constant_checked(self):
  for owner in r.ENUMS:
   for value in [enum(owner)[:-1],enum(owner)+enum(owner)[:1]]:
    with self.assertRaises(ValueError):r.verify_enum(value,owner)
 def test_wrong_constant_value_checked(self):
  owner=next(iter(r.ENUMS));value=enum(owner);value[0]['blob']='ffffffff'
  with self.assertRaises(ValueError):r.verify_enum(value,owner)
if __name__=='__main__':unittest.main()
