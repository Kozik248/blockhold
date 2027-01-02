extends SceneTree
const F = preload("res://tests/natural_start_fixture.gd")
const V = preload("res://scripts/system/map_start_validator.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks:int=0
var failures:int=0
var rows:Array=[]
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
 return ok
func stones(world:VoxelWorldManager) -> int:
 var ids:Dictionary={}
 for body:DebrisBlock in world.get_node("Debris").get_children():
  if body.pool_active and not body.pool_release_pending and body.material_id==C.BlockType.STONE:ids[body.resource_id]=true
 for worker:WorkerAI in world.get_workers():
  if worker.carried_material==C.BlockType.STONE:ids[worker.carried_resource_id]=true
 return ids.size()
func run() -> void:
 root.size=Vector2i(1280,800)
 for seed_value:int in [424242,76543]:
  var world:VoxelWorldManager=await F.start(self,seed_value)
  var report:Dictionary=V.inspect_start(world)
  check(report.ready and report.valid,"seed %s has a viable natural start" % seed_value)
  check(report.stone_contact.is_empty() and report.stone_access=="excavation_required" and report.warnings.has("STONE_REQUIRES_EXCAVATION"),"seed %s reports buried stone honestly" % seed_value)
  var plan:Dictionary=report.stone_excavation_plan
  if not check(plan.get("targets",[]).size()==3,"seed %s has an exact three-mine witness" % seed_value):await F.close(self);continue
  var actor:WorkerAI=world.get_workers()[0]
  check(stones(world)==0 and world.block_states.is_empty() and actor.move_speed==1.5 and Engine.time_scale==1.0,"no injected stone/buildings or accelerated worker/simulation")
  var row:Dictionary={"seed":seed_value,"plan":plan,"mine_results":[],"time_scale":Engine.time_scale,"speed":actor.move_speed}
  current_scene.get_node("GameFlowManager").resume_game()
  for target:Vector3i in plan.targets:
   var material:int=world.get_voxel_material(target)
   check(material==C.BlockType.DIRT if target!=plan.targets.back() else material==C.BlockType.STONE,"excavation uses actual initial soil/stone cells")
   var command:Dictionary=world.execute_game_command(world.make_world_command(Cmd.Kind.MINE,target))
   check(command.accepted==1,"normal Mine command accepted for planned cell")
   var marker:TaskMarker3D
   for candidate:TaskMarker3D in world.get_task_markers():
    if candidate.anchor==target:marker=candidate
   if not check(is_instance_valid(marker),"normal mining marker exists for this stage"):break
   check(world.execute_game_command(world.make_game_command(Cmd.Kind.ASSIGN_MARKER,[world.get_entity_id(actor)],Vector3i.ZERO,world.get_entity_id(marker),marker.revision)).accepted==1,"real civilian assignment accepted")
   var last_tick:int=Engine.get_physics_frames()+90*Engine.physics_ticks_per_second
   while (world.get_voxel_material(target)!=C.BlockType.AIR or actor._marker_spawn_pending) and Engine.get_physics_frames()<last_tick:await physics_frame
   var removed:bool=world.get_voxel_material(target)==C.BlockType.AIR
   check(removed and not actor._marker_spawn_pending,"default-speed actor completes mining and its asynchronous receipt")
   row.mine_results.append({"target":target,"removed":removed,"actor_cell":actor.current_cell,"pending":actor._marker_spawn_pending})
   if not removed:break
  var receipt_tick:int=Engine.get_physics_frames()+15*Engine.physics_ticks_per_second
  while stones(world)==0 and Engine.get_physics_frames()<receipt_tick:await physics_frame
  row.physical_stones=stones(world)
  check(row.physical_stones>=1,"buried natural stone becomes an actual identifiable physical resource")
  for worker:WorkerAI in world.get_workers():check(worker.is_alive() and worker.move_speed==1.5,"all four default civilians survive initial excavation")
  if DisplayServer.get_name()!="headless":
   for frame:int in range(3):await process_frame
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png("res://output/natural-buried-%s.png" % seed_value)==OK,"native excavation image saved")
  rows.append(row)
  var file:FileAccess=FileAccess.open("res://output/natural-buried-stone.json",FileAccess.WRITE);file.store_string(JSON.stringify(rows,"  "));file.close()
  await F.close(self)
 check(rows.size()==2,"both previously non-direct stone seeds completed")
 print("%s: natural buried stone (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
