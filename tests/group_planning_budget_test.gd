extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
const Planner=preload("res://scripts/system/group_destinations.gd")
var checks:int=0
var failures:int=0
var peak_advance_queries:int=0
var peak_access_nodes:int=0
var input_queries:Array[int]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func step(world:VoxelWorldManager)->void:
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var before:int=nav.ordinary_path_search_count
 world.group_orders.advance(1.0)
 peak_advance_queries=maxi(peak_advance_queries,nav.ordinary_path_search_count-before)
 peak_access_nodes=maxi(peak_access_nodes,world.group_orders.last_advance_access_nodes)
func drain(world:VoxelWorldManager)->bool:
 for frame:int in range(500):
  if world.group_orders.requests.is_empty():return true
  step(world)
 return false
func resolve(world:VoxelWorldManager,ids:Array[int])->Array[WorkerAI]:
 var result:Array[WorkerAI]=[]
 for id:int in ids:result.append(world.resolve_entity(id) as WorkerAI)
 return result
func issue(world:VoxelWorldManager,ids:Array[int],cell:Vector3i,kind:int=Cmd.Kind.MOVE)->Dictionary:
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var before:int=nav.ordinary_path_search_count
 var result:Dictionary=world.execute_game_command(world.make_game_command(kind,ids,cell))
 var searches:int=nav.ordinary_path_search_count-before
 input_queries.append(searches)
 check(result.accepted==ids.size(),"all eligible large-group actors retain intent")
 check(searches<=8,"input yields within8 route searches")
 return result
func run()->void:
 var scene:Node3D=F.create(self)
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 for z:int in range(1,25):
  for x:int in range(1,25):world.voxels[I.index_of(Vector3i(x,0,z))]=C.BlockType.DIRT
 F.sync(world)
 var actors:Array[WorkerAI]=[world.get_workers()[0]]
 actors[0].reset_to(Vector3i(2,0,2))
 for index:int in range(1,50):actors.append(F.extra_worker(world,Vector3i(2+index%8,0,2+index/8)))
 var ids:Array[int]=[]
 for actor:WorkerAI in actors:ids.append(world.get_entity_id(actor))
 var target:=Vector3i(18,0,18)
 var expected:Dictionary=Planner.plan(world,actors,target)
 check(expected.reason=="" and expected.cells.size()==50,"original deterministic planner provides50 exact slots")
 issue(world,ids,target)
 check(world.group_orders.requests.size()==1,"large intent waits as one request before planning")
 check(actors.all(func(a:WorkerAI):return a.unit_order.kind!=Orders.Kind.MOVE),"no actor moves before all routes prepared")
 var saw_partial:bool=false
 for frame:int in range(500):
  if world.group_orders.requests.is_empty():break
  step(world)
  if not world.group_orders.requests.is_empty() and actors.any(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE):saw_partial=true
 check(not saw_partial,"planning never exposes a partially committed movement group")
 check(world.group_orders.requests.is_empty() and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE and a.unit_order.cell==expected.cells[world.get_entity_id(a)]),"all50 eventual goals equal existing exact slot mapping")
 check(peak_advance_queries<=8,"each advance including final commit respects global8-query cap")
 # Checkpoint partway through route preparation, with only stable intent in DTO.
 issue(world,ids,Vector3i(18,0,17));step(world)
 var snapshot:Dictionary=world.serialize()
 check(snapshot.pending_group_orders.size()==1,"partial plan remains serializable")
 if snapshot.pending_group_orders.size()==1:
  check(snapshot.pending_group_orders[0].size()==5 and snapshot.pending_group_orders[0].actors==ids,"checkpoint contains exact IDs and existing intent DTO only")
 check(world.deserialize(snapshot)==OK,"actual transaction restores checkpoint during planning")
 actors=resolve(world,ids)
 check(drain(world) and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"restored intent recomputes and completes all50 routes")
 # Superseding Stop must invalidate an existing partial result.
 issue(world,ids,Vector3i(17,0,18));step(world)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[ids[0]])).accepted==1,"new Stop supersedes one pending member")
 check(drain(world) and actors[0].unit_order.kind==Orders.Kind.STOP,"old partial plan never overwrites superseding Stop")
 check(actors.slice(1).all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"other49 members still complete their retained group intent")
 # A graph revision invalidates all partially prepared routes before publication.
 issue(world,ids,target);step(world)
 for z:int in range(1,25):
  for y:int in [1,2]:world._register_block(Vector3i(11,y,z),C.BlockType.STONE,0,C.BlockType.STONE)
 F.sync(world)
 for frame:int in range(8):step(world)
 check(world.group_orders.requests.size()==1 and actors.all(func(a:WorkerAI):return a.unit_order.kind!=Orders.Kind.MOVE),"new barrier keeps whole group pending without stale route publication")
 world._remove_block(Vector3i(11,1,10),[],[]);world._remove_block(Vector3i(11,2,10),[],[]);F.sync(world)
 check(drain(world) and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"opened corridor restarts exact preparation and completes")
 # Change a start after some preparation, without creating a new actor ID.
 issue(world,ids,Vector3i(18,0,16));step(world);actors[0].reset_to(Vector3i(3,0,10))
 check(drain(world) and actors[0]._path.size()>0 and actors[0]._path[0]==actors[0].current_cell,"changed start recomputes instead of installing old prepared route")
 # Two requests share one global query budget, including occupied-start escape.
 world._register_block(actors[0].current_cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 check(world.deposit_resource(C.BlockType.STONE,actors[0].current_cell)!=null and world.get_node("VoxelPathfinder").is_stockpile_blocked(actors[0].current_cell),"finite actual stock really blocks occupied start before budgeted escape")
 var left:Array[int]=[];var right:Array[int]=[]
 for index:int in range(50):
  if index<25:left.append(ids[index])
  else:right.append(ids[index])
 issue(world,left,Vector3i(18,0,18));issue(world,right,Vector3i(18,0,10))
 check(drain(world) and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.MOVE),"both requests and occupied escape complete under shared budget")
 check(peak_advance_queries<=8,"occupied candidate searches and both requests remain globally bounded")
 # Engineering role fixture, matching existing unit-order tests; no economy claim.
 for actor:WorkerAI in actors:actor.role=WorkerAI.Role.KNIGHT
 issue(world,ids,target,Cmd.Kind.DEFEND)
 check(drain(world) and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.DEFEND),"large military defense retains class and exact command kind")
 issue(world,ids,Vector3i(18,0,17),Cmd.Kind.ATTACK_MOVE)
 check(drain(world) and actors.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.ATTACK_MOVE),"large attack-move retains military command kind")
 check(peak_advance_queries<=8,"all measured preparation and commit steps respect global cap")
 check(peak_access_nodes>0 and peak_access_nodes<=128,"all requests share bounded128-node approach discovery per manager step")
 var file:=FileAccess.open("res://output/group-planning-budget.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"peak_advance_queries":peak_advance_queries,"peak_access_nodes":peak_access_nodes,"input_queries":input_queries,"actors":50,"scope":"Controlled actual commands/SaveLoad/route preparation on24x24 terrain, plus engineering military roles. Query budget is own work cap, not reference balance, natural economy, full battle or FPS."},"  "));file.close()
 scene.free()
 print("%s: budgeted group planning (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
