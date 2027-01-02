extends SceneTree
## Controlled physical courtesy-return state; natural paid-economy proof is separate.
const F=preload("res://tests/task_marker_fixture.gd")
const RF=preload("res://tests/rack_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
var checks:=0
var failures:=0
var world:VoxelWorldManager
var mover:WorkerAI
var recruit:WorkerAI
var rack:WeaponRack
var paid_id:int
var closest:=INF
var yielded_with_reservation:=false
var yielded_remote_equip:=false
var idle_return_yielded:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func until(condition:Callable,seconds:float)->bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:
  closest=minf(closest,mover.global_position.distance_to(recruit.global_position))
  idle_return_yielded=idle_return_yielded or (mover.state==WorkerAI.State.IDLE and mover._traffic_resume_goal==Vector3i(8,0,10))
  if recruit._traffic_resume_goal.x>=0:
   yielded_with_reservation=yielded_with_reservation or (recruit.state==WorkerAI.State.EQUIPPING and recruit._equip_rack!=null and recruit._equip_rack.get_ref()==rack and rack.get_equipment_resource_id()==paid_id)
   if recruit.role!=WorkerAI.Role.CIVILIAN:yielded_remote_equip=true
  await physics_frame;await process_frame
 return condition.call()
func state(actor:WorkerAI)->Dictionary:
 return {"id":world.get_entity_id(actor),"cell":actor.current_cell,"role":actor.role,"state":actor.state,"path":actor._path,"index":actor._path_index,"moving":actor.is_moving,"waiting":actor._traffic_waiting,"yield":actor._traffic_resume_goal,"order":actor.unit_order}
func run()->void:
 var scene:=F.create(self,true);current_scene=scene;world=scene.get_node("VoxelWorldManager")
 world.voxels.fill(C.BlockType.AIR);world.block_states.clear()
 for z:int in range(3,14):world._register_block(Vector3i(8,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
 world._register_block(Vector3i(7,0,9),C.BlockType.STONE,0,C.BlockType.STONE)
 F.sync(world)
 mover=world.get_workers()[0];mover.reset_to(Vector3i(8,0,9));mover.autonomy_enabled=true
 rack=world.get_weapon_rack();rack.cell=Vector3i(8,0,4);rack.set_active(true);rack.set_physics_process(false)
 check(RF.supply(world,rack),"controlled fixture supplies one physical sword through ownership API")
 paid_id=rack.get_equipment_resource_id()
 recruit=F.extra_worker(world,Vector3i(8,0,10),true)
 check(world.get_entity_id(mover)<world.get_entity_id(recruit),"ordinary mover has lower ID than equipping civilian")
 check(mover.state==WorkerAI.State.IDLE and mover.move_to(Vector3i(8,0,10)),"controlled courtesy return keeps IDLE while physically moving to original stand")
 check(world.execute_game_command(world.make_rearm_command(recruit,rack)).accepted==1,"ordinary Rearm reserves existing paid sword and walks toward rack")
 check(rack.get_equipment_resource_id()==paid_id and recruit.role==WorkerAI.Role.CIVILIAN,"accepting Rearm neither grants equipment nor consumes rack remotely")
 check(await until(func():return mover._traffic_waiting or recruit._traffic_waiting or idle_return_yielded,4.0),"actual blocked step or courtesy yield is observed before completion")
 var completed:bool=await until(func():return recruit.role==WorkerAI.Role.KNIGHT and mover.current_cell==Vector3i(8,0,10) and not mover.is_moving,12.0)
 check(completed,"temporary siding lets paid recruit and ordinary mover finish opposite corridor goals")
 check(not yielded_remote_equip,"no equipment transfer occurs while parked away from rack")
 check(recruit.get_equipment_resource_id()==paid_id and rack.charges==0,"only actual rack arrival transfers exact paid sword once")
 check(closest>=0.55,"equipping courtesy preserves physical capsule separation")
 if not completed:print("TRAFFIC_REARM_STALL ",JSON.stringify([state(mover),state(recruit)]))
 if completed:
  check(idle_return_yielded and mover.unit_order.kind==0,"real IDLE return temporarily yields and retains autonomous order")
  check(recruit.current_cell==rack.cell and recruit._at_anchor and not recruit.is_moving,"new knight stands at real rack access after equipment commit")
  var saved:=world.serialize();check(world.deserialize(saved)==OK,"ordinary checkpoint preserves completed paid equipment")
  check(world.resolve_entity(int(saved.workers[1].entity_id))!=null,"original second worker identity survives checkpoint")
 if DisplayServer.get_name()!="headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,0,8)),45,-65,12,true)
  for frame:int in range(5):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/equipping-traffic.png")==OK,"native capture records controlled paid rearm and corridor")
 scene.free()
 await blocked_rack_return()
 await occupied_built_rack()
 print("%s: equipping traffic courtesy (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)

func blocked_rack_return()->void:
 # The only way back to the idle origin goes through the assigned rack stand.
 var scene:=F.create(self,true)
 current_scene=scene
 world=scene.get_node("VoxelWorldManager")
 world.voxels.fill(C.BlockType.AIR)
 world.block_states.clear()
 for z:int in range(7,14):
  world._register_block(Vector3i(8,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
 F.sync(world)
 mover=world.get_workers()[0]
 mover.reset_to(Vector3i(8,0,8))
 mover.autonomy_enabled=true
 rack=world.get_weapon_rack()
 rack.cell=Vector3i(8,0,9)
 rack.set_active(true)
 rack.set_physics_process(false)
 check(RF.supply(world,rack),"single-lane rack receives a real sword")
 paid_id=rack.get_equipment_resource_id()
 recruit=F.extra_worker(world,Vector3i(8,0,12),true)
 closest=INF
 yielded_remote_equip=false
 check(world.execute_game_command(world.make_rearm_command(recruit,rack)).accepted==1,"paid recruit starts before the stand is blocked")
 check(mover.move_to(Vector3i(8,0,10)),"idle path crosses the reserved stand")
 check(await until(func():return mover.current_cell==rack.cell and recruit._traffic_waiting,6.0),"returning idle worker blocks the final rack approach")
 var completed:=await until(func():return recruit.role==WorkerAI.Role.KNIGHT and not mover.is_moving,10.0)
 check(completed and recruit.current_cell==rack.cell and recruit.get_equipment_resource_id()==paid_id and rack.charges==0,
  "unowned idle return cannot deadlock the paid rack stand")
 check(mover.unit_order.kind==0 and mover.current_cell.z<9 and mover._traffic_resume_goal.x<0,
  "idle civilian clears the lane with no dangling return through the soldier")
 check(not yielded_remote_equip and closest>=0.55,"no remote transfer or physical overlap")
 if not completed:print("RACK_RETURN_STALL ",JSON.stringify([state(mover),state(recruit)]))
 scene.free()


func occupied_built_rack() -> void:
 # A built rack has several legal approaches. The chosen one can become
 # occupied after the paid sword was reserved, even on an open plain.
 var scene := F.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var site := Vector3i(8,1,7)
 world._register_block(site,C.BlockType.WEAPON_RACK,0,C.BlockType.WOOD_PLANK)
 F.sync(world)
 world._sync_functional_blocks()
 mover = world.get_workers()[0]
 rack = world.get_rack_at(site)
 check(rack != null and RF.supply(world,rack),"built rack receives an actual sword before departure")
 if rack == null or not rack.has_equipment():
  scene.free()
  return
 paid_id = rack.get_equipment_resource_id()
 recruit = F.extra_worker(world,Vector3i(8,0,13),true)
 closest = INF
 check(world.execute_game_command(world.make_rearm_command(recruit,rack)).accepted==1,"built rack accepts a normal rearmer")
 if recruit._path.is_empty():
  scene.free()
  return
 var stand:Vector3i = recruit._path.back()
 check(mover.reset_to(stand) and world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(mover)])).accepted==1,
  "stationary peer occupies the planned side after departure")
 check(await until(func():return recruit._traffic_waiting,7.0),"the chosen access really becomes blocked")
 check(recruit.role==WorkerAI.Role.CIVILIAN and rack.get_equipment_resource_id()==paid_id,"waiting never equips remotely")
 var done := await until(func():return recruit.role==WorkerAI.Role.KNIGHT,10.0)
 check(done and recruit.current_cell!=stand and rack.can_access_from(recruit.current_cell),
  "recruit reaches another physical rack face without repeating the command")
 check(done and recruit.get_equipment_resource_id()==paid_id and rack.charges==0,
  "only one original sword transfers from the same reservation")
 check(mover.current_cell==stand and not mover.is_moving and closest>=0.55,
  "the stopped peer remains untouched and capsules stay separate")
 if not done: print("BUILT_RACK_STALL ",JSON.stringify([state(mover),state(recruit)]))
 scene.free()
