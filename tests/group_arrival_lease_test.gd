extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
var failures:int=0
var checks:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func run()->void:
 var scene:Node3D=F.create(self);var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var actors:Array[WorkerAI]=[world.get_workers()[0]]
 for index:int in range(1,9):actors.append(F.extra_worker(world,Vector3i(2+index%5,0,3+index/5)))
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:ids.append(world.get_entity_id(actor))
 world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,ids,Vector3i(12,0,12)))
 for tick:int in range(200):
  if world.group_orders.requests.is_empty():break
  world.group_orders.advance(1.0)
 check(world.group_orders._formations.size()==1,"actual group command publishes one arrival cohort")
 var formation:Variant=world.group_orders._formations[0]
 var owner:int=0;var child:int=0
 for id:int in ids:
  if not formation.record.dependencies[id].is_empty():owner=id;child=formation.record.dependencies[id][0];break
 check(owner>0 and child>0,"actual access forest has an outer member waiting for its inner child")
 for id:int in ids:
  var actor:WorkerAI=world.resolve_entity(id) as WorkerAI
  actor.reset_to(formation.record.destinations[id]);actor.unit_order=Orders.create(Orders.Kind.MOVE,formation.record.destinations[id])
 var waiter:WorkerAI=world.resolve_entity(owner) as WorkerAI
 var helper:WorkerAI=world.resolve_entity(child) as WorkerAI
 # Exercise the real step gate while a child has not reached its slot.
 var goal:Vector3i=formation.record.destinations[owner]
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var approach:=Vector3i(-1,-1,-1)
 for direction:Vector3i in VoxelPathfinder.CARDINAL:
  var candidate:Vector3i=goal+direction
  if not formation.goal_cells.has(candidate) and nav.can_step(candidate,goal,true):
   approach=candidate
   break
 check(approach.x>=0,"outer slot has a clear adjacent approach")
 if approach.x>=0:
  waiter.reset_to(approach)
  waiter.unit_order=Orders.create(Orders.Kind.MOVE,goal)
  waiter._path.assign([goal]);waiter._path_index=0;waiter.is_moving=true
  helper.reset_to(Vector3i(2,0,2));helper.unit_order=Orders.create(Orders.Kind.MOVE,formation.record.destinations[child])
  formation.refresh_active(world)
  check(not waiter._begin_segment(goal),"dependent worker waits outside its slot")
  helper.reset_to(formation.record.destinations[child]);helper.unit_order=Orders.create(Orders.Kind.MOVE,formation.record.destinations[child])
  formation.refresh_active(world)
  check(waiter._begin_segment(goal),"cleared dependency allows the next step without an artificial retry delay")
  waiter.reset_to(goal);waiter.unit_order=Orders.create(Orders.Kind.MOVE,goal)
 helper.reset_to(Vector3i(2,0,2));helper.unit_order=Orders.create(Orders.Kind.MOVE,formation.record.destinations[child]);helper.state=WorkerAI.State.DIRECT_MOVE
 helper._traffic_resume_goal=helper.unit_order.cell;helper._traffic_yield_for=owner;helper._traffic_yield_cell=waiter.current_cell;helper._traffic_yield_seen=true
 waiter.is_moving=true
 formation.refresh_active(world)
 check(formation.active_ids.has(child) and not formation.active_ids.has(owner),"parked helper is ready while its requester still depends on it")
 check(world.group_orders.arrival_priority(helper,waiter),"current arrival priority belongs to the parked child")
 check(helper._traffic_yield_released(),"obsolete courtesy lease releases instead of waiting for a requester that depends on this helper")
 world.group_orders.cancel([child])
 check(not helper._traffic_yield_released(),"ordinary noncohort lease still protects an occupied crossing")
 scene.free()
 print("%s: arrival lease priority (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
