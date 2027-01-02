extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
var rows:Array=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
 return ok
func until(condition:Callable,seconds:float)->bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func capture(scene:Node3D,label:String)->void:
 if DisplayServer.get_name()=="headless":return
 scene.get_node("MainHUD").hide();scene.get_node("HUD").hide()
 scene.get_node("CameraBase").set_view(scene.get_node("VoxelWorldManager").to_global(Vector3(7,1,6)),0,-55,22,true)
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/attack-descending-target-"+label+".png")==OK,"actual native frame records supported corridor and physical target pose")
func close_scene(scene:Node3D)->void:
 current_scene=null;scene.free();await process_frame
func exercise(disconnected:bool)->void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 var ground:StaticBody3D=scene.get_node("Ground");ground.collision_layer=0;ground.collision_mask=0;ground.get_node("CollisionShape3D").disabled=true
 var data=PackedByteArray();data.resize(I.VOLUME);data.fill(C.BlockType.AIR)
 for x:int in range(1,6):
  for z:int in range(2,11):data[I.index_of(Vector3i(x,0,z))]=C.BlockType.DIRT
 for x:int in range(6,11):data[I.index_of(Vector3i(x,0,6))]=C.BlockType.DIRT
 for x:int in range(13,17):data[I.index_of(Vector3i(x,0,6))]=C.BlockType.DIRT
 var high:=Vector3i(15 if disconnected else 8,1,6);var landing:=high+Vector3i(-1,-1,0)
 data[I.index_of(high)]=C.BlockType.DIRT
 world.island_anchors.clear();world._integrity.set_anchors([],true);world.voxels=data
 world.base_cell=Vector3i(13 if disconnected else 2,0,6);world.get_home_crystal().cell=world.base_cell;world.get_home_crystal().reset_crystal(true)
 world._register_block(Vector3i(3,0,5),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var actor:WorkerAI=world.get_workers()[0];actor.autonomy_enabled=true;actor.automatic_targeting=false
 check(actor.reset_to(Vector3i(3,0,3)),"controlled original civilian starts on supported logistics platform")
 var sword:Node3D=world.deposit_resource(C.BlockType.SWORD,Vector3i(3,0,5))
 if not check(sword!=null,"finite physical sword funds exact real Rearm"):await close_scene(scene);return
 var sword_id:int=sword.resource_id;var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(4,0,3);rack.set_active(true)
 if not check(await until(func():return rack.has_equipment(),25.0),"ordinary hauling supplies original sword to actual rack"):await close_scene(scene);return
 if not check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"normal Rearm reserves original paid sword"):await close_scene(scene);return
 if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,25.0),"actual civilian reaches rack and equips class"):await close_scene(scene);return
 check(actor.get_equipment_resource_id()==sword_id,"native equipped sword keeps original positive ID")
 var actor_id:int=world.get_entity_id(actor)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[actor_id],Vector3i(3,0,6))).accepted==1,"ordinary Move stages actual same-shore Knight")
 if not check(await until(func():return not actor.is_moving and actor.current_cell==Vector3i(3,0,6),20.0),"actual motor reaches supported waiting cell"):await close_scene(scene);return
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[actor_id])).accepted==1,"normal Stop holds prior intention before moving hostile appears")
 var spawner:EnemySpawner=world.get_enemy_spawner();spawner.spawn_cell=high
 var enemy:EnemyAI=spawner.spawn_enemy()
 if not check(enemy!=null,"real hostile spawns on authored upper step"):await close_scene(scene);return
 var mid=func():return not enemy._at_anchor and enemy.is_moving and enemy.current_cell==high and enemy._segment_to==landing and world.to_local(enemy.global_position).y>1.10 and world.to_local(enemy.global_position).y<1.75
 if not check(await until(mid,15.0),"native enemy motor actually commits supported descending step"):await close_scene(scene);return
 enemy.set_physics_process(false);actor.set_physics_process(false)
 var target_id:int=world.get_entity_id(enemy);var before_health:float=enemy.health;var old_order:PackedByteArray=var_to_bytes(actor.unit_order)
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 check(not nav._ordinary_pending and nav.can_step(high,landing),"actual committed enemy transition is legal on coherent graph")
 check(not CombatRules.can_melee(actor,enemy),"waiting Knight has no actual melee contact with unfinished physical step")
 var reply:Dictionary=world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[actor_id],Vector3i.ZERO,target_id))
 rows.append({"disconnected":disconnected,"reply":reply,"actor_id":actor_id,"sword_id":sword_id,"target_id":target_id,"current":enemy.current_cell,"landing":enemy._segment_to,"position":enemy.global_position})
 if disconnected:
  check(reply.accepted==0,"moving hostile on permanently disconnected far island still rejects Attack")
  check(var_to_bytes(actor.unit_order)==old_order and actor.get_equipment_resource_id()==sword_id,"rejected disconnected moving target preserves prior Stop and paid equipment")
  await capture(scene,"disconnected");await close_scene(scene);return
 if not check(reply.accepted==1,"ordinary Attack accepts reachable moving target at its committed landing"):await close_scene(scene);return
 check(actor.unit_order.kind==Orders.Kind.ATTACK and actor.unit_order.target_id==target_id,"accepted moving-target intention preserves original hostile ID")
 check(enemy.health==before_health,"acceptance itself applies no synthetic melee damage")
 await capture(scene,"committed")
 actor.set_physics_process(true)
 for frame:int in range(150):await physics_frame
 check(enemy.health==before_health,"planning future contact cannot damage held enemy before actual contact is legal")
 check(actor.get_equipment_resource_id()==sword_id,"pursuit retains original paid sword")
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 if not check(V.validate(saved)==OK,"actual accepted pursuit and unfinished enemy segment validate for SaveLoad"):await close_scene(scene);return
 check(world.deserialize(saved)==OK,"ordinary Load restores accepted moving-target pursuit")
 if not check(await until(func():return not world.is_world_loading(),25.0),"real staged moving-target Load completes"):await close_scene(scene);return
 check(var_to_bytes(saved)==bytes,"Load preserves caller-owned pursuit document bytes")
 actor=world.resolve_entity(actor_id) as WorkerAI;enemy=world.resolve_entity(target_id) as EnemyAI
 if not check(is_instance_valid(actor) and is_instance_valid(enemy),"original paid actor and hostile IDs remain exact"):await close_scene(scene);return
 check(actor.get_equipment_resource_id()==sword_id and actor.unit_order.kind==Orders.Kind.ATTACK,"same paid pursuit intention survives Load without reissue")
 check(await until(func():return enemy.health<before_health,20.0),"actual enemy finishes native step and takes genuine contact damage")
 await capture(scene,"landed")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[actor_id])).accepted==1,"ordinary Stop releases restored pursuit")
 before_health=enemy.health
 for frame:int in range(100):await physics_frame
 check(enemy.health==before_health,"stopped pursuer applies no stale damage")
 await close_scene(scene)
func run()->void:
 await exercise(false);await exercise(true)
 var f=FileAccess.open("res://output/attack-descending-target.json",FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows},"  "));f.close()
 print("%s: descending target Attack native (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
