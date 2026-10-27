import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_lua_timer as r

def rows(name):
 result=[dict(offset=i*7+12,op=op,value=v) for i,(op,v) in enumerate(r.SHAPES[name])]
 for row in result:
  if row['op'].startswith('br') or row['op'] in ['ble','blt.un']:row['value']=result[row['value']]['offset']
  if row['op'] in ['call','callvirt']:row['signature']=r.SIG[row['value']]
 if name in {'Start': 4, 'Check': 4}:result[{'Start': 4, 'Check': 4}[name]]["generic_signature"]="0a0112b494"
 if name in {'Start': 4, 'Check': 4}:result[{'Start': 4, 'Check': 4}[name]]["generic_type"]=r.O
 return result
class LuaTimerTests(unittest.TestCase):
 def test_boolean_or_integer_is_not_a_decoded_float_literal(self):
  for bad in [False,0]:
   data=rows('clr_RemainingSeconds');data[0]['value']=bad
   with self.assertRaises(ValueError):r.verify_flow(data,'clr_RemainingSeconds')
 def test_boolean_cannot_replace_argument_index(self):
  data=rows('Check');data[0]['value']=True
  with self.assertRaises(ValueError):r.verify_flow(data,'Check')
 def test_complete_conditional_clock_flows(self):
  for name in r.SHAPES:
   data=rows(name);before=copy.deepcopy(data);d=r.verify_flow(data,name);self.assertIsNone(d['actual_mode_clock']);self.assertEqual(data,before)
 def test_check_is_inclusive_and_does_not_read_running(self):
  d=r.verify_flow(rows('Check'),'Check');self.assertEqual(d['finite_initialized_predicate'],'selected_clock >= _startTime + _delay');self.assertFalse(d['reads_running_in_this_method']);self.assertFalse(d['writes_or_resets_in_this_method'])
 def test_clock_branches_cannot_be_swapped(self):
  data=rows('clr_ElapsedSeconds');data[6]['value']=r.c(r.T,'get_time')
  with self.assertRaises(ValueError):r.verify_flow(data,'clr_ElapsedSeconds')
 def test_comparison_cannot_be_strict(self):
  data=rows('Check');data[20]['op']='ble.un'
  with self.assertRaises(ValueError):r.verify_flow(data,'Check')
 def test_jump_into_operand_or_wrong_branch_rejected(self):
  for destination in [13,rows('Check')[25]['offset'],True]:
   data=rows('Check');data[8]['value']=destination
   with self.assertRaises(ValueError):r.verify_flow(data,'Check')
 def test_changed_signature_or_other_timer_owner_rejected(self):
  for key,value in [('signature','00000d'),('value','Brix.Utils.Timer::get_time')]:
   data=rows('clr_ElapsedSeconds');data[6][key]=value
   with self.assertRaises(ValueError):r.verify_flow(data,'clr_ElapsedSeconds')
 def test_stopped_elapsed_is_stored_not_fresh_clock(self):
  data=rows('clr_ElapsedSeconds');data[17]['value']=r.f('_startTime')
  with self.assertRaises(ValueError):r.verify_flow(data,'clr_ElapsedSeconds')
 def test_remaining_is_clamped_subtraction_not_addition(self):
  for index,key,value in [(0,'value',1.0),(5,'op','add'),(6,'value','UnityEngine.Mathf::Min')]:
   data=rows('clr_RemainingSeconds');data[index][key]=value
   with self.assertRaises(ValueError):r.verify_flow(data,'clr_RemainingSeconds')
 def test_start_optional_delay_guard_and_initialization_are_required(self):
  for index,key,value in [(9,'value',rows('Start')[17]['offset']),(15,'value',r.f('_startTime')),(27,'op','ldc.i4.0'),(31,'op','call')]:
   data=rows('Start');data[index][key]=value
   with self.assertRaises(ValueError):r.verify_flow(data,'Start')
 def test_additional_effects_missing_returns_and_duplicate_offsets_fail(self):
  for name in r.SHAPES:
   for mode in ['extra','missing','offset']:
    data=rows(name)
    if mode=='extra':data.append(dict(op='call',value='Other',offset=9999))
    elif mode=='missing':data.pop()
    else:data[1]['offset']=data[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_generic_target_is_lua_timer_not_other_userdata(self):
  for name,index in {'Start': 4, 'Check': 4}.items():
   for value in [None,'0a0112b498','0a0112b49400',True]:
    data=rows(name);data[index]['generic_signature']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_generic_token_must_resolve_to_named_lua_timer(self):
  for name,index in {'Start': 4, 'Check': 4}.items():
   for value in [None,'Other.Timer','Brix.Utils.Timer']:
    data=rows(name);data[index]['generic_type']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
if __name__=='__main__':unittest.main()
