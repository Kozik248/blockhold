import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_projectile_ammo as reader
ROWS = {'weapon_setter': [{'op': 'newobj', 'value': '.<>c__AnonStorey0::.ctor', 'offset': 12},
                   {'op': 'stloc.0', 'value': None, 'offset': 17},
                   {'op': 'ldloc.0', 'value': None, 'offset': 18},
                   {'op': 'ldarg.1', 'value': None, 'offset': 19},
                   {'op': 'stfld', 'value': '.<>c__AnonStorey0::value', 'offset': 20},
                   {'op': 'ldarg.0', 'value': None, 'offset': 25},
                   {'op': 'ldloc.0', 'value': None, 'offset': 26},
                   {'op': 'ldfld', 'value': '.<>c__AnonStorey0::value', 'offset': 27},
                   {'op': 'stfld', 'value': 'Brix.Game.AI.ProjectileWeapon::AmmoCount', 'offset': 32},
                   {'op': 'ldarg.0', 'value': None, 'offset': 37},
                   {'op': 'call',
                    'value': 'UnityEngine.Component::GetComponent',
                    'offset': 38,
                    'signature': '3001001e00'},
                   {'op': 'stloc.1', 'value': None, 'offset': 43},
                   {'op': 'ldloc.1', 'value': None, 'offset': 44},
                   {'op': 'ldnull', 'value': None, 'offset': 45},
                   {'op': 'call',
                    'value': 'UnityEngine.Object::op_Inequality',
                    'offset': 46,
                    'signature': '000202128091128091'},
                   {'op': 'brfalse', 'value': 79, 'offset': 51},
                   {'op': 'ldloc.1', 'value': None, 'offset': 56},
                   {'op': 'callvirt',
                    'value': 'Brix.Network.NetworkGameComponent::get_ParentRecepteur',
                    'offset': 57,
                    'signature': '200012ad08'},
                   {'op': 'ldloc.0', 'value': None, 'offset': 62},
                   {'op': 'ldftn',
                    'value': '.<>c__AnonStorey0::<>m__0',
                    'offset': 63,
                    'signature': '2001011298a0',
                    'target_rva': 655584},
                   {'op': 'newobj', 'value': 'System.Action`1::.ctor', 'offset': 69},
                   {'op': 'call',
                    'value': 'Brix.Utils.Factories.GameObjectExtender::WithComponent',
                    'offset': 74,
                    'signature': '100102011280ad15128179011e00'},
                   {'op': 'ret', 'value': None, 'offset': 79}],
 'parent_callback': [{'op': 'ldarg.1', 'value': None, 'offset': 1},
                     {'op': 'ldarg.0', 'value': None, 'offset': 2},
                     {'op': 'ldfld', 'value': '.<>c__AnonStorey0::value', 'offset': 3},
                     {'op': 'callvirt',
                      'value': '.CharacterState::set_AmmoCount',
                      'offset': 8,
                      'signature': '20010108'},
                     {'op': 'ret', 'value': None, 'offset': 13}],
 'character_setter': [{'op': 'ldarg.0', 'value': None, 'offset': 1},
                      {'op': 'ldarg.1', 'value': None, 'offset': 2},
                      {'op': 'call',
                       'value': '.CharacterState::set_NetworkammoCount',
                       'offset': 3,
                       'signature': '20010108'},
                      {'op': 'ldarg.0', 'value': None, 'offset': 8},
                      {'op': 'dup', 'value': None, 'offset': 9},
                      {'op': 'ldfld', 'value': '.CharacterState::updateId', 'offset': 10},
                      {'op': 'ldc.i4.1', 'value': None, 'offset': 15},
                      {'op': 'add', 'value': None, 'offset': 16},
                      {'op': 'call',
                       'value': '.CharacterState::set_NetworkupdateId',
                       'offset': 17,
                       'signature': '20010108'},
                      {'op': 'ret', 'value': None, 'offset': 22}],
 'character_getter': [{'op': 'ldarg.0', 'value': None, 'offset': 1},
                      {'op': 'ldfld', 'value': '.CharacterState::ammoCount', 'offset': 2},
                      {'op': 'ret', 'value': None, 'offset': 7}]}

class ProjectileAmmoTests(unittest.TestCase):
 def rows(self,name):return copy.deepcopy(ROWS[name])
 def target_index(self):return next(i for i,x in enumerate(ROWS['weapon_setter']) if x['op']=='ldftn')
 def reject(self,name,index,key,value):
  rows=self.rows(name);rows[index][key]=value
  with self.assertRaises(ValueError):getattr(reader,name)(rows)
 def test_selected_callback_anchored_to_weapon_target(self):
  facts=reader.weapon_setter(self.rows('weapon_setter'));self.assertEqual(facts['parent_callback_target'],{'flat_metadata_name':'.<>c__AnonStorey0::<>m__0','rva':655584,'signature':'2001011298a0'});self.assertTrue(facts['callback_body_verified_in_same_report'])
 def test_ambiguous_name_cannot_select_different_rva(self):self.reject('weapon_setter',self.target_index(),'target_rva',655585)
 def test_missing_target_anchor_rejects(self):
  rows=self.rows('weapon_setter');del rows[self.target_index()]['target_rva']
  with self.assertRaises(ValueError):reader.weapon_setter(rows)
 def test_callback_signature_cannot_change(self):self.reject('weapon_setter',self.target_index(),'signature','2001011281d9')
 def test_bool_target_rva_rejects(self):self.reject('weapon_setter',self.target_index(),'target_rva',True)
 def test_selector_requires_both_expected_signature_and_rva(self):self.assertEqual(reader.SELECTORS[reader.CALLBACK],{'signature':'2001011298a0','rva':655584})
 def test_callback_only_forwards_requested_value(self):
  facts=reader.parent_callback(self.rows('parent_callback'));self.assertFalse(facts['delegate_executed']);self.assertFalse(facts['resource_inventory_mutation_in_this_body']);self.assertIn('captured requested value',facts['operation'])
 def test_callback_cannot_forward_other_field(self):self.reject('parent_callback',2,'value','.<>c__AnonStorey0::Power')
 def test_callback_cannot_write_health(self):self.reject('parent_callback',3,'value','.CharacterState::set_Health')
 def test_state_setter_preserves_read_after_network_ammo(self):
  facts=reader.character_setter(self.rows('character_setter'));self.assertEqual(facts['ordered_operations'],['set_NetworkammoCount(requested value)','read current updateId after the ammo setter call','set_NetworkupdateId(read updateId + 1)']);self.assertFalse(facts['network_setter_internals_verified']);self.assertFalse(facts['physical_arrow_or_quiver_transfer_verified'])
 def test_update_increment_cannot_be_removed(self):self.reject('character_setter',6,'op','ldc.i4.0')
 def test_network_setter_call_overloads_checked(self):
  for index in [2,8]:self.reject('character_setter',index,'signature','2001010c')
 def test_getter_exposes_field_without_runtime_value(self):
  facts=reader.character_getter(self.rows('character_getter'));self.assertEqual(facts['source_field'],'CharacterState.ammoCount');self.assertIsNone(facts['runtime_value'])
 def test_extra_resource_mutation_rejected(self):
  for name in ROWS:
   rows=self.rows(name);rows.append({'op':'call','value':'Other::ConsumeInventory'})
   with self.subTest(name=name),self.assertRaises(ValueError):getattr(reader,name)(rows)
 def test_no_input_or_shared_fact_mutation(self):
  for name in ROWS:
   rows=self.rows(name);before=copy.deepcopy(rows);getattr(reader,name)(rows);self.assertEqual(rows,before)
  value=reader.weapon_setter(self.rows('weapon_setter'));value['parent_callback_target']['rva']=1;self.assertEqual(reader.weapon_setter(self.rows('weapon_setter'))['parent_callback_target']['rva'],655584)
if __name__=='__main__':unittest.main()
