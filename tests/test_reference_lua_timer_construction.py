import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_lua_timer_construction as r
def rows(name):
 data=[dict(offset=12+7*i,op=op,value=v) for i,(op,v) in enumerate(r.SHAPES[name])]
 for x in data:
  if x['op'] in ['call','newobj']:x['signature']=r.SIG[x['value']]
 if name in {'New': 14}:data[{'New': 14}[name]]["generic_signature"]="0a0112b494"
 if name in {'New': 14}:data[{'New': 14}[name]]["generic_type"]=r.O
 return data
class ConstructionTests(unittest.TestCase):
 def test_complete_flows_preserve_unknowns_and_input(self):
  for name in r.SHAPES:
   data=rows(name);before=copy.deepcopy(data);d=r.verify_flow(data,name)
   self.assertIsNone(d['actual_mode_clock']);self.assertIsNone(d['missing_second_argument_default']);self.assertFalse(d['runtime_observed']);self.assertEqual(data,before)
 def test_explicit_constructor_argument_direction(self):
  d=r.verify_flow(rows('.ctor'),'.ctor');self.assertEqual(d['use_unscaled_time_field_from_constructor_argument'],2);self.assertEqual(d['delay_field_from_constructor_argument'],1);self.assertEqual(d['initial_start_time'],0.0)
 def test_all_reordered_or_replaced_operations_rejected(self):
  for name,shape in r.SHAPES.items():
   for i in range(len(shape)):
    with self.subTest(name=name,index=i):
     data=rows(name);data[i]['op']='nop'
     with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_constructor_overload_signature_required(self):
  for signature in ['200001','2002010c08',None]:
   data=rows('New');data[12]['signature']=signature
   with self.assertRaises(ValueError):r.verify_flow(data,'New')
 def test_all_call_overloads_required(self):
  for name in r.SHAPES:
   for i,row in enumerate(rows(name)):
    if row['op'] in ['call','newobj']:
     data=rows(name);data[i]['signature']='00'
     with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_argument_swap_and_field_swap_rejected(self):
  for index,key,value in [(13,'op','ldarg.1'),(16,'op','ldarg.2'),(14,'value',r.f('_delay')),(17,'value',r.f('_useUnscaledTime'))]:
   data=rows('.ctor');data[index][key]=value
   with self.assertRaises(ValueError):r.verify_flow(data,'.ctor')
 def test_bool_not_integer_or_float_literal(self):
  for name,index,values in [('.ctor',2,[True,10.0]),('.ctor',19,[False,0]),('New',0,[True,1.0])]:
   for value in values:
    data=rows(name);data[index]['value']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_no_hidden_default_guard_or_extra_effect(self):
  for name in r.SHAPES:
   for mode in ['insert','remove','offset']:
    data=rows(name)
    if mode=='insert':data.append(dict(op='stfld',value=r.f('_running'),offset=9999))
    elif mode=='remove':data.pop()
    else:data[1]['offset']=data[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_other_timer_or_argument_index_rejected(self):
  for index,key,value in [(8,'value',r.A+'::AsFloat'),(6,'op','ldc.i4.0'),(12,'value','Brix.Utils.Timer::.ctor'),(13,'value','Other::desc')]:
   data=rows('New');data[index][key]=value
   with self.assertRaises(ValueError):r.verify_flow(data,'New')
 def test_generic_target_is_lua_timer_not_other_userdata(self):
  for name,index in {'New': 14}.items():
   for value in [None,'0a0112b498','0a0112b49400',True]:
    data=rows(name);data[index]['generic_signature']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
 def test_generic_token_must_resolve_to_named_lua_timer(self):
  for name,index in {'New': 14}.items():
   for value in [None,'Other.Timer','Brix.Utils.Timer']:
    data=rows(name);data[index]['generic_type']=value
    with self.assertRaises(ValueError):r.verify_flow(data,name)
if __name__=='__main__':unittest.main()
