import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_projectile_rules as reader
W=reader.WEAPON
def rows(pairs):return [dict(op=op,value=value,offset=n*3) for n,(op,value) in enumerate(pairs)]
def ammo():return rows([('ldarg.0',None),('call',W+'::get_AmmoCountGetter'),('ldc.i4.0',None),('cgt',None),('ret',None)])
def stamina():return rows([('ldarg.1',None),('callvirt','UnityEngine.Component::GetComponent'),('callvirt','Brix.Game.AI.Damage.BricktronDamageReceiver::get_CurrentStamina'),('ldarg.0',None),('ldfld',W+'::StaminaCost'),('conv.r4',None),('clt.un',None),('ldc.i4.0',None),('ceq',None),('ret',None)])
def throwable():return rows([('ldarg.1',None),('ldfld','Brix.Game.AI.Labor::navigation'),('ldfld','Brix.Game.AI.Navigation::Locomotion'),('callvirt','Brix.Game.AI.Locomotion4::get_Common'),('ldfld','Brix.Game.Locomotion.Common::Grabbing'),('ldfld','Brix.Game.Locomotion.Grabbing::GrabbedTarget'),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('ret',None)])
def availability():
    data=rows([('ldarg.0',None),('call',W+'::HasAmmo'),('brtrue',None),('ldarg.0',None),('ldarg.1',None),('call',W+'::HasThrowableUnit'),('brfalse',None),('ldarg.0',None),('ldarg.1',None),('call',W+'::HasEnoughStamina'),('br.s',None),('ldc.i4.0',None),('stloc.0',None),('ldloc.0',None),('ret',None)])
    for index,target in [(2,7),(6,11),(10,12)]:data[index]['value']=data[target]['offset']
    return data
class ProjectileRuleTests(unittest.TestCase):
    def test_getter_is_plain_field(self):
        result=reader.ammo_getter(rows([('ldarg.0',None),('ldfld',W+'::AmmoCount'),('ret',None)]));self.assertFalse(result['runtime_count_observed'])
    def test_zero_is_not_positive_ammo(self):self.assertFalse(reader.has_ammo(ammo())['zero_counts_as_ammo'])
    def test_other_getter_rejected(self):
        data=ammo();data[1]['value']='Other::Count'
        with self.assertRaises(ValueError):reader.has_ammo(data)
    def test_zero_threshold_change_rejected(self):
        data=ammo();data[2]['op']='ldc.i4.1'
        with self.assertRaises(ValueError):reader.has_ammo(data)
    def test_stamina_unordered_is_rejected(self):self.assertTrue(reader.has_stamina(stamina())['unordered_comparison_is_rejected'])
    def test_wrong_stamina_cost_rejected(self):
        data=stamina();data[4]['value']=W+'::Power'
        with self.assertRaises(ValueError):reader.has_stamina(data)
    def test_other_comparison_rejected(self):
        data=stamina();data[6]['op']='cgt'
        with self.assertRaises(ValueError):reader.has_stamina(data)
    def test_throwable_is_presence_only(self):self.assertFalse(reader.has_throwable(throwable())['successful_throw_is_proved'])
    def test_throwable_equality_rejected(self):
        data=throwable();data[-2]['value']='UnityEngine.Object::op_Equality'
        with self.assertRaises(ValueError):reader.has_throwable(data)
    def test_predicate_has_stamina_after_both_alternatives(self):
        result=reader.availability(availability());self.assertEqual(result['predicate'],'(HasAmmo OR HasThrowableUnit) AND HasEnoughStamina');self.assertIsNone(result['runtime_weapon_enabled']);self.assertFalse(result['range_checked_in_this_method'])
    def test_alternative_cannot_skip_stamina(self):
        data=availability();data[2]['value']=data[12]['offset']
        with self.assertRaises(ValueError):reader.availability(data)
    def test_negative_branch_cannot_accept(self):
        data=availability();data[6]['value']=data[7]['offset']
        with self.assertRaises(ValueError):reader.availability(data)
    def test_wrong_second_condition_rejected(self):
        data=availability();data[9]['value']=W+'::HasAmmo'
        with self.assertRaises(ValueError):reader.availability(data)
    def test_missing_offset_rejected(self):
        data=availability();del data[2]['offset']
        with self.assertRaises(ValueError):reader.availability(data)
if __name__=='__main__':unittest.main()
