import unittest,sys,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from read_reference_character_level import constructor_default,direct_getter,OWNER,FIELD

def ctor():
 pairs=[('ldarg.0',None),('newobj','Brix.External.Signals.Signal::.ctor'),('stfld',OWNER+'::CapacityChanged'),('ldarg.0',None),('ldc.r4',25.0),('stfld',OWNER+'::BaseAggroRange'),('ldarg.0',None),('ldc.i4.s',75),('stfld',OWNER+'::AttackCooldown'),('ldarg.0',None),('ldc.i4.1',None),('stfld',FIELD),('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::.ctor'),('ret',None)]
 rows=[dict(op=op,value=value) for op,value in pairs]
 for i,s in [(1,'200001'),(2,'06128851'),(5,'060c'),(8,'0608'),(11,'0608'),(13,'200001')]:rows[i]['signature']=s
 return rows

def getter():return [dict(op='ldarg.0',value=None),dict(op='ldfld',value=FIELD,signature='0608'),dict(op='ret',value=None)]

class LevelInitializationTests(unittest.TestCase):
 def test_valid_constructor_is_only_static_evidence(self):
  rows=ctor();before=copy.deepcopy(rows);d=constructor_default(rows)
  self.assertEqual(d['constructor_default'],1);self.assertIsNone(d['effective_runtime_level']);self.assertEqual(rows,before)
 def test_direct_getter_not_runtime_value(self):
  d=direct_getter(getter());self.assertEqual(d['reads_field'],FIELD);self.assertFalse(d['computed_or_clamped_in_getter']);self.assertIsNone(d['effective_runtime_level'])
 def test_changed_constant_rejected(self):
  rows=ctor();rows[10]['op']='ldc.i4.2'
  with self.assertRaises(ValueError):constructor_default(rows)
 def test_later_override_rejected(self):
  rows=ctor();rows[-1:-1]=[dict(op='ldarg.0',value=None),dict(op='ldc.i4.2',value=None),dict(op='stfld',value=FIELD,signature='0608')]
  with self.assertRaises(ValueError):constructor_default(rows)
 def test_foreign_field_rejected(self):
  rows=ctor();rows[11]['value']=OWNER+'::_otherLevel'
  with self.assertRaises(ValueError):constructor_default(rows)
 def test_signatures_checked(self):
  for index in [1,2,5,8,11,13]:
   with self.subTest(index=index):
    rows=ctor();rows[index]['signature']='060c'
    if index==5:rows[index]['signature']='0608'
    with self.assertRaises(ValueError):constructor_default(rows)
 def test_additional_call_rejected(self):
  rows=ctor();rows.insert(-1,dict(op='call',value=OWNER+'::Update'))
  with self.assertRaises(ValueError):constructor_default(rows)
 def test_computed_getter_rejected(self):
  rows=getter();rows.insert(-1,dict(op='ldc.i4.1',value=None));rows.insert(-1,dict(op='add',value=None))
  with self.assertRaises(ValueError):direct_getter(rows)
 def test_wrong_getter_type_or_field_rejected(self):
  for key,value in [('signature','060c'),('value',OWNER+'::_otherLevel')]:
   rows=getter();rows[1][key]=value
   with self.assertRaises(ValueError):direct_getter(rows)
 def test_truncated_constructor_rejected(self):
  with self.assertRaises(ValueError):constructor_default(ctor()[:-1])
if __name__=='__main__':unittest.main()
