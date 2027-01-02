extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const Validator=preload("res://scripts/system/save_state_validator.gd")
const SITE=Vector3i(8,1,9)
var checks:int=0
var failures:int=0
var world:VoxelWorldManager
var evidence:Array=[]
func _initialize() -> void:call_deferred("run")
func check(ok:bool,text:String) -> bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+text)
 return ok
func until(condition:Callable,seconds:float=100.0) -> bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick:int=Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames()<last_tick:await physics_frame
 return condition.call()
func close_scene() -> void:
 paused=false
 var scene=current_scene;current_scene=null;scene.free();await process_frame
func loose_count(material:int) -> int:
 var count:int=0
 for body:DebrisBlock in world.get_loose_resources():
  if int(body.material_id)==material:count+=1
 return count
func create_case() -> void:
 var scene=F.create(self,true);current_scene=scene;world=scene.get_node("VoxelWorldManager")
 # A small authored floating island keeps real Jolt and disables the demo ground.
 world.preset=7;world._restore_ground();F.sync(world)
 check(is_equal_approx(Engine.time_scale,1.0) and is_equal_approx(world.get_workers()[0].move_speed,1.5),"normal time scale and original civilian speed preserved")
func legacy_case() -> bool:
 create_case()
 # Reproduce the measured old save: an earned sleeping log inside a completed
 # Carpenter cube. This is a controlled legacy fixture, not free gameplay gear.
 world._register_block(SITE,C.BlockType.CHOPPING_BLOCK,0,C.BlockType.STONE);F.sync(world)
 var log_body=world.spawn_resource_with_id(C.BlockType.WOOD_LOG,world.to_global(Vector3(SITE)+Vector3(0.279,0.113,0.507)),world.reserve_resource_id())
 if not check(log_body!=null,"legacy original loose log is a real pooled body"):return false
 log_body.sleeping=true
 var original_id:int=log_body.resource_id
 if not check(original_id>0,"legacy original resource identity is positive before snapshot"):return false
 check(world.is_solid_at(world.to_local(log_body.global_position)),"legacy fixture reproduces measured center inside completed construction")
 var saved:Dictionary=world.serialize();var original_bytes:PackedByteArray=var_to_bytes(saved)
 if not check(Validator.validate(saved)==OK,"legacy snapshot is format-valid with original physical resource identity"):return false
 if not check(world.deserialize(saved)==OK,"ordinary Load accepts legacy fixture"):return false
 check(var_to_bytes(saved)==original_bytes,"Load does not mutate caller snapshot or rewrite original saved positions")
 for frame in range(360):await physics_frame
 var restored=world.resolve_resource(original_id)
 var safe:bool=restored!=null and int(restored.material_id)==C.BlockType.WOOD_LOG and not world.is_solid_at(world.to_local(restored.global_position))
 evidence.append({"case":"legacy_load","original_id":original_id,"alive_after_six_seconds":restored!=null,"position":str(restored.global_position) if restored!=null else "missing","safe":safe})
 if not check(safe,"earned loose log survives six real Jolt seconds after Load outside solid construction"):return false
 var actor:WorkerAI=world.get_workers()[0]
 check(actor._find_approach(actor._build_pickup_task(-1,restored),Vector3i(-1,-1,-1),false).x>=0,"recovered original log has an actual civilian pickup approach")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,SITE)).accepted==1,"ordinary Carpenter craft accepts the recovered earned log")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(actor)])).accepted==1,"ordinary Return work enables original civilian")
 if not check(await until(func():return loose_count(C.BlockType.WOOD_PLANK)==2),"original civilian physically turns recovered log into exactly two paid planks"):return false
 check(world.resolve_resource(original_id)==null and loose_count(C.BlockType.WOOD_LOG)==0,"original log is consumed once, without duplicate refund")
 await close_scene();return true
func paid_construction_case() -> bool:
 create_case()
 var log_body=world.spawn_resource_with_id(C.BlockType.WOOD_LOG,world.to_global(Vector3(SITE)+Vector3(0.279,0.22,0.507)),world.reserve_resource_id())
 var stone=world.spawn_resource_with_id(C.BlockType.STONE,world.to_global(Vector3(4.5,1.3,3.5)),world.reserve_resource_id())
 if not check(log_body!=null and stone!=null,"paid fixture supplies one real stone and one independent original log"):return false
 var log_id:int=log_body.resource_id;var stone_id:int=stone.resource_id
 if not check(log_id>0 and stone_id>0 and log_id!=stone_id,"both paid fixture resource identities are positive and distinct"):return false
 if not check(await until(func():return log_body.is_available() and stone.is_available(),15.0),"both original loose resources settle through Jolt before planning"):return false
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,SITE,{"block":C.BlockType.CHOPPING_BLOCK,"rotation":0})).accepted==1,"normal blueprint is allowed over a loose item without hiding it")
 var actor:WorkerAI=world.get_workers()[0]
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[world.get_entity_id(actor)])).accepted==1,"original civilian receives normal construction autonomy")
 if not check(await until(func():return world.get_voxel_material(SITE)==C.BlockType.CHOPPING_BLOCK),"actual worker pays stone and completes Carpenter"):return false
 var retained=world.resolve_resource(log_id)
 check(world.get_block_state(SITE).materials==[C.BlockType.STONE] and world.resolve_resource(stone_id)==null,"construction consumes exactly the original one-stone receipt")
 var safe:bool=retained!=null and not world.is_solid_at(world.to_local(retained.global_position))
 evidence.append({"case":"paid_construction","log_id":log_id,"stone_id":stone_id,"safe":safe,"position":str(retained.global_position) if retained!=null else "missing"})
 if not check(safe,"paid construction keeps independent original log outside its future collider"):return false
 var saved:Dictionary=world.serialize();check(Validator.validate(saved)==OK,"paid corrected construction snapshot validates")
 check(world.deserialize(saved)==OK,"paid construction and cleared resource restore normally")
 for frame in range(360):await physics_frame
 retained=world.resolve_resource(log_id)
 check(retained!=null and not world.is_solid_at(world.to_local(retained.global_position)),"same paid log survives Load and six further real Jolt seconds")
 return true
func finish() -> void:
 if DisplayServer.get_name()!="headless" and is_instance_valid(world):
  var rig=current_scene.get_node("CameraBase")
  rig.set_view(world.to_global(Vector3(SITE)+Vector3.ONE*0.5),0.8,-0.9,10.0,true)
  for frame in range(8):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/construction-loose-resource.png")==OK,"native frame captures real paid Carpenter and preserved log")
 var f=FileAccess.open("res://output/construction-loose-resource.json",FileAccess.WRITE);f.store_string(JSON.stringify({"checks":checks,"failures":failures,"cases":evidence},"  "));f.close()
 if current_scene!=null:await close_scene()
 print("%s: construction loose resources (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run() -> void:
 if not await legacy_case():await finish();return
 await paid_construction_case();await finish()
