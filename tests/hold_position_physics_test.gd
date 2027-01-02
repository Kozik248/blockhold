extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
const HOLD_COMMAND:int=42
const HOLD_ORDER:int=6
var checks:int=0
var failures:int=0
var ui_press_count:int=0
var ui_events:Array=[]
func _initialize() -> void:call_deferred("run")
func check(ok:bool,message:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
 return ok
func until(condition:Callable,seconds:float) -> bool:
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func finish(scene:Node) -> void:
 current_scene=null;scene.free();await process_frame
 print("%s: hold position paid contact (%d checks,%d failures)." % ["PASS"if failures==0 else"FAIL",checks,failures]);quit(0 if failures==0 else 1)
func hold(world:VoxelWorldManager,ids:Array[int]) -> Dictionary:
 return world.make_game_command(HOLD_COMMAND as Cmd.Kind,ids)
func run() -> void:
 var scene:Node3D=F.create(self,true);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 world._register_block(Vector3i(5,0,3),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK);F.sync(world)
 var actor:WorkerAI=world.get_workers()[0];actor.autonomy_enabled=true
 var sword:Node3D=world.deposit_resource(C.BlockType.SWORD,Vector3i(5,0,3));var paid_id:int=sword.resource_id
 var rack:WeaponRack=world.get_weapon_rack();rack.cell=Vector3i(7,0,3);rack.set_active(true)
 if not check(await until(func():return rack.has_equipment(),20.0),"ordinary hauling supplies one finite positive sword"):await finish(scene);return
 check(world.execute_game_command(world.make_rearm_command(actor,rack)).accepted==1,"ordinary Rearm accepted for funded civilian")
 if not check(await until(func():return actor.role==WorkerAI.Role.KNIGHT,20.0),"actual physical equip completes"):await finish(scene);return
 var id:int=world.get_entity_id(actor);var spot:Vector3i=Vector3i(5,0,7)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],spot)).accepted==1,"ordinary Move stages real funded knight")
 if not check(await until(func():return actor.current_cell==spot and not actor.is_moving,20.0),"knight reaches actual hold site"):await finish(scene);return
 var command:Dictionary=hold(world,[id]);var old_version:Dictionary=command.duplicate(true);old_version.version=26
 check(not Cmd.valid(old_version),"old command26 cannot smuggle new Hold opcode")
 if not check(world.execute_game_command(command).accepted==1,"ordinary Hold command accepts selected military actor"):await finish(scene);return
 check(actor.unit_order.kind==HOLD_ORDER and actor.unit_order.cell==spot,"Hold persists exact physical anchor rather than a target identity")
 var origin:Vector3=actor.global_position
 var civilian:WorkerAI=F.extra_worker(world,Vector3i(3,0,10),true)
 var before_order:Dictionary=actor.unit_order.duplicate(true)
 var mixed:Dictionary=hold(world,[id,world.get_entity_id(civilian)])
 check(world.execute_game_command(mixed).reason=="role" and actor.unit_order==before_order,"mixed civilian group rejects before changing any military order")
 civilian.faction_id=Faction.Id.HOSTILE
 mixed=hold(world,[id,world.get_entity_id(civilian)])
 check(world.execute_game_command(mixed).reason=="ownership" and actor.unit_order==before_order,"foreign ownership rejects entire Hold group atomically")
 civilian.faction_id=Faction.Id.PLAYER
 var bad:Dictionary=hold(world,[id]);bad.target_id=1
 check(not Cmd.valid(bad),"Hold rejects smuggled target ID")
 bad=hold(world,[id]);bad.payload={"spread":true}
 check(not Cmd.valid(bad),"Hold has no formation payload")
 var spawner:EnemySpawner=world.get_enemy_spawner();spawner.spawn_cell=Vector3i(10,0,7)
 var far:EnemyAI=spawner.spawn_enemy();far.set_physics_process(false)
 for frame:int in range(130):await physics_frame
 check(actor.current_cell==spot and actor.global_position.distance_to(origin)<0.04 and not actor.is_moving and far.health==far.max_health,"held knight does not pursue visible out-of-reach stationary hostile")
 check(preload("res://scripts/ui/unit_selection_details.gd").capture([actor]).text.contains("Trzyma pozycję"),"idle held selection states the actual Hold stance instead of generic defense")
 spawner.spawn_cell=Vector3i(6,0,7);var near:EnemyAI=spawner.spawn_enemy();near.set_physics_process(false)
 if not check(await until(func():return near.health<near.max_health,4.0),"held knight actually damages adjacent visible hostile with ordinary cooldown"):await finish(scene);return
 check(actor.current_cell==spot and actor.global_position.distance_to(origin)<0.04 and actor.get_equipment_resource_id()==paid_id,"contact attack preserves anchor, exact sword and health rules")
 # Preserve live Hold across a normal snapshot and reject civilian corruption.
 var saved:Dictionary=world.serialize();var bytes:PackedByteArray=var_to_bytes(saved)
 check(V.validate(saved)==OK,"paid live Hold checkpoint validates")
 var corrupt:Dictionary=saved.duplicate(true)
 for row:Dictionary in corrupt.workers:
  if row.entity_id==world.get_entity_id(civilian):row.unit_order={"version":1,"kind":HOLD_ORDER,"cell":row.cell,"target_id":0}
 check(V.validate(corrupt)!=OK,"saved civilian cannot own a military Hold intention")
 check(world.deserialize(saved)==OK and var_to_bytes(saved)==bytes,"Load retains Hold without mutating caller DTO")
 actor=world.resolve_entity(id)
 check(actor!=null and actor.unit_order.kind==HOLD_ORDER and actor.get_equipment_resource_id()==paid_id,"restored actor owns exact original sword and Hold intention")
 # Test committed-step safety through the existing command boundary.
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],Vector3i(5,0,9))).accepted==1,"normal Move replaces Hold")
 if not check(await until(func():return not actor._at_anchor and actor.is_moving,2.0),"real physical step has begun before new Hold"):await finish(scene);return
 var committed:Vector3i=actor._segment_to;var position_before:Vector3=actor.global_position
 check(world.execute_game_command(hold(world,[id])).accepted==1 and actor.global_position.distance_to(position_before)<0.0001,"Hold during step does not teleport capsule")
 check(await until(func():return actor._at_anchor and not actor.is_moving,3.0),"Hold finishes only already committed safe step")
 check(actor.current_cell==committed and actor.unit_order.kind==HOLD_ORDER and actor.unit_order.cell==committed,"committed endpoint becomes durable Hold anchor")
 if DisplayServer.get_name()!="headless":await ui_checks(scene,actor)
 await finish(scene)
func click(point:Vector2) -> void:
 var move=InputEventMouseMotion.new();move.position=point;root.push_input(move,true);await process_frame
 var down=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.position=point;down.pressed=true;root.push_input(down,true);await process_frame
 var up=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=point;up.pressed=false;root.push_input(up,true)
 await process_frame;await physics_frame;await process_frame
func ui_checks(scene:Node3D,actor:WorkerAI) -> void:
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager");world.enable_controls=true
 var controller:PlayerController=scene.get_node("PlayerController");controller.set_physics_process(true)
 var panel:Control=scene.get_node("MainHUD").unit_orders_panel
 var settings=root.get_node("SettingsManager");var original:Dictionary=settings.get_settings()
 for scale:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=original.duplicate(true);values.ui_scale=scale;values.resolution=Vector2i(1280,720);check(settings.apply_settings(values,false)==OK and is_equal_approx(float(settings.get_settings().ui_scale),scale) and is_equal_approx(root.content_scale_factor,scale),"actual supported UI scale is applied "+str(scale))
  controller.set_selected_workers([actor]);await process_frame;await process_frame
  var button:Button=panel._buttons[HOLD_COMMAND]
  check(not button.disabled and root.get_visible_rect().encloses(panel.get_global_rect()) and panel.get_global_rect().encloses(button.get_global_rect()),"Hold action fits actual panel at scale "+str(scale))
  var before_stop:Rect2=button.get_global_rect()
  var id:int=world.get_entity_id(actor);world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[id]))
  controller._refresh_unit_panel()
  for settle:int in range(4):await process_frame
  var button_rect:Rect2=button.get_global_rect()
  if not button.pressed.is_connected(on_hold_pressed):button.pressed.connect(on_hold_pressed)
  var presses_before:int=ui_press_count
  await click(button.get_global_rect().get_center())
  ui_events.append({"scale":scale,"applied_scale":settings.get_settings().ui_scale,"before_stop_rect":before_stop,"press_rect":button_rect,"release_rect":button.get_global_rect(),"pressed_signals":ui_press_count-presses_before,"can_orders":world.can_issue_orders(),"mouse_mode":Input.mouse_mode,"selection_size":controller.selected_workers.size(),"result_order":actor.unit_order.duplicate(true)})
  var event_file=FileAccess.open("res://output/hold-click-events.json",FileAccess.WRITE);event_file.store_string(JSON.stringify(ui_events,"  "));event_file.close()
  check(actor.unit_order.kind==HOLD_ORDER,"real Hold button issues queued command at scale "+str(scale))
  check(await until(func():return panel.details.text.contains("Trzyma pozycję"),1.0),"native held inspector refreshes actual stance at scale "+str(scale))
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/hold-position-ui.png")==OK,"native GPU captures new ordinary stance control")
 settings.apply_settings(original,false);await process_frame

func on_hold_pressed() -> void:
 ui_press_count+=1
