extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func drain(world:VoxelWorldManager)->bool:
 for frame:int in range(150):
  if world.group_orders.requests.is_empty():return true
  world.group_orders.advance(1.0)
 return false
func run()->void:
 var scene:Node3D=F.create(self)
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var actors:Array[WorkerAI]=[world.get_workers()[0]];actors[0].reset_to(Vector3i(2,0,3))
 for index:int in range(1,9):actors.append(F.extra_worker(world,Vector3i(2+index%5,0,3+index/5)))
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:ids.append(world.get_entity_id(actor))
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,ids,Vector3i(12,0,12))).accepted==9 and drain(world),"nine exact group movement goals are prepared")
 var snapshot:Dictionary=world.serialize()
 var records:Array=snapshot.pending_group_orders
 check(records.size()==1 and records[0].version==4,"active arrival cohort persists as versioned intent after path publication")
 if records.size()==1 and records[0].version==4:
  var record:Dictionary=records[0]
  check(record.size()==7 and record.actors.size()==9 and record.destinations.size()==9,"strict cohort DTO contains exact actors, targets and dependencies without paths")
  check(record.dependencies.values().any(func(children:Array):return not children.is_empty()),"only access ancestors wait for their deeper dependent goals")
  var cohort:Variant=world.group_orders._formations[0]
  var exclusions_before:Array[Vector3i]=cohort.exclusions_for(ids[0])
  var caller_copy:Array[Vector3i]=cohort.exclusions_for(ids[0])
  caller_copy.clear()
  check(cohort.exclusions_for(ids[0])==exclusions_before,"caller route edits do not alter later branch exclusions")
  var goals:Dictionary=record.destinations.duplicate(true)
  var module=preload("res://scripts/system/group_movement_orders.gd")
  check(module.valid(record),"strict version4 access forest validates")
  var ranks_ok:bool=true
  for actor:WorkerAI in actors:
   var rank:Array[int]=world.group_orders._arrival_rank(actor,world.group_orders._formations[0])
   ranks_ok=ranks_ok and rank.size() in [0,3]
   for other:WorkerAI in actors:
    if actor==other:continue
    ranks_ok=ranks_ok and not (world.group_orders.arrival_priority(actor,other) and world.group_orders.arrival_priority(other,actor))
  check(ranks_ok,"ready and waiting arrival ranks return typed arrays with antisymmetric priority")
  for variant:int in range(5):
   var bad:Dictionary=snapshot.duplicate(true)
   match variant:
    0:bad.pending_group_orders[0].unexpected=true
    1:bad.pending_group_orders[0].dependencies[ids[0]]=[ids[1]];bad.pending_group_orders[0].dependencies[ids[1]]=[ids[0]]
    2:bad.pending_group_orders[0].destinations[ids[0]]=Vector3i(128,0,0)
    3:bad.pending_group_orders[0].destinations.erase(ids[0])
    4:bad.pending_group_orders[0].kind=Cmd.Kind.ATTACK_MOVE
   check(world.deserialize(bad)==ERR_FILE_CORRUPT and is_instance_valid(actors[0]),"malformed cohort rejects before teardown")
  var legacy:Dictionary=snapshot.duplicate(true)
  legacy.pending_group_orders[0].version=3
  legacy.pending_group_orders[0].erase("dependencies")
  legacy.pending_group_orders[0].layers=[record.actors.duplicate()]
  check(world.deserialize(legacy)==OK and drain(world),"older layered version3 reads and upgrades without losing exact targets")
  check(world.deserialize(snapshot)==OK,"actual SaveLoad accepts active cohort")
  var during:Dictionary=world.serialize()
  check(during.pending_group_orders.size()==1 and during.pending_group_orders[0].destinations==goals,"loading preserves exact published targets before route reconstruction")
  check(drain(world),"saved active targets rebuild their routes")
  var rebuilt:Dictionary=world.serialize()
  check(rebuilt.pending_group_orders.size()==1 and rebuilt.pending_group_orders[0].destinations==goals,"recomputed active cohort never reassigns target IDs")
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[ids[0]])).accepted==1,"Stop supersedes a saved cohort member")
  var after_cohort:Variant=world.group_orders._formations[0]
  check(after_cohort.exclusions_for(ids[0]).is_empty(),"removed actor no longer receives exclusions")
  check(not after_cohort.goal_cells.has(goals[ids[0]]) and after_cohort.record.actors.all(func(id:int):return goals[ids[0]] not in after_cohort.exclusions_for(id)),"Stop immediately frees removed destination from goal and route restrictions")
  var stopped:Dictionary=world.serialize()
  check(stopped.pending_group_orders.size()==1 and ids[0] not in stopped.pending_group_orders[0].actors and not stopped.pending_group_orders[0].destinations.has(ids[0]),"cancel removes target and layer membership consistently")
 scene.free()
 print("%s: persistent group arrival cohort (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
