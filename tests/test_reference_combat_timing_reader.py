import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_combat_timing as reader
P=reader.PROF;I=reader.INFO
def rows(pairs):return [dict(op=op,value=value,offset=n) for n,(op,value) in enumerate(pairs)]
def random_rows():
    result=rows([('ldarg.0',None),('ldfld',P+'::AttackCooldown'),('ldarg.0',None),('ldfld',P+'::AttackCooldownRandomness'),('neg',None),('ldarg.0',None),('ldfld',P+'::AttackCooldownRandomness'),('call','UnityEngine.Random::Range'),('add',None),('ret',None)])
    result[7]['signature']='0002080808';return result
def frame_rows():return rows([('ldarg.0',None),('dup',None),('ldfld',I+'::CurrentFrame'),('ldc.i4.1',None),('add',None),('stfld',I+'::CurrentFrame'),('ret',None)])
def wait_rows():return rows([('ldarg.0',None),('callvirt','Brix.Game.AI.Labor::get_Occupation'),('callvirt','Brix.Game.AI.Occupation::get_Profession'),('callvirt',P+'::get_RandomizedAttackCooldown'),('call','Motus.Behavior.Node::WaitForTicks'),('ret',None)])
def strike_rows():return rows([('ldarg.0',None),('call',I+'::get_Locomotion'),('ldarg.0',None),('ldfld',I+'::MeleeTarget'),('callvirt','UnityEngine.GameObject::GetComponent'),('ldarg.0',None),('ldflda',I+'::WantStrikeFrom'),('call','Brix.Engine.XYZ::ToVector3'),('callvirt','Brix.Game.AI.Locomotion4::DoStrike'),('pop',None),('ldarg.0',None),('ldarg.0',None),('ldfld',I+'::CurrentFrame'),('ldarg.0',None),('ldfld',I+'::Attacker'),('callvirt','Brix.Game.AI.Labor::get_Profession'),('callvirt',P+'::get_RandomizedAttackCooldown'),('add',None),('stfld',I+'::NextAttackFrame'),('ret',None)])
def speed_rows():return rows([('ldc.r4',1.0),('ldarg.0',None),('call',P+'::get_CharacterLevel'),('ldc.i4.1',None),('sub',None),('ldc.i4.0',None),('call','UnityEngine.Mathf::Max'),('conv.r4',None),('ldc.r4',0.30000001192092896),('mul',None),('add',None),('ret',None)])
def level_rows():
    return rows([('nop',None),('ldarg.0',None),('callvirt','Brix.Network.NetworkGameComponent::get_AssetKey'),('call','Brix.External.Factories.Factory::Peek'),('callvirt','UnityEngine.GameObject::GetComponent'),('stloc.2',None),('ldarg.0',None),('ldloc.2',None),('ldfld',P+'::AttackCooldown'),('conv.r4',None),('ldarg.0',None),('call',P+'::get_AttackSpeedLevelMultiplier'),('div',None),('call','UnityEngine.Mathf::RoundToInt'),('stfld',P+'::AttackCooldown'),('ret',None)])
class CombatTimingTests(unittest.TestCase):
    def test_random_integer_overload(self):
        result=reader.randomized(random_rows());self.assertEqual(result['random_overload'],'Int32 Range(Int32, Int32)');self.assertIsNone(result['runtime_random_result'])
    def test_random_float_overload_rejected(self):
        data=random_rows();data[7]['signature']='00020c0c0c'
        with self.assertRaises(ValueError):reader.randomized(data)
    def test_random_wrong_jitter_field_rejected(self):
        data=random_rows();data[6]['value']=P+'::Other'
        with self.assertRaises(ValueError):reader.randomized(data)
    def test_frame_counter_is_not_seconds(self):
        result=reader.next_frame(frame_rows());self.assertEqual(result['increment_per_call'],1);self.assertIsNone(result['seconds_per_increment'])
    def test_other_counter_is_rejected(self):
        data=frame_rows();data[5]['value']=I+'::Other'
        with self.assertRaises(ValueError):reader.next_frame(data)
    def test_wait_ticks_proves_unit_only(self):
        result=reader.wait_ticks(wait_rows());self.assertEqual(result['unit'],'behavior_ticks');self.assertIsNone(result['seconds'])
    def test_seconds_wait_is_not_accepted(self):
        data=wait_rows();data[4]['value']='Motus.Behavior.Node::WaitForSeconds'
        with self.assertRaises(ValueError):reader.wait_ticks(data)
    def test_strike_schedules_but_not_proves_damage(self):
        result=reader.strike(strike_rows());self.assertTrue(result['DoStrike_result_discarded']);self.assertFalse(result['actual_hit_observed'])
    def test_wrong_strike_counter_rejected(self):
        data=strike_rows();data[-2]['value']=I+'::NextRangedTargetFrame'
        with self.assertRaises(ValueError):reader.strike(data)
    def test_level_multiplier_exact_factor(self):
        data=speed_rows();self.assertIsNone(reader.speed_multiplier(data)['effective_runtime_level']);data[8]['value']=0.2
        with self.assertRaises(ValueError):reader.speed_multiplier(data)
    def test_level_uses_factory_template(self):
        result=reader.level_cooldown(level_rows());self.assertTrue(result['base_is_factory_template']);self.assertFalse(result['repeated_level_setter_compounds_previous_cooldown'])
    def test_multiply_instead_of_divide_rejected(self):
        data=level_rows();data[-4]['op']='mul'
        with self.assertRaises(ValueError):reader.level_cooldown(data)
    def test_wrong_template_source_rejected(self):
        data=level_rows();data[3]['value']='Other::Peek'
        with self.assertRaises(ValueError):reader.level_cooldown(data)
    def test_branch_into_tail_rejected(self):
        data=level_rows();data[0]={'op':'br','value':data[8]['offset'],'offset':0}
        with self.assertRaises(ValueError):reader.level_cooldown(data)
    def test_switch_into_tail_rejected(self):
        data=level_rows();data[0]={'op':'switch','value':[data[8]['offset']],'offset':0}
        with self.assertRaises(ValueError):reader.level_cooldown(data)
    def test_extra_side_effect_rejected(self):
        for read,fixture in [(reader.randomized,random_rows),(reader.next_frame,frame_rows),(reader.wait_ticks,wait_rows),(reader.strike,strike_rows),(reader.speed_multiplier,speed_rows)]:
            data=fixture();data.insert(0,{'op':'call','value':'Unexpected::Mutation','offset':-1})
            with self.subTest(reader=read.__name__),self.assertRaises(ValueError):read(data)
if __name__=='__main__':unittest.main()

class TypeTokenTests(unittest.TestCase):
    def pe(self,name='TypeDef',rows=None):
        from types import SimpleNamespace as S
        return S(net=S(mdtables=S(**{name:S(rows=['type-row'] if rows is None else rows)})))
    def token(self,table=2,rid=1):
        from types import SimpleNamespace as S
        return S(table=table,rid=rid)
    def test_type_definition_token_resolves(self):
        self.assertEqual(reader.type_token_row(self.pe(),self.token()),'type-row')
    def test_reference_and_generic_type_tokens_resolve(self):
        for number,name in [(1,'TypeRef'),(27,'TypeSpec')]:
            self.assertEqual(reader.type_token_row(self.pe(name),self.token(number)),'type-row')
    def test_zero_and_negative_rows_do_not_index_from_end(self):
        for rid in (0,-1):
            with self.assertRaises(ValueError):reader.type_token_row(self.pe(),self.token(rid=rid))
    def test_out_of_range_or_noninteger_rows_rejected(self):
        for rid in (2,True,1.0,None):
            with self.assertRaises(ValueError):reader.type_token_row(self.pe(),self.token(rid=rid))
    def test_missing_type_table_rejected(self):
        with self.assertRaises(ValueError):reader.type_token_row(self.pe('TypeRef'),self.token())
    def test_empty_type_table_rejected(self):
        with self.assertRaises(ValueError):reader.type_token_row(self.pe(rows=[]),self.token())
    def test_method_token_is_not_a_type(self):
        with self.assertRaises(ValueError):reader.type_token_row(self.pe(),self.token(6))

class VariableIndexTests(unittest.TestCase):
    def test_zero_and_largest_operand_preserved(self):
        self.assertEqual(reader.variable_index(0),0);self.assertEqual(reader.variable_index(65535),65535)
    def test_out_of_range_variables_rejected(self):
        for value in (-1,65536):
            with self.assertRaises(ValueError):reader.variable_index(value)
    def test_noninteger_variables_rejected(self):
        for value in (True,0.0,None,'0'):
            with self.assertRaises(ValueError):reader.variable_index(value)

class UserStringTokenTests(unittest.TestCase):
    def make(self,value='checked literal',flag=0,missing=False):
        from types import SimpleNamespace as S
        item=S(value=value,flag=flag)
        return S(net=S(user_strings=None if missing else S(get=lambda index:item))),S(table=0x70,rid=1)
    def test_literal_is_data_not_a_callable(self):
        pe,token=self.make();self.assertEqual(reader.user_string_value(pe,token),'checked literal')
    def test_empty_and_unicode_values_are_supported(self):
        for value in ('','żółw'):
            pe,token=self.make(value,1);self.assertEqual(reader.user_string_value(pe,token),value)
    def test_non_user_string_token_rejected(self):
        pe,token=self.make();token.table=2
        with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_zero_negative_and_out_of_range_rid_rejected(self):
        for rid in (0,-1,0x1000000):
            pe,token=self.make();token.rid=rid
            with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_boolean_and_float_rid_rejected(self):
        for rid in (True,1.0,None):
            pe,token=self.make();token.rid=rid
            with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_missing_heap_rejected(self):
        pe,token=self.make(missing=True)
        with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_missing_entry_rejected(self):
        pe,token=self.make();pe.net.user_strings.get=lambda index:None
        with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_invalid_decoded_string_rejected(self):
        for value in (None,b'bytes',1):
            pe,token=self.make(value)
            with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_oversized_string_rejected(self):
        pe,token=self.make('x'*65537)
        with self.assertRaises(ValueError):reader.user_string_value(pe,token)
    def test_missing_or_invalid_utf16_flag_rejected(self):
        for flag in (None,2,True):
            pe,token=self.make(flag=flag)
            with self.assertRaises(ValueError):reader.user_string_value(pe,token)
