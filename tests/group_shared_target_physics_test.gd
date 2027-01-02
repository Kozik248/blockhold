extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
var checks:int=0
var failures:int=0
var peak:int=0
var access_peak:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func until(world:VoxelWorldManager,condition:Callable,seconds:float)->bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:
  await physics_frame
  peak=maxi(peak,world.group_orders.last_advance_searches);access_peak=maxi(access_peak,world.group_orders.last_advance_access_nodes)
 return condition.call()
func run()->void:
 var scene:Node3D=F.create(self,true);var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(2,0,2))
 for index:int in range(1,10):actors.append(F.extra_worker(world,Vector3i(2+index%5,0,2+index/5),true))
 var first:Array[int]=[];var second:Array[int]=[]
 for index:int in range(10):
  actors[index].set_physics_process(true);actors[index].autonomy_enabled=true
  if index<5:first.append(world.get_entity_id(actors[index]))
  else:second.append(world.get_entity_id(actors[index]))
 for frame:int in range(5):await physics_frame
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,first,Vector3i(12,0,8))).accepted==5,"first physical group accepts shared target region")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,second,Vector3i(12,0,8))).accepted==5,"second physical group queues before first publication")
 check(await until(world,func():return world.group_orders.requests.is_empty(),10.0),"both physical preparations complete")
 var goals:Dictionary={};var distinct:Dictionary={}
 for actor:WorkerAI in actors:goals[world.get_entity_id(actor)]=actor.unit_order.cell;distinct[actor.unit_order.cell]=true
 check(distinct.size()==10,"separate physical cohorts publish ten unique slots")
 var started:int=Time.get_ticks_msec()
 var arrived:bool=await until(world,func():return actors.all(func(a:WorkerAI):return a.current_cell==goals[world.get_entity_id(a)] and a._at_anchor and not a.is_moving),45.0)
 check(arrived,"both real cohorts reach all ten slots at production speed and time1")
 check(peak<=8 and access_peak>0 and access_peak<=128,"both physical groups retain shared query and approach-work budgets")
 var rows:Array=[]
 for actor:WorkerAI in actors:rows.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"goal":goals[world.get_entity_id(actor)],"moving":actor.is_moving,"lease":actor._traffic_resume_goal,"yield_for":actor._traffic_yield_for})
 var file:=FileAccess.open("res://output/group-shared-target.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"arrived":arrived,"peak":peak,"access_peak":access_peak,"wall_msec":Time.get_ticks_msec()-started,"actors":rows,"records":world.group_orders.serialize()},"  "));file.close()
 scene.free();print("%s: physical shared group target (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
