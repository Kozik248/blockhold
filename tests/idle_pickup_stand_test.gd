extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,text:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
func run() -> void:
 var scene:Node3D=F.create(self)
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var tm:TaskManager=world.get_node("TaskManager")
 var pf:VoxelPathfinder=world.get_node("VoxelPathfinder")
 # Authored unit fixture matching the measured one-exit ledge, not a natural-map proof.
 for cell:Vector3i in [Vector3i(3,1,5),Vector3i(2,1,5),Vector3i(2,3,5),Vector3i(3,1,4),Vector3i(3,2,4),Vector3i(3,3,4),Vector3i(3,1,6),Vector3i(3,2,6),Vector3i(3,3,6)]:F.set_cell(world,cell,C.BlockType.STONE)
 for x:int in [1,2]:
  for z:int in [4,5,6]:
   if x==2 and z==5:continue
   for y:int in [1,2,3]:F.set_cell(world,Vector3i(x,y,z),C.BlockType.STONE)
 F.sync(world)
 var courier:WorkerAI=world.get_workers()[0]
 courier.reset_to(Vector3i(4,0,5));courier.autonomy_enabled=true
 var resident:WorkerAI=F.extra_worker(world,Vector3i(3,1,5))
 var body:DebrisBlock=world.spawn_debris(C.BlockType.STONE,world.to_global(Vector3(2.5,2.2,5.5))) as DebrisBlock
 body.set_physics_process(false);body.freeze=true;body.sleeping=true
 var goal:Vector3i=courier._find_approach(courier._build_pickup_task(-1,body))
 check(body.is_available() and goal==resident.current_cell,"real pickup geometry exposes the occupied single stand")
 courier._path=pf.find_path(courier.current_cell,goal);courier._path_index=1
 check(world.worker_traffic._can_yield(resident,courier) and world.worker_traffic._parking_route(resident,courier).is_empty(),"idle autonomous blocker has no physical siding because requester fills the only exit")
 check(world.worker_traffic._parking_route(courier,resident).size()>1,"requester could leave the entrance; terrain itself is connected")
 check(tm._find_loose_build_resource(courier.current_cell,C.BlockType.STONE,[],courier.get_instance_id())==null,"courier cannot reserve input whose only pickup stand is occupied by another worker")
 check(tm._find_loose_build_resource(resident.current_cell,C.BlockType.STONE,[],resident.get_instance_id())==body,"worker already at the stand can claim the same real input")
 check(tm._loose_build_reservations.is_empty(),"lookup itself never creates a partial claim")
 var task:Dictionary=tm._make_task(TaskManager.TaskType.BUILD,Vector3i(7,1,5))
 var requirements:Array[int]=[C.BlockType.STONE];tm._init_requirements(task,requirements)
 var claimed:bool=tm._reserve_build_resource(task,courier.current_cell,courier.get_instance_id())
 check(not claimed,"atomic reservation leaves ledge input for its reachable resident")
 if claimed:tm._release_stock(task)
 check(tm._reserve_build_resource(task,resident.current_cell,resident.get_instance_id()),"resident can reserve the entire pending batch")
 check(task.inputs.size()==1 and task.inputs[0].resource_id==body.get_instance_id(),"single physical stone identity is retained")
 tm._release_stock(task)
 resident.command_stop()
 check(tm._find_loose_build_resource(courier.current_cell,C.BlockType.STONE,[],courier.get_instance_id())==null,"explicit Stop is still respected")
 resident.command_return_work();resident.reset_to(Vector3i(6,0,6))
 courier._path.clear()
 check(tm._find_loose_build_resource(courier.current_cell,C.BlockType.STONE,[],courier.get_instance_id())==body,"same input becomes selectable when the stand really clears")
 scene.free()
 # A free terminal pickup can still lie beyond an idle peer in a one-exit corridor.
 scene=F.create(self);world=scene.get_node("VoxelWorldManager");tm=world.get_node("TaskManager");pf=world.get_node("VoxelPathfinder")
 for x:int in [1,2,3]:
  for z:int in [4,5,6]:
   if z==5 and x!=1:continue
   for y:int in [1,2,3]:F.set_cell(world,Vector3i(x,y,z),C.BlockType.STONE)
 F.sync(world)
 courier=world.get_workers()[0];courier.reset_to(Vector3i(4,0,5));courier.autonomy_enabled=true
 resident=F.extra_worker(world,Vector3i(3,0,5))
 body=world.spawn_debris(C.BlockType.STONE,world.to_global(Vector3(2.2,1.2,5.5))) as DebrisBlock
 body.set_physics_process(false);body.freeze=true;body.sleeping=true
 var strict_goal:Vector3i=courier._find_approach(courier._build_pickup_task(-1,body),Vector3i(-1,-1,-1),false)
 var ordinary:Vector3i=courier._find_approach(courier._build_pickup_task(-1,body))
 check(ordinary==resident.current_cell,"ordinary traffic retains existing courtesy to an idle resident")
 check(strict_goal.x<0,"free input terminal beyond idle transit blocker is not presently reservable by courier")
 check(tm._find_loose_build_resource(courier.current_cell,C.BlockType.STONE,[],courier.get_instance_id())==null,"resource selection does not reserve through another worker on the only route")
 check(tm._find_loose_build_resource(resident.current_cell,C.BlockType.STONE,[],resident.get_instance_id())==body,"resident can still claim input beyond its own transit cell")
 check(tm._loose_build_reservations.is_empty(),"blocked transit lookup holds no physical item")
 resident.reset_to(Vector3i(6,0,6))
 check(tm._find_loose_build_resource(courier.current_cell,C.BlockType.STONE,[],courier.get_instance_id())==body,"next lookup observes a cleared transit route without stale failure cache")
 scene.free()
 # Delivery must not choose an occupied equal-cost stand when a clear one is available.
 scene=F.create(self);world=scene.get_node("VoxelWorldManager");tm=world.get_node("TaskManager");pf=world.get_node("VoxelPathfinder")
 var delivery_station:Vector3i=Vector3i(4,1,4)
 world._register_block(delivery_station,C.BlockType.CHOPPING_BLOCK,0,C.BlockType.STONE)
 for blocked:Vector3i in [Vector3i(2,1,4),Vector3i(3,1,5)]:
  for y:int in range(1,4):F.set_cell(world,Vector3i(blocked.x,y,blocked.z),C.BlockType.STONE)
 F.sync(world)
 courier=world.get_workers()[0];courier.reset_to(Vector3i(3,0,3));courier.autonomy_enabled=true
 resident=F.extra_worker(world,Vector3i(3,0,4))
 body=world.spawn_debris(C.BlockType.WOOD_LOG,world.to_global(Vector3(3.5,1.2,3.5))) as DebrisBlock
 body.set_physics_process(false);body.freeze=true;body.sleeping=true
 var delivery_id:int=tm.add_craft_task(delivery_station)
 var delivery_task:Dictionary=tm.get_next_task(courier.current_cell,courier.get_instance_id())
 check(delivery_id>=0 and delivery_task.get("id",-1)==delivery_id,"ordinary craft task reserves the one real loose log")
 if delivery_task.get("id",-1)==delivery_id:
  courier.current_task=delivery_task;courier._build_pickup=courier.current_cell
  var clear_delivery:Vector3i=courier._find_approach(delivery_task,Vector3i(-1,-1,-1),false)
  check(clear_delivery==Vector3i(4,0,3),"actual delivery geometry has an immediately reachable free stand")
  check(courier._find_approach(delivery_task)==resident.current_cell,"legacy equal-cost candidate order exposes the avoidable occupied delivery stand")
  courier._path=pf.find_path(courier.current_cell,resident.current_cell);courier._path_index=1
  check(world.worker_traffic._parking_route(resident,courier).is_empty(),"idle delivery resident is boxed by geometry and the requesting courier")
  var original_log_id:int=body.resource_id
  courier._fetch_build_resource()
  check(not courier._path.is_empty() and courier._path.back()==clear_delivery,"actual paid pickup routes cargo to the available clear delivery stand")
  check(not resident.current_cell in courier._path,"actual cargo route does not enter the unnecessarily occupied work stand")
  check(int(courier.carried_material)==int(C.BlockType.WOOD_LOG) and courier.carried_resource_id==original_log_id and tm.owns_task(delivery_id,courier.get_instance_id()),"preference preserves exact log identity and exclusive craft ownership")
  check(resident.current_cell==Vector3i(3,0,4) and not resident.is_moving,"clear delivery requires no forced idle displacement")
 scene.free()
 # A formerly clear loose pickup becomes occupied after an exclusive claim.
 scene=F.create(self);world=scene.get_node("VoxelWorldManager");tm=world.get_node("TaskManager");pf=world.get_node("VoxelPathfinder")
 for cell:Vector3i in [Vector3i(3,1,5),Vector3i(2,1,5),Vector3i(2,3,5),Vector3i(3,1,4),Vector3i(3,2,4),Vector3i(3,3,4),Vector3i(3,1,6),Vector3i(3,2,6),Vector3i(3,3,6)]:F.set_cell(world,cell,C.BlockType.STONE)
 for x:int in [1,2]:
  for z:int in [4,5,6]:
   if x==2 and z==5:continue
   for y:int in [1,2,3]:F.set_cell(world,Vector3i(x,y,z),C.BlockType.STONE)
 F.sync(world)
 courier=world.get_workers()[0];courier.reset_to(Vector3i(4,0,5));courier.autonomy_enabled=true
 resident=F.extra_worker(world,Vector3i(6,0,6))
 body=world.spawn_debris(C.BlockType.STONE,world.to_global(Vector3(2.5,2.2,5.5))) as DebrisBlock
 body.set_physics_process(false);body.freeze=true;body.sleeping=true
 check(world.place_blueprint(Vector3i(7,1,5),C.BlockType.STONE),"ordinary blueprint creates a real loose-input construction demand")
 var claimed_task:Dictionary=tm.get_next_task(courier.current_cell,courier.get_instance_id())
 check(not claimed_task.is_empty(),"courier exclusively claims input while its only access stand is clear")
 if not claimed_task.is_empty():
  courier.current_task=claimed_task
  var reserved_body:Node3D=tm.get_build_resource(claimed_task.id)
  var original_pickup:Vector3i=courier._find_build_pickup(claimed_task)
  check(reserved_body==body and original_pickup==Vector3i(3,1,5),"actual claimed loose body has the expected unique reachable stand")
  resident.reset_to(original_pickup)
  check(courier._find_build_pickup(claimed_task).x<0,"already claimed loose pickup does not rely on an occupied impossible-yield stand")
  check(tm.owns_task(claimed_task.id,courier.get_instance_id()) and tm.get_build_resource(claimed_task.id)==body,"blocked pickup lookup preserves exclusive physical input claim")
  resident.reset_to(Vector3i(6,0,6))
  check(courier._find_build_pickup(claimed_task)==original_pickup,"same reserved input becomes reachable after its stand really clears")
 scene.free()
 print("%s: occupied pickup stand (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
