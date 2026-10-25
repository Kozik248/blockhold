"""Verify the exact parent ammo callback and CharacterState bridge, without inventory claims."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import exact,read_reference as metadata
from read_reference_projectile_firing import ammo_setter as local_ammo_setter
W='Brix.Game.AI.ProjectileWeapon';S='.CharacterState'
CALLBACK='.<>c__AnonStorey0::<>m__0';CALLBACK_RVA=655584;CALLBACK_SIGNATURE='2001011298a0'
SELECTORS={CALLBACK:{'signature':CALLBACK_SIGNATURE,'rva':CALLBACK_RVA}}

def weapon_setter(rows):
 value=local_ammo_setter(rows)
 targets=[row for row in rows if row['op']=='ldftn']
 if len(targets)!=1 or targets[0].get('value')!=CALLBACK or type(targets[0].get('target_rva')) is not int or targets[0]['target_rva']!=CALLBACK_RVA or targets[0].get('signature')!=CALLBACK_SIGNATURE:
  raise ValueError('Parent ammo callback is not anchored to the selected method')
 value['parent_callback_target']={'flat_metadata_name':CALLBACK,'rva':CALLBACK_RVA,'signature':CALLBACK_SIGNATURE}
 value['callback_body_verified_in_same_report']=True
 return value

def parent_callback(rows):
 exact(rows,[('ldarg.1',None),('ldarg.0',None),('ldfld','.<>c__AnonStorey0::value'),('callvirt',S+'::set_AmmoCount'),('ret',None)])
 if rows[3].get('signature')!='20010108':raise ValueError('Callback does not use the Int32 AmmoCount setter')
 return {'operation':'CharacterState argument1.set_AmmoCount(captured requested value)','delegate_executed':False,'resource_inventory_mutation_in_this_body':False}

def character_setter(rows):
 exact(rows,[('ldarg.0',None),('ldarg.1',None),('call',S+'::set_NetworkammoCount'),('ldarg.0',None),('dup',None),('ldfld',S+'::updateId'),('ldc.i4.1',None),('add',None),('call',S+'::set_NetworkupdateId'),('ret',None)])
 for index in [2,8]:
  if rows[index].get('signature')!='20010108':raise ValueError('Character state does not call the Int32 network setter')
 return {'ordered_operations':['set_NetworkammoCount(requested value)','read current updateId after the ammo setter call','set_NetworkupdateId(read updateId + 1)'],'clamp_in_this_body':False,'network_setter_internals_verified':False,'physical_arrow_or_quiver_transfer_verified':False}

def character_getter(rows):
 exact(rows,[('ldarg.0',None),('ldfld',S+'::ammoCount'),('ret',None)])
 return {'source_field':'CharacterState.ammoCount','runtime_value':None}
CHECKS={W+'::set_AmmoCountGetter':weapon_setter,CALLBACK:parent_callback,S+'::set_AmmoCount':character_setter,S+'::get_AmmoCount':character_getter}

def read_reference(installation):
 value=metadata(installation,CHECKS,selectors=SELECTORS);value['origin']='installed_projectile_ammo_bridge_metadata';value.pop('cooldown_seconds',None);value.pop('behavior_ticks_per_second',None)
 value['runtime_inventory_or_refill_observed']=False
 value['notes']=['The anonymous callback is selected by exact signature and RVA and anchored to the verified ldftn target in ProjectileWeapon.set_AmmoCountGetter. Flat anonymous type names alone are ambiguous.',
 'The delegate is never executed. Its body forwards the captured requested integer to CharacterState.set_AmmoCount, which calls the ammo network setter before reading/incrementing the update counter.',
 'CharacterState.ammoCount is a state field. Network setter internals, inventory ownership, physical ammunition, quiver capacity, refill and sentinel semantics remain unverified.',
 'No claim of infinite ammunition or one transported resource per counter decrement is made. Default prototype content and balance remain unchanged.']
 return value

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 value=read_reference(a.installation);a.output.write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified4 anchored ammo bridge methods; physical inventory and refill remain unknown.')
if __name__=='__main__':main()
