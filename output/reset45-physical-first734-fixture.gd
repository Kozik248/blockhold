extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
var checks:int=0
var failures:int=0
var peak_queries:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func until(condition:Callable,seconds:float,world:VoxelWorldManager)->bool:
 var deadline:int=Time.get_ticks_msec()+int(seconds*1000)
 while not condition.call() and Time.get_ticks_msec()<deadline:
  await physics_frame
  peak_queries=maxi(peak_queries,world.group_orders.last_advance_searches)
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
  actor.autonomy_enabled=false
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
 var arrived:bool=await until(func():return actors.all(func(a:WorkerAI):return a.current_cell==goals[world.get_entity_id(a)] and a._at_anchor and not a.is_moving),90.0,world)
 check(arrived,"all50 real capsules physically reach their own slots without teleport or time scaling")
 check(peak_queries<=8,"every observed group preparation step stays within8 native queries")
 check(actors.all(func(a:WorkerAI):return a.is_alive() and world.get_entity_id(a) in ids),"physical movement preserves all original50 identities and life states")
 var observations:Array=[]
 for actor:WorkerAI in actors:observations.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"goal":goals[world.get_entity_id(actor)],"position":actor.global_position,"moving":actor.is_moving,"state":actor.state,"reason":actor.last_interrupt_reason,"path":actor._path.duplicate()})
 if DisplayServer.get_name()!="headless":
  root.size=Vector2i(1280,800);scene.get_node("CameraBase").set_view(Vector3(17,1,17),45,-65,24,true)
  for frame:int in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/group-planning-budget.png")==OK,"native renderer captures actual50actor arrival scene")
 var f:=FileAccess.open("res://output/group-planning-budget-physics.json",FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"arrived":arrived,"travel_wall_msec":Time.get_ticks_msec()-started,"peak_group_queries":peak_queries,"renderer":DisplayServer.get_name(),"time_scale":Engine.time_scale,"actors":observations,"scope":"Controlled50civilian physical group movement and mid-plan SaveLoad. No funding, battle, reference parameters or full M7 FPS acceptance."},"  "));f.close()
 current_scene=null;scene.free();await process_frame
 print("%s: physical budgeted group (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
