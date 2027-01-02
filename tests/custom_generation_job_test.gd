extends SceneTree
const Grid=preload("res://scripts/world/structural_integrity_manager.gd")
const Job=preload("res://scripts/world/voxel_generation_job.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var job:RefCounted=Job.new()
 check(job.has_method("configure_custom_map"),"background generation accepts validated custom terrain")
 if not job.has_method("configure_custom_map"):finish();return
 var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for x in range(48,57):
  for z in range(48,57):raw[Grid.index_of(Vector3i(x,20,z))]=2
 var expected:PackedByteArray=raw.duplicate()
 var definition:Dictionary={"title":"Wyspa próbna","crystal":[52,20,52],"spawns":[[51,20,52],[53,20,52],[52,20,51],[52,20,53]],"trees":[[49,20,49]],"fiber_plants":[[55,20,49]],"anchors":[[52,20,52]],"enemy_spawn":[55,20,55]}
 var original:Dictionary=definition.duplicate(true)
 job.seed_value=77
 check(job.configure_custom_map(raw,definition)==OK,"valid authored map is configured before background work")
 raw.fill(0);definition.crystal[0]=0;definition.trees.clear()
 var bad:Dictionary=original.duplicate(true);bad.spawns=[]
 check(job.configure_custom_map(expected,bad)!=OK,"invalid replacement does not erase valid configured input")
 var task:int=WorkerThreadPool.add_task(job._generate_island_thread,true,"Custom Map Test")
 var deadline:int=Time.get_ticks_msec()+1200000 # Only a hang guard.
 while not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec()<deadline:await process_frame
 check(WorkerThreadPool.is_task_completed(task),"custom map builds on actual WorkerThreadPool")
 if not WorkerThreadPool.is_task_completed(task):job.cancel();WorkerThreadPool.wait_for_task_completion(task);finish();return
 WorkerThreadPool.wait_for_task_completion(task)
 var result:Dictionary=job.take_result()
 check(not result.is_empty() and result.voxels==expected,"thread result preserves exact authored voxel bytes despite caller mutation")
 check(result.get("base")==Vector3i(52,20,52) and result.get("seed")==77,"authored crystal and explicit session seed survive generation")
 check(result.get("trees")==[Vector3i(49,20,49)] and result.get("fiber_plants")==[Vector3i(55,20,49)],"only authored vegetation is planned; no procedural plants added")
 check(result.get("anchors")==[Vector3i(52,20,52)] and result.get("start_cells",[]).size()==4 and result.get("enemy_spawn")==Vector3i(55,20,55),"authored structural and start markers survive worker handoff")
 check(result.solid_ids.size()==81 and not result.chunks.is_empty(),"common mesh builder emits real solid cells and chunk geometry")
 check(result.tree_occupancy.has(Vector3i(49,23,49)) and result.tree_occupancy.has(Vector3i(55,21,49)),"common navigation snapshot contains authored tree and fiber occupancy")
 check(not result.walkable_ids.has(Grid.index_of(Vector3i(49,20,49))) and result.walkable_ids.has(Grid.index_of(Vector3i(51,20,52))),"common walkability excludes vegetation and retains explicit civilian floor")
 check(job.configure_custom_map(expected,original)==ERR_BUSY,"late configuration cannot race with an already handed-off job")
 check(job.take_result().is_empty(),"result ownership transfers only once")
 finish()
func finish()->void:
 print("%s: custom map generation job (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
