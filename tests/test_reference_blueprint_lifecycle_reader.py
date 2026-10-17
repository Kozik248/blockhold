import copy,sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import read_reference_blueprint_lifecycle as reader
B=reader.B;R=reader.R
def completed_rows():
 pairs=[('call','UnityEngine.Networking.NetworkServer::get_active'),('brfalse',None),('ldarg.0',None),('call','Brix.Components.NetworkBrixComponent::get_Released'),('brtrue',None),('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::get_recepteur'),('callvirt',R+'::IsFull'),('brfalse',None),('ldarg.0',None),('call',B+'::FindPairedBlueprint'),('stloc.0',None),('ldloc.0',None),('ldnull',None),('call','UnityEngine.Object::op_Inequality'),('brfalse',None),('ldloc.0',None),('callvirt',B+'::MorphToObject'),('pop',None),('ldarg.0',None),('call',B+'::MorphToObject'),('pop',None),('ret',None)]
 rows=[{'op':op,'value':value,'offset':i*3} for i,(op,value) in enumerate(pairs)]
 for source,target in {1:22,4:22,8:22,15:19}.items():rows[source]['value']=rows[target]['offset']
 return rows
class BlueprintLifecycleTests(unittest.TestCase):
 def test_verified_guards_do_not_promote_cost_or_duration(self):
  facts=reader.completed(completed_rows());self.assertTrue(facts['server_active_required']);self.assertTrue(facts['receiver_IsFull_required']);self.assertIsNone(facts['runtime_consumed_materials']);self.assertIsNone(facts['runtime_build_seconds'])
 def test_released_blueprint_guard_cannot_be_inverted(self):
  rows=completed_rows();rows[4]['op']='brfalse'
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_server_guard_cannot_be_bypassed(self):
  rows=completed_rows();rows[1]['value']=rows[19]['offset']
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_full_capacity_guard_cannot_be_bypassed(self):
  rows=completed_rows();rows[8]['value']=rows[19]['offset']
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_isempty_is_not_full(self):
  rows=completed_rows();rows[7]['value']=R+'::IsEmpty'
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_pair_branch_cannot_skip_self_morph(self):
  rows=completed_rows();rows[15]['value']=rows[-1]['offset']
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_extra_work_timer_rejects_known_handler_shape(self):
  rows=completed_rows();rows.insert(-1,{'op':'call','value':'WaitForSeconds','offset':999})
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_missing_self_morph_rejects(self):
  rows=completed_rows();rows[20]['value']=B+'::PretendConcrete'
  with self.assertRaises(ValueError):reader.completed(rows)
 def test_noarg_full_overload_checks_remaining_description(self):
  rows=[{'op':op,'value':value} for op,value in [('ldarg.0',None),('ldfld',R+'::_currentCapacity'),('callvirt','.Description::NoneOrZeros'),('ret',None)]]
  self.assertEqual(reader.full(rows)['overload'],'instance Boolean IsFull()');rows[1]['value']=R+'::_baseCapacity'
  with self.assertRaises(ValueError):reader.full(rows)
 def test_overload_selector_is_explicit_boolean_noarg(self):
  self.assertEqual(reader.SELECTORS,{R+'::IsFull':'200002'})


def wipe_rows():
 pairs=[('ldarg.0',None),('ldfld',R+'::_storedItems'),('call','Smooth.Slinq.Slinqable::Slinq'),('ldsfld',R+'::<>f__am$cache6'),('brtrue.s',None),('ldnull',None),('ldftn',R+'::<Wipe>m__6'),('newobj','Smooth.Delegates.DelegateFunc`2::.ctor'),('stsfld',R+'::<>f__am$cache6'),('ldsfld',R+'::<>f__am$cache6'),('call','Smooth.Slinq.Slinq::Select'),('call','Brix.Utils.Collections.CollectionExtender::ToPooledList'),('stloc.0',None),('ldloc.0',None),('call','Smooth.Slinq.Slinqable::Slinq'),('stloc.1',None),('ldloca.s',1),('ldsfld',R+'::<>f__am$cache7'),('brtrue.s',None),('ldnull',None),('ldftn',R+'::<Wipe>m__7'),('newobj','Smooth.Delegates.DelegateAction`1::.ctor'),('stsfld',R+'::<>f__am$cache7'),('ldsfld',R+'::<>f__am$cache7'),('call','Smooth.Slinq.Slinq`2::ForEach'),('ldarg.0',None),('ldfld',R+'::_storedItems'),('callvirt','System.Collections.Generic.HashSet`1::Clear'),('ret',None)]
 rows=[dict(op=op,value=value,offset=index*3) for index,(op,value) in enumerate(pairs)]
 for source,target in {4:9,18:23}.items():rows[source]['value']=rows[target]['offset']
 return rows

def morph_rows():
 pairs=[('ldnull',None),('stloc.0',None),('ldarg.0',None),('call',B+'::get_IsAnti'),('brtrue',None),('ldarg.0',None),('ldfld',B+'::BlueprintResult'),('ldarg.0',None),('callvirt','Brix.Network.NetworkGameComponent::get_faction'),('ldarg.0',None),('call','UnityEngine.Component::get_transform'),('callvirt','UnityEngine.Transform::get_position'),('ldarg.0',None),('call','UnityEngine.Component::get_transform'),('callvirt','UnityEngine.Transform::get_rotation'),('ldnull',None),('ldc.i4.1',None),('call','Brix.Transactions.Transactor::SpawnUNet'),('stloc.0',None)]
 pairs += [('nop',None)]*(107-len(pairs))
 pairs += [('ldarg.0',None),('call','Brix.Network.NetworkGameComponent::get_recepteur'),('call','UnityEngine.Object::op_Implicit'),('brfalse',None),('ldarg.0',None),('call','UnityEngine.Component::get_gameObject'),('call','Brix.Game.Components.GameComponentExtender::SafeNetworkDestroy'),('ldloc.0',None),('ret',None)]
 rows=[dict(op=op,value=value,offset=index*3) for index,(op,value) in enumerate(pairs)]
 rows[4]['value']=rows[43]['offset'];rows[110]['value']=rows[111]['offset']
 return rows

class BlueprintDisposalTests(unittest.TestCase):
 def test_wipe_validates_copy_destroy_and_clear_without_runtime_cost(self):
  value=reader.wipe(wipe_rows());self.assertTrue(value['takes_pooled_list_before_iteration']);self.assertIsNone(value['runtime_consumed_materials'])
 def test_wipe_requires_owned_stored_set(self):
  rows=wipe_rows();rows[1]['value']=R+'::_otherItems'
  with self.assertRaises(ValueError):reader.wipe(rows)
 def test_wipe_requires_verified_mapping_delegate(self):
  rows=wipe_rows();rows[6]['value']=R+'::<Other>m__6'
  with self.assertRaises(ValueError):reader.wipe(rows)
 def test_wipe_requires_verified_destroy_delegate(self):
  rows=wipe_rows();rows[20]['value']=R+'::<Drop>m__7'
  with self.assertRaises(ValueError):reader.wipe(rows)
 def test_wipe_requires_snapshot_before_mutating_iteration(self):
  rows=wipe_rows();rows[11]['value']='System.Linq.Enumerable::ToList'
  with self.assertRaises(ValueError):reader.wipe(rows)
 def test_wipe_cache_branch_cannot_skip_destroy_iteration(self):
  rows=wipe_rows();rows[18]['value']=rows[25]['offset']
  with self.assertRaises(ValueError):reader.wipe(rows)
 def test_wipe_clear_cannot_be_replaced_with_resource_drop(self):
  rows=wipe_rows();rows[27]['value']='ReturnToWorld'
  with self.assertRaises(ValueError):reader.wipe(rows)
 def test_mapping_returns_descriptor_game_object(self):
  rows=[dict(op='ldarg.0',value=None),dict(op='callvirt',value='Brix.Game.Semantique.IDescriptor::get_GameObject'),dict(op='ret',value=None)]
  self.assertEqual(reader.wipe_object(rows)['result'],'descriptor.GameObject')
  rows[1]['value']='Other::get_GameObject'
  with self.assertRaises(ValueError):reader.wipe_object(rows)
 def test_destroy_delegate_does_not_claim_resource_return(self):
  rows=[dict(op='ldarg.0',value=None),dict(op='call',value='Brix.Game.Components.GameComponentExtender::SafeNetworkDestroy'),dict(op='ret',value=None)]
  self.assertFalse(reader.wipe_destroy(rows)['returns_resource_to_world'])
  rows[1]['value']='DropMaterial'
  with self.assertRaises(ValueError):reader.wipe_destroy(rows)
 def test_morph_reports_only_checked_regions(self):
  value=reader.morph(morph_rows());self.assertTrue(value['non_anti_prefix_spawns_BlueprintResult']);self.assertIsNone(value['runtime_consumed_materials']);self.assertIn('middle geometry logic is not interpreted',value['verified_regions'])
 def test_anti_condition_cannot_be_inverted(self):
  rows=morph_rows();rows[4]['op']='brfalse'
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_anti_jump_cannot_enter_spawn_arguments(self):
  rows=morph_rows();rows[4]['value']=rows[17]['offset']
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_morph_requires_blueprint_result_not_free_resource(self):
  rows=morph_rows();rows[6]['value']=B+'::OtherResult'
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_morph_requires_own_object_disposal(self):
  rows=morph_rows();rows[113]['value']='ReturnResource'
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_external_branch_cannot_skip_own_object_loading(self):
  rows=morph_rows();rows[80].update(op='br',value=rows[113]['offset'])
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_external_switch_cannot_enter_disposal(self):
  rows=morph_rows();rows[80].update(op='switch',value=[rows[113]['offset']])
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_tail_receiver_branch_cannot_skip_disposal(self):
  rows=morph_rows();rows[110]['value']=rows[114]['offset']
  with self.assertRaises(ValueError):reader.morph(rows)
 def test_unknown_morph_shape_rejected(self):
  with self.assertRaises(ValueError):reader.morph(morph_rows()[:-1])
