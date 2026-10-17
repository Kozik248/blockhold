"""Verify blueprint completion guards as static CIL facts, never runtime costs."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import exact,read_reference as checked_metadata
from read_reference_damage_rules import branch_exact
B='Brix.Game.Components.Blueprint';R='Brix.Game.Semantique.Recepteur';I='Brix.Game.Semantique.IRecepteur'
def completed(rows):
 expected=[('call','UnityEngine.Networking.NetworkServer::get_active'),('brfalse','checked'),('ldarg.0',None),('call','Brix.Components.NetworkBrixComponent::get_Released'),('brtrue','checked'),('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::get_recepteur'),('callvirt',R+'::IsFull'),('brfalse','checked'),('ldarg.0',None),('call',B+'::FindPairedBlueprint'),('stloc.0',None),('ldloc.0',None),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('brfalse','checked'),('ldloc.0',None),('callvirt',B+'::MorphToObject'),('pop',None),('ldarg.0',None),('call',B+'::MorphToObject'),('pop',None),('ret',None)]
 branch_exact(rows,expected,{1:22,4:22,8:22,15:19})
 return {'server_active_required':True,'released_blueprint_rejected':True,'receiver_IsFull_required':True,'paired_blueprint_morphs_if_present':True,'self_morph_called_after_guards':True,'separate_work_timer_in_this_method':False,'runtime_build_seconds':None,'runtime_consumed_materials':None}
def inventory_hook(rows):
 expected=[('ldarg.0',None),('call','Brix.Components.NetworkBrixComponent::OnRequested'),('ldsfld',B+'::BlueprintCreated'),('ldarg.0',None),('call','Brix.Engine.GameSignals::Invoke'),('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::get_recepteur'),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('brfalse','checked'),('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::get_recepteur'),('ldfld',R+'::InventoryChanged'),('ldarg.0',None),('ldftn',B+'::OnReceivedNewItem'),('newobj','System.Action::.ctor'),('callvirt','Brix.External.Signals.Signal::Connect'),('pop',None),('ldarg.0',None),('call',B+'::get_State'),('ldc.i4.4',None),('call','.EnumExtensions::HasFlag'),('brtrue','checked'),('ldarg.0',None),('call','UnityEngine.Component::GetComponent'),('stloc.0',None),('ldloc.0',None),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('brfalse','checked'),('ldloc.0',None),('callvirt','Brix.IO.Serialization.SerializationComponent::Unsubscribe'),('ret',None)]
 branch_exact(rows,expected,{9:18,22:32,29:32})
 return {'receiver_inventory_changed_connects_completion_handler':True,'connection_requires_receiver':True,'runtime_delivery_observed':False}
def full(rows):
 exact(rows,[('ldarg.0',None),('ldfld',R+'::_currentCapacity'),('callvirt','.Description::NoneOrZeros'),('ret',None)])
 return {'condition':'_currentCapacity.NoneOrZeros()','overload':'instance Boolean IsFull()','runtime_full_observed':False}
def add_to(rows):
 expected=[('ldarg.0',None),('callvirt',I+'::get_StoredItems'),('ldarg.1',None),('callvirt','System.Collections.Generic.HashSet`1::Add'),('pop',None),('ldarg.0',None),('callvirt',I+'::get_ContentDescription'),('ldarg.1',None),('callvirt','Brix.Game.Semantique.IDescriptor::get_Description'),('callvirt','.Description::AddAllFrom'),('ldarg.0',None),('callvirt',I+'::get_AcceptMultipleResourceType'),('brtrue','checked'),('ldarg.0',None),('callvirt',I+'::get_CurrentCapacity'),('ldarg.1',None),('callvirt','Brix.Game.Semantique.IDescriptor::get_Description'),('callvirt','.Description::IntersectWith'),('ldarg.0',None),('callvirt',I+'::get_CurrentCapacity'),('ldarg.1',None),('callvirt','Brix.Game.Semantique.IDescriptor::get_Description'),('callvirt','.Description::Subtract'),('ret',None)]
 branch_exact(rows,expected,{12:18})
 return {'tracks_descriptor_in_stored_set':True,'adds_descriptor_to_content_description':True,'subtracts_descriptor_from_current_capacity':True,'single_resource_mode_intersects_capacity_first':True,'one_descriptor_equals_one_physical_unit':None,'runtime_consumed_materials':None}
def receiver_destroy(rows):
 exact(rows,[('ldarg.0',None),('call','Brix.Components.BrixComponent::OnDestroy'),('ldarg.0',None),('call',R+'::Wipe'),('ldarg.0',None),('call',R+'::get_ItemsAddedSignal'),('callvirt','Brix.External.Signals.IClearableSignal::Clear'),('ldarg.0',None),('ldfld',R+'::OnResourceAdded'),('callvirt','Brix.External.Signals.SignalBase`1::Clear'),('ldarg.0',None),('ldfld',R+'::OnResourceRemoved'),('callvirt','Brix.External.Signals.SignalBase`1::Clear'),('ret',None)])
 return {'calls_Wipe_before_clearing_signals':True,'runtime_resource_destruction_observed':False}
def wipe(rows):
 expected=[('ldarg.0',None),('ldfld',R+'::_storedItems'),('call','Smooth.Slinq.Slinqable::Slinq'),('ldsfld',R+'::<>f__am$cache6'),('brtrue.s','checked'),('ldnull',None),('ldftn',R+'::<Wipe>m__6'),('newobj','Smooth.Delegates.DelegateFunc`2::.ctor'),('stsfld',R+'::<>f__am$cache6'),('ldsfld',R+'::<>f__am$cache6'),('call','Smooth.Slinq.Slinq::Select'),('call','Brix.Utils.Collections.CollectionExtender::ToPooledList'),('stloc.0',None),('ldloc.0',None),('call','Smooth.Slinq.Slinqable::Slinq'),('stloc.1',None),('ldloca.s',1),('ldsfld',R+'::<>f__am$cache7'),('brtrue.s','checked'),('ldnull',None),('ldftn',R+'::<Wipe>m__7'),('newobj','Smooth.Delegates.DelegateAction`1::.ctor'),('stsfld',R+'::<>f__am$cache7'),('ldsfld',R+'::<>f__am$cache7'),('call','Smooth.Slinq.Slinq`2::ForEach'),('ldarg.0',None),('ldfld',R+'::_storedItems'),('callvirt','System.Collections.Generic.HashSet`1::Clear'),('ret',None)]
 branch_exact(rows,expected,{4:9,18:23})
 return {'source':'_storedItems','maps_descriptors_to_game_objects':True,'takes_pooled_list_before_iteration':True,'invokes_checked_destroy_delegate_for_each':True,'clears_stored_set_after_iteration':True,'runtime_consumed_materials':None}

def wipe_object(rows):
 exact(rows,[('ldarg.0',None),('callvirt','Brix.Game.Semantique.IDescriptor::get_GameObject'),('ret',None)])
 return {'result':'descriptor.GameObject','runtime_observed':False}

def wipe_destroy(rows):
 exact(rows,[('ldarg.0',None),('call','Brix.Game.Components.GameComponentExtender::SafeNetworkDestroy'),('ret',None)])
 return {'action':'SafeNetworkDestroy(GameObject)','returns_resource_to_world':False,'runtime_observed':False}

def morph(rows):
 if len(rows)!=116:raise ValueError('Unsupported blueprint morph shape')
 prefix=[dict(row) for row in rows[:19]]
 if prefix[4].get('value')!=rows[43]['offset']:raise ValueError('Unsupported anti-blueprint branch')
 prefix[4]['value']='checked'
 exact(prefix,[('ldnull',None),('stloc.0',None),('ldarg.0',None),('call',B+'::get_IsAnti'),('brtrue','checked'),('ldarg.0',None),('ldfld',B+'::BlueprintResult'),('ldarg.0',None),('callvirt','Brix.Network.NetworkGameComponent::get_faction'),('ldarg.0',None),('call','UnityEngine.Component::get_transform'),('callvirt','UnityEngine.Transform::get_position'),('ldarg.0',None),('call','UnityEngine.Component::get_transform'),('callvirt','UnityEngine.Transform::get_rotation'),('ldnull',None),('ldc.i4.1',None),('call','Brix.Transactions.Transactor::SpawnUNet'),('stloc.0',None)])
 tail=rows[107:]
 branch_exact(tail,[('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::get_recepteur'),('call','UnityEngine.Object::op_Implicit'),('brfalse','checked'),('ldarg.0',None),('call','UnityEngine.Component::get_gameObject'),('call','Brix.Game.Components.GameComponentExtender::SafeNetworkDestroy'),('ldloc.0',None),('ret',None)],{3:4})
 interior={row['offset'] for row in tail[1:]}
 for row in rows[:107]:
  if row['op'].startswith(('br','bge','ble','bgt','blt','beq','bne','leave')) and row.get('value') in interior:raise ValueError('Branch enters morph disposal tail')
  if row['op']=='switch' and any(value in interior for value in row.get('value',[])):raise ValueError('Switch enters morph disposal tail')
 return {'verified_regions':'closed spawn prefix and disposal tail only; middle geometry logic is not interpreted','non_anti_prefix_spawns_BlueprintResult':True,'spawn_uses_own_faction_position_rotation':True,'final_disposal_calls_SafeNetworkDestroy_on_blueprint':True,'runtime_consumed_materials':None,'runtime_build_seconds':None}

CHECKS={B+'::OnReceivedNewItem':completed,B+'::OnRequested':inventory_hook,R+'::IsFull':full,R+'::AddTo':add_to,R+'::OnDestroy':receiver_destroy,R+'::Wipe':wipe,R+'::<Wipe>m__6':wipe_object,R+'::<Wipe>m__7':wipe_destroy,B+'::MorphToObject':morph}
SELECTORS={R+'::IsFull':'200002'}
def read_reference(installation: Path):
 result=checked_metadata(installation,CHECKS,SELECTORS)
 result['origin']='installed_blueprint_lifecycle_metadata'
 for key in ('cooldown_seconds','behavior_ticks_per_second'):result.pop(key,None)
 result['runtime_consumed_materials']=None;result['runtime_build_seconds']=None
 result['notes']=['Static completion/delivery guards only; no method bodies, assets or delegates are exported or executed.','Receiver semantic capacity is not automatically a count of physical inputs. Mapping and actual consumed building materials remain unverified.','Absence of a timer in one handler does not establish total construction duration or absence of timers elsewhere.','Checked Wipe maps stored descriptors to GameObjects, invokes SafeNetworkDestroy for each and clears the set; this is static disposal logic, not an observed physical cost.','Morph validation covers only its spawn prefix and final disposal tail; middle geometry logic is deliberately not interpreted.','No prototype costs, timing or completion rules are changed by this report.']
 return result
def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--installation',type=Path,required=True);parser.add_argument('--output',type=Path,required=True)
 args=parser.parse_args();result=read_reference(args.installation)
 args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print('Verified',len(CHECKS),'blueprint lifecycle/disposal methods; physical costs and runtime duration remain unverified.')
if __name__=='__main__':main()
