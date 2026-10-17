"""Verify typed resistance and regeneration formulas from metadata, without runtime claims."""
from __future__ import annotations
import argparse,json,struct,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'));sys.path.insert(0,str(ROOT/'.godot/reference-tools'))
from read_reference_combat_timing import exact,read_reference as read_checked_metadata
D='Brix.Game.AI.Damage.DamageReceiver';T='.SerializableTimestamp'
TYPES={'Melee':0,'Piercing':1,'Explosive':2,'Suicide':3,'Magical':4,'Siege':5,'Absolute':6}
FIELDS={0:'_meleeResistance',1:'_piercingResistance',2:'_explosiveResistance',4:'_magicResistance',5:'_siegeResistance'}

def branch_exact(rows,expected,branches):
    if len(rows)!=len(expected):raise ValueError('Unsupported method length')
    normalized=[dict(row) for row in rows]
    for source,target in branches.items():
        if rows[source].get('value')!=rows[target].get('offset'):raise ValueError('Unsupported branch destination')
        normalized[source]['value']='checked'
    exact(normalized,expected)

def resistances(rows):
    if len(rows)!=40 or rows[0]['op']!='ldarg.2' or rows[1]['op']!='switch' or rows[2]['op']!='br':raise ValueError('Unsupported resistance dispatch')
    targets=rows[1].get('value')
    if not isinstance(targets,list) or len(targets)!=6 or rows[2].get('value')!=rows[-2]['offset']:raise ValueError('Unsupported resistance switch')
    expected_offsets={}
    for offset,field in zip((3,10,17,24,31),('_meleeResistance','_piercingResistance','_magicResistance','_explosiveResistance','_siegeResistance')):
        exact(rows[offset:offset+7],[('ldarg.1',None),('ldc.r4',1.0),('ldarg.0',None),('ldfld',D+'::'+field),('sub',None),('mul',None),('ret',None)])
        expected_offsets[field]=rows[offset]['offset']
    exact(rows[-2:],[('ldarg.1',None),('ret',None)])
    for damage_type,field in FIELDS.items():
        if targets[damage_type]!=expected_offsets[field]:raise ValueError('Damage type maps to a different resistance')
    if targets[3]!=rows[-2]['offset']:raise ValueError('Suicide is not the unscaled branch')
    return {'formula':'incoming_damage * (1 - resistance_for_type)','resistance_fields_by_type_id':FIELDS,
            'suicide_absolute_and_unmatched_type':'incoming_damage unchanged','runtime_damage_observed':False}

def regen_getter(rows):
    exact(rows,[('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('ret',None)])
    return {'source':'_regenPerSecond'}

def regen_tick(rows):
    expected=[('ldarg.0',None),('call',D+'::get_RegenPerSecond'),('ldc.r4',0.0),('beq','checked'),
        ('ldarg.0',None),('ldfld',D+'::_lastRegenTick'),('callvirt',T+'::get_Delta'),('ldc.r4',1.0),('blt.un','checked'),
        ('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('ldc.r4',0.0),('bge.un','checked'),
        ('ldarg.0',None),('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('neg',None),('ldnull',None),('callvirt',D+'::ApplyDamage'),('br','checked'),
        ('ldarg.0',None),('ldfld',D+'::_lastDamageTimestamp'),('callvirt',T+'::get_Delta'),('ldarg.0',None),('ldfld',D+'::_delayBeforeRegenPops'),('ble.un','checked'),
        ('ldarg.0',None),('ldarg.0',None),('ldfld',D+'::_regenPerSecond'),('callvirt',D+'::Heal'),
        ('ldarg.0',None),('ldfld',D+'::_lastRegenTick'),('callvirt',T+'::Reset'),('ret',None)]
    branch_exact(rows,expected,{3:33,8:33,12:20,19:30,25:30})
    return {'nonzero_regen_required':True,'minimum_regen_timestamp_delta':1.0,'positive_heal_delay_comparison':'last_damage_delta > _delayBeforeRegenPops',
            'positive_heal_amount':'_regenPerSecond','negative_regen_action':'ApplyDamage(-_regenPerSecond, null)',
            'resets_regen_timestamp_after_eligible_check':True,'catch_up_loop':False,'uses_external_regenerator_in_this_method':False,'actual_runtime_healing_observed':False}

def effective_regen(rows):
    expected=[('ldarg.0',None),('ldfld',D+'::ExternalRegenerator'),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('brfalse','checked'),
        ('ldarg.0',None),('ldfld',D+'::ExternalRegenerator'),('callvirt','Brix.Game.Components.RegenAura::get_RegenPerSecond'),('conv.r4',None),
        ('ldarg.0',None),('call',D+'::get_RegenPerSecond'),('call','UnityEngine.Mathf::Max'),('br','checked'),('ldarg.0',None),('call',D+'::get_RegenPerSecond'),('ret',None)]
    branch_exact(rows,expected,{4:13,12:15})
    return {'with_external_regenerator':'max(external.RegenPerSecond, own.RegenPerSecond)','without_external_regenerator':'own.RegenPerSecond','runtime_aura_observed':False}

def heal(rows):
    exact(rows,[('ldarg.0',None),('ldfld',D+'::_lastHealTimestamp'),('callvirt',T+'::Reset'),('ldarg.0',None),('dup',None),
        ('call',D+'::get_CurrentHP'),('ldarg.1',None),('add',None),('call',D+'::set_CurrentHP'),('ret',None)])
    return {'requested_hp':'CurrentHP + amount','resets_last_heal_timestamp':True}

def current_hp(rows):
    branch_exact(rows,[('ldarg.0',None),('ldfld',D+'::_hp'),('stloc.0',None),('ldarg.1',None),('ldc.r4',0.0),('ldarg.0',None),
        ('call',D+'::get_MaxHP'),('call','UnityEngine.Mathf::Clamp'),('stloc.1',None),('ldloc.1',None),('ldloc.0',None),('beq','checked'),
        ('ldarg.0',None),('ldloc.1',None),('call',D+'::set_Network_hp'),('ret',None)],{11:15})
    return {'hp_assignment':'clamp(requested_hp, 0, MaxHP)','network_hp_set_only_when_changed':True}

def timestamp_delta(rows):
    exact(rows,[('call','UnityEngine.Time::get_time'),('ldarg.0',None),('call',T+'::get_Timestamp'),('sub',None),('ret',None)])
    return {'expression':'UnityEngine.Time.time - Timestamp','clock':'Unity game time','clock_unit':'seconds (Unity 5.6 API documentation)','wall_clock':False}

def timestamp_getter(rows):
    exact(rows,[('ldarg.0',None),('ldfld',T+'::_dateOfBirthAccordingToLocalTime'),('ret',None)])
    return {'timestamp_source':'_dateOfBirthAccordingToLocalTime'}

def timestamp_reset(rows):
    exact(rows,[('ldarg.0',None),('ldc.r4',0.0),('stfld',T+'::_age'),('ldarg.0',None),('call','UnityEngine.Time::get_time'),('stfld',T+'::_dateOfBirthAccordingToLocalTime'),('ret',None)])
    return {'sets_age':0.0,'birth_timestamp_source':'UnityEngine.Time.time'}

CHECKS={D+'::ApplyResistances':resistances,D+'::get_RegenPerSecond':regen_getter,D+'::BrixFixedUpdate':regen_tick,
        D+'::get_EffectiveRegenPerSecond':effective_regen,D+'::set_CurrentHP':current_hp,
        'Brix.Game.AI.Damage.BricktronDamageReceiver::Heal':heal,'Brix.Game.AI.Damage.ObjectDamageReceiver::Heal':heal,
        T+'::get_Delta':timestamp_delta,T+'::get_Timestamp':timestamp_getter,T+'::Reset':timestamp_reset}

def read_reference(installation: Path):
    import dnfile
    report=read_checked_metadata(installation,CHECKS)
    pe=dnfile.dnPE(report['source']['path']);constants={id(row.Parent.row):row for row in pe.net.mdtables.Constant.rows};matches=[]
    for typ in pe.net.mdtables.TypeDef.rows:
        if str(typ.TypeNamespace)+'.'+str(typ.TypeName)!='Brix.Game.AI.Damage.DamageType':continue
        values={}
        for field in typ.FieldList:
            c=constants.get(id(field.row))
            if c is not None:
                if c.Type!=8 or len(c.Value.value)!=4:raise ValueError('Unsupported enum constant')
                values[str(field.row.Name)]=struct.unpack('<i',c.Value.value)[0]
        matches.append(values)
    if matches!=[TYPES]:raise ValueError('Damage type enum differs from verified dispatch')
    report['origin']='installed_damage_and_regeneration_metadata';report.pop('cooldown_seconds');report.pop('behavior_ticks_per_second')
    report['damage_type_enum']=TYPES
    report['clock_api_documentation']=['https://docs.unity3d.com/560/Documentation/ScriptReference/Time-time.html','https://docs.unity3d.com/560/Documentation/ScriptReference/Time-timeScale.html']
    report['notes']=['Only verified formulas, predicates and method locators are exported; no game code execution or asset export.',
        'Formulas do not prove actual initialized HP, resistances, alive/server scheduling, aura state or observed healing of a character.',
        'Resistance calculation is one stage of receiving damage, not the entire blocking/armor/reaction pipeline. Prototype gameplay remains unchanged.']
    return report

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();result=read_reference(args.installation)
    args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Verified',len(result['methods']),'damage/healing methods and 7 enum constants; runtime results remain unobserved.')
if __name__=='__main__':main()
