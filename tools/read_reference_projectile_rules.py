"""Verify projectile availability predicates without inferring runtime weapon activation."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import exact,read_reference as read_checked_metadata
WEAPON='Brix.Game.AI.ProjectileWeapon'

def ammo_getter(rows):
    exact(rows,[('ldarg.0',None),('ldfld',WEAPON+'::AmmoCount'),('ret',None)])
    return {'source_field':'AmmoCount','runtime_count_observed':False}

def has_ammo(rows):
    exact(rows,[('ldarg.0',None),('call',WEAPON+'::get_AmmoCountGetter'),('ldc.i4.0',None),('cgt',None),('ret',None)])
    return {'predicate':'AmmoCount > 0','zero_counts_as_ammo':False,'runtime_availability':None}

def has_stamina(rows):
    exact(rows,[('ldarg.1',None),('callvirt','UnityEngine.Component::GetComponent'),
        ('callvirt','Brix.Game.AI.Damage.BricktronDamageReceiver::get_CurrentStamina'),
        ('ldarg.0',None),('ldfld',WEAPON+'::StaminaCost'),('conv.r4',None),('clt.un',None),('ldc.i4.0',None),('ceq',None),('ret',None)])
    return {'finite_values_predicate':'CurrentStamina >= StaminaCost','unordered_comparison_is_rejected':True,'runtime_stamina_observed':False}

def has_throwable(rows):
    exact(rows,[('ldarg.1',None),('ldfld','Brix.Game.AI.Labor::navigation'),('ldfld','Brix.Game.AI.Navigation::Locomotion'),
        ('callvirt','Brix.Game.AI.Locomotion4::get_Common'),('ldfld','Brix.Game.Locomotion.Common::Grabbing'),
        ('ldfld','Brix.Game.Locomotion.Grabbing::GrabbedTarget'),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('ret',None)])
    return {'predicate':'Grabbing.GrabbedTarget != null (Unity object comparison)','runtime_grabbed_target_observed':False,
            'successful_throw_is_proved':False}

def availability(rows):
    if len(rows)!=15 or any('offset' not in row for row in rows):raise ValueError('Unsupported availability dispatch')
    if rows[2].get('value')!=rows[7]['offset'] or rows[6].get('value')!=rows[11]['offset'] or rows[10].get('value')!=rows[12]['offset']:
        raise ValueError('Unsupported availability branches')
    normalized=[dict(row) for row in rows]
    for i in (2,6,10):normalized[i]['value']='checked'
    exact(normalized,[('ldarg.0',None),('call',WEAPON+'::HasAmmo'),('brtrue','checked'),('ldarg.0',None),('ldarg.1',None),
        ('call',WEAPON+'::HasThrowableUnit'),('brfalse','checked'),('ldarg.0',None),('ldarg.1',None),
        ('call',WEAPON+'::HasEnoughStamina'),('br.s','checked'),('ldc.i4.0',None),('stloc.0',None),('ldloc.0',None),('ret',None)])
    return {'predicate':'(HasAmmo OR HasThrowableUnit) AND HasEnoughStamina','range_checked_in_this_method':False,
            'line_of_sight_checked_in_this_method':False,'runtime_weapon_enabled':None}

CHECKS={WEAPON+'::get_AmmoCountGetter':ammo_getter,WEAPON+'::HasAmmo':has_ammo,
        WEAPON+'::HasEnoughStamina':has_stamina,WEAPON+'::HasThrowableUnit':has_throwable,
        WEAPON+'::IsAvailableFor':availability}

def read_reference(installation: Path):
    report=read_checked_metadata(installation,CHECKS)
    report['origin']='installed_projectile_availability_metadata'
    report.pop('cooldown_seconds');report.pop('behavior_ticks_per_second')
    report['runtime_weapon_enabled']=None
    report['notes']=['Only verified predicate facts and method locators are exported; no game code is executed.',
        'Availability of the component is not proof of class activation, target eligibility, a successful throw or ammunition after initialization.',
        'Zero AmmoCount is not positive ammunition in HasAmmo; a grabbed target can satisfy the alternative condition.',
        'This does not establish ammo consumption, reload logistics or actual runtime stamina. Prototype combat is unchanged.']
    return report

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();report=read_reference(args.installation)
    args.output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Verified',len(report['methods']),'projectile predicates; runtime activation remains unknown.')
if __name__=='__main__':main()
