import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_projectile_parameters as reader
# Frozen numeric/token fixtures from the checked installed metadata; no installation required by tests.
ROWS = {'flatten': [{'op': 'ldarga.s', 'value': 0, 'offset': 1},
             {'op': 'ldfld', 'value': 'UnityEngine.Vector3::x', 'offset': 3},
             {'op': 'ldc.r4', 'value': 0.0, 'offset': 8},
             {'op': 'ldarga.s', 'value': 0, 'offset': 13},
             {'op': 'ldfld', 'value': 'UnityEngine.Vector3::z', 'offset': 15},
             {'op': 'newobj', 'value': 'UnityEngine.Vector3::.ctor', 'offset': 20},
             {'op': 'ret', 'value': None, 'offset': 25}],
 'far_enough': [{'op': 'ldarg.1', 'value': None, 'offset': 12},
                {'op': 'ldarg.0', 'value': None, 'offset': 13},
                {'op': 'call', 'value': 'UnityEngine.Component::get_transform', 'offset': 14},
                {'op': 'callvirt', 'value': 'UnityEngine.Transform::get_position', 'offset': 19},
                {'op': 'call', 'value': 'UnityEngine.Vector3::op_Subtraction', 'offset': 24},
                {'op': 'stloc.0', 'value': None, 'offset': 29},
                {'op': 'ldloca.s', 'value': 0, 'offset': 30},
                {'op': 'call', 'value': 'UnityEngine.Vector3::get_sqrMagnitude', 'offset': 32},
                {'op': 'ldarg.0', 'value': None, 'offset': 37},
                {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::MinRange', 'offset': 38},
                {'op': 'ldarg.0', 'value': None, 'offset': 43},
                {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::MinRange', 'offset': 44},
                {'op': 'mul', 'value': None, 'offset': 49},
                {'op': 'clt.un', 'value': None, 'offset': 50},
                {'op': 'ldc.i4.0', 'value': None, 'offset': 52},
                {'op': 'ceq', 'value': None, 'offset': 53},
                {'op': 'ret', 'value': None, 'offset': 55}],
 'shoot_range': [{'op': 'ldarg.0', 'value': None, 'offset': 12},
                 {'op': 'call', 'value': 'UnityEngine.Component::get_transform', 'offset': 13},
                 {'op': 'callvirt', 'value': 'UnityEngine.Transform::get_position', 'offset': 18},
                 {'op': 'ldarg.1', 'value': None, 'offset': 23},
                 {'op': 'call', 'value': 'UnityEngine.Vector3::op_Subtraction', 'offset': 24},
                 {'op': 'stloc.0', 'value': None, 'offset': 29},
                 {'op': 'ldloc.0', 'value': None, 'offset': 30},
                 {'op': 'call',
                  'value': 'Brix.Utils.Locomotion.Vector3LocoExtension::Flatten',
                  'offset': 31,
                  'signature': '0001118095118095'},
                 {'op': 'stloc.2', 'value': None, 'offset': 36},
                 {'op': 'ldloca.s', 'value': 2, 'offset': 37},
                 {'op': 'call', 'value': 'UnityEngine.Vector3::get_magnitude', 'offset': 39},
                 {'op': 'stloc.1', 'value': None, 'offset': 44},
                 {'op': 'ldloc.1', 'value': None, 'offset': 45},
                 {'op': 'ldarg.0', 'value': None, 'offset': 46},
                 {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::MinRange', 'offset': 47},
                 {'op': 'blt.un', 'value': 71, 'offset': 52},
                 {'op': 'ldloc.1', 'value': None, 'offset': 57},
                 {'op': 'ldarg.0', 'value': None, 'offset': 58},
                 {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::MaxRange', 'offset': 59},
                 {'op': 'cgt.un', 'value': None, 'offset': 64},
                 {'op': 'ldc.i4.0', 'value': None, 'offset': 66},
                 {'op': 'ceq', 'value': None, 'offset': 67},
                 {'op': 'br.s', 'value': 72, 'offset': 69},
                 {'op': 'ldc.i4.0', 'value': None, 'offset': 71},
                 {'op': 'ret', 'value': None, 'offset': 72}],
 'spend_stamina': [{'op': 'ldarg.1', 'value': None, 'offset': 12},
                   {'op': 'callvirt', 'value': 'UnityEngine.GameObject::GetComponent', 'offset': 13},
                   {'op': 'stloc.0', 'value': None, 'offset': 18},
                   {'op': 'ldloc.0', 'value': None, 'offset': 19},
                   {'op': 'call', 'value': 'UnityEngine.Object::op_Implicit', 'offset': 20},
                   {'op': 'brfalse', 'value': 50, 'offset': 25},
                   {'op': 'ldloc.0', 'value': None, 'offset': 30},
                   {'op': 'dup', 'value': None, 'offset': 31},
                   {'op': 'callvirt',
                    'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::get_CurrentStamina',
                    'offset': 32},
                   {'op': 'ldarg.0', 'value': None, 'offset': 37},
                   {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::StaminaCost', 'offset': 38},
                   {'op': 'conv.r4', 'value': None, 'offset': 43},
                   {'op': 'sub', 'value': None, 'offset': 44},
                   {'op': 'callvirt',
                    'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::set_CurrentStamina',
                    'offset': 45},
                   {'op': 'ret', 'value': None, 'offset': 50}],
 'stamina_setter': [{'op': 'ldarg.1', 'value': None, 'offset': 12},
                    {'op': 'ldarg.0', 'value': None, 'offset': 13},
                    {'op': 'ldfld',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::_stamina',
                     'offset': 14},
                    {'op': 'ble.un', 'value': 69, 'offset': 19},
                    {'op': 'ldarg.0', 'value': None, 'offset': 24},
                    {'op': 'ldarg.1', 'value': None, 'offset': 25},
                    {'op': 'ldarg.0', 'value': None, 'offset': 26},
                    {'op': 'call',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::get_MaxStamina',
                     'offset': 27},
                    {'op': 'call', 'value': 'UnityEngine.Mathf::Min', 'offset': 32},
                    {'op': 'call',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::set_Network_stamina',
                     'offset': 37},
                    {'op': 'ldarg.0', 'value': None, 'offset': 42},
                    {'op': 'ldfld',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::_lastStaminaHealing',
                     'offset': 43},
                    {'op': 'brfalse', 'value': 64, 'offset': 48},
                    {'op': 'ldarg.0', 'value': None, 'offset': 53},
                    {'op': 'ldfld',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::_lastStaminaHealing',
                     'offset': 54},
                    {'op': 'callvirt', 'value': '.SerializableTimestamp::Reset', 'offset': 59},
                    {'op': 'br', 'value': 120, 'offset': 64},
                    {'op': 'ldarg.1', 'value': None, 'offset': 69},
                    {'op': 'ldarg.0', 'value': None, 'offset': 70},
                    {'op': 'ldfld',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::_stamina',
                     'offset': 71},
                    {'op': 'bge.un', 'value': 120, 'offset': 76},
                    {'op': 'ldarg.0', 'value': None, 'offset': 81},
                    {'op': 'ldarg.1', 'value': None, 'offset': 82},
                    {'op': 'ldc.r4', 'value': 0.0, 'offset': 83},
                    {'op': 'call', 'value': 'UnityEngine.Mathf::Max', 'offset': 88},
                    {'op': 'call',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::set_Network_stamina',
                     'offset': 93},
                    {'op': 'ldarg.0', 'value': None, 'offset': 98},
                    {'op': 'ldfld',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::_lastStaminaLostTimestamp',
                     'offset': 99},
                    {'op': 'brfalse', 'value': 120, 'offset': 104},
                    {'op': 'ldarg.0', 'value': None, 'offset': 109},
                    {'op': 'ldfld',
                     'value': 'Brix.Game.AI.Damage.BricktronDamageReceiver::_lastStaminaLostTimestamp',
                     'offset': 110},
                    {'op': 'callvirt', 'value': '.SerializableTimestamp::Reset', 'offset': 115},
                    {'op': 'ret', 'value': None, 'offset': 120}]}
class ProjectileParameterTests(unittest.TestCase):
 def rows(self,name):return copy.deepcopy(ROWS[name])
 def reject(self,name,index,field,value):
  rows=self.rows(name);rows[index][field]=value
  with self.assertRaises(ValueError):getattr(reader,name)(rows)
 def test_horizontal_range_and_both_boundaries(self):
  facts=reader.shoot_range(self.rows('shoot_range'));self.assertEqual(facts['finite_values_predicate'],'MinRange <= horizontal_xz_distance <= MaxRange');self.assertTrue(facts['both_boundaries_included']);self.assertTrue(facts['height_ignored_in_this_gate']);self.assertFalse(facts['runtime_hit_or_weapon_activation_observed'])
 def test_separate_3d_gate_does_not_add_maximum(self):
  facts=reader.far_enough(self.rows('far_enough'));self.assertEqual(facts['finite_values_predicate'],'squared_3D_distance >= MinRange * MinRange');self.assertFalse(facts['maximum_checked_here'])
 def test_flatten_is_exact_checked_projection(self):self.assertEqual(reader.flatten(self.rows('flatten'))['mapping'],'(x, y, z) -> (x, 0, z)')
 def test_vertical_component_cannot_be_reintroduced(self):self.reject('flatten',2,'value',1.0)
 def test_swapped_projection_axis_rejected(self):self.reject('flatten',4,'value','UnityEngine.Vector3::y')
 def test_ambiguous_overload_cannot_supply_projection(self):self.reject('shoot_range',7,'signature','00021180951180950c')
 def test_missing_call_signature_rejects(self):
  rows=self.rows('shoot_range');rows[7].pop('signature')
  with self.assertRaisesRegex(ValueError,'overload'):reader.shoot_range(rows)
 def test_minimum_branch_cannot_enter_success(self):self.reject('shoot_range',15,'value',ROWS['shoot_range'][20]['offset'])
 def test_range_boundaries_cannot_be_swapped(self):self.reject('shoot_range',18,'value',reader.W+'::MinRange')
 def test_maximum_comparison_cannot_be_inverted(self):self.reject('shoot_range',19,'op','clt.un')
 def test_distance_square_cannot_be_silently_removed(self):self.reject('far_enough',7,'value','UnityEngine.Vector3::get_magnitude')
 def test_spend_forwards_one_subtraction_but_not_shot_count(self):
  facts=reader.spend_stamina(self.rows('spend_stamina'));self.assertEqual(facts['setter_argument'],'CurrentStamina - float(StaminaCost)');self.assertEqual(facts['charge_count_per_method_call'],1);self.assertIsNone(facts['calls_per_successful_shot'])
 def test_subtraction_cannot_turn_into_addition(self):self.reject('spend_stamina',12,'op','add')
 def test_missing_receiver_cannot_fall_into_setter(self):self.reject('spend_stamina',5,'value',ROWS['spend_stamina'][6]['offset'])
 def test_stamina_source_cannot_be_health(self):self.reject('spend_stamina',8,'value',reader.D+'::get_CurrentHealth')
 def test_setter_bounds_and_timestamps_remain_request_branches(self):
  facts=reader.stamina_setter(self.rows('stamina_setter'));self.assertEqual(facts['finite_increase_setter_argument'],'min(request, MaxStamina)');self.assertEqual(facts['finite_decrease_setter_argument'],'max(request, 0)');self.assertEqual(facts['decrease_resets_existing_timestamp'],'_lastStaminaLostTimestamp');self.assertTrue(facts['equal_finite_request_does_nothing']);self.assertTrue(facts['network_setter_internals_not_interpreted'])
 def test_decrease_cannot_reset_healing_timestamp(self):self.reject('stamina_setter',30,'value',reader.D+'::_lastStaminaHealing')
 def test_upper_clamp_cannot_be_reversed(self):self.reject('stamina_setter',8,'value','UnityEngine.Mathf::Max')
 def test_zero_floor_cannot_be_negative(self):self.reject('stamina_setter',23,'value',-1.0)
 def test_branch_cannot_bypass_decrease_comparison(self):self.reject('stamina_setter',3,'value',ROWS['stamina_setter'][21]['offset'])
 def test_injected_mutation_rejects_every_closed_flow(self):
  for name in ROWS:
   rows=self.rows(name);rows.insert(0,{'op':'call','value':'Unexpected::Mutate','offset':-1})
   with self.subTest(name=name),self.assertRaises(ValueError):getattr(reader,name)(rows)
if __name__=='__main__':unittest.main()
