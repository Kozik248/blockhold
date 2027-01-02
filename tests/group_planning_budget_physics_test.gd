extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
var checks:int=0
var failures:int=0
var peak_queries:int=0
var samples:Array=[]
var next_sample:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func until(condition:Callable,seconds:float,world:VoxelWorldManager)->bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:
  await physics_frame
  peak_queries=maxi(peak_queries,world.group_orders.last_advance_searches)
  if Engine.get_physics_frames()>=next_sample:
   next_sample=Engine.get_physics_frames()+Engine.physics_ticks_per_second
   var rows:Array=[]
   for id:int in [13,14,19,22,32]:
    var actor:WorkerAI=world.resolve_entity(id) as WorkerAI
    if actor==null:continue
    rows.append({"id":id,"cell":actor.current_cell,"position":world.to_local(actor.global_position),"segment":actor._segment_to,"anchor":actor._at_anchor,"path":actor._path,"index":actor._path_index,"lease":actor._traffic_resume_goal,"for":actor._traffic_yield_for,"moving":actor.is_moving,"active":world.group_orders._arrival_members.get(id).active_ids.keys() if world.group_orders._arrival_members.has(id) else []})
   samples.append({"tick":Engine.get_physics_frames(),"actors":rows})
   var trace:=FileAccess.open("res://output/group-planning-trace.json",FileAccess.WRITE);trace.store_string(JSON.stringify(samples));trace.close()
 return condition.call()
func run()->void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 for z:int in range(1,25):
  for x:int in range(1,25):world.voxels[I.index_of(Vector3i(x,0,z))]=C.BlockType.DIRT
 F.sync(world)
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(2,0,2))
 for index:int in range(1,50):actors.append(F.extra_worker(world,Vector3i(2+index%8,0,2+index/8),true))
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:
  actor.autonomy_enabled=true # Ordinary idle workers may yield; disabling autonomy pins completed goals.
  ids.append(world.get_entity_id(actor))
 for frame:int in range(5):await physics_frame
 check(actors.all(func(a:WorkerAI):return a.is_alive() and a._at_anchor),"50 actual physical capsules settle at distinct initial anchors")
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder");var before:int=nav.ordinary_path_search_count
 var command:Dictionary=world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,ids,Vector3i(18,0,18)))
 check(command.accepted==50 and nav.ordinary_path_search_count-before<=8,"ordinary group command accepts all50 without synchronous query burst")
 for frame:int in range(3):await physics_frame
 check(world.group_orders.requests.size()==1 and actors.all(func(a:WorkerAI):return a.unit_order.kind!=Orders.Kind.MOVE),"real physics frames preserve entire pending group before route preparation completes")
 var snapshot:Dictionary=world.serialize()
 check(snapshot.pending_group_orders.size()==1 and world.deserialize(snapshot)==OK,"actual physics-phase checkpoint restores still-pending50actor intent")
 actors.clear()
 for id:int in ids:actors.append(world.resolve_entity(id) as WorkerAI)
 check(await until(func():return world.group_orders.requests.is_empty(),10.0,world),"restored preparation eventually publishes complete group")
 var goals:Dictionary={}
 for actor:WorkerAI in actors:goals[world.get_entity_id(actor)]=actor.unit_order.cell
 check(actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"all50 exact movement orders exist together at publication")
 var distinct:Dictionary={}
 for cell:Vector3i in goals.values():distinct[cell]=true
 check(distinct.size()==50,"committed50actor formation has50 distinct actual slots")
 var started:int=Time.get_ticks_msec()
 var physics_started:int=Engine.get_physics_frames()
 for frame:int in range(180):
  await physics_frame
  peak_queries=maxi(peak_queries,world.group_orders.last_advance_searches)
 check(actors.any(func(a:WorkerAI):return not a._at_anchor or a.current_cell.z>8),"published cohort is physically travelling before second checkpoint")
 var moving_snapshot:Dictionary=world.serialize()
 check(moving_snapshot.pending_group_orders.size()==1 and moving_snapshot.pending_group_orders[0].version==4 and moving_snapshot.pending_group_orders[0].destinations==goals,"moving checkpoint stores same50 exact destination IDs and access forest")
 var positions:Dictionary={}
 for actor:WorkerAI in actors:positions[world.get_entity_id(actor)]=actor.global_position
 check(world.deserialize(moving_snapshot)==OK,"actual mid-arrival SaveLoad accepts active forest and movement")
 actors.clear()
 for id:int in ids:actors.append(world.resolve_entity(id) as WorkerAI)
 check(actors.size()==50 and actors.all(func(a:WorkerAI):return a.is_alive() and a.global_position.is_equal_approx(positions[world.get_entity_id(a)])),"load preserves all50 real positions and identities without resetting them to starts or goals")
 var restored_intent:Dictionary=world.serialize()
 check(restored_intent.pending_group_orders.size()==1 and restored_intent.pending_group_orders[0].destinations==goals,"loaded pending routes keep exact original per-ID goals")
 check(await until(func():return world.group_orders.requests.is_empty(),10.0,world),"moving forest rebuild completes under same global query budget")
 check(actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE and a.unit_order.cell==goals[world.get_entity_id(a)]),"reconstructed physical cohort republishes all original targets")
 var remaining_seconds:float=maxf(0.0,90.0-float(Engine.get_physics_frames()-physics_started)/Engine.physics_ticks_per_second)
 var arrived:bool=await until(func():return actors.all(func(a:WorkerAI):return a.current_cell==goals[world.get_entity_id(a)] and a._at_anchor and not a.is_moving),remaining_seconds,world)
 var arrival_wall_msec:int=Time.get_ticks_msec()-started
 check(arrived,"all50 real capsules physically reach their own slots without teleport or time scaling")
 check(peak_queries<=8,"every observed group preparation step stays within8 native queries")
 check(actors.all(func(a:WorkerAI):return a.is_alive() and world.get_entity_id(a) in ids),"physical movement preserves all original50 identities and life states")
 if arrived:
  for frame:int in range(3):await physics_frame
  check(world.group_orders._formations.is_empty() and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.AUTO),"whole cohort releases completed Move goals back to ordinary autonomy")
 var contacts:Array=[]
 for actor:WorkerAI in actors:
  if actor.current_cell==goals[world.get_entity_id(actor)] and not actor.is_moving:continue
  var rows:Array=[]
  for index:int in range(actor.get_slide_collision_count()):
   var hit:KinematicCollision3D=actor.get_slide_collision(index)
   var body:Object=hit.get_collider()
   rows.append({"collider":str(body.get_path()) if body is Node else str(body),"normal":hit.get_normal(),"position":hit.get_position(),"depth":hit.get_depth()})
  contacts.append({"id":world.get_entity_id(actor),"waypoints":actor._waypoints,"waypoint_index":actor._waypoint_index,"velocity":actor.velocity,"contacts":rows,"local_position":world.to_local(actor.global_position),"target_surface":nav.surface_position(actor._segment_to)})
 var diagnostic:=FileAccess.open("res://output/group-planning-contacts.json",FileAccess.WRITE);diagnostic.store_string(JSON.stringify(contacts,"  "));diagnostic.close()
 var observations:Array=[]
 for actor:WorkerAI in actors:observations.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"goal":goals[world.get_entity_id(actor)],"position":actor.global_position,"moving":actor.is_moving,"state":actor.state,"reason":actor.last_interrupt_reason,"path":actor._path.duplicate(),"autonomy":actor.autonomy_enabled,"order":actor.unit_order,"traffic_resume":actor._traffic_resume_goal,"yield_for":actor._traffic_yield_for,"traffic_waiting":actor._traffic_waiting,"path_index":actor._path_index,"segment_to":actor._segment_to,"at_anchor":actor._at_anchor,"yield_cell":actor._traffic_yield_cell,"yield_seen":actor._traffic_yield_seen})
 if DisplayServer.get_name()!="headless":
  root.size=Vector2i(1280,800);scene.get_node("CameraBase").set_view(world.to_global(Vector3(18,1,18)),45,-65,28,true)
  for frame:int in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/group-planning-budget.png")==OK,"native renderer captures actual50actor arrival scene")
  var hud:Node=scene.get_node("HUD");var main_hud:Node=scene.get_node("MainHUD")
  var hud_visible:bool=hud.visible;var main_visible:bool=main_hud.visible
  hud.hide();main_hud.hide()
  for frame:int in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(not hud.visible and not main_hud.visible,"world arrival evidence excludes HUD overlays")
  check(root.get_texture().get_image().save_png("res://output/group-planning-budget-world.png")==OK,"unobstructed native frame exposes whole completed50actor formation")
  hud.visible=hud_visible;main_hud.visible=main_visible
 var f:=FileAccess.open("res://output/group-planning-budget-physics.json",FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"arrived":arrived,"travel_wall_msec":arrival_wall_msec,"peak_group_queries":peak_queries,"physics_frames_elapsed":Engine.get_physics_frames()-physics_started,"arrival_records":world.group_orders.serialize(),"active_layers":world.group_orders._formations.map(func(item):return item.active_ids.keys()),"renderer":DisplayServer.get_name(),"time_scale":Engine.time_scale,"actors":observations,"scope":"Controlled50civilian physical group movement, mid-plan and mid-arrival SaveLoad within same90s. No funding, battle, reference parameters or full M7 FPS acceptance."},"  "));f.close()
 current_scene=null;scene.free();await process_frame
 print("%s: physical budgeted group (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
