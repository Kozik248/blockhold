extends SceneTree
## Finite engineering resources; no natural economy or Castle Story statistic claim.
const F=preload("res://tests/task_marker_fixture.gd")
const Data=preload("res://tests/arbalist_fixture.gd")
const Archer=preload("res://tests/archer_fixture.gd")
const E=preload("res://scripts/economy/equipment_catalog.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,text:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
 return ok
func until(condition:Callable,seconds:float=65.0)->bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func finish(scene:Node)->void:
 current_scene=null;scene.free();await process_frame
 print("%s: mixed ranged classes native (%d checks,%d failures)."%["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func occurrences(snapshot:Dictionary,id:int)->int:
 var count:int=0
 for worker:Dictionary in snapshot.workers:
  var owned:Dictionary=worker.get("equipment_loadout",{})
  if owned.is_empty():
   if int(worker.get("equipment_resource_id",0))==id:count+=1
  else:
   for item:Dictionary in owned.get("items",[]):
    if item.resource_id==id:count+=1
 for key:String in ["projectiles","debris"]:
  for item:Dictionary in snapshot.get(key,[]):
   if item.resource_id==id:count+=1
 return count
func run()->void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 if not check(Data.install(),"opt-in physical equipment installed without changing default data"):await finish(scene);return
 var catalog:Dictionary=Archer.catalog();catalog.equipment.append(Data.catalog().equipment[3])
 if not check(E.load_data(catalog),"distinct Archer and Arbalist kits coexist with existing melee classes"):await finish(scene);return
 var actors:Array[WorkerAI]=[world.get_workers()[0],F.extra_worker(world,Vector3i(3,0,5),true),F.extra_worker(world,Vector3i(4,0,5),true),F.extra_worker(world,Vector3i(5,0,5),true)]
 var roles:Array[int]=[1,3,2,4];var keys:Array[String]=[E.KNIGHT_KEY,"halberdier.fixture",Archer.KEY,Data.KEY]
 var stages:Array[Vector3i]=[Vector3i(3,0,11),Vector3i(5,0,11),Vector3i(4,0,5),Vector3i(4,0,9)]
 var stocks:Array[Vector3i]=[Vector3i(3,0,6),Vector3i(6,0,6),Vector3i(9,0,6)]
 for stock:Vector3i in stocks:world._register_block(stock,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 F.sync(world)
 var rack=world.get_weapon_rack();rack.cell=Vector3i(7,0,3);rack.set_active(true)
 for actor:WorkerAI in actors:actor.autonomy_enabled=true;actor.move_speed=5.0;actor.automatic_targeting=false
 var paid:Array[int]=[];var ids:Array[int]=[];var ammo:Array[int]=[]
 for index:int in range(4):
  var actor:WorkerAI=actors[index];var actor_id:int=world.get_entity_id(actor);ids.append(actor_id)
  if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":keys[index]})).accepted==1,"ordinary rack command selects exact kit%d"%index):await finish(scene);return
  var items:Array=E.items_for(keys[index]);var own:Array[int]=[]
  for slot:int in range(items.size()):
   var body:Node3D=world.deposit_resource(C.Economy.material_for_key(items[slot].item) as C.BlockType,stocks[slot])
   if not check(body!=null and body.resource_id>0,"finite original physical component exists for kit%d slot%d"%[index,slot]):await finish(scene);return
   paid.append(body.resource_id);own.append(body.resource_id)
   if E.is_ammunition_slot(items[slot].slot):ammo.append(body.resource_id)
  if not check(await until(func():return rack.has_equipment()),"native civilian logistics actually deliver complete kit%d"%index):await finish(scene);return
  if not check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm reserves finite kit%d"%index):await finish(scene);return
  if not check(await until(func():return actor.role==roles[index]),"physical arrival establishes actual role%d"%roles[index]):await finish(scene);return
  check(actor.get_equipment_loadout().key==keys[index] and actor.get_equipment_loadout().items.map(func(item:Dictionary):return item.resource_id)==own,"class and exact paid IDs remain distinct%d"%index)
  if not check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[actor_id],stages[index])).accepted==1 and await until(func():return actor.current_cell==stages[index] and not actor.is_moving),"ordinary Move stages paid class%d"%roles[index]):await finish(scene);return
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[actor_id])).accepted==1,"ordinary Stop preserves staged equipment")
 if not check(ammo.size()==2,"two independent classes own two different finite rounds"):await finish(scene);return
 for actor:WorkerAI in actors:actor.set_physics_process(false)
 world.get_enemy_spawner().spawn_cell=Vector3i(11,0,7)
 var enemy:EnemyAI=world.get_enemy_spawner().spawn_enemy()
 if not check(enemy!=null,"one real stationary hostile exists within both authored ranges"):await finish(scene);return
 enemy.set_physics_process(false);var enemy_id:int=world.get_entity_id(enemy);var hp:float=enemy.health
 var shooters:Array[int]=[ids[2],ids[3]]
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,shooters,Vector3i.ZERO,enemy_id)).accepted==2,"same ordinary Attack addresses two different ranged classes")
 actors[2].set_physics_process(true);actors[3].set_physics_process(true)
 if not check(await until(func():return world.projectiles.count()==2,8.0),"actual Archer and Arbalist independently launch both owned rounds"):await finish(scene);return
 actors[2].set_physics_process(false);actors[3].set_physics_process(false)
 var flying:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(flying)
 check(V.validate(flying)==OK and flying.projectiles.size()==2,"mixed class in-flight checkpoint validates")
 var legacy:Array=flying.workers.filter(func(record:Dictionary):return record.role==WorkerRole.KNIGHT)
 check(legacy.size()==1 and not legacy[0].has("equipment_loadout") and legacy[0].equipment_resource_id==paid[0],"legacy single-sword field retains its actual original ID without a duplicate modern manifest")
 check(flying.projectiles.all(func(shot:Dictionary):return shot.resource_id in ammo and shot.source_id in shooters),"both real flying identities retain their correct original shooters")
 for id:int in paid:check(occurrences(flying,id)==1,"equipment and flying ammunition have one physical owner%d"%id)
 for source_role:int in [2,4]:
  var bad:Dictionary=flying.duplicate(true)
  for record:Dictionary in bad.workers:
   if record.role==source_role:record.role=4 if source_role==2 else 2
  check(V.validate(bad)==ERR_FILE_CORRUPT,"swapping named classes cannot pass common ranged-family validation%d"%source_role)
 if not check(world.deserialize(flying)==OK and var_to_bytes(flying)==bytes,"Load preserves mixed class intentions, flying shots and caller bytes"):await finish(scene);return
 actors.clear()
 for id:int in ids:actors.append(world.resolve_entity(id) as WorkerAI)
 enemy=world.resolve_entity(enemy_id) as EnemyAI;enemy.set_physics_process(false)
 for index:int in range(4):actors[index].set_physics_process(false);check(actors[index].role==roles[index] and actors[index].get_equipment_loadout().key==keys[index],"Load preserves independent named role and kit%d"%index)
 var hint_controller:PlayerController=scene.get_node("PlayerController");var hint_hud:MainHUD=scene.get_node("MainHUD")
 var choose_archer:Array[WorkerAI]=[actors[2]];var choose_arbalist:Array[WorkerAI]=[actors[3]]
 hint_controller.set_selected_workers(choose_archer);hint_hud.refresh_general_cards()
 var archer_reason:String=preload("res://scripts/ui/first_game_help.gd").worker_reason(actors[2])
 var arbalist_reason:String=preload("res://scripts/ui/first_game_help.gd").worker_reason(actors[3])
 check(archer_reason!=arbalist_reason and hint_hud.unit_orders_panel.explanation.text==archer_reason,"fixture primes a distinct real Archer explanation")
 hint_controller.set_selected_workers(choose_arbalist)
 check(hint_hud.unit_orders_panel.explanation.text==arbalist_reason,"actual selection immediately refreshes correct Arbalist explanation without waiting for periodic poll")
 hint_controller.clear_selection()
 check(hint_hud.unit_orders_panel.explanation.text.is_empty(),"clearing real selection immediately clears stale prior-class explanation")
 if DisplayServer.get_name()!="headless":
  root.size=Vector2i(1280,720);world.set_physics_process(false)
  var controller:PlayerController=scene.get_node("PlayerController");var hud:MainHUD=scene.get_node("MainHUD");var settings:Node=root.get_node("SettingsManager")
  for scale_value:float in [0.75,1.0,1.25,1.5]:
   var prefs:Dictionary=settings.get_settings();prefs.ui_scale=scale_value;settings.apply_settings(prefs,false)
   for frame:int in range(3):await process_frame
   for role:int in [1,2,3,4]:
    var button:Button=hud.selection_class_buttons[role]
    check(button.visible and root.get_visible_rect().encloses(button.get_global_rect()),"all live class selectors fit actual viewport at scale%s role%d"%[scale_value,role])
   for actor_index:int in [2,3]:
    controller.clear_selection();await process_frame
    var button:Button=hud.selection_class_buttons[roles[actor_index]];var point:Vector2=button.get_global_rect().get_center()
    var motion:=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;root.push_input(motion,true);await process_frame
    for pressed:bool in [true,false]:
     var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.position=point;event.global_position=point;root.push_input(event,true);await process_frame
    check(controller.selected_workers.size()==1 and controller.selected_workers[0]==actors[actor_index],"real scaled class click distinguishes Archer from Arbalist at%s role%d"%[scale_value,roles[actor_index]])
  var prefs:Dictionary=settings.get_settings();prefs.ui_scale=1.0;settings.apply_settings(prefs,false)
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(5,0,8)),45,-65,15,true)
  for frame:int in range(3):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/mixed-ranged-classes.png")==OK,"actual GPU captures four paid classes and class selector")
  var info:CanvasLayer=scene.get_node("HUD");var hud_visible:bool=hud.visible;var info_visible:bool=info.visible
  hud.hide();info.hide()
  for frame:int in range(3):await process_frame
  await RenderingServer.frame_post_draw
  var camera:Camera3D=scene.get_node("CameraBase/CameraElevation/Camera3D");var body_clear:bool=true;var body_points:Array=[]
  for actor:WorkerAI in actors:
   for height:float in [0.0,0.9,1.8]:
    var point:Vector2=camera.unproject_position(actor.global_position+Vector3.UP*height);body_points.append(point)
    if not root.get_visible_rect().has_point(point):body_clear=false
  check(body_clear,"separate unobstructed observer frame keeps all four actual paid bodies inside viewport")
  check(root.get_texture().get_image().save_png("res://output/mixed-ranged-formation.png")==OK,"actual renderer separately captures all four paid classes without HUD occlusion")
  var projection_file=FileAccess.open("res://output/mixed-ranged-body-projections.json",FileAccess.WRITE);projection_file.store_string(JSON.stringify({"visible":body_clear,"points":body_points,"actor_ids":ids},"  "));projection_file.close()
  hud.visible=hud_visible;info.visible=info_visible
  world.set_physics_process(true)
 check(await until(func():return world.projectiles.count()==0,8.0) and enemy.health==hp-15.0,"both native projectiles apply exactly two existing authored7.5 hits")
 var final:Dictionary=world.serialize()
 for id:int in paid:check(occurrences(final,id)==1,"two impacts and all four classes preserve each original physical ID%d"%id)
 check(V.validate(final)==OK,"mixed live class terminal checkpoint remains valid")
 await finish(scene)
