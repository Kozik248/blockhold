extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Orders=preload("res://scripts/combat/unit_order.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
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
 current_scene=null;scene.free();await process_frame
 print("%s: physical group melee contacts (%d checks,%d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 world._register_block(Vector3i(5,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var fighters:Array[WorkerAI]=[world.get_workers()[0],F.extra_worker(world,Vector3i(3,0,5),true),F.extra_worker(world,Vector3i(3,0,9),true)]
 if not check(fighters.all(func(a:WorkerAI):return a!=null),"three real civilian capsules exist in controlled flat-floor fixture"):await finish(scene);return
 var raw_ids:Array[int]=[]
 for index:int in range(3):
  var sword:Node3D=world.deposit_resource(C.BlockType.SWORD,Vector3i(5,0,3))
  if not check(sword!=null,"finite controlled sword stock funds one real rearm"):await finish(scene);return
  raw_ids.append(sword.resource_id)
 var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(7,0,3);rack.set_active(true)
 var ids:Array[int]=[];var paid_ids:Array[int]=[]
 for index:int in range(3):
  var actor:WorkerAI=fighters[index];actor.autonomy_enabled=true;actor.set_physics_process(true)
  if not check(await until(func():return rack.has_equipment(),20.0),"ordinary hauling physically supplies next controlled sword to rack"):await finish(scene);return
  var sword_id:int=int(rack.get_equipment_loadout().items[0].resource_id)
  if not check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm selects actual funded sword"):await finish(scene);return
  if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,20.0),"civilian physically equips its positive sword ID"):await finish(scene);return
  var id:int=world.get_entity_id(actor);ids.append(id);paid_ids.append(sword_id)
  var cell:Vector3i=Vector3i(3+index,0,7)
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],cell)).accepted==1,"ordinary Move stages same-side attack approach")
  if not check(await until(func():return actor.current_cell==cell and not actor.is_moving,20.0),"funded knight reaches its actual collinear starting cell"):await finish(scene);return
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[id])).accepted==1,"ordinary Stop holds staging before hostile exists")
 var spawner:EnemySpawner=world.get_enemy_spawner();spawner.spawn_cell=Vector3i(10,0,7)
 var enemy:EnemyAI=spawner.spawn_enemy()
 if not check(enemy!=null,"real stationary hostile is spawned for controlled approach geometry"):await finish(scene);return
 # Explicit tough stationary engineering dummy; this is not a natural
 # enemy-stat or reference-value assertion. Keep it alive for all arrivals.
 enemy.max_health=1000.0;enemy.health=1000.0;enemy.set_physics_process(false)
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder")
 var blockers:Array[WorkerAI]=[]
 for direction:Vector3i in VoxelPathfinder.CARDINAL:
  var contact:Vector3i=enemy.current_cell+direction
  var blocker:WorkerAI=F.extra_worker(world,contact)
  if not check(blocker!=null,"a separate worker occupies each supported melee contact"):
   await finish(scene);return
  blockers.append(blocker)
  check(blocker.command_stop(),"explicit Stop makes the contact blocker ineligible to yield")
 var nav_stable:bool=not nav._ordinary_pending
 var blocked_approaches:bool=fighters.all(func(actor:WorkerAI):return actor._find_intercept_cell(enemy).x<0)
 check(nav_stable and blocked_approaches,"coherent terrain remains connected while all live melee contact slots are occupied")
 var target_id:int=world.get_entity_id(enemy)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,ids,Vector3i.ZERO,target_id)).accepted==3,"ordinary group Attack accepts same visible enemy for all three knights")
 for frame:int in range(30):await physics_frame
 check(fighters.all(func(a:WorkerAI):return a.unit_order.kind==Orders.Kind.ATTACK and a.unit_order.target_id==target_id),"orders remain explicit while contact stays blocked")
 check(enemy.health==enemy.max_health,"blocked melee contact does not deal damage")
 for blocker:WorkerAI in blockers:
  blocker.queue_free()
 await process_frame
 check(await until(func():return fighters.all(func(a:WorkerAI):return not a._path.is_empty()),1.0),"native physics plans all three actual approach routes before first contact")
 var goals:Dictionary={};var goal_rows:Array=[]
 for actor:WorkerAI in fighters:
  if actor._path.is_empty():continue
  var goal:Vector3i=actor._path.back();goals[goal]=true
  goal_rows.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"goal":goal,"path":actor._path.duplicate(),"sword_id":actor.get_equipment_resource_id()})
  check(CombatRules.can_melee_from(world,world.get_node("VoxelPathfinder"),goal,world.to_global(world.get_node("VoxelPathfinder").surface_position(goal)),enemy),"each announced goal is a supported visible melee contact")
 check(goals.size()==3,"three same-side attackers reserve distinct currently available melee approaches")
 var f=FileAccess.open("res://output/combat-group-plan.json",FileAccess.WRITE);f.store_string(JSON.stringify({"distinct_goals":goals.size(),"knights":goal_rows,"funded_ids":raw_ids,"target_id":target_id},"  "));f.close()
 check(await until(func():return fighters.all(func(a:WorkerAI):return CombatRules.can_melee(a,enemy)),15.0),"all three real capsules physically reach simultaneous valid melee contacts without walking through hostile body")
 var contacts:Array=[]
 for actor:WorkerAI in fighters:contacts.append({"id":world.get_entity_id(actor),"cell":actor.current_cell,"position":actor.global_position,"in_melee":CombatRules.can_melee(actor,enemy),"moving":actor.is_moving,"state":actor.state,"path":actor._path.duplicate()})
 var contact_file=FileAccess.open("res://output/combat-group-arrivals.json",FileAccess.WRITE);contact_file.store_string(JSON.stringify({"contacts":contacts,"enemy_cell":enemy.current_cell,"dummy_max_health":enemy.max_health,"enemy_health":enemy.health},"  "));contact_file.close()
 check(enemy.health<enemy.max_health,"ordinary cooldowns damage tough controlled hostile during actual group approach")
 check(paid_ids.all(func(id:int):return id in raw_ids) and fighters.all(func(a:WorkerAI):return a.role==WorkerAI.Role.KNIGHT and a.get_equipment_resource_id() in paid_ids),"all original equipment IDs remain owned without role reset or healing")
 if DisplayServer.get_name()!="headless":
  root.size=Vector2i(1280,720);scene.get_node("CameraBase").set_view(enemy.global_position+Vector3.UP*0.5,45,-65,13,true)
  for frame:int in range(4):await process_frame
  await RenderingServer.frame_post_draw
  var camera:Camera3D=scene.get_node("CameraBase/CameraElevation/Camera3D")
  var clear:bool=true
  var projections:Array=[]
  for actor:WorkerAI in fighters:
   for height:float in [0.0,0.8,1.8]:
    var point:Vector2=camera.unproject_position(actor.global_position+Vector3.UP*height)
    projections.append(point)
    if not root.get_visible_rect().has_point(point):clear=false
    if scene.get_node("MainHUD").task_list_panel.get_global_rect().has_point(point) or scene.get_node("HUD/Panel").get_global_rect().has_point(point):clear=false
  check(clear,"all three native contact bodies project inside viewport clear of status and task HUD")
  var view_file=FileAccess.open("res://output/combat-group-visible.json",FileAccess.WRITE);view_file.store_string(JSON.stringify({"clear":clear,"body_points":projections},"  "));view_file.close()
  check(root.get_texture().get_image().save_png("res://output/combat-group-contact.png")==OK,"native renderer captures original funded group and actual hostile contact")
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 check(V.validate(saved)==OK and world.deserialize(saved)==OK,"active actual group-combat snapshot validates and loads")
 check(var_to_bytes(saved)==bytes,"group combat Load preserves caller snapshot bytes")
 var loaded_ids:Array[int]=[]
 for actor:WorkerAI in world.get_workers():loaded_ids.append(actor.get_equipment_resource_id())
 check(paid_ids.all(func(id:int):return loaded_ids.count(id)==1),"Load retains each funded sword exactly once")
 await finish(scene)
