extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func run()->void:
 var scene:Node3D=F.create(self);var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(2,0,3))
 for index:int in range(1,9):actors.append(F.extra_worker(world,Vector3i(2+index%5,0,3+index/5)))
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:ids.append(world.get_entity_id(actor))
 world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,ids,Vector3i(12,0,12)))
 for tick:int in range(200):
  if world.group_orders.requests.is_empty():break
  world.group_orders.advance(1.0)
 check(world.group_orders.requests.is_empty(),"complete group prepared before normal replanning")
 var goals:Dictionary={};var access:Dictionary={}
 for actor:WorkerAI in actors:goals[actor.unit_order.cell]=true
 for actor:WorkerAI in actors:
  var allowed:Dictionary={}
  for cell:Vector3i in actor._path:
   if goals.has(cell):allowed[cell]=true
  access[world.get_entity_id(actor)]=allowed
 for actor:WorkerAI in actors:
  var id:int=world.get_entity_id(actor)
  check(actor.move_to(actor.unit_order.cell),"normal retry keeps reachable fixed target")
  check(actor._path.all(func(cell:Vector3i):return not goals.has(cell) or access[id].has(cell)),"normal retry never cuts through a different reserved arrival branch")
  actor._traffic_resume_goal=actor.unit_order.cell
  var recovery:Array[Vector3i]=actor._traffic_resume_route(actor.unit_order.cell,null)
  check(not recovery.is_empty() and recovery.all(func(cell:Vector3i):return not goals.has(cell) or access[id].has(cell)),"courtesy recovery keeps the prepared access branch while lease is still present")
  actor._traffic_resume_goal=Vector3i(-1,-1,-1)
 scene.free()
 print("%s: arrival route retry (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
