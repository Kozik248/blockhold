extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:int=0
var failures:int=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,text:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
func resource(world:VoxelWorldManager,cell:Vector3) -> DebrisBlock:
 var body:DebrisBlock=world.spawn_debris(C.BlockType.WOOD_LOG,world.to_global(cell)) as DebrisBlock
 body.set_physics_process(false)
 body.freeze=true
 body.sleeping=true
 return body
func run() -> void:
 var scene:Node3D=F.create(self)
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var tm:TaskManager=world.get_node("TaskManager")
 var actor:WorkerAI=world.get_workers()[0]
 F.set_cell(world,Vector3i(5,1,5),C.BlockType.STONE)
 F.sync(world)
 var blocked:DebrisBlock=resource(world,Vector3(5.5,1.5,5.5))
 var first:DebrisBlock=resource(world,Vector3(10.5,1.2,8.5))
 var second:DebrisBlock=resource(world,Vector3(12.5,1.2,9.5))
 check(blocked.is_available() and first.is_available() and second.is_available(),"synthetic resting inputs are all available; no physical-sleep shortcut in natural economy proof")
 check(actor._find_approach(actor._build_pickup_task(-1,blocked)).x<0,"nearest available input is physically sealed inside a solid voxel")
 check(actor._find_approach(actor._build_pickup_task(-1,first)).x>=0,"farther input has a legal reachable pickup")
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG,[],actor.get_instance_id())==first,"real actor selects nearest reachable input instead of sealed nearest item")
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG)==blocked,"coordinate-only legacy lookup preserves its established distance-only behavior")
 var task:Dictionary=tm._make_task(TaskManager.TaskType.BUILD,Vector3i(9,1,9))
 var requirements:Array[int]=[C.BlockType.WOOD_LOG,C.BlockType.WOOD_LOG]
 tm._init_requirements(task,requirements)
 check(tm._reserve_build_resource(task,actor.current_cell,actor.get_instance_id()),"two-input batch atomically reserves both reachable inputs")
 var ids:Dictionary={}
 for input:Dictionary in task.inputs:ids[input.resource_id]=true
 check(ids.size()==2 and ids.has(first.get_instance_id()) and ids.has(second.get_instance_id()) and not ids.has(blocked.get_instance_id()),"batch uses distinct physical inputs and never reserves the sealed item")
 tm._release_stock(task)
 check(tm._loose_build_reservations.is_empty(),"released batch leaves no resource claims")
 var insufficient:Dictionary=tm._make_task(TaskManager.TaskType.BUILD,Vector3i(9,1,9))
 requirements=[C.BlockType.WOOD_LOG,C.BlockType.WOOD_LOG,C.BlockType.WOOD_LOG]
 tm._init_requirements(insufficient,requirements)
 check(not tm._reserve_build_resource(insufficient,actor.current_cell,actor.get_instance_id()),"available but unreachable third input cannot satisfy an entire batch")
 check(insufficient.inputs.is_empty() and tm._loose_build_reservations.is_empty(),"failed batch does not hold any partial reservation")
 tm._marker_resource_owners[first.get_instance_id()]={"worker_id":-1}
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG,[],actor.get_instance_id())==second,"a reachable resource owned by a marker is still excluded")
 tm._marker_resource_owners.erase(first.get_instance_id())
 var haul:Dictionary=tm._make_task(TaskManager.TaskType.HAUL,Vector3i(10,0,8))
 haul.state=TaskManager.TaskState.RESERVED
 haul.resource_id=first.get_instance_id()
 tm.tasks.append(haul)
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG,[],actor.get_instance_id())==second,"a reserved Haul retains ownership of its reachable resource")
 tm.tasks.erase(haul)
 F.set_cell(world,Vector3i(10,1,8),C.BlockType.STONE)
 F.sync(world)
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG,[],actor.get_instance_id())==second,"next poll rechecks changed geometry instead of reusing a stale access result")
 F.set_cell(world,Vector3i(10,1,8),C.BlockType.AIR)
 F.sync(world)
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG,[],actor.get_instance_id())==first,"removing the blocker restores nearest reachable input on the next call")
 check(tm._find_loose_build_resource(actor.current_cell,C.BlockType.WOOD_LOG,[first,second],actor.get_instance_id())==null,"caller exclusions cannot be bypassed by the access filter")
 scene.free()
 print("%s: loose input reachability (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
