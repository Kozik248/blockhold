import copy,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_lua_terrain_binding as r

def rows(name):
 result=[]
 for i,(op,value,sig,gs,gt) in enumerate(r.SHAPES[name]):
  row={'op':op,'value':value,'offset':11+i*7}
  if sig is not None:row['signature']=sig
  if gs is not None:row.update(generic_signature=gs,generic_type=gt)
  result.append(row)
 for row in result:
  if row['op'].startswith('br'):row['value']=result[row['value']]['offset']
 return result

def resolve(tag,rid):
 values={(1,766):r.DESCRIPTOR,(0,1510):r.ENUM}
 if (tag,rid) not in values:raise ValueError('Unknown metadata token')
 return values[(tag,rid)]
class LuaTerrainBindingTests(unittest.TestCase):
 def test_complete_flows(self):
  for name in r.SHAPES:self.assertIsInstance(r.verify_flow(rows(name),name),dict)
 def test_all_opcodes_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_all_operands_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['value']='changed'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_call_signatures_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if 'signature' not in row:continue
    bad=rows(name);bad[i]['signature']='000001'
    if row['signature']=='000001':bad[i]['signature']='200001'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_generic_method_type_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if 'generic_type' not in row:continue
    bad=rows(name);bad[i]['generic_type']='Wrong'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_branches_checked(self):
  for i,row in enumerate(rows('.cctor')):
   if row['op'].startswith('br'):
    bad=rows('.cctor');bad[i]['value']=bad[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(bad,'.cctor')
 def test_body_truncation_and_extension_rejected(self):
  for name in r.SHAPES:
   for bad in [rows(name)[:-1],rows(name)+[{'op':'ret','value':None,'offset':99999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_offsets_are_strict(self):
  for value in [True,-1,1.5,2**32]:
   bad=rows('BigLib');bad[0]['offset']=value
   with self.assertRaises(ValueError):r.verify_flow(bad,'BigLib')
 def test_field_and_member_generic_signatures_agree(self):
  a=r.verify_generic('0615128bf901119798',resolve,True);b=r.verify_generic('15128bf901119798',resolve);self.assertEqual(a,b);self.assertEqual(a['enum'],r.ENUM)
 def test_similarly_named_flatworld_enum_rejected(self):
  def wrong(tag,rid):return 'Brix.Engine.FlatWorld.TerrainType' if (tag,rid)==(0,1510) else resolve(tag,rid)
  with self.assertRaises(ValueError):r.verify_generic('15128bf901119798',wrong)
 def test_wrong_descriptor_rejected(self):
  with self.assertRaises(ValueError):r.verify_generic('15128bf901119798',lambda tag,rid:'Wrong')
 def test_generic_arity_and_value_type_required(self):
  for bad in ['15128bf902119798','15128bf901129798','15118bf901119798']:
   with self.assertRaises(ValueError):r.verify_generic(bad,resolve)
 def test_extra_truncated_or_malformed_signature_rejected(self):
  for bad in ['',None,'zz','15128bf9011197','15128bf90111979800','0615128bf901119798']:
   with self.assertRaises(ValueError):r.verify_generic(bad,resolve)
 def test_field_prefix_required(self):
  with self.assertRaises(ValueError):r.verify_generic('15128bf901119798',resolve,True)
 def test_invalid_or_noncanonical_compressed_integers_rejected(self):
  for data in [b'',b'\x80',b'\xe0',b'\x80\x01',b'\xc0\x00\x01\x00']:
   with self.assertRaises(ValueError):r.uint(data,0)
  for pos in [-1,False,99]:
   with self.assertRaises(ValueError):r.uint(b'\x01',pos)
 def test_compressed_integer_boundaries(self):
  for data,value in [(b'\x7f',127),(b'\x80\x80',128),(b'\xbf\xff',16383),(b'\xc0\x00\x40\x00',16384)]:self.assertEqual(r.uint(data,0),(value,len(data)))
if __name__=='__main__':unittest.main()
