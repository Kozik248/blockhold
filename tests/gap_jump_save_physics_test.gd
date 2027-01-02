extends SceneTree
const C=preload("res://scripts/economy/block_catalog.gd")
const I=preload("res://scripts/world/structural_integrity_manager.gd")
const Cmd=preload("res://scripts/system/game_command.gd")
const V=preload("res://scripts/system/save_state_validator.gd")
var checks:int=0
var failures:int=0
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
func capture(label:String,worker:WorkerAI)->void:
 if DisplayServer.get_name()=="headless":return
 worker.set_physics_process(false)
 await process_frame
 await RenderingServer.frame_post_draw
 check(get_root().get_texture().get_image().save_png("res://output/gap-jump-save-"+label+".png")==OK,"actual native GPU frame captured")
 worker.set_physics_process(true)
func finish(scene:Node)->void:
 current_scene=null;scene.free();await process_frame
 print("%s: actual gap jump SaveLoad (%d checks,%d failures)" % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
func run()->void:
 var scene:Node3D=load("res://scenes/main.tscn").instantiate()
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager")
 world.generate_on_ready=false;world.enable_controls=false;world.visual_feedback_enabled=false;world.preset=0
 root.add_child(scene);current_scene=scene;world.set_physics_process(false)
 scene.get_node("PlayerController").set_physics_process(false);scene.get_node("CameraBase").controls_enabled=false
 world.get_home_crystal().set_physics_process(false);world.get_enemy_spawner().set_physics_process(false)
 var ground:StaticBody3D=scene.get_node("Ground");ground.collision_layer=0;ground.collision_mask=0;ground.get_node("CollisionShape3D").disabled=true
 var data=PackedByteArray();data.resize(I.VOLUME);data.fill(C.BlockType.AIR)
 for x:int in range(2,9):
  for y:int in range(2 if x==5 else 3):data[I.index_of(Vector3i(x,y,4))]=C.BlockType.DIRT
 world.island_anchors.clear();world._integrity.set_anchors([],true)
 world.voxels=data;world._rebuild_static()
 var nav:VoxelPathfinder=world.get_node("VoxelPathfinder");nav.rebuild(data)
 var actor:WorkerAI=world.get_workers()[0];actor.autonomy_enabled=false
 check(actor.reset_to(Vector3i(3,2,4)),"real actor starts on supported bank")
 if not check(await until(func():return actor.is_on_floor(),5.0),"actual capsule establishes floor"):await finish(scene);return
 var id:int=world.get_entity_id(actor);var target=Vector3i(7,2,4)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.MOVE,[id],target)).accepted==1,"ordinary Move records far-bank goal")
 var in_air=func():return actor.is_moving and not actor._at_anchor and nav.is_gap_jump(actor.current_cell,actor._segment_to) and not actor.is_on_floor() and world.to_local(actor.global_position).x>4.8
 if not check(await until(in_air,10.0),"actual capsule reaches airborne middle of committed jump"):await finish(scene);return
 await capture("airborne",actor)
 var saved:Dictionary=world.serialize();var bytes=var_to_bytes(saved)
 check(V.validate(saved)==OK,"airborne jump document validates before world teardown")
 var before:Vector3=actor.global_position
 if not check(world.deserialize(saved)==OK,"actual airborne SaveLoad is accepted"):await finish(scene);return
 check(var_to_bytes(saved)==bytes,"Load preserves caller-owned bytes")
 if not check(await until(func():return not world.is_world_loading(),20.0),"world finishes actual staged restore"):await finish(scene);return
 check(world.get_voxel_material(Vector3i(4,2,4))==C.BlockType.DIRT and world.get_voxel_material(Vector3i(6,2,4))==C.BlockType.DIRT,"actual structurally supported banks survive Load integrity rebuild")
 actor=world.resolve_entity(id) as WorkerAI
 if not check(is_instance_valid(actor),"same persistent entity ID restored"):await finish(scene);return
 check(actor.global_position.distance_to(before)<0.6,"restored actor remains near saved airborne position without reset to shore")
 check(actor.unit_order.cell==target,"far-bank ordinary order survives Load")
 check(actor.state!=WorkerAI.State.FALLING,"legal restored jump is not reclassified as unsupported fall")
 if not check(await until(func():return not actor.is_moving and actor.current_cell==target,20.0),"restored real motor reaches original far-bank goal"):await finish(scene);return
 check(await until(func():return actor.is_on_floor(),3.0) and actor.state!=WorkerAI.State.FALLING,"restored jump ends in real floor contact")
 check(world.get_entity_id(actor)==id,"arrival keeps original worker identity")
 await capture("restored-arrival",actor)
 await finish(scene)
