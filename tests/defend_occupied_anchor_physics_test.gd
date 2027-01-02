extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const RF=preload("res://tests/rack_fixture.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
const Guard=Vector3i(7,0,5)
var checks:int=0
var failures:int=0
var facts:Dictionary={}
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
 return ok
func until(condition:Callable,seconds:float) -> bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func finish(scene:Node) -> void:
 var f=FileAccess.open("res://output/defend-occupied-anchor.json",FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"facts":facts},"  "));f.close()
 current_scene=null;scene.free();await process_frame
 print("%s: defend occupied anchor (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 var scene=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var worker:WorkerAI=world.get_workers()[0];var rack=world.get_weapon_rack()
 rack.set_active(true)
 if not check(RF.supply(world,rack),"controlled fixture supplies one real sword through ownership APIs"):await finish(scene);return
 check(worker.reset_to(rack.get_access_cell(worker.current_cell)),"controlled civilian positioned at reachable rack access")
 worker.autonomy_enabled=true;worker.set_physics_process(true)
 if not check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted==1,"ordinary Rearm accepted for paid sword"):await finish(scene);return
 if not check(await until(func():return worker.role==WorkerAI.Role.KNIGHT,12.0),"real equipment arrival consumes original paid sword"):await finish(scene);return
 var paid_id:int=worker.get_equipment_resource_id();var worker_id:int=world.get_entity_id(worker)
 if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[worker_id],Vector3i(8,0,5))).accepted==1,"paid knight receives ordinary move to combat approach"):await finish(scene);return
 if not check(await until(func():return worker.current_cell==Vector3i(8,0,5) and not worker.is_moving,15.0),"actual paid knight reaches approach without resetting role or gear"):await finish(scene);return
 if not check(worker.role==WorkerAI.Role.KNIGHT and worker.get_equipment_resource_id()==paid_id,"controlled approach retains exact original paid role and sword"):await finish(scene);return
 var blocker:WorkerAI=F.extra_worker(world,Guard,true)
 if not check(blocker!=null,"independent friendly civilian occupies exact requested guard support"):await finish(scene);return
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[world.get_entity_id(blocker)])).accepted==1,"ordinary Stop holds friendly blocker at guard point")
 for frame in range(20):await physics_frame
 check(worker.is_on_floor() and blocker.is_on_floor(),"both real Jolt capsules establish support contact")
 var spawner=world.get_enemy_spawner();spawner.spawn_cell=Vector3i(9,0,5)
 var enemy=spawner.spawn_enemy()
 if not check(enemy!=null,"actual hostile spawns beside defender inside guard radius"):await finish(scene);return
 enemy.set_physics_process(false)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[worker_id],Guard)).accepted==1,"ordinary Defend accepts temporarily occupied point")
 check(worker._inside_defense(enemy),"actual hostile lies inside commanded defense zone")
 var hp:float=enemy.health
 var hit:bool=await until(func():return enemy.health<hp,7.0)
 facts={"guard":Guard,"worker_cell":worker.current_cell,"blocker_cell":blocker.current_cell,"worker_state":worker.state,"enemy_health_before":hp,"enemy_health_after":enemy.health,"paid_sword_id":paid_id,"defend_kind":worker.unit_order.kind}
 if not check(hit,"defender damages actual nearby hostile before reaching occupied guard anchor"):await finish(scene);return
 check(blocker.current_cell==Guard and worker.current_cell!=Guard,"defender did not push or teleport through friendly guard blocker")
 check(worker.unit_order.kind==Orders.Kind.DEFEND and worker.unit_order.cell==Guard and worker.get_equipment_resource_id()==paid_id,"combat preserves persistent Defend anchor and exact paid sword")
 if DisplayServer.get_name()!="headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,1,5)),0.75,-0.85,9.0,true)
  for frame in range(8):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/defend-occupied-anchor.png")==OK,"native frame shows real defender hit beside occupied guard support")
 enemy.take_damage(10000)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[world.get_entity_id(blocker)],Vector3i(14,0,5))).accepted==1,"ordinary Move releases the friendly guard support")
 check(await until(func():return worker.current_cell==Guard and not worker.is_moving,15.0),"defender resumes same original guard destination after hostile disappears and space opens")
 check(worker.unit_order.kind==Orders.Kind.DEFEND and worker.unit_order.cell==Guard and worker.get_equipment_resource_id()==paid_id,"arrival retains Defend intention and original paid equipment")
 check(Engine.time_scale==1.0 and worker.move_speed==1.5,"controlled regression uses normal time and movement speed")
 await finish(scene)
