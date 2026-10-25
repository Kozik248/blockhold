"""Check range and stamina gates as static metadata, without claiming successful shots."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import exact,read_reference as metadata
from read_reference_damage_rules import branch_exact
W='Brix.Game.AI.ProjectileWeapon';D='Brix.Game.AI.Damage.BricktronDamageReceiver';F='Brix.Utils.Locomotion.Vector3LocoExtension::Flatten'
FLATTEN_SIGNATURE='0001118095118095'

def flatten(rows):
 exact(rows,[('ldarga.s',0),('ldfld','UnityEngine.Vector3::x'),('ldc.r4',0.0),('ldarga.s',0),('ldfld','UnityEngine.Vector3::z'),('newobj','UnityEngine.Vector3::.ctor'),('ret',None)])
 return {'mapping':'(x, y, z) -> (x, 0, z)','selected_signature':FLATTEN_SIGNATURE}

def far_enough(rows):
 exact(rows,[('ldarg.1',None),('ldarg.0',None),('call','UnityEngine.Component::get_transform'),('callvirt','UnityEngine.Transform::get_position'),('call','UnityEngine.Vector3::op_Subtraction'),('stloc.0',None),('ldloca.s',0),('call','UnityEngine.Vector3::get_sqrMagnitude'),('ldarg.0',None),('ldfld',W+'::MinRange'),('ldarg.0',None),('ldfld',W+'::MinRange'),('mul',None),('clt.un',None),('ldc.i4.0',None),('ceq',None),('ret',None)])
 return {'finite_values_predicate':'squared_3D_distance >= MinRange * MinRange','minimum_boundary_included':True,'maximum_checked_here':False,'runtime_range_observed':False}

def shoot_range(rows):
 branch_exact(rows,[('ldarg.0',None),('call','UnityEngine.Component::get_transform'),('callvirt','UnityEngine.Transform::get_position'),('ldarg.1',None),('call','UnityEngine.Vector3::op_Subtraction'),('stloc.0',None),('ldloc.0',None),('call',F),('stloc.2',None),('ldloca.s',2),('call','UnityEngine.Vector3::get_magnitude'),('stloc.1',None),('ldloc.1',None),('ldarg.0',None),('ldfld',W+'::MinRange'),('blt.un','checked'),('ldloc.1',None),('ldarg.0',None),('ldfld',W+'::MaxRange'),('cgt.un',None),('ldc.i4.0',None),('ceq',None),('br.s','checked'),('ldc.i4.0',None),('ret',None)],{15:23,22:24})
 if rows[7].get('signature')!=FLATTEN_SIGNATURE:raise ValueError('Unchecked Flatten overload')
 return {'finite_values_predicate':'MinRange <= horizontal_xz_distance <= MaxRange','both_boundaries_included':True,'height_ignored_in_this_gate':True,'line_of_sight_checked_here':False,'runtime_hit_or_weapon_activation_observed':False}

def spend_stamina(rows):
 branch_exact(rows,[('ldarg.1',None),('callvirt','UnityEngine.GameObject::GetComponent'),('stloc.0',None),('ldloc.0',None),('call','UnityEngine.Object::op_Implicit'),('brfalse','checked'),('ldloc.0',None),('dup',None),('callvirt',D+'::get_CurrentStamina'),('ldarg.0',None),('ldfld',W+'::StaminaCost'),('conv.r4',None),('sub',None),('callvirt',D+'::set_CurrentStamina'),('ret',None)],{5:14})
 return {'receiver_required':True,'setter_argument':'CurrentStamina - float(StaminaCost)','charge_count_per_method_call':1,'calls_per_successful_shot':None,'runtime_stamina_observed':False}

def stamina_setter(rows):
 branch_exact(rows,[('ldarg.1',None),('ldarg.0',None),('ldfld',D+'::_stamina'),('ble.un','checked'),('ldarg.0',None),('ldarg.1',None),('ldarg.0',None),('call',D+'::get_MaxStamina'),('call','UnityEngine.Mathf::Min'),('call',D+'::set_Network_stamina'),('ldarg.0',None),('ldfld',D+'::_lastStaminaHealing'),('brfalse','checked'),('ldarg.0',None),('ldfld',D+'::_lastStaminaHealing'),('callvirt','.SerializableTimestamp::Reset'),('br','checked'),('ldarg.1',None),('ldarg.0',None),('ldfld',D+'::_stamina'),('bge.un','checked'),('ldarg.0',None),('ldarg.1',None),('ldc.r4',0.0),('call','UnityEngine.Mathf::Max'),('call',D+'::set_Network_stamina'),('ldarg.0',None),('ldfld',D+'::_lastStaminaLostTimestamp'),('brfalse','checked'),('ldarg.0',None),('ldfld',D+'::_lastStaminaLostTimestamp'),('callvirt','.SerializableTimestamp::Reset'),('ret',None)],{3:17,12:16,16:32,20:32,28:32})
 return {'finite_increase_setter_argument':'min(request, MaxStamina)','finite_decrease_setter_argument':'max(request, 0)','equal_finite_request_does_nothing':True,'increase_resets_existing_timestamp':'_lastStaminaHealing','decrease_resets_existing_timestamp':'_lastStaminaLostTimestamp','network_setter_internals_not_interpreted':True,'runtime_stamina_observed':False}

CHECKS={F:flatten,W+'::IsFarEnough':far_enough,W+'::IsInRangeToShoot':shoot_range,W+'::SpendStamina':spend_stamina,D+'::set_CurrentStamina':stamina_setter}
SELECTORS={F:FLATTEN_SIGNATURE}
def read_reference(installation):
 result=metadata(installation,CHECKS,SELECTORS);result['origin']='installed_projectile_range_stamina_metadata';result.pop('cooldown_seconds',None);result.pop('behavior_ticks_per_second',None)
 result['runtime_weapon_activation_observed']=False;result['ammo_consumption_per_shot']=None
 result['notes']=['Only bounded checked method dataflow and locators are exported. No game methods or delegates are executed.','IsFarEnough uses a 3D minimum-distance check, while IsInRangeToShoot uses the checked horizontal Flatten overload and inclusive minimum/maximum bounds. Their call ordering is not established.','SpendStamina forwards one subtraction to the checked setter if the receiver exists. Successful-shot call count, networking internals, actual resource/ammo logistics and elapsed timing remain unverified.','No default game balance, range, class activation or ammunition values are changed.']
 return result

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();report=read_reference(a.installation);a.output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified5 range/stamina methods; successful shots and ammo consumption remain unobserved.')
if __name__=='__main__':main()
