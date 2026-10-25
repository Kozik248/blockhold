"""Bounded metadata proof of projectile dispatch and local ammo accounting; never runs game code."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import read_reference as metadata
from read_reference_damage_rules import branch_exact
from read_reference_projectile_rules import ammo_getter
W='Brix.Game.AI.ProjectileWeapon'
PATTERNS = {'dispatch': [('ldarg.0', None),
              ('ldloca.s', 0),
              ('ldarg.3', None),
              ('ldarg.s', 4),
              ('ldarg.s', 6),
              ('ldarg.s', 7),
              ('ldarg.s', 8),
              ('call', 'Brix.Game.AI.ProjectileWeapon::TryThrowUnit'),
              ('brfalse', 'checked'),
              ('ldloc.0', None),
              ('ret', None),
              ('ldarg.0', None),
              ('ldloca.s', 0),
              ('ldarg.3', None),
              ('ldarg.s', 4),
              ('ldarg.s', 6),
              ('ldarg.s', 7),
              ('ldarg.s', 9),
              ('call', 'Brix.Game.AI.ProjectileWeapon::TryThrowThing'),
              ('brfalse', 'checked'),
              ('ldloc.0', None),
              ('ret', None),
              ('ldarg.0', None),
              ('ldloca.s', 0),
              ('ldarg.1', None),
              ('ldarg.2', None),
              ('ldarg.3', None),
              ('ldarg.s', 4),
              ('ldarg.s', 5),
              ('ldarg.s', 7),
              ('ldarg.s', 8),
              ('ldarg.s', 9),
              ('call', 'Brix.Game.AI.ProjectileWeapon::TryThrowBullet'),
              ('brfalse', 'checked'),
              ('ldloc.0', None),
              ('ret', None),
              ('ldsfld', 'Brix.Game.AI.ProjectileWeapon::logger'),
              ('ldstr', 'checked-diagnostic'),
              ('ldarg.1', None),
              ('ldarg.3', None),
              ('ldarg.s', 4),
              ('ldarg.s', 5),
              ('ldarg.s', 8),
              ('ldarg.0', None),
              ('ldfld', 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey'),
              ('callvirt', 'Brix.Utils.Logging.BrixLogger::WarnFormat'),
              ('ldnull', None),
              ('ret', None)],
 'bullet': [('ldarg.1', None),
            ('ldnull', None),
            ('stind.ref', None),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey'),
            ('call', 'Brix.External.Factories.AssetKeyExtenderMethods::IsNullOrInvalid'),
            ('brfalse', 'checked'),
            ('ldc.i4.0', None),
            ('ret', None),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey'),
            ('ldarg.s', 5),
            ('ldarg.2', None),
            ('ldarg.3', None),
            ('ldarg.s', 6),
            ('ldarg.s', 4),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.ProjectileWeapon::Power'),
            ('ldarg.s', 7),
            ('mul', None),
            ('ldarg.s', 8),
            ('ldarg.s', 9),
            ('call', 'UnityEngine.Mathf::RoundToInt'),
            ('call', 'Brix.Game.AI.KinematicProjectile::FireAt'),
            ('stloc.0', None),
            ('ldloc.0', None),
            ('callvirt', 'UnityEngine.Component::GetComponent'),
            ('stloc.1', None),
            ('ldloc.1', None),
            ('call', 'UnityEngine.Object::op_Implicit'),
            ('brfalse', 'checked'),
            ('ldloc.1', None),
            ('ldarg.2', None),
            ('ldarg.s', 6),
            ('ldc.r4', 30.0),
            ('callvirt', '.MagicProjectile::Init'),
            ('ldloc.0', None),
            ('callvirt', 'UnityEngine.Component::get_gameObject'),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.ProjectileWeapon::ammoAssetKey'),
            ('callvirt', '.AssetKey::get_AssetId'),
            ('call', 'UnityEngine.Networking.NetworkServer::Spawn'),
            ('ldarg.1', None),
            ('ldloc.0', None),
            ('callvirt', 'Brix.Game.AI.Projectile::GetAttack'),
            ('stind.ref', None),
            ('ldarg.0', None),
            ('ldarg.s', 5),
            ('call', 'Brix.Game.AI.ProjectileWeapon::SpendStamina'),
            ('ldarg.0', None),
            ('dup', None),
            ('call', 'Brix.Game.AI.ProjectileWeapon::get_AmmoCountGetter'),
            ('ldc.i4.1', None),
            ('sub', None),
            ('call', 'Brix.Game.AI.ProjectileWeapon::set_AmmoCountGetter'),
            ('ldc.i4.1', None),
            ('ret', None)],
 'ammo_setter': [('newobj', '.<>c__AnonStorey0::.ctor'),
                 ('stloc.0', None),
                 ('ldloc.0', None),
                 ('ldarg.1', None),
                 ('stfld', '.<>c__AnonStorey0::value'),
                 ('ldarg.0', None),
                 ('ldloc.0', None),
                 ('ldfld', '.<>c__AnonStorey0::value'),
                 ('stfld', 'Brix.Game.AI.ProjectileWeapon::AmmoCount'),
                 ('ldarg.0', None),
                 ('call', 'UnityEngine.Component::GetComponent'),
                 ('stloc.1', None),
                 ('ldloc.1', None),
                 ('ldnull', None),
                 ('call', 'UnityEngine.Object::op_Inequality'),
                 ('brfalse', 'checked'),
                 ('ldloc.1', None),
                 ('callvirt', 'Brix.Network.NetworkGameComponent::get_ParentRecepteur'),
                 ('ldloc.0', None),
                 ('ldftn', '.<>c__AnonStorey0::<>m__0'),
                 ('newobj', 'System.Action`1::.ctor'),
                 ('call', 'Brix.Utils.Factories.GameObjectExtender::WithComponent'),
                 ('ret', None)]}
BRANCHES = {'dispatch': {8: 11, 19: 22, 33: 36}, 'bullet': {6: 9, 30: 36}, 'ammo_setter': {15: 22}}

def checked(name,rows):
 normalized=[dict(row) for row in rows]
 for row in normalized:
  if row.get('op')=='ldstr':
   if not isinstance(row.get('value'),str) or len(row['value'])>1024:raise ValueError('Invalid diagnostic literal')
   row['value']='checked-diagnostic'
 branch_exact(normalized,PATTERNS[name],BRANCHES[name])

def dispatch(rows):
 checked('dispatch',rows)
 return {'dispatch_order':['TryThrowUnit','TryThrowThing','TryThrowBullet'],'first_true_returns_assigned_attack_without_later_attempts':True,'all_false_returns_null_after_diagnostic':True,'runtime_shot_observed':False}

def bullet(rows):
 checked('bullet',rows)
 return {'asset_predicate_true_returns_false_before_factory':True,'positive_ammo_count_checked_in_this_method':False,'factory':'Brix.Game.AI.KinematicProjectile::FireAt','true_path_calls_network_spawn_and_assigns_GetAttack_result':True,'true_path_SpendStamina_call_count':1,'true_path_ammo_setter_argument':'AmmoCountGetter - 1','sentinel_exception_in_this_decrement':False,'runtime_shot_or_ammo_observed':False}

def ammo_setter(rows):
 checked('ammo_setter',rows)
 return {'own_field_assignment':'AmmoCount = requested_value','own_assignment_precedes_optional_parent_callback':True,'own_assignment_clamped':False,'optional_parent_callback_internals_not_interpreted':True,'runtime_ammo_observed':False}

CHECKS={W+'::Fire':dispatch,W+'::TryThrowBullet':bullet,W+'::get_AmmoCountGetter':ammo_getter,W+'::set_AmmoCountGetter':ammo_setter}
def read_reference(installation):
 result=metadata(installation,CHECKS);result['origin']='installed_projectile_firing_metadata';result.pop('cooldown_seconds',None);result.pop('behavior_ticks_per_second',None)
 result['runtime_weapon_activation_observed']=False;result['runtime_ammo_observed']=False
 result['notes']=['Only checked metadata dataflow and method locators are exported. No methods/delegates are executed and no assets are extracted.','Fire tries unit, then thing, then bullet; the first true attempt returns its assigned attack. A failed dispatch logs a bounded diagnostic and returns null.','The successful return path inside TryThrowBullet calls the projectile factory and network Spawn, assigns the GetAttack result, calls SpendStamina once and forwards AmmoCountGetter-1 to the setter. The getter and local field assignment are checked; optional parent callback internals remain uninterpreted.','No positive-ammo predicate exists in TryThrowBullet itself. This does not establish caller ordering, activation, successful runtime shots, initial/current counts, refill logistics, cadence or a complete firing contract. No default prototype parameters change.']
 return result

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();report=read_reference(a.installation);a.output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified4 projectile firing/accounting methods; runtime shots remain unobserved.')
if __name__=='__main__':main()
