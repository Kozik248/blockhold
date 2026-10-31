import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_lua_terrain_settings as r

def fixture(name):
 if name in r.WRAPPERS:segments=[r.WRAPPERS[name]]
 else:segments=[r.PREFIXES[name],[('nop',None,None)],r.BLOCKS[name],[('nop',None,None)],r.TAILS[name]]
 rows=[];patch=[]
 for shape in segments:
  start=len(rows)
  for op,value,sig in shape:
   row={'op':op,'value':value,'offset':1+len(rows)*5}
   if sig is not None:row['signature']=sig
   if r.branch(op):patch.append((len(rows),start+len(shape) if value=='END' else start+value))
   rows.append(row)
 for index,target in patch:rows[index]['value']=rows[target]['offset']
 return rows
NAMES=[*r.WRAPPERS,*r.BLOCKS]
class TerrainSettingsBridgeTests(unittest.TestCase):
 def test_complete_wrappers_and_closed_conditional_flows(self):
  for name in NAMES:self.assertIn('scope',r.verify(fixture(name),name))
 def test_nested_table_and_conditional_interface_are_explicit(self):
  for name in r.BLOCKS:
   d=r.verify(fixture(name),name);self.assertEqual(d['table_path'],['terrainType','terrainType']);self.assertEqual(d['settings_test'],'implements ITerrainType');self.assertFalse(d['whole_settings_method_interpreted'])
 def test_all_verified_opcodes_checked(self):
  for name in NAMES:
   rows=fixture(name)
   for i,row in enumerate(rows):
    if row['op']=='nop':continue
    bad=copy.deepcopy(rows);bad[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify(bad,name)
 def test_all_verified_operands_checked(self):
  for name in NAMES:
   rows=fixture(name)
   for i,row in enumerate(rows):
    if row['op']=='nop':continue
    bad=copy.deepcopy(rows);bad[i]['value']='changed'
    with self.assertRaises(ValueError):r.verify(bad,name)
 def test_signatures_checked(self):
  for name in NAMES:
   for i,row in enumerate(fixture(name)):
    if 'signature' not in row:continue
    bad=fixture(name);bad[i]['signature']='000001'
    with self.assertRaises(ValueError):r.verify(bad,name)
 def test_branch_targets_checked(self):
  for name in r.BLOCKS:
   for i,row in enumerate(fixture(name)):
    if not r.branch(row['op']):continue
    bad=fixture(name);bad[i]['value']=bad[-1]['offset']
    with self.assertRaises(ValueError):r.verify(bad,name)
 def test_outside_branch_cannot_enter_argument_block_midway(self):
  for name in r.BLOCKS:
   bad=fixture(name);i=len(r.PREFIXES[name]);bad[i].update(op='br.s',value=bad[i+2]['offset'])
   with self.assertRaises(ValueError):r.verify(bad,name)
 def test_outside_switch_cannot_enter_argument_block_midway(self):
  for name in r.BLOCKS:
   bad=fixture(name);i=len(r.PREFIXES[name]);bad[i].update(op='switch',value=[bad[i+2]['offset']])
   with self.assertRaises(ValueError):r.verify(bad,name)
 def test_root_local_overwrite_rejected(self):
  for name in r.BLOCKS:
   for slot in ([0,1] if name.endswith('SetLuaBrushSettings') else [0,1,2]):
    bad=fixture(name);bad[len(r.PREFIXES[name])].update(op='stloc.s',value=slot)
    with self.assertRaises(ValueError):r.verify(bad,name)
 def test_root_local_address_escape_rejected(self):
  for name in r.BLOCKS:
   bad=fixture(name);bad[len(r.PREFIXES[name])].update(op='ldloca.s',value=1)
   with self.assertRaises(ValueError):r.verify(bad,name)
 def test_unknown_method_rejected(self):
  with self.assertRaises(ValueError):r.verify(fixture(NAMES[0]),'Unknown::Method')
 def test_duplicate_bridge_call_rejected(self):
  name=next(iter(r.BLOCKS));bad=fixture(name);i=len(r.PREFIXES[name]);bad[i].update(op='callvirt',value='Brix.Input.WorldEditor.ITerrainType::get_TerrainType',signature='200008')
  with self.assertRaises(ValueError):r.verify(bad,name)
 def test_truncated_and_extra_returns_rejected(self):
  for name in NAMES:
   bad=fixture(name)[:-1]
   with self.assertRaises(ValueError):r.verify(bad,name)
  for name in r.BLOCKS:
   bad=fixture(name);bad[len(r.PREFIXES[name])].update(op='ret',value=None)
   with self.assertRaises(ValueError):r.verify(bad,name)
 def test_offsets_and_boolean_integer_literals_rejected(self):
  for value in [True,-1,1.5,2**32]:
   bad=fixture(NAMES[0]);bad[0]['offset']=value
   with self.assertRaises(ValueError):r.verify(bad,NAMES[0])
  name=NAMES[1];bad=fixture(name);bad[0]['value']=True
  with self.assertRaises(ValueError):r.verify(bad,name)
 def test_unrelated_settings_instructions_not_claimed_interpreted(self):
  for name in r.BLOCKS:
   rows=fixture(name);rows[len(r.PREFIXES[name])].update(op='ldstr',value='unrelated field');self.assertFalse(r.verify(rows,name)['whole_settings_method_interpreted'])
 def test_numeric_conversion_is_not_a_clamp_claim(self):
  get=next(n for n in r.BLOCKS if n.endswith('GetLuaBrushSettings'));set_=next(n for n in r.BLOCKS if n.endswith('SetLuaBrushSettings'))
  self.assertEqual(r.verify(fixture(get),get)['numeric_opcode'],'box System.Int32');self.assertEqual(r.verify(fixture(set_),set_)['numeric_opcode'],'conv.i4')
if __name__=='__main__':unittest.main()
