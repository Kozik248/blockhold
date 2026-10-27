import unittest,sys,copy,struct
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_job_modifiers as r

def table(ranged=False):
 rows=[]
 def a(op,value=None,sig=None):
  d=dict(op=op,value=value,offset=len(rows)*5+12)
  if sig:d['signature']=sig
  rows.append(d)
 for op,v,sig in [('ldarg.0',None,None),('isinst',r.BUILDER,None),('brfalse',None,None),('ldarg.0',None,None),('ldfld',r.OWNER+'::labor',None),('callvirt','Brix.Game.AI.Labor::get_Occupation','2000129c98'),('callvirt',r.OCC+'::get_CurrentJob','2000119ca0'),('stloc.0',None,None),('ldloc.0',None,None)]:a(op,v,sig)
 if ranged:a('ldc.i4.3');a('sub')
 si=len(rows);a('switch');bi=len(rows);a('br');start=len(rows)
 values=[.6,1.,.8,.8,.8,.8] if ranged else [1,1,1,-1,-1,-1,0,0,0]
 for v in values:
  if ranged:a('ldc.r4',struct.unpack('<f',struct.pack('<f',v))[0])
  else:a('ldc.i4.m1' if v==-1 else 'ldc.i4.'+str(v))
  a('ret')
 order=[0,1,3,2] if ranged else [0,1,3,2,4,6,5]
 rows[si]['value']=[rows[start+2*i]['offset'] for i in order]
 rows[bi]['value']=rows[-4]['offset'];rows[2]['value']=rows[-2]['offset']
 return rows

def projectile():
 ops=[('ldarg.0',None,None),('call',r.OWNER+'::get_OccupationType','2000119c9c'),('ldc.i4.2',None,None),('bne.un',31,None),('call','Brix.Game.Rules.CombatRules::get_ArrowSpeedMultiplier','00000c'),('br',41,None),('ldarg.0',None,None),('call',r.OWNER+'::get_ProjectileSpeedMultiplier','20000c'),('ret',None,None)]
 return [dict(op=o,value=v,offset=i*5+1,**({'signature':s} if s else {})) for i,(o,v,s) in enumerate(ops)]

def declarations():return [dict(name=n,rva=100+i,signature=s,virtual=v,new_slot=ns,final=False,static=False) for i,(n,(s,v,ns)) in enumerate(r.SPECS.items())]

class JobModifiers(unittest.TestCase):
 def test_instruction_numeric_operands_preserve_decoded_types(self):
  for op,expected,bad in [('ldarga.s',1,True),('ldarga.s',1,1.0),('ldc.r4',0.0,False),('ldc.r4',0.0,0)]:
   with self.subTest(op=op,bad=bad),self.assertRaises(ValueError):r.instruction(dict(op=op,value=bad),op,expected)
 def test_switch_order_is_semantic_not_sorted_offsets(self):
  rows=table();before=copy.deepcopy(rows);d=r.job_table(rows)
  self.assertEqual(list(d['values_by_job_id'].values()),[1,1,-1,1,-1,0,-1]);self.assertEqual(rows,before);self.assertIsNone(d['effective_units'])
 def test_ranged_subtracts_three_and_preserves_float32(self):
  d=r.job_table(table(True),True);self.assertEqual(set(d['values_by_job_id']),{'3','4','5','6'});self.assertEqual(d['values_by_job_id']['3'],struct.unpack('<f',struct.pack('<f',.6))[0]);self.assertEqual(d['values_by_job_id']['4'],1.)
 def test_changed_valid_literal_is_read_not_fabricated(self):
  rows=table();rows[11]['op']='ldc.i4.7';self.assertEqual(r.job_table(rows)['values_by_job_id']['0'],7)
 def test_prefix_symbols_local_and_call_signatures_fail_closed(self):
  for index,key,val in [(1,'value',r.MAGITRON),(4,'value',r.OWNER+'::other'),(5,'signature','200008'),(6,'value',r.OCC+'::get_Type'),(7,'op','stloc.1'),(8,'op','ldloc.1')]:
   rows=table();rows[index][key]=val
   with self.subTest(index=index),self.assertRaises(ValueError):r.job_table(rows)
 def test_cooldown_domain_arithmetic_cannot_change(self):
  for index,op in [(9,'ldc.i4.2'),(10,'add')]:
   rows=table(True);rows[index]['op']=op
   with self.assertRaises(ValueError):r.job_table(rows,True)
 def test_branch_must_reach_complete_distinct_return(self):
  for v in [13,table()[12]['offset'],table()[9]['value'][1],True]:
   rows=table();rows[9]['value'][0]=v
   with self.assertRaises(ValueError):r.job_table(rows)
 def test_default_and_type_branches_not_aliased(self):
  rows=table();rows[2]['value']=rows[10]['value']
  with self.assertRaises(ValueError):r.job_table(rows)
 def test_trailing_effects_and_missing_return_rejected(self):
  for rows in [table()[:-1],table()+[dict(op='call',value='Evil',offset=999)],table()]:
   if len(rows)==29:rows[12]['op']='nop'
   with self.assertRaises(ValueError):r.job_table(rows)
 def test_invalid_offsets_rejected(self):
  for v in [True,-1,12,1.5]:
   rows=table();rows[1]['offset']=v
   with self.assertRaises(ValueError):r.job_table(rows)
 def test_float32_payload_has_to_be_exact_finite(self):
  for op,value in [('ldc.r4',.6),('ldc.r4',float('nan')),('ldc.r4',float('inf')),('ldc.r8',1.),('ldc.r4',True),('ldc.r4',1e40)]:
   rows=[dict(offset=1,op=op,value=value),dict(offset=6,op='ret',value=None)]
   with self.assertRaises(ValueError):r.constant_return(rows,'float32')
 def test_base_constants_are_not_effective_runtime_values(self):
  for op,kind,value in [('ldc.r4','float32',1.),('ldc.i4.0','bool',None),('ldc.i4.1','bool',None)]:
   d=r.constant_return([dict(offset=1,op=op,value=value),dict(offset=6,op='ret',value=None)],kind);self.assertIsNone(d['effective_runtime_value'])
 def test_boolean_is_not_arbitrary_integer(self):
  with self.assertRaises(ValueError):r.constant_return([dict(offset=1,op='ldc.i4.2',value=None),dict(offset=6,op='ret',value=None)],'bool')
 def test_builder_override_retains_delegated_unknown_rule(self):
  d=r.builder_projectile(projectile());self.assertEqual(d['equal_to_literal'],2);self.assertIsNone(d['rule_getter_value'])
 def test_builder_wrong_domain_branch_or_call_rejected(self):
  for index,key,val in [(2,'op','ldc.i4.3'),(3,'value',36),(4,'value','Other::Speed'),(7,'op','callvirt'),(1,'signature','200008')]:
   rows=projectile();rows[index][key]=val
   with self.assertRaises(ValueError):r.builder_projectile(rows)
 def test_six_dispatch_declarations(self):self.assertEqual(set(r.declarations(declarations())),set(r.SPECS))
 def test_declaration_loss_duplicates_or_flags_rejected(self):
  for rows in [declarations()[:-1],declarations()[:-1]+[declarations()[0]]]:
   with self.assertRaises(ValueError):r.declarations(rows)
  for key,value in [('virtual',True),('new_slot',True),('static',True),('final',True),('signature','200002'),('rva',True)]:
   rows=declarations();rows[0][key]=value
   with self.subTest(key=key),self.assertRaises(ValueError):r.declarations(rows)
 def test_job_and_category_domains_separate(self):
  f={'JobPerTools':{'value_type':r.OCC+'+Job'},'OccupationsPerTools':{'value_type':r.OCC+'+Type'}};e={r.OCC+'+Job':r.JOBS.copy(),r.OCC+'+Type':{'Archer':2}}
  self.assertEqual(r.validate_enums(f,e),r.JOBS)
  for changed in ['enum','field']:
   ff=copy.deepcopy(f);ee=copy.deepcopy(e)
   if changed=='enum':ee[r.OCC+'+Job']['Archer']=2
   else:ff['JobPerTools']['value_type']=r.OCC+'+Type'
   with self.assertRaises(ValueError):r.validate_enums(ff,ee)
if __name__=='__main__':unittest.main()
