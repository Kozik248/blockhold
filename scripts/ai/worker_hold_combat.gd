extends RefCounted
## Authored Hold stance: complete an already committed step, never plan pursuit.
## Contact/cooldown/ammunition stay in the ordinary existing combat modules.
const Vision=preload("res://scripts/combat/unit_line_of_sight.gd")
const Profile=preload("res://scripts/combat/projectile_profile.gd")
static func in_reach(worker:Node3D,enemy:Node3D) -> bool:
 if not worker._valid_enemy(enemy):return false
 if not WorkerRole.is_ranged(worker.role):return CombatRules.can_melee(worker,enemy)
 var profile:Dictionary=worker.Equipment.projectile_profile(worker.get_equipment_loadout().key)
 if not Profile.valid(profile) or worker.Loadout.ammunition_count(worker._equipment_loadout)==0:return false
 return Profile.in_range(worker._world.to_local(worker.global_position)+Vector3.UP*0.85,worker._world.to_local(enemy.global_position)+Vector3.UP*0.85,profile) and Vision.visible(worker,enemy)
static func tick(worker:Node3D,delta:float) -> void:
 if worker.state==worker.State.DIRECT_MOVE and worker.is_moving:return
 var enemy:Node3D=worker._knight_target.get_ref() as Node3D if worker._knight_target!=null else null
 if not in_reach(worker,enemy):
  worker._knight_target=null
  worker._combat_time=0.0
  worker._stop_combat_route()
  enemy=null
 if enemy==null:
  worker._knight_scan_time-=delta
  if worker._knight_scan_time<=0.0 and worker._heavy_poll_ready() and worker.automatic_targeting:
   worker._knight_scan_time=0.5
   worker.polling_metrics.knight_scans+=1
   var nearest:float=INF
   for candidate:Node3D in worker.get_tree().get_nodes_in_group("voxel_enemies"):
    if not in_reach(worker,candidate):continue
    var distance:float=worker.global_position.distance_squared_to(candidate.global_position)
    if distance<nearest:nearest=distance;enemy=candidate
 if enemy==null:
  worker.state=worker.State.GUARDING
  return
 worker._knight_target=weakref(enemy)
 worker._tick_knight(delta)
