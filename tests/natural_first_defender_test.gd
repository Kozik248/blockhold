extends "res://tests/natural_defender_fixture.gd"
## Long end-to-end Sandbox acceptance, actual generated siege12345 and paid sword.
## No terrain/item/speed/health grants. Invasion victory is a separate contract.
const SaveValidator=preload("res://scripts/system/save_state_validator.gd")
func artifact_path(suffix:String) -> String:
 return "res://output/%s-%s" % [get_script().resource_path.get_file().get_basename(),suffix]
var samples:Array=[]
var last_sample:float=-5.0
func observe_supply(force:bool=false) -> void:
 if not is_instance_valid(world) or not world.game_session.active:return
 for task:Dictionary in world.get_task_manager().tasks:
  if task.get("automatic",false):
   if task.get("recipe_key","")=="carpentry.planks":automatic_plank_producer_seen=true
   if task.get("recipe_key","")=="forge.sword":automatic_sword_producer_seen=true
 var now:float=world.game_session.elapsed_seconds
 if not force and now-last_sample<5.0:return
 last_sample=now
 var manager:TaskManager=world.get_task_manager()
 var diagnostic=preload("res://scripts/ui/work_diagnostics.gd")
 var snapshot:Dictionary=diagnostic.capture(manager)
 var actors:Array=[];var tasks:Array=[];var resources:Array=[]
 for actor:WorkerAI in world.get_workers():actors.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"role":actor.role,"state":actor.state,"task":actor.current_task.duplicate(true),"cargo":int(actor.carried_material),"cargo_id":actor.carried_resource_id,"reason":actor.last_interrupt_reason,"moving":actor.is_moving,"at_anchor":actor._at_anchor,"path":actor._path.duplicate(),"path_index":actor._path_index,"segment_to":actor._segment_to,"waypoint_index":actor._waypoint_index,"waypoint_count":actor._waypoints.size(),"yield_goal":actor._traffic_resume_goal,"yield_for":actor._traffic_yield_for,"yield_seen":actor._traffic_yield_seen,"yield_cell":actor._traffic_yield_cell,"traffic_waiting":actor._traffic_waiting,"traffic_waited":actor._traffic_waited,"order":actor.unit_order.duplicate(true)})
 for task:Dictionary in manager.tasks:tasks.append({"task":task.duplicate(true),"reason":diagnostic.task_reason(manager,task,snapshot)})
 for body:Node3D in world.get_node("Debris").get_children():
  if body is DebrisBlock and (not body.pool_active or body.pool_release_pending):continue
  if not (body is DebrisBlock or body is StoredResource):continue
  resources.append({"id":body.resource_id,"material":int(body.material_id),"stored":body.stored,"available":body.is_available(),"position":world.to_local(body.global_position)})
 samples.append({"time":now,"stage":active.get("stage",""),"actors":actors,"tasks":tasks,"snapshot":snapshot,"resources":resources})
 var f=FileAccess.open(artifact_path("supply.json"),FileAccess.WRITE);f.store_string(JSON.stringify(samples,"  "));f.close()
func until(condition:Callable,seconds:float) -> bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:
  observe_supply();await physics_frame
 observe_supply(true);return condition.call()
func finish_probe(ok:bool) -> void:
 active.first_defender_completed=ok
 if is_instance_valid(world):
  observe_supply(true)
  var terminal=FileAccess.open(artifact_path("terminal.var"),FileAccess.WRITE);terminal.store_var(world.serialize());terminal.close()
  active.first_defender_game_seconds=world.game_session.elapsed_seconds
  check(Engine.time_scale==1.0 and world.game_session.mode==0,"normal Sandbox and unaccelerated simulation retained")
  check(world.get_workers().size()==4,"all four original actors survive natural first defender economy")
  var original_ids:Array=[];var knights:int=0
  for actor:WorkerAI in world.get_workers():
   original_ids.append(world.get_entity_id(actor))
   check(actor.is_alive() and actor.move_speed==1.5,"original actor keeps normal speed and health")
   if actor.role==WorkerAI.Role.KNIGHT:
    knights+=1;check(int(actor.get_equipment_resource_id())==int(active.get("sword_resource_id",-1)),"natural knight owns exact paid sword before SaveLoad")
  check(ok and knights==1,"one actual paid knight completed without granting gear")
  if ok:
   check(physical_count(C.BlockType.WOOD_LOG)==1,"minimum four-plank path consumes exactly two of three original natural logs")
   active.unconsumed_natural_logs=physical_count(C.BlockType.WOOD_LOG)
   check(automatic_plank_producer_seen and automatic_sword_producer_seen,"ordinary rack demand produced both paid dependency recipes without manual duplicate batches")
   active.automatic_plank_producer_seen=automatic_plank_producer_seen;active.automatic_sword_producer_seen=automatic_sword_producer_seen
   for body:DebrisBlock in world.get_loose_resources():
    if body.material_id==C.BlockType.WOOD_LOG:check(body.resource_id in active.initial_remaining_log_ids,"remaining log retains one original harvested identity")
   var flow:GameFlowManager=current_scene.get_node("GameFlowManager")
   check(flow.pause_game(),"ordinary Pause freezes earned state for checkpoint")
   var saved:Dictionary=world.serialize();var before:PackedByteArray=var_to_bytes(saved)
   check(SaveValidator.validate(saved)==OK,"earned default-time first-defender snapshot validates")
   var f=FileAccess.open(artifact_path("earned.var"),FileAccess.WRITE);f.store_var(saved);f.close()
   check(world.deserialize(saved)==OK,"ordinary Load restores paid natural first defender")
   var deadline:int=Time.get_ticks_msec()+60000
   while world.is_world_loading() and Time.get_ticks_msec()<deadline:await process_frame
   check(not world.is_world_loading(),"ordinary first-defender Load completes")
   check(var_to_bytes(saved)==before,"Load preserves caller checkpoint bytes")
   var loaded_ids:Array=[];knights=0
   for actor:WorkerAI in world.get_workers():
    loaded_ids.append(world.get_entity_id(actor))
    if actor.role==WorkerAI.Role.KNIGHT:
     knights+=1;check(int(actor.get_equipment_resource_id())==int(active.sword_resource_id),"Load preserves exact paid sword owner")
   original_ids.sort();loaded_ids.sort()
   check(original_ids==loaded_ids and knights==1,"Load retains four original IDs and exactly one paid knight")
   check(world.game_session.mode==0 and world.game_session.elapsed_seconds>=float(saved.game_session.elapsed_seconds) and world.game_session.elapsed_seconds<float(saved.game_session.elapsed_seconds)+1.0,"Load retains Sandbox clock without rewinding or acceleration")
   active.original_actor_ids=original_ids;active.load_completed=true
   check(flow.resume_game(),"ordinary Resume reveals the restored paid settlement")
   if DisplayServer.get_name()!="headless":
    var help=current_scene.get_node("MainHUD").first_game_panel
    if help.content.visible:help.toggle.pressed.emit()
    var knight:WorkerAI=null
    for actor:WorkerAI in world.get_workers():
     if actor.role==WorkerAI.Role.KNIGHT:knight=actor;break
    active.native_knight_cell=knight.current_cell
    current_scene.get_node("CameraBase").set_view(knight.global_position+Vector3.UP*0.8,45.0,-65.0,10.0,true)
    for frame in range(8):await process_frame
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(artifact_path("paid.png"))==OK,"native frame records earned settlement and original paid knight")
 rows.append(active.duplicate(true));checkpoint()
 if current_scene!=null:await F.close(self)
 print("%s: natural first defender (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
