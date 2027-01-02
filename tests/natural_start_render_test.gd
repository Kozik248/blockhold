extends SceneTree
const F = preload("res://tests/natural_start_fixture.gd")
const V = preload("res://scripts/system/map_start_validator.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks:int = 0
var failures:int = 0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,text:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
 return ok
func until(condition:Callable,seconds:float) -> bool:
 var last_tick:int = Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func stone_count(world:VoxelWorldManager) -> int:
 var count:int=0
 for resource:DebrisBlock in world.get_loose_resources():
  if resource.material_id==C.BlockType.STONE:count+=1
 return count
func finish() -> void:
 await F.close(self)
 print("%s: natural start native harvest (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
func run() -> void:
 root.size=Vector2i(1280,800)
 var world:VoxelWorldManager = await F.start(self,2)
 if not check(is_instance_valid(world),"normal selected seed starts through real GameFlow"):await finish();return
 var flow:Node = current_scene.get_node("GameFlowManager")
 var report:Dictionary = V.inspect_start(world)
 if not check(report.ready and report.valid,"normal seed2 exposes legal wood and stone work contacts"):await finish();return
 check(world.get_workers().size()==4 and world.block_states.is_empty() and world.get_loose_resources().is_empty(),"ordinary initial four civilians have no injected buildings or resource items")
 check(Engine.time_scale==1.0,"actual resource work uses normal simulation time")
 for worker:WorkerAI in world.get_workers():check(worker.move_speed==1.5,"native civilian uses unchanged default move speed")
 var terrain:PackedByteArray = world.voxels.duplicate()
 var tree:TreeEntity = world.resolve_entity(report.wood_contact.entity_id)
 var tree_cell:Vector3i = tree.cell
 var tree_ref:WeakRef = weakref(tree)
 flow.resume_game()
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.CHOP,[],Vector3i.ZERO,world.get_entity_id(tree))).accepted==1,"actual player command requests the validator's reachable natural tree")
 if not check(await until(func():return tree_ref.get_ref()==null or not tree_ref.get_ref().is_available(),120.0),"autonomous civilian physically reaches and harvests natural tree"):await finish();return
 check(world.voxels==terrain,"first natural wood requires no terrain injection or edits")
 var logs:int = 0
 var ids:Dictionary = {}
 for resource:DebrisBlock in world.get_loose_resources():
  if resource.material_id==C.BlockType.WOOD_LOG:logs+=1;ids[resource.resource_id]=true
 check(logs==3 and ids.size()==3,"actual tree yields three distinct physical wood items")
 flow.pause_game()
 report=V.inspect_start(world)
 var mine:Vector3i = report.stone_contact.get("target",Vector3i(-1,-1,-1))
 check(mine.x>=0 and world.get_voxel_material(mine)==C.BlockType.STONE,"post-harvest validator still identifies natural stone")
 flow.resume_game()
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.MINE,mine)).accepted==1,"actual mining command creates a flag at reachable natural stone")
 var marker:TaskMarker3D
 for candidate:TaskMarker3D in world.get_task_markers():
  if candidate.anchor==mine:marker=candidate
 if not check(is_instance_valid(marker),"normal mining marker exists"):await finish();return
 var workers:Array[WorkerAI]=world.get_workers()
 var actor:WorkerAI=workers[0]
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER,[world.get_entity_id(actor)],Vector3i.ZERO,world.get_entity_id(marker),marker.revision)).accepted==1,"normal actor assignment drives real mining task")
 if not check(await until(func():return world.get_voxel_material(mine)==C.BlockType.AIR,120.0),"default-speed civilian physically mines natural stone without a flat fixture"):await finish();return
 check(await until(func():return not actor._marker_spawn_pending and stone_count(world)>0,15.0),"deferred physical mining receipt finishes and publishes real stone")
 var stones:int=0
 for resource:DebrisBlock in world.get_loose_resources():
  if resource.material_id==C.BlockType.STONE:stones+=1
 check(stones>=1,"mined natural stone produces an actual physical input for first construction")
 for worker:WorkerAI in world.get_workers():check(worker.is_alive() and worker.move_speed==1.5,"natural first resources preserve four living default civilians")
 flow.pause_game()
 var evidence:Dictionary={"seed":2,"simulation_time_scale":Engine.time_scale,"tree_cell":tree_cell,"stone_cell":mine,"physical_logs":logs,"distinct_log_ids":ids.size(),"physical_stones":stones,"validator":report,"checks":checks,"failures":failures}
 var file:FileAccess=FileAccess.open("res://output/natural-start-harvest.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(evidence,"  "));file.close()
 if DisplayServer.get_name()!="headless":
  flow.resume_game()
  for frame in range(3):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/natural-start-harvest.png")==OK,"native first-resource evidence image saved")
 await finish()
