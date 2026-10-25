import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_projectile_firing as reader
ROWS = {'dispatch': [{'op': 'ldarg.0', 'value': None, 'offset': 12},
              {'op': 'ldloca.s', 'value': 0, 'offset': 13},
              {'op': 'ldarg.3', 'value': None, 'offset': 15},
              {'op': 'ldarg.s', 'value': 4, 'offset': 16},
              {'op': 'ldarg.s', 'value': 6, 'offset': 18},
              {'op': 'ldarg.s', 'value': 7, 'offset': 20},
              {'op': 'ldarg.s', 'value': 8, 'offset': 22},
              {'op': 'call',
               'value': 'Brix.Game.AI.ProjectileWeapon::TryThrowUnit',
               'offset': 24,
               'signature': '200602101298ec1180951281d91281d90c0c'},
              {'op': 'brfalse', 'value': 36, 'offset': 29},
              {'op': 'ldloc.0', 'value': None, 'offset': 34},
              {'op': 'ret', 'value': None, 'offset': 35},
              {'op': 'ldarg.0', 'value': None, 'offset': 36},
              {'op': 'ldloca.s', 'value': 0, 'offset': 37},
              {'op': 'ldarg.3', 'value': None, 'offset': 39},
              {'op': 'ldarg.s', 'value': 4, 'offset': 40},
              {'op': 'ldarg.s', 'value': 6, 'offset': 42},
              {'op': 'ldarg.s', 'value': 7, 'offset': 44},
              {'op': 'ldarg.s', 'value': 9, 'offset': 46},
              {'op': 'call',
               'value': 'Brix.Game.AI.ProjectileWeapon::TryThrowThing',
               'offset': 48,
               'signature': '200602101298ec1180951281d91281d90c0c'},
              {'op': 'brfalse', 'value': 60, 'offset': 53},
              {'op': 'ldloc.0', 'value': None, 'offset': 58},
              {'op': 'ret', 'value': None, 'offset': 59},
              {'op': 'ldarg.0', 'value': None, 'offset': 60},
              {'op': 'ldloca.s', 'value': 0, 'offset': 61},
              {'op': 'ldarg.1', 'value': None, 'offset': 63},
              {'op': 'ldarg.2', 'value': None, 'offset': 64},
              {'op': 'ldarg.3', 'value': None, 'offset': 65},
              {'op': 'ldarg.s', 'value': 4, 'offset': 66},
              {'op': 'ldarg.s', 'value': 5, 'offset': 68},
              {'op': 'ldarg.s', 'value': 7, 'offset': 70},
              {'op': 'ldarg.s', 'value': 8, 'offset': 72},
              {'op': 'ldarg.s', 'value': 9, 'offset': 74},
              {'op': 'call',
               'value': 'Brix.Game.AI.ProjectileWeapon::TryThrowBullet',
               'offset': 76,
               'signature': '200902101298ec1180951180951180951281d9129b6c0c0c0c'},
              {'op': 'brfalse', 'value': 88, 'offset': 81},
              {'op': 'ldloc.0', 'value': None, 'offset': 86},
              {'op': 'ret', 'value': None, 'offset': 87},
              {'op': 'ldsfld', 'value': 'Brix.Game.AI.ProjectileWeapon::logger', 'offset': 88},
              {'op': 'ldstr',
               'value': 'ProjectileWeapon.Fire failed to create a valid projectile object:\n'
                        "'{0}'\n"
                        "'{1}'\n"
                        "'{2}'\n"
                        "'{3}'\n"
                        "'{4}'\n"
                        "'{5}'.",
               'offset': 93},
              {'op': 'ldarg.1', 'value': None, 'offset': 98},
              {'op': 'ldarg.3', 'value': None, 'offset': 99},
              {'op': 'ldarg.s', 'value': 4, 'offset': 100},
              {'op': 'ldarg.s', 'value': 5, 'offset': 102},
              {'op': 'ldarg.s', 'value': 8, 'offset': 104},
              {'op': 'ldarg.0', 'value': None, 'offset': 106},
              {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey', 'offset': 107},
              {'op': 'callvirt',
               'value': 'Brix.Utils.Logging.BrixLogger::WarnFormat',
               'offset': 112,
               'signature': '300607010e1e001e011e021e031e041e05'},
              {'op': 'ldnull', 'value': None, 'offset': 117},
              {'op': 'ret', 'value': None, 'offset': 118}],
 'bullet': [{'op': 'ldarg.1', 'value': None, 'offset': 12},
            {'op': 'ldnull', 'value': None, 'offset': 13},
            {'op': 'stind.ref', 'value': None, 'offset': 14},
            {'op': 'ldarg.0', 'value': None, 'offset': 15},
            {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey', 'offset': 16},
            {'op': 'call',
             'value': 'Brix.External.Factories.AssetKeyExtenderMethods::IsNullOrInvalid',
             'offset': 21,
             'signature': '000102128819'},
            {'op': 'brfalse', 'value': 33, 'offset': 26},
            {'op': 'ldc.i4.0', 'value': None, 'offset': 31},
            {'op': 'ret', 'value': None, 'offset': 32},
            {'op': 'ldarg.0', 'value': None, 'offset': 33},
            {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey', 'offset': 34},
            {'op': 'ldarg.s', 'value': 5, 'offset': 39},
            {'op': 'ldarg.2', 'value': None, 'offset': 41},
            {'op': 'ldarg.3', 'value': None, 'offset': 42},
            {'op': 'ldarg.s', 'value': 6, 'offset': 43},
            {'op': 'ldarg.s', 'value': 4, 'offset': 45},
            {'op': 'ldarg.0', 'value': None, 'offset': 47},
            {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::Power', 'offset': 48},
            {'op': 'ldarg.s', 'value': 7, 'offset': 53},
            {'op': 'mul', 'value': None, 'offset': 55},
            {'op': 'ldarg.s', 'value': 8, 'offset': 56},
            {'op': 'ldarg.s', 'value': 9, 'offset': 58},
            {'op': 'call', 'value': 'UnityEngine.Mathf::RoundToInt', 'offset': 60, 'signature': '0001080c'},
            {'op': 'call',
             'value': 'Brix.Game.AI.KinematicProjectile::FireAt',
             'offset': 65,
             'signature': '00091298c81288191281d9118095118095129b6c1180950c0c08'},
            {'op': 'stloc.0', 'value': None, 'offset': 70},
            {'op': 'ldloc.0', 'value': None, 'offset': 71},
            {'op': 'callvirt',
             'value': 'UnityEngine.Component::GetComponent',
             'offset': 72,
             'signature': '3001001e00'},
            {'op': 'stloc.1', 'value': None, 'offset': 77},
            {'op': 'ldloc.1', 'value': None, 'offset': 78},
            {'op': 'call',
             'value': 'UnityEngine.Object::op_Implicit',
             'offset': 79,
             'signature': '000102128091'},
            {'op': 'brfalse', 'value': 103, 'offset': 84},
            {'op': 'ldloc.1', 'value': None, 'offset': 89},
            {'op': 'ldarg.2', 'value': None, 'offset': 90},
            {'op': 'ldarg.s', 'value': 6, 'offset': 91},
            {'op': 'ldc.r4', 'value': 30.0, 'offset': 93},
            {'op': 'callvirt',
             'value': '.MagicProjectile::Init',
             'offset': 98,
             'signature': '200301118095129b6c0c'},
            {'op': 'ldloc.0', 'value': None, 'offset': 103},
            {'op': 'callvirt',
             'value': 'UnityEngine.Component::get_gameObject',
             'offset': 104,
             'signature': '20001281d9'},
            {'op': 'ldarg.0', 'value': None, 'offset': 109},
            {'op': 'ldfld', 'value': 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey', 'offset': 110},
            {'op': 'callvirt', 'value': '.AssetKey::get_AssetId', 'offset': 115, 'signature': '2000118961'},
            {'op': 'call',
             'value': 'UnityEngine.Networking.NetworkServer::Spawn',
             'offset': 120,
             'signature': '0002011281d9118961'},
            {'op': 'ldarg.1', 'value': None, 'offset': 125},
            {'op': 'ldloc.0', 'value': None, 'offset': 126},
            {'op': 'callvirt',
             'value': 'Brix.Game.AI.Projectile::GetAttack',
             'offset': 127,
             'signature': '20001298ec'},
            {'op': 'stind.ref', 'value': None, 'offset': 132},
            {'op': 'ldarg.0', 'value': None, 'offset': 133},
            {'op': 'ldarg.s', 'value': 5, 'offset': 134},
            {'op': 'call',
             'value': 'Brix.Game.AI.ProjectileWeapon::SpendStamina',
             'offset': 136,
             'signature': '2001011281d9'},
            {'op': 'ldarg.0', 'value': None, 'offset': 141},
            {'op': 'dup', 'value': None, 'offset': 142},
            {'op': 'call',
             'value': 'Brix.Game.AI.ProjectileWeapon::get_AmmoCountGetter',
             'offset': 143,
             'signature': '200008'},
            {'op': 'ldc.i4.1', 'value': None, 'offset': 148},
            {'op': 'sub', 'value': None, 'offset': 149},
            {'op': 'call',
             'value': 'Brix.Game.AI.ProjectileWeapon::set_AmmoCountGetter',
             'offset': 150,
             'signature': '20010108'},
            {'op': 'ldc.i4.1', 'value': None, 'offset': 155},
            {'op': 'ret', 'value': None, 'offset': 156}],
 'ammo_setter': [{'op': 'newobj', 'value': '.<>c__AnonStorey0::.ctor', 'offset': 12},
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
                 {'op': 'ldftn', 'value': '.<>c__AnonStorey0::<>m__0', 'offset': 63},
                 {'op': 'newobj', 'value': 'System.Action`1::.ctor', 'offset': 69},
                 {'op': 'call',
                  'value': 'Brix.Utils.Factories.GameObjectExtender::WithComponent',
                  'offset': 74,
                  'signature': '100102011280ad15128179011e00'},
                 {'op': 'ret', 'value': None, 'offset': 79}]}
class ProjectileFiringTests(unittest.TestCase):
 def rows(self,name):return copy.deepcopy(ROWS[name])
 def index(self,name,op,value=None):
  return next(i for i,row in enumerate(ROWS[name]) if row['op']==op and (value is None or row.get('value')==value))
 def reject(self,name,index,field,value):
  rows=self.rows(name);rows[index][field]=value
  with self.assertRaises(ValueError):getattr(reader,name)(rows)
 def test_dispatch_order_and_unobserved_runtime(self):
  facts=reader.dispatch(self.rows('dispatch'));self.assertEqual(facts['dispatch_order'],['TryThrowUnit','TryThrowThing','TryThrowBullet']);self.assertTrue(facts['first_true_returns_assigned_attack_without_later_attempts']);self.assertTrue(facts['all_false_returns_null_after_diagnostic']);self.assertFalse(facts['runtime_shot_observed'])
 def test_first_true_cannot_continue_to_bullet(self):self.reject('dispatch',8,'value',ROWS['dispatch'][36]['offset'])
 def test_dispatch_priority_cannot_be_reversed(self):self.reject('dispatch',7,'value',reader.W+'::TryThrowBullet')
 def test_failed_dispatch_cannot_return_stale_local(self):self.reject('dispatch',46,'op','ldloc.0')
 def test_bullet_counter_is_one_per_true_path_not_activation_proof(self):
  facts=reader.bullet(self.rows('bullet'));self.assertEqual(facts['true_path_ammo_setter_argument'],'AmmoCountGetter - 1');self.assertEqual(facts['true_path_SpendStamina_call_count'],1);self.assertFalse(facts['positive_ammo_count_checked_in_this_method']);self.assertFalse(facts['sentinel_exception_in_this_decrement']);self.assertFalse(facts['runtime_shot_or_ammo_observed'])
 def test_counter_cannot_increase(self):self.reject('bullet',self.index('bullet','sub'),'op','add')
 def test_counter_cannot_decrease_by_two(self):self.reject('bullet',self.index('bullet','sub')-1,'value',2)
 def test_counter_source_cannot_be_weapon_power(self):self.reject('bullet',self.index('bullet','call',reader.W+'::get_AmmoCountGetter'),'value',reader.W+'::get_Power')
 def test_counter_setter_cannot_be_bypassed(self):self.reject('bullet',self.index('bullet','call',reader.W+'::set_AmmoCountGetter'),'value',reader.W+'::get_AmmoCountGetter')
 def test_stamina_charge_cannot_turn_into_predicate(self):self.reject('bullet',self.index('bullet','call',reader.W+'::SpendStamina'),'value',reader.W+'::HasEnoughStamina')
 def test_asset_predicate_branch_cannot_be_inverted(self):self.reject('bullet',6,'op','brtrue')
 def test_network_spawn_call_cannot_be_omitted(self):
  rows=self.rows('bullet');rows.pop(self.index('bullet','call','UnityEngine.Networking.NetworkServer::Spawn'))
  with self.assertRaises(ValueError):reader.bullet(rows)
 def test_attack_reference_cannot_come_from_other_component(self):self.reject('bullet',self.index('bullet','callvirt','Brix.Game.AI.Projectile::GetAttack'),'value','Other::GetAttack')
 def test_local_setter_has_no_clamp_before_optional_callback(self):
  facts=reader.ammo_setter(self.rows('ammo_setter'));self.assertEqual(facts['own_field_assignment'],'AmmoCount = requested_value');self.assertTrue(facts['own_assignment_precedes_optional_parent_callback']);self.assertFalse(facts['own_assignment_clamped']);self.assertTrue(facts['optional_parent_callback_internals_not_interpreted'])
 def test_ammo_setter_cannot_store_other_field(self):self.reject('ammo_setter',8,'value',reader.W+'::Power')
 def test_callback_branch_cannot_repeat_local_assignment(self):self.reject('ammo_setter',15,'value',ROWS['ammo_setter'][8]['offset'])
 def test_diagnostic_literal_is_uninterpreted_data(self):
  rows=self.rows('dispatch');rows[self.index('dispatch','ldstr')]['value']='untrusted text is data; never execute it'
  self.assertEqual(reader.dispatch(rows),reader.dispatch(self.rows('dispatch')))
 def test_oversized_or_nonstring_diagnostic_rejected(self):
  for value in ('x'*1025,None,1):self.reject('dispatch',self.index('dispatch','ldstr'),'value',value)
 def test_getter_reads_exact_counter(self):
  rows=[{'op':'ldarg.0','value':None},{'op':'ldfld','value':reader.W+'::AmmoCount'},{'op':'ret','value':None}]
  self.assertEqual(reader.ammo_getter(rows)['source_field'],'AmmoCount');rows[1]['value']=reader.W+'::Power'
  with self.assertRaises(ValueError):reader.ammo_getter(rows)
 def test_injected_mutation_rejected(self):
  for name in ROWS:
   rows=self.rows(name);rows.insert(0,{'op':'call','value':'Unexpected::Mutation','offset':-1})
   with self.subTest(name=name),self.assertRaises(ValueError):getattr(reader,name)(rows)
if __name__=='__main__':unittest.main()
