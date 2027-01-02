extends "res://tests/defend_occupied_anchor_physics_test.gd"
const LOS=preload("res://scripts/combat/unit_line_of_sight.gd")
func finish(scene:Node)->void:
 if DisplayServer.get_name()!="headless":
  for frame in range(3):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/defend-travel-contact.png")==OK,"native renderer captures actual early interception")
 var out=FileAccess.open("res://output/defend-travel-contact-result.json",FileAccess.WRITE);out.store_string(JSON.stringify({"checks":checks,"failures":failures,"facts":facts},"  "));out.close()
 current_scene=null;scene.free();await process_frame
 print("%s: defend travelling contact (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run()->void:
 var scene=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager");var actor:WorkerAI=world.get_workers()[0];var rack=world.get_weapon_rack()
 rack.set_active(true)
 if not check(RF.supply(world,rack),"controlled rack receives a real physical sword"):await finish(scene);return
 actor.autonomy_enabled=true;actor.set_physics_process(true);check(actor.reset_to(rack.get_access_cell(actor.current_cell)),"civilian begins at reachable rack stand")
 check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm accepts real paid sword")
 if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,15.0),"real physical equip completes"):await finish(scene);return
 var paid:int=actor.get_equipment_resource_id();var start=Vector3i(3,0,7)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[world.get_entity_id(actor)],start)).accepted==1,"ordinary Move stages paid knight without reset or gear replacement")
 if not check(await until(func():return actor.current_cell==start and not actor.is_moving,15.0),"real paid knight physically reaches controlled approach"):await finish(scene);return
 check(actor.role==WorkerAI.Role.KNIGHT and actor.get_equipment_resource_id()==paid,"setup preserves original paid military role and sword")
 for frame in range(3):await physics_frame
 var id:int=world.get_entity_id(actor);var goal=Vector3i(10,0,7)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],goal)).accepted==1,"ordinary Move begins long approach")
 if not check(await until(func():return actor.is_moving and not actor._at_anchor,5.0),"actual first step is committed"):await finish(scene);return
 var committed:Vector3i=actor._segment_to;var before:Vector3=actor.global_position
 var spawner=world.get_enemy_spawner();spawner.spawn_cell=Vector3i(5,0,8);var enemy:EnemyAI=spawner.spawn_enemy()
 if not check(enemy!=null,"actual hostile exists next to approach"):await finish(scene);return
 enemy.set_physics_process(false)
 check(LOS.visible(actor,enemy) and world.to_global(world.get_node("VoxelPathfinder").surface_position(goal)).distance_to(enemy.global_position)<=Orders.DEFEND_RADIUS,"hostile is visible and inside defended area")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[id],goal)).accepted==1,"ordinary Defend takes over long approach")
 check(actor._segment_to==committed and actor.global_position==before,"Defend preserves the already committed physical step")
 var hp:float=enemy.health;var arrived_first:bool=false;var last_tick:int=Engine.get_physics_frames()+15*Engine.physics_ticks_per_second
 while enemy.health==hp and Engine.get_physics_frames()<last_tick:
  if actor.current_cell==goal:arrived_first=true;break
  await physics_frame
 facts={"guard":goal,"enemy_cell":enemy.current_cell,"first_guard_arrival_before_damage":arrived_first,"health_at_first_event":enemy.health,"actor_at_first_event":actor.current_cell,"state":actor.state,"equipment_id":paid}
 check(enemy.health<hp and not arrived_first,"Defend engages visible reachable hostile before finishing the entire guard commute")
 check(actor.get_equipment_resource_id()==paid,"interception preserves original paid sword identity")
 await finish(scene)
