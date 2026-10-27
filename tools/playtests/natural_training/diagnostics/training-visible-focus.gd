extends "res://diagnostics/training-front-defend.gd"
## Authored player strategy: paid economy, ordinary Defend and explicit group Attack.
## Only select a new target when an actual knight sees it within its real sense radius.
const CommanderVision=preload("res://scripts/combat/unit_line_of_sight.gd")
var commander_target_id:int=0
var commander_next_scan:float=0.0
var commander_orders:Array=[]
var trace_attempts:Array=[]
var trace_statuses:Array=[]
var trace_recording:bool=false
func focus_visible_target()->void:
 super.focus_visible_target()
 var now:float=world.game_session.elapsed_seconds
 if now<commander_next_scan:return
 commander_next_scan=now+0.5
 var army:Array[WorkerAI]=live_army()
 if army.is_empty():return
 var target:Node3D=world.resolve_entity(commander_target_id) as Node3D if commander_target_id>0 else null
 var observer_id:int=0
 if not army[0]._valid_enemy(target):
  target=null
  var best:float=INF
  for candidate:Node3D in get_nodes_in_group("voxel_enemies"):
   if not army[0]._valid_enemy(candidate):continue
   var seen_by:int=0
   for actor:WorkerAI in army:
    if actor.global_position.distance_squared_to(candidate.global_position)<=actor.knight_sense_radius*actor.knight_sense_radius and CommanderVision.visible(actor,candidate):
     seen_by=world.get_entity_id(actor)
     break
   if seen_by==0:continue
   var score:float=candidate.global_position.distance_squared_to(world.get_home_crystal().global_position)
   if score<best:best=score;target=candidate;observer_id=seen_by
 if target==null:
  if commander_target_id>0:
   commander_target_id=0
   check(guard_all(),"ordinary group Defend regroups survivors after the previous visible target is gone")
  return
 var target_id:int=world.get_entity_id(target)
 var ids:Array[int]=[]
 for actor:WorkerAI in army:
  if actor.unit_order.kind!=preload("res://scripts/combat/unit_order.gd").Kind.ATTACK or actor.unit_order.target_id!=target_id:ids.append(world.get_entity_id(actor))
 if ids.is_empty():return
 var trace_before:Array=[]
 for actor:WorkerAI in army:
  var actor_id:int=world.get_entity_id(actor)
  if actor_id not in ids:continue
  trace_before.append({"id":actor_id,"state":WorkerAI.State.keys()[actor.state],"alive":actor.is_alive(),"health":actor.health,"at_anchor":actor._at_anchor,"cell":actor.current_cell,"segment_to":actor._segment_to,"moving":actor.is_moving,"order":actor.unit_order.duplicate(true)})
  var callback:Callable=_trace_status.bind(actor_id)
  if not actor.status_changed.is_connected(callback):actor.status_changed.connect(callback)
 var trace_pending:bool=world.get_node("VoxelPathfinder")._ordinary_pending
 trace_statuses=[];trace_recording=true
 var result:Dictionary=world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,ids,Vector3i.ZERO,target_id))
 trace_recording=false
 var trace_after:Array=[]
 for actor:WorkerAI in army:
  if world.get_entity_id(actor) in ids:trace_after.append({"id":world.get_entity_id(actor),"order":actor.unit_order.duplicate(true),"state":WorkerAI.State.keys()[actor.state]})
 var attempt:Dictionary={"time":now,"ids":ids.duplicate(),"target_id":target_id,"target_cell":target.current_cell,"target_position":target.global_position,"target_at_anchor":target.get("_at_anchor"),"target_segment_to":target.get("_segment_to"),"pending_before":trace_pending,"reply":result.duplicate(true),"before":trace_before,"after":trace_after,"synchronous_statuses":trace_statuses.duplicate(true)}
 trace_attempts.append(attempt)
 if int(result.accepted)!=ids.size():
  var snapshot_path:String="res://output/rejected-attack-"+str(trace_attempts.size())+".var"
  var snapshot_file=FileAccess.open(snapshot_path,FileAccess.WRITE);snapshot_file.store_var(world.serialize());snapshot_file.close();attempt.snapshot=snapshot_path
  var candidates:Array=[]
  for actor:WorkerAI in army:
   if world.get_entity_id(actor) in ids and (actor.unit_order.kind!=preload("res://scripts/combat/unit_order.gd").Kind.ATTACK or actor.unit_order.target_id!=target_id):candidates.append({"id":world.get_entity_id(actor),"contacts":_trace_static_contacts(actor,target)})
  attempt.rejected_actor_geometry=candidates
 var trace_file=FileAccess.open("res://output/commander-command-attempts.json",FileAccess.WRITE);trace_file.store_string(JSON.stringify(trace_attempts,"  "));trace_file.close();active.commander_attempts=trace_attempts.duplicate(true)

 if not check(result.accepted==ids.size(),"ordinary player group Attack accepts the observed hostile without granting resources or stats"):return
 commander_target_id=target_id
 commander_orders.append({"time":now,"actor_ids":ids,"target_id":target_id,"observed_by":observer_id,"accepted":result.accepted,"enemy_health":target.health,"target_position":target.global_position})
 active.commander_strategy="coverage_aware_Defend_plus_explicit_visible_group_Attack"
 active.commander_orders=commander_orders.duplicate(true)
 checkpoint()

func _trace_status(message:String,actor_id:int)->void:
 if trace_recording:trace_statuses.append({"id":actor_id,"message":message})
func _trace_static_contacts(actor:WorkerAI,target:Node3D)->Array:
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder");var result:Array=[];var seen:Dictionary={}
 var centers:Array[Vector3i]=preload("res://scripts/ai/worker_targeting.gd").occupied_contact_cells(target)
 var start:Vector3i=actor.current_cell if actor._at_anchor else actor._segment_to
 for center:Vector3i in centers:
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in range(-1,2):
    var cell:Vector3i=center+direction+Vector3i.UP*dy
    if seen.has(cell) or cell in centers or not nav.is_walkable(cell):continue
    seen[cell]=true
    if not CombatRules.can_melee_from(world,nav,cell,world.to_global(nav.surface_position(cell)),target):continue
    var route:Array[Vector3i]=nav.find_path_from_occupied_start(start,cell,centers)
    var blocker:WorkerAI=world.worker_traffic.blocker(actor,cell)
    result.append({"cell":cell,"static_route_size":route.size(),"stand_available":world.worker_traffic.stand_available(actor,cell),"blocker_id":world.existing_entity_id(blocker) if is_instance_valid(blocker) else 0})
 return result
