import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_damage_rules as reader
D=reader.D;T=reader.T
def rows(pairs):return [dict(op=op,value=value,offset=n*3) for n,(op,value) in enumerate(pairs)]
def resistance_rows():
    result=rows([('ldarg.2',None),('switch',None),('br',None)])
    for field in ('_meleeResistance','_piercingResistance','_magicResistance','_explosiveResistance','_siegeResistance'):
        for op,value in [('ldarg.1',None),('ldc.r4',1.0),('ldarg.0',None),('ldfld',D+'::'+field),('sub',None),('mul',None),('ret',None)]:result.append({'op':op,'value':value,'offset':len(result)*3})
    result+=rows([('ldarg.1',None),('ret',None)])
    for i,row in enumerate(result):row['offset']=i*3
    result[1]['value']=[result[i]['offset'] for i in (3,10,24,38,17,31)];result[2]['value']=result[38]['offset']
    return result

def regeneration_rows():
    result=rows([('ldarg.0',None),('call',D+'::get_RegenPerSecond'),('ldc.r4',0.0),('beq',None),('ldarg.0',None),('ldfld',D+'::_lastRegenTick'),('callvirt',T+'::get_Delta'),('ldc.r4',1.0),('blt.un',None),('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('ldc.r4',0.0),('bge.un',None),('ldarg.0',None),('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('neg',None),('ldnull',None),('callvirt',D+'::ApplyDamage'),('br',None),('ldarg.0',None),('ldfld',D+'::_lastDamageTimestamp'),('callvirt',T+'::get_Delta'),('ldarg.0',None),('ldfld',D+'::_delayBeforeRegenPops'),('ble.un',None),('ldarg.0',None),('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('callvirt',D+'::Heal'),('ldarg.0',None),('ldfld',D+'::_lastRegenTick'),('callvirt',T+'::Reset'),('ret',None)])
    for src,target in {3:33,8:33,12:20,19:30,25:30}.items():result[src]['value']=result[target]['offset']
    return result

def hp_rows():
    result=rows([('ldarg.0',None),('ldfld',D+'::_hp'),('stloc.0',None),('ldarg.1',None),('ldc.r4',0.0),('ldarg.0',None),('call',D+'::get_MaxHP'),('call','UnityEngine.Mathf::Clamp'),('stloc.1',None),('ldloc.1',None),('ldloc.0',None),('beq',None),('ldarg.0',None),('ldloc.1',None),('call',D+'::set_Network_hp'),('ret',None)])
    result[11]['value']=result[15]['offset'];return result
class DamageRuleTests(unittest.TestCase):
    def test_exact_typed_resistance_mapping(self):
        result=reader.resistances(resistance_rows());self.assertEqual(result['resistance_fields_by_type_id'][2],'_explosiveResistance');self.assertEqual(result['resistance_fields_by_type_id'][4],'_magicResistance');self.assertFalse(result['runtime_damage_observed'])
    def test_swapped_magic_and_explosive_rejected(self):
        data=resistance_rows();data[1]['value'][2],data[1]['value'][4]=data[1]['value'][4],data[1]['value'][2]
        with self.assertRaises(ValueError):reader.resistances(data)
    def test_default_not_resisted(self):
        result=reader.resistances(resistance_rows());self.assertIn('unchanged',result['suicide_absolute_and_unmatched_type'])
    def test_suicide_cannot_map_to_melee(self):
        data=resistance_rows();data[1]['value'][3]=data[1]['value'][0]
        with self.assertRaises(ValueError):reader.resistances(data)
    def test_add_instead_of_one_minus_rejected(self):
        data=resistance_rows();data[7]['op']='add'
        with self.assertRaises(ValueError):reader.resistances(data)
    def test_regeneration_uses_own_rate_and_no_catchup(self):
        result=reader.regen_tick(regeneration_rows());self.assertEqual(result['minimum_regen_timestamp_delta'],1.0);self.assertFalse(result['catch_up_loop']);self.assertFalse(result['uses_external_regenerator_in_this_method'])
    def test_regeneration_delay_is_strict(self):
        result=reader.regen_tick(regeneration_rows());self.assertIn(' > ',result['positive_heal_delay_comparison'])
    def test_changed_delay_equality_rejected(self):
        data=regeneration_rows();data[25]['op']='blt.un'
        with self.assertRaises(ValueError):reader.regen_tick(data)
    def test_branch_bypassing_delay_rejected(self):
        data=regeneration_rows();data[12]['value']=data[26]['offset']
        with self.assertRaises(ValueError):reader.regen_tick(data)
    def test_negative_regeneration_is_damage(self):self.assertIn('ApplyDamage(-',reader.regen_tick(regeneration_rows())['negative_regen_action'])
    def test_current_hp_clamps_to_zero_and_max(self):self.assertEqual(reader.current_hp(hp_rows())['hp_assignment'],'clamp(requested_hp, 0, MaxHP)')
    def test_current_hp_does_not_floor_at_one(self):
        data=hp_rows();data[4]['value']=1.0
        with self.assertRaises(ValueError):reader.current_hp(data)
    def test_timestamp_is_game_time(self):
        data=rows([('call','UnityEngine.Time::get_time'),('ldarg.0',None),('call',T+'::get_Timestamp'),('sub',None),('ret',None)])
        self.assertFalse(reader.timestamp_delta(data)['wall_clock']);data[0]['value']='UnityEngine.Time::get_realtimeSinceStartup'
        with self.assertRaises(ValueError):reader.timestamp_delta(data)
    def test_heal_requests_addition_and_resets_timestamp(self):
        data=rows([('ldarg.0',None),('ldfld',D+'::_lastHealTimestamp'),('callvirt',T+'::Reset'),('ldarg.0',None),('dup',None),('call',D+'::get_CurrentHP'),('ldarg.1',None),('add',None),('call',D+'::set_CurrentHP'),('ret',None)])
        self.assertTrue(reader.heal(data)['resets_last_heal_timestamp']);data[7]['op']='sub'
        with self.assertRaises(ValueError):reader.heal(data)
    def test_own_regen_getter_does_not_substitute_effective(self):
        data=rows([('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('ret',None)])
        self.assertEqual(reader.regen_getter(data)['source'],'_regenPerSecond')
    def test_reset_timestamp_source_and_age(self):
        data=rows([('ldarg.0',None),('ldc.r4',0.0),('stfld',T+'::_age'),('ldarg.0',None),('call','UnityEngine.Time::get_time'),('stfld',T+'::_dateOfBirthAccordingToLocalTime'),('ret',None)])
        self.assertEqual(reader.timestamp_reset(data)['sets_age'],0.0);data[4]['value']='Other::Clock'
        with self.assertRaises(ValueError):reader.timestamp_reset(data)
if __name__=='__main__':unittest.main()
