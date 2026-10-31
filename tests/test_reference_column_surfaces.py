import copy,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
import read_reference_column_surfaces as r

def rows(name):
 value=[{'op':op,'value':v,'offset':7+i*5,**({'signature':sig} if sig is not None else {})} for i,(op,v,sig) in enumerate(r.SHAPES[name])]
 for row in value:
  if r.branch(row['op']):row['value']=value[row['value']]['offset']
 return value

def paint():
 return [{'op':'nop','value':None,'offset':1}]+[{'op':op,'value':v,'offset':10+i*5,**({'signature':sig} if sig is not None else {})} for i,(op,v,sig) in enumerate(r.PAINT_BLOCK)]+[{'op':'ret','value':None,'offset':100}]
class ColumnSurfaceTests(unittest.TestCase):
 def test_seven_complete_flows(self):
  self.assertEqual(len(r.SHAPES),7)
  for name in r.SHAPES:self.assertIn('scope',r.verify_flow(rows(name),name))
 def test_all_opcodes_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_all_values_checked(self):
  for name in r.SHAPES:
   for i in range(len(rows(name))):
    bad=rows(name);bad[i]['value']='changed'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_call_signatures_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if 'signature' not in row:continue
    bad=rows(name);bad[i]['signature']='000001'
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_branch_targets_checked(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if not r.branch(row['op']):continue
    bad=rows(name);bad[i]['value']=bad[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_truncated_or_extra_flow_rejected(self):
  for name in r.SHAPES:
   for bad in [rows(name)[:-1],rows(name)+[{'op':'ret','value':None,'offset':99999}]]:
    with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_literal_bool_is_not_integer(self):
  name=r.LAYER+'::SetColumnCrustType';bad=rows(name);i=next(i for i,row in enumerate(bad) if row['value']==16);bad[i]['value']=True
  with self.assertRaises(ValueError):r.verify_flow(bad,name)
 def test_invalid_offsets_rejected(self):
  for value in [True,-1,2**32,1.5]:
   bad=rows(r.API+'::SetColumnType');bad[0]['offset']=value
   with self.assertRaises(ValueError):r.verify_flow(bad,r.API+'::SetColumnType')
 def test_field_int32_and_identity_checked(self):
  good=[{'owner':r.SETTINGS,'name':'terrainType','signature':'0608'}];self.assertEqual(r.verify_field(good)['cli_type'],'Int32')
  for key,v in [('owner','Wrong'),('name','other'),('signature','0605')]:
   bad=copy.deepcopy(good);bad[0][key]=v
   with self.assertRaises(ValueError):r.verify_field(bad)
  for bad in [[],good+good]:
   with self.assertRaises(ValueError):r.verify_field(bad)
 def test_default_and_storage_channel_facts_are_separate(self):
  self.assertEqual(r.verify_flow(rows(r.SETTINGS+'::.ctor'),r.SETTINGS+'::.ctor')['initial_terrain_type_int'],2)
  facts=r.verify_flow(rows(r.LAYER+'::SetColumnCrustType'),r.LAYER+'::SetColumnCrustType');self.assertEqual(facts['key_formula'],'x | (z << 16)');self.assertFalse(facts['other_color_channels_changed_in_this_method'])
 def test_closed_paint_callsite_scope_explicit(self):
  facts=r.verify_callsite(paint());self.assertFalse(facts['all_trigger_conditions_interpreted']);self.assertEqual(facts['start_offset'],10)
 def test_every_paint_instruction_and_operand_checked(self):
  for i in range(1,9):
   for key,v in [('op','nop'),('value','changed')]:
    bad=paint();bad[i][key]=v
    with self.assertRaises(ValueError):r.verify_callsite(bad)
 def test_paint_call_signature_checked(self):
  bad=paint();bad[8]['signature']='000001'
  with self.assertRaises(ValueError):r.verify_callsite(bad)
 def test_external_branch_cannot_enter_argument_middle(self):
  for op in ['br','brfalse','beq','leave']:
   bad=paint();bad[0].update(op=op,value=15)
   with self.assertRaises(ValueError):r.verify_callsite(bad)
  bad=paint();bad[0].update(op='switch',value=[10,15])
  with self.assertRaises(ValueError):r.verify_callsite(bad)
 def test_exception_entry_cannot_bypass_argument_setup(self):
  for entry in [15,True,-1,2**32]:
   with self.assertRaises(ValueError):r.verify_callsite(paint(),[entry])
  self.assertIn('call',r.verify_callsite(paint(),[1,10,100]))
 def test_ambiguous_column_setter_rejected(self):
  bad=paint();bad[0].update(op='call',value=r.API+'::SetColumnType')
  with self.assertRaises(ValueError):r.verify_callsite(bad)
 def test_unrelated_prefix_not_claimed_as_interpreted(self):
  bad=paint();bad[0].update(op='ldc.i4.1',value=None);self.assertFalse(r.verify_callsite(bad)['all_trigger_conditions_interpreted'])
 def test_outside_guard_getter_and_setter_differ(self):
  get=r.verify_flow(rows(r.LAYER+'::GetColumnCrustType'),r.LAYER+'::GetColumnCrustType');put=r.verify_flow(rows(r.LAYER+'::SetColumnCrustType'),r.LAYER+'::SetColumnCrustType');self.assertEqual(get['when_IsOutside_returns_true'],0);self.assertEqual(put['when_IsOutside_returns_true'],'no write')
if __name__=='__main__':unittest.main()
