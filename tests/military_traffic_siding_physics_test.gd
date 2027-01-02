extends SceneTree
## Finite four-sword engineering fixture; ordinary Rearm/Move/Stop and real Load.
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
var world:VoxelWorldManager
var ids:Array[int]=[]
var paid_ids:Array[int]=[]
var closest:float=INF
var goals:Array[Vector3i]=[Vector3i(8,0,5),Vector3i(7,0,13),Vector3i(8,0,4),Vector3i(7,0,14)]
func _initialize()->void:
 Engine.physics_ticks_per_second=240;Engine.time_scale=4.0;call_deferred("run")
func check(ok:bool,text:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
 return ok
func actors()->Array[WorkerAI]:
 var result:Array[WorkerAI]=[]
 for id:int in ids:result.append(world.resolve_entity(id) as WorkerAI)
 return result
func until(condition:Callable,seconds:float)->bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:
  var live:Array[WorkerAI]=actors()
  for a:int in range(live.size()):
   for b:int in range(a+1,live.size()):closest=minf(closest,live[a].global_position.distance_to(live[b].global_position))
  await physics_frame
  await process_frame
 return bool(condition.call())
func arrived()->bool:
 var live:Array[WorkerAI]=actors()
 for i:int in range(live.size()):
  if live[i].current_cell!=goals[i] or live[i].is_moving:return false
 return true
func finish(scene:Node)->void:
 var rows:Array=[]
 for actor:WorkerAI in actors():rows.append({"id":world.get_entity_id(actor),"role":actor.role,"cell":actor.current_cell,"order":actor.unit_order,"sword":actor.get_equipment_resource_id(),"waiting":actor._traffic_waiting,"resume_goal":actor._traffic_resume_goal})
 var file=FileAccess.open("res://output/military-junction.json",FileAccess.WRITE);file.store_string(JSON.stringify({"checks":checks,"failures":failures,"actors":rows,"paid_ids":paid_ids,"closest":closest},"  "));file.close()
 if DisplayServer.get_name()!="headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,0,9)),40,-55,15,true);scene.get_node("MainHUD").hide();scene.get_node("HUD").hide();await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/military-junction.png")==OK,"native GPU captures real paid military junction")
 current_scene=null;scene.free();await process_frame
 print("%s: paid military junction (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run()->void:
 var scene:Node3D=F.create(self,true);current_scene=scene;world=scene.get_node("VoxelWorldManager")
 world._register_block(Vector3i(5,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var fighters:Array[WorkerAI]=[world.get_workers()[0],F.extra_worker(world,Vector3i(3,0,5),true),F.extra_worker(world,Vector3i(3,0,9),true),F.extra_worker(world,Vector3i(3,0,13),true)]
 if not check(fighters.all(func(a:WorkerAI):return a!=null),"four actual civilian capsules start controlled finite-stock fixture"):await finish(scene);return
 var funded:Array[int]=[]
 for i:int in range(4):
  var sword:Node3D=world.deposit_resource(C.BlockType.SWORD,Vector3i(5,0,3))
  if not check(sword!=null,"one finite physical sword funds one original soldier"):await finish(scene);return
  funded.append(sword.resource_id)
 var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(7,0,3);rack.set_active(true)
 var starts:Array[Vector3i]=[Vector3i(7,0,11),Vector3i(8,0,11),Vector3i(9,0,11),Vector3i(8,0,10)]
 for i:int in range(4):
  var actor:WorkerAI=fighters[i];actor.autonomy_enabled=true;actor.set_physics_process(true)
  if not check(await until(func():return rack.has_equipment(),25.0),"ordinary hauling supplies actual funded rack"):await finish(scene);return
  var sword_id:int=int(rack.get_equipment_loadout().items[0].resource_id)
  if not check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm accepts finite sword"):await finish(scene);return
  if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,25.0),"real arrival retains paid knight role and original sword"):await finish(scene);return
  var id:int=world.get_entity_id(actor);ids.append(id);paid_ids.append(sword_id)
  if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],starts[i])).accepted==1,"ordinary Move stages armed actor without reset or teleport"):await finish(scene);return
  if not check(await until(func():return actor.current_cell==starts[i] and not actor.is_moving,25.0),"actual knight reaches original supported junction start"):await finish(scene);return
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[id])).accepted==1,"ordinary Stop holds staging before all actors are ready")
 world.voxels.fill(C.BlockType.AIR);world.block_states.clear()
 for z:int in range(3,12):world._register_block(Vector3i(8,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
 for z:int in range(11,15):
  for x:int in [7,9]:world._register_block(Vector3i(x,0,z),C.BlockType.STONE,0,C.BlockType.STONE)
 world._register_block(Vector3i(8,0,14),C.BlockType.STONE,0,C.BlockType.STONE);world._register_block(Vector3i(7,0,9),C.BlockType.STONE,0,C.BlockType.STONE);world._register_block(Vector3i(8,0,12),C.BlockType.STONE,0,C.BlockType.STONE);world._register_block(Vector3i(8,1,12),C.BlockType.STAIRS,2,C.BlockType.WOOD_PLANK);world._register_block(Vector3i(8,1,10),C.BlockType.GATE_OPEN,0,C.BlockType.WOOD_PLANK,[6,6,6]);F.sync(world)
 for i:int in range(4):check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[ids[i]],goals[i])).accepted==1,"four ordinary military Move orders retain distinct opposing goals")
 check(await until(func():return actors().any(func(a:WorkerAI):return a._traffic_waiting),3.0),"native military capsule actually waits at the contested junction")
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 check(V.validate(saved)==OK and world.deserialize(saved)==OK,"actual paid military checkpoint validates and restores original IDs")
 check(var_to_bytes(saved)==bytes,"Load leaves caller checkpoint unchanged")
 check(await until(arrived,15.0),"all four paid knights finish original opposing goals after Load through gate and stairs")
 check(paid_ids.all(func(id:int):return id in funded) and actors().all(func(a:WorkerAI):return a.role==WorkerAI.Role.KNIGHT and a.get_equipment_resource_id() in paid_ids),"four exact funded sword identities and military roles survive traffic")
 check(closest>=0.55,"manual military cooperation preserves actual capsule spacing")
 var fixed:Vector3i=actors()[0].current_cell
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[ids[0]])).accepted==1,"explicit military Stop accepted")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[ids[1]],fixed)).accepted==1,"opposing Move accepts stopped occupied endpoint without moving peer")
 await create_timer(0.75).timeout
 check(actors()[0].current_cell==fixed and actors()[0].unit_order.kind==Orders.Kind.STOP and actors()[1].current_cell!=fixed,"traffic never overrides explicit military Stop or enters its occupied endpoint")
 await finish(scene)
