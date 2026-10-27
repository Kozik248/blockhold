import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_lua_timer_mutators as r

def rows(name):
 result=[dict(op=op,value=value,offset=11+9*i) for i,(op,value) in enumerate(r.SHAPES[name])]
 for row in result:
  if row['op'].startswith('br'):row['value']=result[row['value']]['offset']
  if row['op'] in ('call','callvirt'):row['signature']=r.SIG[row['value']]
 if name in ('Set','Reset'):result[4].update(generic_signature='0a0112b494',generic_type=r.O)
 return result
class MutatorTests(unittest.TestCase):
 def test_all_complete_flows_preserve_input_and_unknown_mode(self):
  for n in r.SHAPES:
   data=rows(n);before=copy.deepcopy(data);facts=r.verify_flow(data,n)
   self.assertFalse(facts['runtime_observed']);self.assertIsNone(facts['actual_mode_clock']);self.assertEqual(data,before)
 def test_set_changes_delay_and_zero_start_only(self):
  d=r.verify_flow(rows('Set'),'Set');self.assertEqual(d['writes_start_time'],0.0)
  for k in ('writes_running','writes_initialized','clears_stored_elapsed'):self.assertIs(d[k],False)
 def test_reset_does_not_restart_stopped_timer(self):
  d=r.verify_flow(rows('Reset'),'Reset');self.assertEqual(d['writes_start_time'],'selected Unity clock')
  for k in ('writes_running','writes_initialized','clears_stored_elapsed'):self.assertIs(d[k],False)
 def test_clock_flag_setter_does_not_rebase(self):
  self.assertFalse(r.verify_flow(rows('set_useUnscaledTime'),'set_useUnscaledTime')['rebases_start_time'])
 def test_named_serialization_methods_do_not_prove_registration(self):
  d=r.verify_flow(rows('OnDeserialized'),'OnDeserialized');self.assertFalse(d['hook_registration_verified']);self.assertFalse(d['checks_running'])
  self.assertEqual(r.verify_flow(rows('OnSerializing'),'OnSerializing')['if_stopped'],'no state write')
 def test_every_instruction_opcode_required(self):
  for n in r.SHAPES:
   for i in range(len(r.SHAPES[n])):
    data=rows(n);data[i]['op']='nop'
    with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_every_operand_required(self):
  for n in r.SHAPES:
   for i,row in enumerate(rows(n)):
    data=rows(n);data[i]['value']='Other.owner::wrong' if isinstance(row['value'],str) else 99999
    with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_every_call_signature_required(self):
  for n in r.SHAPES:
   for i,row in enumerate(rows(n)):
    if row['op'] not in ('call','callvirt'):continue
    for sig in (None,'00',True):
     data=rows(n);data[i]['signature']=sig
     with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_wrong_generic_instantiation_rejected(self):
  for n in ('Set','Reset'):
   for key,values in [('generic_signature',[None,True,'0a0112b498','0a0112b49400']),('generic_type',[None,True,'Other.Timer'])]:
    for value in values:
     data=rows(n);data[4][key]=value
     with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_boolean_cannot_substitute_for_index_or_float(self):
  for n,i in [('Set',0),('Set',13),('Reset',0),('set_useUnscaledTime',1)]:
   data=rows(n);data[i]['value']=False
   with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_branch_target_must_be_exact_integer_boundary(self):
  for n in r.SHAPES:
   for i,row in enumerate(rows(n)):
    if not row['op'].startswith('br'):continue
    for target in [True,12,rows(n)[0]['offset']]:
     data=rows(n);data[i]['value']=target
     with self.assertRaises(ValueError):r.verify_flow(data,n)
 def test_extra_missing_reordered_and_bad_offsets_rejected(self):
  for n in r.SHAPES:
   for mode in ('extra','missing','swap','offset'):
    data=rows(n)
    if mode=='extra':data.append(dict(op='stfld',value=r.O+'::_running',offset=9999))
    elif mode=='missing':data.pop()
    elif mode=='swap':data[0],data[1]=data[1],data[0]
    else:data[1]['offset']=data[0]['offset']
    with self.assertRaises(ValueError):r.verify_flow(data,n)
class AttributeTests(unittest.TestCase):
 def records(self):return [dict(method=n,parent_table='MethodDef',parent_owner=r.O,parent_signature='200101118af9',attribute_constructor=a,signature='200001',value='01000000') for n,a in r.ATTRIBUTES.items()]
 def test_exact_two_attributes_and_no_input_mutation(self):
  data=self.records();before=copy.deepcopy(data);self.assertEqual(r.verify_attributes(data),r.ATTRIBUTES);self.assertEqual(data,before)
 def test_wrong_parent_constructor_signature_blob_or_owner_rejected(self):
  for key,value in [('parent_table','Field'),('parent_owner','Other.Timer'),('parent_signature','200001'),('attribute_constructor','Other.OnSerializingAttribute::.ctor'),('signature','000001'),('value','01000100'),('method','Reset')]:
   data=self.records();data[0][key]=value
   with self.assertRaises(ValueError):r.verify_attributes(data)
 def test_missing_extra_duplicate_or_nonrecord_rejected(self):
  data=self.records()
  for value in [None,[],data[:1],data+[data[0]],[data[0],data[0]],[True,data[1]]]:
   with self.assertRaises(ValueError):r.verify_attributes(value)
 def test_swapped_attributes_cannot_be_attached_to_wrong_methods(self):
  data=self.records();data[0]['attribute_constructor'],data[1]['attribute_constructor']=data[1]['attribute_constructor'],data[0]['attribute_constructor']
  with self.assertRaises(ValueError):r.verify_attributes(data)
if __name__=='__main__':unittest.main()
