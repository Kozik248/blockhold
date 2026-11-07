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
func step(world:VoxelWorldManager)->void:
 world.group_orders.advance(1.0)
 peak=maxi(peak,world.group_orders.last_advance_searches)
 access_peak=maxi(access_peak,world.group_orders.last_advance_access_nodes)
func drain(world:VoxelWorldManager)->bool:
 for frame:int in range(300):
  if world.group_orders.requests.is_empty():return true
  step(world)
 return false
func goals(world:VoxelWorldManager,ids:Array[int])->Dictionary:
 var result:Dictionary={}
 for id:int in ids:result[id]=(world.resolve_entity(id) as WorkerAI).unit_order.cell
 return result
func distinct(values:Dictionary)->int:
 var cells:Dictionary={}
 for cell:Vector3i in values.values():cells[cell]=true
 return cells.size()
func run()->void:
 var scene:Node3D=F.create(self);var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(2,0,2))
 for index:int in range(1,10):actors.append(F.extra_worker(world,Vector3i(2+index%5,0,2+index/5)))
 var a:Array[int]=[];var b:Array[int]=[];var all_ids:Array[int]=[]
 for index:int in range(10):
  var id:int=world.get_entity_id(actors[index]);all_ids.append(id)
  if index<5:a.append(id)
  else:b.append(id)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,a,Vector3i(12,0,12))).accepted==5,"first queued group retains all five intents")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,b,Vector3i(12,0,12))).accepted==5,"second queued group retains all five intents")
 step(world)
 check(world.group_orders.requests.size()==2 and world.group_orders._jobs.any(func(job):return job!=null and not job.cells.is_empty()),"one pending job claims prepared cells before publication")
 var c:Array[int]=[]
 for index:int in range(3):
  var actor:WorkerAI=F.extra_worker(world,Vector3i(2+index,0,5));var id:int=world.get_entity_id(actor);c.append(id);all_ids.append(id)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,c,Vector3i(12,0,12))).accepted==3,"legacy immediate small group respects pending claims")
 check(drain(world),"both simultaneous queued plans finish")
 check(distinct(goals(world,all_ids))==13,"queued and immediate groups publish thirteen nonoverlapping reserved destinations")
 var original_a:Dictionary=goals(world,a)
 var snapshot:Dictionary=world.serialize()
 check(snapshot.pending_group_orders.size()==2 and snapshot.pending_group_orders.all(func(record:Dictionary):return record.version==4),"published groups save separate fixed destination forests")
 check(world.deserialize(snapshot)==OK,"fixed group claims survive actual SaveLoad")
 var d:Array[int]=[]
 for index:int in range(5):
  var actor:WorkerAI=F.extra_worker(world,Vector3i(2+index,0,6));var id:int=world.get_entity_id(actor);d.append(id);all_ids.append(id)
 check(world.group_orders.requests.size()==2,"restored fixed records exist before jobs are rebuilt")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,d,Vector3i(12,0,12))).accepted==5 and drain(world),"new queued group plans around restored fixed intents")
 check(distinct(goals(world,all_ids))==18 and goals(world,a)==original_a,"restored and new groups keep eighteen unique goals without reassignment")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,a)).accepted==5,"Stop cancels exact original group and its claims")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,a,Vector3i(12,0,12))).accepted==5 and drain(world),"cancelled group can request newly available inner slots")
 check(goals(world,a)==original_a and distinct(goals(world,all_ids))==18,"retired ephemeral claims never leak or hide released slots")
 check(peak<=8 and access_peak>0 and access_peak<=128,"all queued groups share eight native queries and128 access nodes per step")
 scene.free();print("%s: pending group destination reservations (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
