import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_behavior_waiter as reader
R=reader.R
def counter():
 return [dict(op=op,value=value) for op,value in [('ldarg.0',None),('dup',None),('ldfld',R+'::_ticksLeftWaiting'),('dup',None),('stloc.0',None),('ldc.i4.1',None),('sub',None),('stfld',R+'::_ticksLeftWaiting'),('ldloc.0',None),('ldc.i4.0',None),('cgt',None),('ret',None)]]
def tick():
 rows=[dict(op=op,value=value,offset=i*3) for i,(op,value) in enumerate([('ldarg.0',None),('call',R+'::IsDelayed'),('brtrue',None),('ldarg.0',None),('ldc.i4.2',None),('call','Motus.Behavior.NodeRun::set_State'),('ret',None)])]
 rows[2]['value']=rows[6]['offset'];return rows
class BehaviorWaiterTests(unittest.TestCase):
 def test_counter_uses_old_value_and_preserves_unknown_cadence(self):
  facts=reader.is_delayed(counter());self.assertEqual(facts['test'],'old_counter > 0');self.assertEqual(facts['zero_delay_checks_until_first_false'],1);self.assertEqual(facts['nonnegative_delay_checks_until_first_false'],'delay + 1');self.assertIsNone(facts['behavior_ticks_per_second']);self.assertIsNone(facts['runtime_wait_seconds'])
 def test_predecrement_cannot_replace_postdecrement(self):
  rows=counter();rows[8]['op']='ldarg.0'
  with self.assertRaises(ValueError):reader.is_delayed(rows)
 def test_counter_increment_rejected(self):
  rows=counter();rows[6]['op']='add'
  with self.assertRaises(ValueError):reader.is_delayed(rows)
 def test_inverted_delay_comparison_rejected(self):
  rows=counter();rows[10]['op']='clt'
  with self.assertRaises(ValueError):reader.is_delayed(rows)
 def test_other_counter_rejected(self):
  rows=counter();rows[2]['value']=R+'::_timeLeft'
  with self.assertRaises(ValueError):reader.is_delayed(rows)
 def test_success_state_numeric_is_not_given_guessed_enum_name(self):
  facts=reader.tick(tick());self.assertEqual(facts['when_false_sets_state_numeric'],2);self.assertTrue(facts['state_enum_name_not_interpreted'])
 def test_delay_branch_cannot_be_inverted(self):
  rows=tick();rows[2]['op']='brfalse'
  with self.assertRaises(ValueError):reader.tick(rows)
 def test_delay_branch_cannot_enter_state_setter(self):
  rows=tick();rows[2]['value']=rows[5]['offset']
  with self.assertRaises(ValueError):reader.tick(rows)
 def test_init_requires_requested_delay(self):
  rows=[dict(op=op,value=value) for op,value in [('ldarg.0',None),('ldarg.0',None),('ldfld',R+'::_delay'),('stfld',R+'::_ticksLeftWaiting'),('ret',None)]]
  self.assertEqual(reader.initialize(rows)['counter_initialized_from'],'_delay');rows[2]['value']=R+'::_other'
  with self.assertRaises(ValueError):reader.initialize(rows)
 def test_wrapper_forwards_requested_argument(self):
  rows=[dict(op='ldarg.0',value=None),dict(op='call',value=reader.W+'::Make'),dict(op='ret',value=None)]
  self.assertEqual(reader.node_wait(rows)['forwards_argument_unchanged_to'],reader.W+'::Make');rows[0]['op']='ldc.i4.0'
  with self.assertRaises(ValueError):reader.node_wait(rows)
 def test_integer_overload_is_explicit(self):self.assertEqual(reader.SELECTORS,{reader.W+'::Make':'000112c00050a808'})
