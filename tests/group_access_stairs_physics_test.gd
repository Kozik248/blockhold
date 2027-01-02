extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
var checks:int=0
var failures:int=0
var peak:int=0
var access_peak:int=0
var observed:Array[WorkerAI]=[]
var closest:float=INF
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func until(world:VoxelWorldManager,condition:Callable,seconds:float)->bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:
  await physics_frame
  peak=maxi(peak,world.group_orders.last_advance_searches)
  access_peak=maxi(access_peak,world.group_orders.last_advance_access_nodes)
  for first:int in range(observed.size()):
   for second:int in range(first+1,observed.size()):closest=minf(closest,observed[first].global_position.distance_to(observed[second].global_position))
 return condition.call()
func run()->void:
 var scene:Node3D=F.create(self,true);var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 world.voxels.fill(C.BlockType.AIR);world.block_states.clear()
 for z:int in range(1,21):world._register_block(Vector3i(8,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
 for z:int in range(1,10):world._register_block(Vector3i(8,1,z),C.BlockType.STONE,0,C.BlockType.STONE)
 var stair:=Vector3i(8,1,10);world._register_block(stair,C.BlockType.STAIRS,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(8,0,14))
 for index:int in range(1,6):actors.append(F.extra_worker(world,Vector3i(8,0,14+index),true))
 observed=actors
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:actor.autonomy_enabled=true;actor.set_physics_process(true);ids.append(world.get_entity_id(actor))
 for frame:int in range(5):await physics_frame
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,ids,Vector3i(8,1,5))).accepted==6,"six production-speed workers accept raised corridor Move")
 check(await until(world,func():return world.group_orders.requests.is_empty(),10.0),"six actor preparation completes under query cap")
 var goals:Dictionary={}
 for actor:WorkerAI in actors:goals[world.get_entity_id(actor)]=actor.unit_order.cell
 check(actors.all(func(a:WorkerAI):return a._path.has(stair)),"every prepared route uses real oriented stair")
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var reserved:Array[Vector3i]=[]
 for cell:Vector3i in goals.values():reserved.append(cell)
 check(nav.find_path_avoiding_cells(Vector3i(8,0,14),Vector3i(8,1,1),reserved).is_empty(),"far outside pocket is inaccessible without crossing reserved goals")
 check(not nav.find_path_avoiding_cells(Vector3i(8,0,14),Vector3i(8,1,8),reserved).is_empty(),"near outside approach is physically connected to original group")
 check(world.group_orders._formations[0].active_ids.has(ids[0]),"front actor owns deepest slot and never waits for a rear actor on unpassable corridor")
 var started:int=Time.get_ticks_msec();var started_tick:int=Engine.get_physics_frames()
 check(await until(world,func():return actors[0]._segment_to==stair and not actors[0]._at_anchor and world.to_local(actors[0].global_position).y>1.1,20.0),"front capsule actually begins supported vertical stair motor before checkpoint")
 var prepared_records:Array=world.group_orders.serialize()
 var snapshot:Dictionary=world.serialize()
 check(world.deserialize(snapshot)==OK,"six-member active access forest loads during committed stair step")
 actors.clear()
 for id:int in ids:actors.append(world.resolve_entity(id) as WorkerAI)
 check(world.serialize().pending_group_orders[0].destinations==goals,"mid-stair restore keeps all six original per-ID slots")
 var remaining:float=maxf(0.0,45.0-float(Engine.get_physics_frames()-started_tick)/Engine.physics_ticks_per_second)
 var arrived:bool=await until(world,func():return actors.all(func(a:WorkerAI):return a.current_cell==goals[world.get_entity_id(a)] and a._at_anchor and not a.is_moving),remaining)
 check(arrived,"six ordered capsules climb and reach fixed slots with inaccessible pocket beyond formation")
 check(access_peak>0 and access_peak<=128,"stair access discovery is sliced within global128-node budget")
 check(peak<=8,"large stair group keeps global native query cap")
 check(closest>=0.55,"six stair followers preserve existing real capsule spacing tolerance")
 if DisplayServer.get_name()!="headless":
  root.size=Vector2i(1280,800);scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,1,6)),45,-55,22,true)
  scene.get_node("MainHUD").hide();scene.get_node("HUD").hide()
  for frame:int in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/group-access-stairs.png")==OK,"native frame exposes all six arrived actors and oriented staircase")
 var rows:Array=[]
 for actor:WorkerAI in actors:rows.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"goal":goals[world.get_entity_id(actor)],"moving":actor.is_moving,"path":actor._path,"lease":actor._traffic_resume_goal,"yield_for":actor._traffic_yield_for})
 var file:=FileAccess.open("res://output/group-six-stair.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"arrived":arrived,"peak":peak,"access_peak":access_peak,"actors":rows,"records":world.group_orders.serialize(),"prepared_records":prepared_records,"closest":closest,"wall_msec":Time.get_ticks_msec()-started,"active":world.group_orders._formations.map(func(item):return item.active_ids.keys())},"  "));file.close()
 scene.free();print("%s: six actor raised corridor (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
