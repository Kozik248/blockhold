extends SceneTree
const V = preload("res://scripts/system/map_start_validator.gd")
const F = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks:int = 0
var failures:int = 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,text:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
func run() -> void:
 check(V.inspect_start(null).issues == ["NO_WORLD"],"missing world gives a value-only diagnostic")
 var scene:Node3D = F.create(self)
 var world:VoxelWorldManager = scene.get_node("VoxelWorldManager")
 var pf:VoxelPathfinder = world.get_node("VoxelPathfinder")
 var worker:WorkerAI = world.get_workers()[0]
 var count:int = world.get_workers().size()
 var tree:TreeEntity = world.spawn_tree(Vector3i(9,0,9))
 var fiber:TreeEntity = world.spawn_tree(Vector3i(10,0,9),"fiber_plant")
 F.set_cell(world,Vector3i(8,1,3),C.BlockType.STONE)
 F.sync(world)
 var before:PackedByteArray = world.voxels.duplicate()
 var position_before:Vector3 = worker.global_position
 var task_count:int = world.get_node("TaskManager").tasks.size()
 var report:Dictionary = V.inspect_start(world,count)
 check(report.ready and report.valid and report.issues.is_empty(),"reachable flat start has supported actor, wood and stone work contacts")
 check(report.wood_contacts==1 and report.fiber_contacts==1,"wood and fiber are counted separately")
 check(not report.stone_contact.is_empty() and not report.wood_contact.is_empty(),"report identifies exact legal stands and targets")
 check(report==V.inspect_start(world,count),"repeated inspection is deterministic on the same graph")
 check(world.voxels==before and worker.global_position==position_before and world.get_node("TaskManager").tasks.size()==task_count,"inspection does not alter terrain, physical actor or task list")
 check(V.inspect_start(world,count+1).issues.has("WORKER_COUNT"),"unexpected population cannot pass the caller's start policy")
 pf._ordinary_pending = true
 report=V.inspect_start(world,count)
 check(not report.ready and not report.valid and report.issues==["WORLD_BUSY"] and report.component_size==0,"unfinished graph is rejected before scanning stale edges")
 pf._ordinary_pending = false
 var original:Vector3i = worker.current_cell
 worker.current_cell=Vector3i(100,60,100)
 report=V.inspect_start(world,count)
 check(not report.valid and report.issues.has("UNSUPPORTED_SPAWN"),"unsupported start cannot use a nearby surface to hide invalid placement")
 worker.current_cell=original
 tree._removed=true
 report=V.inspect_start(world,count)
 check(not report.valid and report.issues.has("NO_WOOD_ACCESS") and report.wood_contacts==0,"removed tree cannot satisfy wood access")
 tree._removed=false
 fiber._removed=true
 report=V.inspect_start(world,count)
 check(report.valid and report.warnings.has("NO_FIBER_ACCESS"),"missing fiber is explicitly reported without pretending it prevents first wood/stone steps")
 fiber._removed=false
 F.set_cell(world,Vector3i(8,1,3),C.BlockType.AIR)
 F.sync(world)
 check(V.inspect_start(world,count).issues.has("NO_STONE_ACCESS"),"wood alone cannot pass first stone access")
 F.set_cell(world,Vector3i(8,1,3),C.BlockType.STONE)
 tree._removed=true
 F.set_cell(world,Vector3i(35,0,35),C.BlockType.DIRT)
 F.set_cell(world,Vector3i(36,0,35),C.BlockType.DIRT)
 var isolated_tree:TreeEntity=world.spawn_tree(Vector3i(35,0,35))
 F.sync(world)
 report=V.inspect_start(world,count)
 check(isolated_tree.is_available() and report.wood_contacts==0 and report.issues.has("NO_WOOD_ACCESS"),"existing wood on another supported island cannot satisfy start access")
 tree._removed=false
 var saved_terrain:PackedByteArray=world.voxels.duplicate()
 # Gap jumps can reach the earlier exposed stone; isolate the buried-only case.
 F.set_cell(world,Vector3i(8,1,3),C.BlockType.AIR)
 for z:int in range(5,9):
  for x:int in range(5,9):
   F.set_cell(world,Vector3i(x,1,z),C.BlockType.STONE)
   F.set_cell(world,Vector3i(x,2,z),C.BlockType.DIRT)
 F.sync(world)
 worker.reset_to(Vector3i(5,2,5))
 var buried_before:PackedByteArray=world.voxels.duplicate()
 report=V.inspect_start(world,count)
 check(report.stone_contact.is_empty() and report.stone_access=="excavation_required" and report.warnings.has("STONE_REQUIRES_EXCAVATION"),"buried stone is distinguished from directly exposed contact")
 check(report.stone_excavation_plan.get("targets",[]).size()==3 and world.voxels==buried_before and worker.current_cell==Vector3i(5,2,5),"bounded two-soil-and-stone plan leaves real terrain and actor untouched")
 world.voxels=saved_terrain
 F.sync(world)
 worker.reset_to(original)
 var extra:WorkerAI = F.extra_worker(world,original)
 check(V.inspect_start(world,count+1).issues.has("DUPLICATE_SPAWN"),"overlapping logical spawn cells are diagnosed")
 F.set_cell(world,Vector3i(30,0,30),C.BlockType.DIRT)
 F.sync(world)
 extra.reset_to(Vector3i(30,0,30))
 report=V.inspect_start(world,count+1)
 check(not report.valid and report.issues.has("DISCONNECTED_SPAWN"),"separately supported but isolated worker fails shared access")
 print("%s: map start validator (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
