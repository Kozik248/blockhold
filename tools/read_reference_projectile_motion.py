"""Verify ordered projectile motion and dispatch as metadata; numeric runtime gravity stays unknown."""
from __future__ import annotations
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from read_reference_combat_timing import read_reference as metadata
from read_reference_damage_rules import branch_exact
P='Brix.Utils.ProjectilePhysics';K='Brix.Game.AI.KinematicProjectile'
PATTERNS = {'gravity_initializer': [('ldc.i4.1', None),
                         ('stsfld', 'Brix.Utils.ProjectilePhysics::showDebug'),
                         ('call', 'UnityEngine.Physics::get_gravity'),
                         ('stloc.0', None),
                         ('ldloca.s', 0),
                         ('ldfld', 'UnityEngine.Vector3::y'),
                         ('stsfld', 'Brix.Utils.ProjectilePhysics::G'),
                         ('ldsfld', 'Brix.Utils.ProjectilePhysics::G'),
                         ('ldc.r4', 2.0),
                         ('div', None),
                         ('stsfld', 'Brix.Utils.ProjectilePhysics::HalfG'),
                         ('ret', None)],
 'next_position': [('ldarg.1', None),
                   ('dup', None),
                   ('ldfld', 'UnityEngine.Vector3::y'),
                   ('ldsfld', 'Brix.Utils.ProjectilePhysics::HalfG'),
                   ('ldarg.2', None),
                   ('mul', None),
                   ('add', None),
                   ('stfld', 'UnityEngine.Vector3::y'),
                   ('ldarg.0', None),
                   ('ldarg.1', None),
                   ('ldobj', 'UnityEngine.Vector3'),
                   ('ldarg.2', None),
                   ('call', 'UnityEngine.Vector3::op_Multiply'),
                   ('call', 'UnityEngine.Vector3::op_Addition'),
                   ('starg.s', 0),
                   ('ldarg.1', None),
                   ('dup', None),
                   ('ldfld', 'UnityEngine.Vector3::y'),
                   ('ldsfld', 'Brix.Utils.ProjectilePhysics::HalfG'),
                   ('ldarg.2', None),
                   ('mul', None),
                   ('add', None),
                   ('stfld', 'UnityEngine.Vector3::y'),
                   ('ldarg.0', None),
                   ('ret', None)],
 'next_velocity': [('ldarga.s', 0),
                   ('dup', None),
                   ('ldfld', 'UnityEngine.Vector3::y'),
                   ('ldsfld', 'Brix.Utils.ProjectilePhysics::G'),
                   ('ldarg.1', None),
                   ('mul', None),
                   ('add', None),
                   ('stfld', 'UnityEngine.Vector3::y'),
                   ('ldarg.0', None),
                   ('ret', None)],
 'update': [('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.KinematicProjectile::FiredPosition'),
            ('call', 'UnityEngine.Vector3::get_zero'),
            ('call', 'UnityEngine.Vector3::op_Equality'),
            ('brfalse', 'checked'),
            ('ret', None),
            ('call', 'UnityEngine.Time::get_deltaTime'),
            ('stloc.0', None),
            ('ldloc.0', None),
            ('ldc.r4', 0.0),
            ('bgt.un', 'checked'),
            ('ret', None),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.KinematicProjectile::StartedMoving'),
            ('brtrue', 'checked'),
            ('ldarg.0', None),
            ('call', 'Brix.Game.AI.KinematicProjectile::StartMoving'),
            ('ldarg.0', None),
            ('call', 'Brix.Game.AI.KinematicProjectile::DeleteIfOutOfBounds'),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.KinematicProjectile::rigidBody'),
            ('ldnull', None),
            ('call', 'UnityEngine.Object::op_Equality'),
            ('brtrue', 'checked'),
            ('ldarg.0', None),
            ('ldfld', 'Brix.Game.AI.KinematicProjectile::rigidBody'),
            ('callvirt', 'UnityEngine.Rigidbody::get_isKinematic'),
            ('brfalse', 'checked'),
            ('ldarg.0', None),
            ('ldloc.0', None),
            ('call', 'Brix.Game.AI.KinematicProjectile::CheckCollisions'),
            ('brtrue', 'checked'),
            ('ldarg.0', None),
            ('ldloc.0', None),
            ('callvirt', 'Brix.Game.AI.KinematicProjectile::Move'),
            ('ret', None)],
 'move': [('ldarg.0', None),
          ('ldnull', None),
          ('call', 'UnityEngine.Object::op_Equality'),
          ('brfalse', 'checked'),
          ('ret', None),
          ('ldarg.0', None),
          ('ldfld', 'Brix.Game.AI.KinematicProjectile::magic'),
          ('call', 'UnityEngine.Object::op_Implicit'),
          ('brfalse', 'checked'),
          ('ldarg.0', None),
          ('ldfld', 'Brix.Game.AI.KinematicProjectile::UseMagicProjectileComponent'),
          ('brfalse', 'checked'),
          ('ldarg.0', None),
          ('ldfld', 'Brix.Game.AI.KinematicProjectile::magic'),
          ('ldarg.1', None),
          ('callvirt', '.MagicProjectile::Move'),
          ('br', 'checked'),
          ('ldarg.0', None),
          ('callvirt', 'Brix.Game.AI.Projectile::GetVelocity'),
          ('stloc.0', None),
          ('ldarg.0', None),
          ('call', 'UnityEngine.Component::get_transform'),
          ('ldarg.0', None),
          ('call', 'UnityEngine.Component::get_transform'),
          ('callvirt', 'UnityEngine.Transform::get_position'),
          ('ldloca.s', 0),
          ('ldarg.1', None),
          ('call', 'Brix.Utils.ProjectilePhysics::ComputeNextPosition'),
          ('callvirt', 'UnityEngine.Transform::set_position'),
          ('ldloca.s', 0),
          ('call', 'UnityEngine.Vector3::get_sqrMagnitude'),
          ('ldc.r4', 9.999999747378752e-05),
          ('blt.un', 'checked'),
          ('ldarg.0', None),
          ('call', 'UnityEngine.Component::get_transform'),
          ('call', 'UnityEngine.Vector3::get_forward'),
          ('ldloc.0', None),
          ('call', 'UnityEngine.Quaternion::FromToRotation'),
          ('callvirt', 'UnityEngine.Transform::set_rotation'),
          ('ret', None)],
 'get_velocity': [('ldarg.0', None),
                  ('ldfld', 'Brix.Game.AI.KinematicProjectile::magic'),
                  ('call', 'UnityEngine.Object::op_Implicit'),
                  ('brfalse', 'checked'),
                  ('ldarg.0', None),
                  ('ldfld', 'Brix.Game.AI.KinematicProjectile::UseMagicProjectileComponent'),
                  ('brfalse', 'checked'),
                  ('ldarg.0', None),
                  ('ldfld', 'Brix.Game.AI.KinematicProjectile::magic'),
                  ('callvirt', '.MagicProjectile::GetVelocity'),
                  ('ret', None),
                  ('ldarg.0', None),
                  ('ldfld', 'Brix.Game.AI.KinematicProjectile::FiredVelocity'),
                  ('ldarg.0', None),
                  ('call', 'UnityEngine.Component::get_transform'),
                  ('callvirt', 'UnityEngine.Transform::get_position'),
                  ('ldarg.0', None),
                  ('ldfld', 'Brix.Game.AI.KinematicProjectile::FiredPosition'),
                  ('call', 'UnityEngine.Vector3::op_Subtraction'),
                  ('call', 'Brix.Utils.ProjectilePhysics::ComputeVelocity'),
                  ('ret', None)],
 'compute_velocity': [('ldarg.0', None),
                      ('ldarg.1', None),
                      ('call', 'Brix.Utils.ProjectilePhysics::ComputeFlightDuration'),
                      ('stloc.0', None),
                      ('ldloc.0', None),
                      ('ldc.r4', 0.0),
                      ('ble.un', 'checked'),
                      ('ldarg.0', None),
                      ('ldloc.0', None),
                      ('call', 'Brix.Utils.ProjectilePhysics::ComputeNextVelocity'),
                      ('br', 'checked'),
                      ('ldarg.0', None),
                      ('ret', None)]}
BRANCHES = {'gravity_initializer': {}, 'next_position': {}, 'next_velocity': {}, 'update': {4: 6, 10: 12, 14: 17, 23: 28, 27: 35, 31: 35}, 'move': {3: 5, 8: 17, 11: 17, 16: 39, 32: 39}, 'get_velocity': {3: 11, 6: 11}, 'compute_velocity': {6: 11, 10: 12}}
def checked(name,rows):branch_exact(rows,PATTERNS[name],BRANCHES[name])
def gravity_initializer(rows):
 checked('gravity_initializer',rows)
 return {'initial_G_source':'UnityEngine.Physics.gravity.y','initial_HalfG_expression':'G / 2.0','numeric_runtime_gravity':None,'later_field_writes_not_scanned':True}
def next_position(rows):
 checked('next_position',rows)
 return {'ordered_operations':['velocity_ref.y += HalfG * delta','position += velocity_ref * delta','velocity_ref.y += HalfG * delta'],'returns_updated_position':True,'velocity_argument_mutated_by_reference':True,'algebraic_reassociation_not_claimed_bitwise_equal':True,'finite_delta_validation_in_this_method':False}
def next_velocity(rows):
 checked('next_velocity',rows)
 return {'operation':'velocity_copy.y += G * delta','returns_updated_copy':True,'velocity_input_mutated_by_reference':False}
def update(rows):
 checked('update',rows)
 return {'origin_gate':'return when Unity Vector3.op_Equality(FiredPosition, Vector3.zero)','delta_source':'UnityEngine.Time.deltaTime','finite_delta_gate':'delta > 0','checks_StartMoving_and_DeleteIfOutOfBounds_before_custom_collision':True,'custom_motion_gate':'rigidBody is Unity-null OR rigidBody.isKinematic','calls_CheckCollisions_before_Move_with_same_delta':True,'collision_true_skips_Move':True,'runtime_update_frequency':None}
def move(rows):
 checked('move',rows)
 return {'Unity_null_self_returns':True,'magic_route_gate':'Unity truth(magic) AND UseMagicProjectileComponent','magic_route':'magic.Move(delta), then return','standard_route':'GetVelocity -> ComputeNextPosition(current position, ref local velocity, delta) -> set_position','local_updated_velocity_used_for_orientation':True,'collision_resolution_not_interpreted_here':True}
def get_velocity(rows):
 checked('get_velocity',rows)
 return {'magic_route_gate':'Unity truth(magic) AND UseMagicProjectileComponent','magic_route':'magic.GetVelocity()','standard_route':'ComputeVelocity(FiredVelocity, current world position - FiredPosition)','runtime_velocity_observed':False}
def compute_velocity(rows):
 checked('compute_velocity',rows)
 return {'duration_source':'ComputeFlightDuration(initial velocity, displacement)','positive_finite_duration':'ComputeNextVelocity(initial velocity, duration)','nonpositive_finite_duration':'return initial velocity','ComputeFlightDuration_internals_not_interpreted':True}
CHECKS={P+'::.cctor':gravity_initializer,P+'::ComputeNextPosition':next_position,P+'::ComputeNextVelocity':next_velocity,K+'::Update':update,K+'::Move':move,K+'::GetVelocity':get_velocity,P+'::ComputeVelocity':compute_velocity}
def read_reference(installation):
 result=metadata(installation,CHECKS);result['origin']='installed_projectile_motion_metadata';result.pop('cooldown_seconds',None);result.pop('behavior_ticks_per_second',None);result['numeric_runtime_gravity']=None;result['runtime_trajectory_or_hit_observed']=False
 result['notes']=['Only closed checked metadata control/dataflow and locators are exported. No game methods or delegates are executed.','Initialization reads Physics.gravity.y; no numeric gravity or later field mutation policy is inferred. The ordered two half-step writes are preserved instead of asserting bitwise equivalence after algebraic reassociation.','The finite delta Update gate uses Time.deltaTime and checks collisions before custom Move; non-kinematic rigid bodies use a different path. Origin comparison is the Unity operator, not a claimed exact-bit comparison.','Flight-duration reconstruction internals, magic movement, physical rigid-body motion, collision resolution, actual update cadence and successful runtime shots remain unverified. Default prototype motion and balance are unchanged.']
 return result

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--installation',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();report=read_reference(a.installation);a.output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8');print('Verified7 projectile motion methods; numeric runtime gravity and hits remain unobserved.')
if __name__=='__main__':main()
