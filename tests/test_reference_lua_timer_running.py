import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_lua_timer_running as r
def rows(name):
 result=[dict(offset=12+7*i,op=op,value=value) for i,(op,value) in enumerate(r.SHAPES[name])]
 for row in result:
  if row['op'].startswith('br'):row['value']=result[row['value']]['offset']
  if row['op'] in ['call','callvirt']:row['signature']=r.SIG[row['value']]
 if name in {'Stop': 4}:result[{'Stop': 4}[name]]["generic_signature"]="0a0112b494"
 if name in {'Stop': 4}:result[{'Stop': 4}[name]]["generic_type"]=r.O
 return result
class RunningTests(unittest.TestCase):
 def test_complete_flows_keep_mode_unknown_and_input_intact(self):
  for n in r.SHAPES:
   data=rows(n);before=copy.deepcopy(data);d=r.verify_flow(data,n);self.assertFalse(d['runtime_observed']);self.assertIsNone(d['actual_mode_clock']);self.assertEqual(data,before)
 def test_running_transitions_preserve_elapsed(self):
  d=r.verify_flow(rows('set_running'),'set_running');self.assertFalse(d['clears_stored_elapsed']);self.assertIn('before clearing',d['running_to_stopped']);self.assertIn('stored _elapsedTime',d['stopped_to_running'])
 def test_stop_requests_false_without_direct_reset(self):
  d=r.verify_flow(rows('Stop'),'Stop');self.assertIs(d['requests_running'],False);self.assertFalse(d['direct_delay_or_elapsed_reset'])
 def test_every_operation_is_required(self):
  for n in r.SHAPES:
   for i in range(len(r.SHAPES[n])):
    data=rows(n);data[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_every_branch_target_is_required(self):
  for n in r.SHAPES:
   for i,row in enumerate(rows(n)):
    if row['op'].startswith('br'):
     for target in [13,True,rows(n)[0]['offset']]:
      data=rows(n);data[i]['value']=target
      with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_all_call_signatures_are_required(self):
  for n in r.SHAPES:
   for i,row in enumerate(rows(n)):
    if row['op'] in ['call','callvirt']:
     data=rows(n);data[i]['signature']='00'
     with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_stop_cannot_request_true_or_change_method_owner(self):
  for value in [r.c(r.D,'get_True'),'Other.Timer::get_False']:
   data=rows('Stop');data[7]['value']=value
   with self.assertRaises(ValueError):r.verify_flow(data,'Stop')
 def test_resume_subtracts_elapsed_and_stores_start_not_elapsed(self):
  for i,key,value in [(25,'op','add'),(32,'op','add'),(26,'value',r.f('_elapsedTime')),(33,'value',r.f('_elapsedTime')),(11,'value',r.f('_startTime'))]:
   data=rows('set_running');data[i][key]=value
   with self.assertRaises(ValueError):r.verify_flow(data,'set_running')
 def test_clock_branches_cannot_be_swapped(self):
  data=rows('set_running');data[22]['value']=r.c(r.T,'get_time')
  with self.assertRaises(ValueError):r.verify_flow(data,'set_running')
 def test_extra_effects_missing_returns_offsets_and_boolean_index_rejected(self):
  for n in r.SHAPES:
   for mode in ['extra','missing','offset']:
    data=rows(n)
    if mode=='extra':data.append(dict(op='stfld',value=r.f('_elapsedTime'),offset=9999))
    elif mode=='missing':data.pop()
    else:data[1]['offset']=data[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(data,n)
  data=rows('set_running');data[0]['value']=True
  with self.assertRaises(ValueError):r.verify_flow(data,'set_running')
 def test_generic_target_is_lua_timer_not_other_userdata(self):
  for name,index in {'Stop': 4}.items():
   for value in [None,'0a0112b498','0a0112b49400',True]:
    data=rows(name);data[index]['generic_signature']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_generic_token_must_resolve_to_named_lua_timer(self):
  for name,index in {'Stop': 4}.items():
   for value in [None,'Other.Timer','Brix.Utils.Timer']:
    data=rows(name);data[index]['generic_type']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
if __name__=='__main__':unittest.main()
