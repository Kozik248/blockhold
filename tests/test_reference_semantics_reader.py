from pathlib import Path
import json,sys,unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_semantics as m

class SemanticReaderTests(unittest.TestCase):
    def row(self,name='MeleeDamage',value=24):return {'$type':'Brix.Game.AI.'+name+', Assembly-CSharp-firstpass','_valeur':value,'valeur':value}
    def parse(self,rows):return m.parse_statistics(json.dumps(rows))
    def consumer(self,ranged=False):
        pairs=[('ldarg.0',None),('ldsfld','Brix.Game.AI.Adjectif::'+('rangeDamage' if ranged else 'meleeDamage')),('call','Brix.Game.AI.Profession::GetStatistic')]
        if not ranged:pairs += [('ldc.i4.s',12),('call','UnityEngine.Mathf::Max')]
        pairs += [('conv.r4',None),('call','Brix.Game.Rules.CombatRules::get_UnitToUnitDamageMultiplier'),('mul',None)]
        if not ranged:pairs += [('ldarg.0',None),('call','Brix.Game.AI.Profession::get_MeleeDamageLevelMultiplier'),('mul',None)]
        pairs += [('call','UnityEngine.Mathf::RoundToInt'),('ret',None)]
        return [{'op':op,'value':value} for op,value in pairs]
    def test_scalar_statistics_preserved(self):self.assertEqual(self.parse([self.row(),self.row('Protection',250)]),{'MeleeDamage':24,'Protection':250})
    def test_worker_and_capacity_statistics_are_raw_quantities(self):
        facts=self.parse([self.row('ToolSmithing',60),self.row('WoodCutting',60),self.row('Encombrement',6)])
        self.assertEqual(facts,{'ToolSmithing':60,'WoodCutting':60,'Encombrement':6})
        self.assertNotIn('work_seconds',facts)
    def test_marker_profile_is_inert_and_not_exported(self):
        marker={'$type':'Brix.Game.AI.KnightTool, Assembly-CSharp-firstpass','Profile':{'Delegate':{'$type':'System.DelegateSerializationHolder'}}}
        self.assertEqual(self.parse([self.row(),marker]),{'MeleeDamage':24})
    def test_arbitrary_clr_type_is_rejected(self):
        row=self.row();row['$type']='System.Diagnostics.Process, System'
        with self.assertRaises(ValueError):self.parse([row])
    def test_duplicate_json_properties_rejected(self):
        with self.assertRaises(ValueError):m.parse_statistics('[{"$type":"Brix.Game.AI.MeleeDamage, Assembly-CSharp-firstpass","_valeur":24,"valeur":24,"valeur":120}]')
    def test_unknown_or_duplicate_statistics_rejected(self):
        for rows in [[self.row('Unknown')],[self.row(),self.row()]]:
            with self.assertRaises(ValueError):self.parse(rows)
    def test_noninteger_negative_or_excessive_quantity_rejected(self):
        for value in [True,-1,24.0,1.5,1000001,float('nan'),float('inf')]:
            with self.assertRaises(ValueError):self.parse([self.row(value=value)])
    def test_conflicting_quantity_fields_rejected(self):
        row=self.row();row['valeur']=25
        with self.assertRaises(ValueError):self.parse([row])
    def test_unknown_fields_missing_values_and_empty_input_rejected(self):
        row=self.row();row['Power']=120
        bad=self.row();bad.pop('valeur')
        for data in [[row],[bad],[],{}]:
            with self.assertRaises(ValueError):self.parse(data)
    def test_missing_or_oversized_text_rejected(self):
        for value in [None,True,' '*131073]:
            with self.assertRaises(ValueError):m.parse_statistics(value)
    def test_damage_consumer_keeps_runtime_unknown(self):
        for ranged in [False,True]:
            facts=m.damage_consumer(self.consumer(ranged),ranged)
            self.assertIsNone(facts['effective_damage'])
            self.assertTrue(facts['unit_damage_rule_multiplier_applied'])
            self.assertEqual(facts['melee_level_multiplier_applied'],not ranged)
    def test_changed_consumer_or_extra_side_effect_rejected(self):
        rows=self.consumer();rows[3]['value']=120
        with self.assertRaises(ValueError):m.damage_consumer(rows,False)
        rows=self.consumer();rows.insert(-1,{'op':'call','value':'Unknown::Change'})
        with self.assertRaises(ValueError):m.damage_consumer(rows,False)
    def test_level_formula_and_unknown_level(self):
        ops=['ldc.r4','ldarg.0','call','ldc.i4.1','sub','ldc.i4.0','call','conv.r4','ldc.r4','mul','add','ret']
        rows=[{'op':op} for op in ops]
        rows[0]['value']=1.0;rows[2]['value']='Brix.Game.AI.Profession::get_CharacterLevel';rows[6]['value']='UnityEngine.Mathf::Max';rows[8]['value']=0.20000000298023224
        self.assertEqual(m.level_multiplier(rows)['per_level_above_one'],0.2)
        self.assertIsNone(m.level_multiplier(rows)['runtime_level'])
        rows[8]['value']=0.3
        with self.assertRaises(ValueError):m.level_multiplier(rows)

    def bonus(self,stamina=False):
        owner='Brix.Game.AI.Damage.'+('BricktronDamageReceiver' if stamina else 'DamageReceiver');field='MaxStamina' if stamina else 'MaxHP'
        pairs=[('ldarg.0',None),('call','UnityEngine.Component::GetComponent'),('callvirt','Brix.External.Factories.AssetKeyHolder::get_AssetKey'),('call','Brix.External.Factories.Factory::Peek'),('callvirt','UnityEngine.GameObject::GetComponent'),('stloc.0',None),('ldarg.0',None),('call','UnityEngine.Component::GetComponent'),('ldarg.1',None),('conv.r4',None),('ldloc.0',None),('callvirt',owner+'::get_'+field),('add',None),('ldarg.0',None),('call','Brix.Game.AI.Profession::get_CharacterLevel'),('conv.r4',None),('mul',None),('callvirt',owner+'::set_'+field),('ret',None)]
        return [{'op':op,'value':value} for op,value in pairs]
    def test_bonus_uses_template_and_level_without_claiming_runtime_maximum(self):
        for stamina in (False,True):
            self.assertIsNone(m.maximum_bonus(self.bonus(stamina),stamina)['runtime_maximum'])
            self.assertIn('factory_template_maximum',m.maximum_bonus(self.bonus(stamina),stamina)['formula'])
        rows=self.bonus();rows[12]['op']='sub'
        with self.assertRaises(ValueError):m.maximum_bonus(rows,False)
    def bonus_links(self):
        rows=[]
        for name,setter in [('protection','SetHpBonus'),('staminaBonus','SetStaminaBonus')]:
            start=len(rows);ops=['ldarg.0','ldfld','ldsfld','callvirt','stloc.s','ldloc.s','ldloc.s','brfalse','ldloc.s','callvirt','br','ldc.i4.0','callvirt']
            block=[{'op':op,'offset':start+i} for i,op in enumerate(ops)]
            values={1:'Brix.Game.AI.Toolbag::_toolStatistics',2:'Brix.Game.AI.Adjectif::'+name,3:'.Description::Get',4:'quantity',5:'profession',6:'quantity',7:start+11,8:'quantity',9:'Brix.Game.AI.Quantite::get_valeur',10:start+12,12:'Brix.Game.AI.Profession::'+setter}
            for i,value in values.items():block[i]['value']=value
            rows+=block
        return rows
    def test_protection_is_hp_bonus_and_missing_value_is_zero(self):
        result=m.toolbag_bonus_links(self.bonus_links())
        self.assertEqual(result['protection']['consumer'],'SetHpBonus')
        self.assertFalse(result['protection']['is_armor_percentage'])
        self.assertEqual(result['staminaBonus']['missing_statistic_bonus'],0)
    def test_bonus_branch_and_source_are_strict(self):
        for index,value in [(1,'Unknown::statistics'),(7,999),(8,'wrong-local'),(10,999),(12,'Unknown::Change')]:
            rows=self.bonus_links();rows[index]['value']=value
            with self.assertRaises(ValueError):m.toolbag_bonus_links(rows)

    def maximum_setter(self,stamina=False):
        owner='Brix.Game.AI.Damage.'+('BricktronDamageReceiver' if stamina else 'DamageReceiver')
        maximum='_maxStamina' if stamina else '_maxHP';current='CurrentStamina' if stamina else 'CurrentHP';network='set_Network_maxStamina' if stamina else 'set_Network_maxHP'
        pairs=[('ldarg.0',None),('ldfld',owner+'::'+maximum),('ldarg.1',None),('beq',21),('ldarg.0',None),('ldfld',owner+'::'+maximum),('stloc.0',None),('ldarg.0',None),('ldarg.1',None),('call',owner+'::'+network),('ldarg.0',None),('ldarg.0',None),('call',owner+'::get_'+current),('ldarg.1',None),('ldloc.0',None),('sub',None),('add',None),('ldc.r4',1.0),('ldarg.1',None),('call','UnityEngine.Mathf::Clamp'),('call',owner+'::set_'+current),('ret',None)]
        return [{'op':op,'value':value,'offset':i} for i,(op,value) in enumerate(pairs)]
    def test_maximum_change_preserves_missing_amount_with_floor(self):
        for stamina in (False,True):
            result=m.maximum_change(self.maximum_setter(stamina),stamina)
            self.assertIn('new_maximum - old_maximum',result['current_after_change'])
            self.assertFalse(result['current_value_is_observed'])
    def test_changed_current_adjustment_or_guard_rejected(self):
        for index,key,value in [(3,'value',20),(15,'op','add'),(17,'value',0.0),(19,'value','Unknown::Clamp')]:
            rows=self.maximum_setter();rows[index][key]=value
            with self.assertRaises(ValueError):m.maximum_change(rows,False)
    def test_fresh_health_guard_does_not_claim_observed_initial_hp(self):
        owner='Brix.Game.AI.Damage.DamageReceiver'
        pairs=[('ldarg.0',None),('call','Brix.Components.NetworkBrixComponent::Awake'),('ldarg.0',None),('ldfld',owner+'::_lastDamageTimestamp'),('brtrue',9),('ldarg.0',None),('ldarg.0',None),('ldfld',owner+'::_maxHP'),('call',owner+'::set_Network_hp'),('ret',None)]
        rows=[{'op':op,'value':value,'offset':i} for i,(op,value) in enumerate(pairs)]
        result=m.fresh_health_initialization(rows)
        self.assertIsNone(result['effective_initial_hp'])
        self.assertIn('null',result['condition'])
        rows[4]['value']=8
        with self.assertRaises(ValueError):m.fresh_health_initialization(rows)

if __name__=='__main__':unittest.main()
