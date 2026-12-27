extends "res://diagnostics/strategy/natural_invasion_open_contacts_guard_test.gd"
## PRIVATE authored training registered profile900s/90s/waves1,2,3; fresh world, no grants.
## Standard main300/60/2,4,6 is unchanged. Minimal two-log first knight,
## parallel paid ore then only automatic rack demand, distinct group guard cells.
func exercise(seed_value:int,map_layout:String="single.v1") -> bool:
 var args := OS.get_cmdline_user_args()
 if not args.is_empty():
  if not check(args.size()==2 and args[0]=="--seed" and args[1].is_valid_int(), "expected a single numeric map seed"): return false
  seed_value = args[1].to_int()
  if not check(seed_value>=1 and seed_value<=2147483647, "fixed seed is in the playable range"): return false
 return await super.exercise(seed_value,map_layout)

func _start_natural_world(seed_value:int,map_layout:String) -> VoxelWorldManager:
 var scene:Node3D=load("res://scenes/main.tscn").instantiate()
 var candidate:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 candidate.generate_on_ready=false;candidate.enable_controls=false;candidate.island_seed=seed_value;candidate.map_layout=map_layout;candidate.new_game_mode=Rules.Mode.INVASION;candidate.new_game_rule_profile=Rules.PROFILE_TRAINING
 root.add_child(scene);current_scene=scene
 for frame in range(5):await process_frame
 var flow:GameFlowManager=scene.get_node("GameFlowManager")
 if not flow.start_new_game():return null
 var deadline:int=Time.get_ticks_msec()+120000
 while (candidate.is_world_generating() or candidate.is_world_loading() or not candidate.game_session.active) and Time.get_ticks_msec()<deadline:await process_frame
 for frame in range(15):await physics_frame
 var pf:VoxelPathfinder=candidate.get_node("VoxelPathfinder")
 while pf._ordinary_pending and Time.get_ticks_msec()<deadline:await physics_frame
 flow.pause_game()
 active.session_seed = candidate.game_session.seed_value
 check(active.session_seed==seed_value,"running session uses the selected seed")
 startup_clock={"elapsed_game_seconds":candidate.game_session.elapsed_seconds,"preparation_remaining":candidate.wave_director.remaining,"default_preparation":candidate.game_session.invasion_profile().preparation,"phase":candidate.wave_director.phase}
 check(candidate.game_session.mode==Rules.Mode.INVASION and candidate.wave_director.phase==0 and is_equal_approx(candidate.wave_director.remaining+candidate.game_session.elapsed_seconds,float(candidate.game_session.invasion_profile().preparation)),"ordinary initialization frames consume only their actual game time from default preparation")
 active.original_actor_ids=[]
 for actor:WorkerAI in candidate.get_workers():active.original_actor_ids.append(candidate.get_entity_id(actor))
 check(candidate.game_session.rule_profile==Rules.PROFILE_TRAINING and candidate.wave_director.rule_profile==Rules.PROFILE_TRAINING and Rules.INVASION_PREPARATION==300.0,"actual registered Training with unchanged Standard globals")
 return candidate
func observe(force:bool=false) -> void:
 if micro_enabled and is_instance_valid(world) and world.game_session.status==Session.Status.RUNNING:focus_visible_target()
 if is_instance_valid(world):observe_army_health(force)
 if not is_instance_valid(world) or not world.game_session.active or world.wave_director==null:return
 for task:Dictionary in world.get_task_manager().tasks:
  if task.get("automatic",false):
   if task.get("recipe_key","")=="carpentry.planks":automatic_plank_producer_seen=true
   if task.get("recipe_key","")=="forge.sword":automatic_sword_producer_seen=true
 super.observe(force)
func available_miner(actor:WorkerAI) -> bool:
 return actor.is_alive() and actor.state!=WorkerAI.State.FALLING and world.get_entity_id(actor) in active.original_actor_ids and actor.role==WorkerAI.Role.CIVILIAN and actor.carried_material==C.BlockType.AIR and actor.current_task.is_empty()

func free_civilian() -> WorkerAI:
 for actor:WorkerAI in world.get_workers():
  if available_miner(actor):return actor
 return null
func guard_all() -> bool:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder");var ids:Array[int]=[]
 var knight:WorkerAI=null
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:ids.append(world.get_entity_id(actor));knight=actor
 if ids.is_empty():return false
 var cell:Vector3i=Vector3i(-1,-1,-1);var score:float=INF
 for point:int in pf.astar.get_point_ids():
  var candidate:Vector3i=I.cell_of(point);var d:float=Vector3(candidate).distance_squared_to(Vector3(world.base_cell))
  if d<score and not pf.find_path_from_occupied_start(knight.current_cell,candidate).is_empty():cell=candidate;score=d
 if cell.x<0:return false
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,ids,cell)).accepted==ids.size(),"ordinary group Defend places actual paid army near crystal"):return false
 var cells:Dictionary={}
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:cells[actor.unit_order.cell]=true
 active.group_guard_cells=cells.keys();checkpoint()
 return check(cells.size()==ids.size(),"ordinary group planner gives distinct actual guard destinations")
func live_army() -> Array[WorkerAI]:
 var result:Array[WorkerAI]=[]
 for actor:WorkerAI in world.get_workers():
  if actor.role==WorkerAI.Role.KNIGHT:result.append(actor)
 return result
func parallel_contact(excluded_actors:Array,excluded_targets:Array) -> Dictionary:
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var supports:Array[Vector3i]=[]
 for point:int in pf.astar.get_point_ids():supports.append(I.cell_of(point))
 supports.sort_custom(func(a:Vector3i,b:Vector3i):return Vector3(a).distance_squared_to(Vector3(world.base_cell))<Vector3(b).distance_squared_to(Vector3(world.base_cell)))
 for stand:Vector3i in supports:
  for direction:Vector3i in VoxelPathfinder.CARDINAL:
   for dy:int in range(3):
    var target:Vector3i=stand+direction+Vector3i.UP*dy
    if target in excluded_targets or world.get_voxel_material(target)!=C.BlockType.ORE:continue
    for actor:WorkerAI in world.get_workers():
     if actor in excluded_actors or not available_miner(actor):continue
     if actor._block_work_cell({"type":TaskManager.TaskType.MINE,"target_cell":target},stand)==target and not pf.find_path_from_occupied_start(actor.current_cell,stand).is_empty():return {"actor":actor,"target":target}
 return {}

func arm_two_more() -> bool:
 micro_enabled=true
 active.stage="minimum_demand_parallel_army";active.army_target=4;active.reinforcements_started_at=world.game_session.elapsed_seconds
 var checkpoint_data:Dictionary=world.serialize()
 check(SaveValidator.validate(checkpoint_data)==OK,"fresh minimum paid first-knight state validates in actual Invasion")
 var f=FileAccess.open("res://output/natural-minimum-invasion-first-paid.var",FileAccess.WRITE);f.store_var(checkpoint_data);f.close()
 active.remaining_original_logs=physical_count(C.BlockType.WOOD_LOG)
 check(active.remaining_original_logs==1 and automatic_plank_producer_seen and automatic_sword_producer_seen,"fresh first knight uses two natural logs and actual automatic recipes")
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 if not check(await until(func():return not pf._ordinary_pending,15.0),"coherent ordinary graph ready for group guard and parallel ore"):return false
 if not guard_all():return false
 for entry:Dictionary in active.stockpiles:
  if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_STOCKPILE_FILTER,entry.cell,{"material_key":entry.material_key,"max_count":2})).accepted==1,"ordinary filters allow two incoming paid ingredients"):return false
 # Empty rack already requests the next sword. Do not queue duplicate manual
 # Carpenter/Forge jobs; ordinary demand creates only its needed paid recipes.
 var miners:Array=[];var targets:Array=[]
 for index:int in range(2):
  var contact:Dictionary=parallel_contact(miners,targets)
  if not check(not contact.is_empty(),"distinct original civilian has real reachable extra ore"):return false
  var actor:WorkerAI=contact.actor;var target:Vector3i=contact.target
  if not check(world.execute_game_command(world.make_world_command(Cmd.Kind.MINE,target)).accepted==1,"ordinary parallel ore marker accepted"):return false
  var marker:TaskMarker3D=null
  for candidate:TaskMarker3D in world.get_task_markers():
   if candidate.anchor==target:marker=candidate
  if not check(marker!=null and world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER,[world.get_entity_id(actor)],Vector3i.ZERO,world.get_entity_id(marker),marker.revision)).accepted==1,"original civilian assigned to paid extra ore work"):return false
  miners.append(actor);targets.append(target)
 active.parallel_mine_targets=targets;checkpoint()
 _sample_preparation_trace("parallel-start",true)
 for index:int in range(2):
  var actor:WorkerAI=miners[index];var target:Vector3i=targets[index]
  var mined:bool=await until(func():return world.get_voxel_material(target)==C.BlockType.AIR and not actor._marker_spawn_pending,120.0)
  if not mined:_sample_preparation_trace("parallel-timeout",true)
  if not check(mined,"real parallel extra ore excavation completes"):return false
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(actor)])).accepted==1,"ordinary Stop releases completed extra mining")
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(actor)])).accepted==1,"ordinary Return work restores extra miner hauling")
 var rack=world.get_rack_at(active.rack)
 while live_army().size()<3 and world.game_session.status==Session.Status.RUNNING:
  var originals_alive:int=0
  for actor:WorkerAI in world.get_workers():
   if world.get_entity_id(actor) in active.original_actor_ids:originals_alive+=1
  if not check(originals_alive>=3,"three original living actors remain available for authored army target"):return false
  if not check(await until(func():return rack.has_equipment() and free_civilian()!=null,180.0),"ordinary automatic Forge and transport supply next actual rack sword"):return false
  var existing_ids:Array[int]=[]
  for actor:WorkerAI in live_army():existing_ids.append(actor.get_equipment_resource_id())
  var paid_id:int=int(rack.get_equipment_loadout().items[0].resource_id);var actor:WorkerAI=free_civilian()
  if not check(paid_id>0 and paid_id not in existing_ids,"next paid sword distinct from all living military equipment"):return false
  if not check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm selects another original civilian"):return false
  if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,120.0),"actual reinforcement physically equips its paid sword"):return false
  check(actor.get_equipment_resource_id()==paid_id,"new owner retains exact paid sword including legitimate recovered equipment")
  if not guard_all():return false
  active.paid_army_sword_ids=[]
  for fighter:WorkerAI in live_army():active.paid_army_sword_ids.append(fighter.get_equipment_resource_id())
  active.last_reinforcement_time=world.game_session.elapsed_seconds;checkpoint()
 active.reinforcements_ready_at=world.game_session.elapsed_seconds;checkpoint()
 if live_army().size()!=3:return false
 active.three_army_ready_at=world.game_session.elapsed_seconds
 # The third extra ore is chosen only AFTER the first two excavations and
 # paid reinforcements, using the now-coherent live terrain, not a stale
 # simultaneously-selected contact whose support may have been removed.
 if not check(await until(func():return not pf._ordinary_pending and free_civilian()!=null,60.0),"one ordinary original civilian available for adaptive fourth ingredient"):return false
 var final_contact:Dictionary=parallel_contact([],[])
 if not check(not final_contact.is_empty(),"third extra ore contact is recomputed on actual post-excavation terrain"):return false
 var fourth_miner:WorkerAI=final_contact.actor
 if not await mine(fourth_miner,final_contact.target):return false
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(fourth_miner)])).accepted==1,"ordinary Stop ends adaptive extra ore assignment")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(fourth_miner)])).accepted==1,"ordinary Return work restores remaining civilian")
 var survey:Dictionary=V.inspect_start(world)
 if not check(not survey.wood_contact.is_empty(),"reachable actual second natural tree remains available"):return false
 var another_tree:TreeEntity=world.resolve_entity(survey.wood_contact.entity_id)
 if not check(another_tree!=null and world.execute_game_command(world.make_game_command(Cmd.Kind.CHOP,[],Vector3i.ZERO,world.get_entity_id(another_tree))).accepted==1,"ordinary second tree Chop funds fourth sword plank"):return false
 active.fourth_ore_target=final_contact.target;active.second_tree_id=world.get_entity_id(another_tree);checkpoint()
 if not check(await until(func():return rack.has_equipment() and free_civilian()!=null,180.0),"remaining original civilian actually produces and supplies fourth funded sword"):return false
 var fourth_sword:int=int(rack.get_equipment_loadout().items[0].resource_id);var fourth_actor:WorkerAI=free_civilian()
 if not check(fourth_sword>0 and live_army().all(func(a:WorkerAI):return a.get_equipment_resource_id()!=fourth_sword),"fourth paid sword has unique live ownership"):return false
 if not check(world.execute_game_command(world.make_rearm_command(fourth_actor,rack)).accepted==1,"ordinary fourth Rearm accepted"):return false
 if not check(await until(func():return fourth_actor.role==WorkerAI.Role.KNIGHT,120.0),"fourth original civilian physically equips its actual sword"):return false
 check(fourth_actor.get_equipment_resource_id()==fourth_sword,"fourth knight retains exact natural sword ID")
 if not guard_all():return false
 active.paid_army_sword_ids=[]
 for actor:WorkerAI in live_army():active.paid_army_sword_ids.append(actor.get_equipment_resource_id())
 active.reinforcements_ready_at=world.game_session.elapsed_seconds;active.army_target_achieved=live_army().size()==4
 var flow:GameFlowManager=current_scene.get_node("GameFlowManager")
 if not check(flow.pause_game(),"ordinary Pause holds actually earned four-knight checkpoint"):return false
 var army_saved:Dictionary=world.serialize();var army_bytes:PackedByteArray=var_to_bytes(army_saved)
 if not check(SaveValidator.validate(army_saved)==OK,"actual funded army checkpoint validates before continued waves"):return false
 var army_file=FileAccess.open("res://output/natural-adaptive4-army.var",FileAccess.WRITE);army_file.store_var(army_saved);army_file.close()
 if not check(world.deserialize(army_saved)==OK,"ordinary Load restores earned four-army and phase"):return false
 var load_deadline:int=Time.get_ticks_msec()+60000
 while world.is_world_loading() and Time.get_ticks_msec()<load_deadline:await process_frame
 check(not world.is_world_loading() and var_to_bytes(army_saved)==army_bytes,"four-army Load preserves caller bytes")
 var actual_ids:Array=[]
 for actor:WorkerAI in live_army():actual_ids.append(actor.get_equipment_resource_id())
 var expected_ids:Array=active.paid_army_sword_ids.duplicate();actual_ids.sort();expected_ids.sort()
 check(actual_ids==expected_ids and world.wave_director.serialize()==army_saved.wave_director and is_equal_approx(world.game_session.elapsed_seconds,float(army_saved.game_session.elapsed_seconds)),"four actual swords, wave progress and game clock remain exact")
 if not check(flow.resume_game(),"ordinary Resume continues paid army after Load"):return false
 active.mid_army_load_completed=true;checkpoint()
 return live_army().size()==4

var micro_enabled:bool=false
var last_focus_at:float=-1.0
var last_focus_id:int=0
var focus_commands:int=0
var training_held:Dictionary={}
func focus_visible_target() -> void:
 var now:float=world.game_session.elapsed_seconds
 if now-last_focus_at<0.4:return
 last_focus_at=now
 var held:int=0
 for actor:WorkerAI in live_army():
  if actor.unit_order.kind==6:held+=1;continue
  if actor.unit_order.kind!=3:continue
  var goal:Vector3i=actor.unit_order.cell
  if actor.current_cell==goal and actor._at_anchor or not actor._at_anchor and actor._segment_to==goal:
   var id:int=world.get_entity_id(actor)
   if check(world.execute_game_command(world.make_game_command(Cmd.Kind.HOLD_POSITION,[id])).accepted==1,"ordinary Hold preserves reached or committed training formation stand"):
    training_held[id]=actor.get_equipment_resource_id();held+=1
 active.training_held_max=maxi(int(active.get("training_held_max",0)),held)
 active.training_held_exact_equipment=training_held.duplicate()

var health_samples:Array=[]
var last_health_sample:float=-5.0
func observe_army_health(force:bool=false) -> void:
 if not world.game_session.active:return
 var now:float=world.game_session.elapsed_seconds
 if not force and now-last_health_sample<5.0:return
 last_health_sample=now
 var rows:Array=[]
 for actor:WorkerAI in world.get_workers():rows.append({"id":world.get_entity_id(actor),"role":actor.role,"health":actor.health,"cell":actor.current_cell,"state":actor.state,"moving":actor.is_moving,"traffic_waiting":actor._traffic_waiting,"goal":actor._path.back() if not actor._path.is_empty() else actor.current_cell,"sword_id":actor.get_equipment_resource_id() if actor.role==WorkerAI.Role.KNIGHT else 0})
 health_samples.append({"time":now,"actors":rows,"stage":active.get("stage","")})
 var trace_file=FileAccess.open("res://output/natural-army-health.json",FileAccess.WRITE);trace_file.store_string(JSON.stringify(health_samples,"  "));trace_file.close()

func finish_probe(ok:bool) -> void:
 if not is_instance_valid(world):
  print("FAIL: natural Invasion world unavailable");quit(1);return
 observe(true)
 active.first_defender_completed=ok;active.first_defender_game_seconds=world.game_session.elapsed_seconds
 active.startup_clock=startup_clock
 active.prototype_rule_profile={"preparation":900.0,"break":90.0,"waves":[1,2,3],"authorship":"Blockhold training experiment, not Castle Story measurement"}
 check(Engine.time_scale==1.0 and world.game_session.mode==Rules.Mode.INVASION,"natural playtest retains ordinary time and Invasion mode")
 if ok and world.game_session.status==Session.Status.RUNNING:
  active.extra_army_completed=await arm_two_more()
 if ok and world.game_session.status==Session.Status.RUNNING:
  check(guard_all(),"ordinary group guard remains active for actual default waves")
  active.stage="three_knights_no_extra_walls_defense";checkpoint()
 # The runner has a separate wall-clock watchdog. Waves use simulation time.
 var defense_start:float=world.game_session.elapsed_seconds
 while world.game_session.status==Session.Status.RUNNING and world.game_session.elapsed_seconds-defense_start<1200.0:
  observe()
  await physics_frame
 observe()
 active.defense_elapsed_seconds=world.game_session.elapsed_seconds-defense_start
 var ended:bool=world.game_session.status!=Session.Status.RUNNING
 check(ended,"actual authored training hostile waves produce a natural match result")
 observe(true)
 var total:int=0
 for count:int in world.game_session.invasion_profile().wave_counts:total+=count
 check(world.game_session.status==Session.Status.VICTORY and world.wave_director.completed_waves==world.game_session.invasion_profile().wave_counts.size() and world.wave_director.total_defeated==total,"all authored training waves actually defeated without debug grants")
 active.outcome=Session.Status.keys()[world.game_session.status]
 active.elapsed_game_seconds=world.game_session.elapsed_seconds
 active.wall_seconds=float(Time.get_ticks_msec()-wall_started)/1000.0
 active.phase_history=history
 active.default_preparation=world.game_session.invasion_profile().preparation
 active.default_break=world.game_session.invasion_profile().break_seconds
 active.default_wave_counts=world.game_session.invasion_profile().wave_counts
 active.crystal_health=world.get_home_crystal().health
 active.total_spawned=world.wave_director.total_spawned;active.total_defeated=world.wave_director.total_defeated
 active.completed_waves=world.wave_director.completed_waves
 var flow:GameFlowManager=current_scene.get_node("GameFlowManager")
 if ended:check(flow.state==GameFlowManager.State.GAME_OVER and flow._game_over.visible,"actual natural match result exposes the ordinary result screen")
 if DisplayServer.get_name()!="headless":
  await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/natural-training-terminal.png")==OK,"actual GPU terminal match result captured before end Load")
 var saved:Dictionary=world.serialize()
 var validation:Error=SaveValidator.validate(saved)
 check(validation==OK,"actual natural end state validates with deaths, paid gear and live wave receipts")
 var f=FileAccess.open("res://output/natural-invasion-final.var",FileAccess.WRITE);f.store_var(saved);f.close()
 if validation==OK:
  check(world.deserialize(saved)==OK,"actual natural result restores without inventing gear or waves")
  var deadline:int=Time.get_ticks_msec()+60000
  while world.is_world_loading() and Time.get_ticks_msec()<deadline:await process_frame
  check(world.game_session.status==saved.game_session.status and world.wave_director.total_spawned==active.total_spawned,"Load preserves the observed natural match outcome and actual issued enemies")
 rows.append(active.duplicate(true));checkpoint();await F.close(self)
 print("%s: authored training fresh four-knight playtest (%d checks,%d failures; outcome=%s; first_defender=%s)" % ["PASS" if failures==0 else "FAIL",checks,failures,active.outcome,ok]);quit(0 if failures==0 else 1)

## Read-only observer: no commands, path searches, time changes or stat overrides.
var _preparation_rows:Array=[]
var _preparation_last:float=-100.0
var _preparation_statuses:Dictionary={}
func _preparation_status(message:String,actor_id:int)->void:
 _preparation_statuses[actor_id]=message
func _sample_preparation_trace(label:String="",snapshot:bool=false)->void:
 if not is_instance_valid(world) or not world.game_session.active:return
 var now:float=world.game_session.elapsed_seconds
 if label.is_empty() and (active.get("stage","") not in ["first_defender_stations","first_defender_warehouse","first_defender_supply","minimum_demand_parallel_army"] or now-_preparation_last<5.0):return
 _preparation_last=now
 var actors:Array=[]
 for actor:WorkerAI in world.get_workers():
  var id:int=world.existing_entity_id(actor);var callback:Callable=_preparation_status.bind(id)
  if not actor.status_changed.is_connected(callback):actor.status_changed.connect(callback)
  var marker:TaskMarker3D=actor.assigned_marker()
  actors.append({"id":id,"role":actor.role,"state":WorkerAI.State.keys()[actor.state],"cell":actor.current_cell,"position":actor.global_position,"at_anchor":actor._at_anchor,"segment_to":actor._segment_to,"path":actor._path.duplicate(),"path_index":actor._path_index,"task":actor.current_task.duplicate(true),"marker_id":world.existing_entity_id(marker) if is_instance_valid(marker) else 0,"marker_pending":actor._marker_spawn_pending,"marker_navigation_waiting":actor._marker_navigation_waiting,"marker_task_id":actor._marker_mine_task_id,"carried_material":actor.carried_material,"last_status":_preparation_statuses.get(id,"")})
 var targets:Array=[]
 for target:Vector3i in active.get("parallel_mine_targets",[]):targets.append({"cell":target,"material":world.get_voxel_material(target)})
 _preparation_rows.append({"time":now,"label":label,"actors":actors,"targets":targets,"tasks":world.get_task_manager().tasks.duplicate(true),"navigation_pending":world.get_node("VoxelPathfinder")._ordinary_pending,"work":preload("res://scripts/ui/work_diagnostics.gd").capture(world.get_task_manager())})
 var file=FileAccess.open("res://output/preparation-passive-trace.json",FileAccess.WRITE);file.store_string(JSON.stringify(_preparation_rows,"  "));file.close()
 if snapshot:
  file=FileAccess.open("res://output/preparation-"+label+".var",FileAccess.WRITE);file.store_var(world.serialize());file.close()
