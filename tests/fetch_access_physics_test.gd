extends "res://tests/fiber_production_physics_test.gd"
# A previously free pickup stand becomes occupied after a real claim. The
# explicit STOP must be respected; other physical stock contacts remain free.
func run() -> void:
 Engine.physics_ticks_per_second=60;Engine.time_scale=1.0
 var scene:Node3D=Fixture.create(self,true);current_scene=scene
 world=scene.get_node("VoxelWorldManager")
 freeze_workers(true)
 world._register_block(STATION,C.BlockType.FORGE,0,C.BlockType.STONE)
 world._register_block(Vector3i(3,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 world._register_block(Vector3i(5,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 var ore:Node3D=world.deposit_resource(C.BlockType.ORE,Vector3i(3,0,12))
 var plank:Node3D=world.deposit_resource(C.BlockType.WOOD_PLANK,Vector3i(5,0,12))
 check(ore!=null and plank!=null,"two actual stored ingredients fund a normal sword")
 if ore==null or plank==null:scene.free();quit(1);return
 var ore_id:int=ore.resource_id;var plank_id:int=plank.resource_id
 var tm:TaskManager=world.get_task_manager();var worker:WorkerAI=world.get_workers()[0]
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"recipe_key":"forge.sword","batches":1})).accepted==1,"normal sword order accepted")
 var task:Dictionary=tm.get_next_task(worker.current_cell,worker.get_instance_id())
 check(not task.is_empty() and task.get("recipe_key","")=="forge.sword","ordinary reservation owns real two-input recipe")
 if task.is_empty():scene.free();quit(1);return
 worker.current_task=task
 check(world.get_resource_id(tm.get_build_resource(task.id))==ore_id,"first exact ore is the reserved input")
 var taken:int=tm.take_build_resource(task.id,worker.get_instance_id())
 check(taken==C.BlockType.ORE and tm.deliver_task_resource(task.id,worker.get_instance_id(),taken,Vector3(STATION)+Vector3.ONE*0.5,ore_id),"first paid ore receipt is actually delivered into escrow")
 check(tm.get_build_resource(task.id)==plank and tm.owns_task(task.id,worker.get_instance_id()),"remaining positive plank ID belongs to same worker claim")
 worker._build_pickup=worker._find_build_pickup(task)
 var first_pickup:Vector3i=worker._build_pickup
 check(first_pickup.x>=0 and world.worker_traffic.blocker(worker,first_pickup)==null,"original warehouse contact was free when planned")
 worker.state=WorkerAI.State.FETCHING_RESOURCE
 check(worker.move_to(first_pickup),"real fetch route begins before contact becomes occupied")
 var holder:WorkerAI=Fixture.extra_worker(world,first_pickup,true)
 check(holder!=null,"actual second capsule occupies previously chosen destination")
 if holder==null:scene.free();quit(1);return
 var holder_id:int=world.get_entity_id(holder)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.STOP,[holder_id])).accepted==1,"ordinary explicit Stop holds occupied pickup contact")
 var alternative:Vector3i=world.get_warehouse().get_access_cell(Vector3i(5,0,12),worker.current_cell,plank,C.BlockType.AIR,worker)
 check(alternative.x>=0 and alternative!=first_pickup,"same reserved pallet has another supported free contact")
 worker.autonomy_enabled=true;worker.set_physics_process(true)
 var picked:bool=await until(func():return worker.carried_resource_id==plank_id and worker.carried_material==C.BlockType.WOOD_PLANK,20.0)
 check(picked,"native fetch replans changed contact and withdraws original reserved second ingredient")
 check(holder.is_alive() and holder.current_cell==first_pickup and int(holder.unit_order.kind)==2,"fetch never commandeers the player's explicitly stopped holder")
 check(tm.owns_task(task.id,worker.get_instance_id()) and task.delivered_resource_ids==[ore_id],"replan preserves original task owner and already-paid ore escrow")
 if picked:check(worker._build_pickup!=first_pickup and worker.get_carried_resource_id()==plank_id,"new contact retains exact paid plank identity")
 var state:Dictionary={"picked":picked,"ore_id":ore_id,"plank_id":plank_id,"first_pickup":first_pickup,"alternative":alternative,"actual_pickup":worker._build_pickup,"worker_cell":worker.current_cell,"moving":worker.is_moving,"traffic_waiting":worker._traffic_waiting,"task":task.duplicate(true),"holder_cell":holder.current_cell}
 var f=FileAccess.open("res://output/fetch-access-state.json",FileAccess.WRITE);f.store_string(JSON.stringify(state,"  "));f.close()
 var saved:Dictionary=world.serialize()
 check(Validator.validate(saved)==OK,"actual interrupted-or-replanned material ownership snapshot validates")
 if picked:
  var bytes:PackedByteArray=var_to_bytes(saved)
  check(world.deserialize(saved)==OK,"normal Load accepts active two-input replan state")
  check(var_to_bytes(saved)==bytes,"Load keeps caller input unchanged")
  var ids:Array[int]=[]
  for row:Dictionary in world.serialize().debris:ids.append(row.resource_id)
  for actor:WorkerAI in world.get_workers():
   if actor.carried_resource_id>0:ids.append(actor.carried_resource_id)
  check(ids.count(ore_id)==1 and ids.count(plank_id)==1,"Load retains each original paid ingredient exactly once")
 if DisplayServer.get_name()!="headless":
  root.size=Vector2i(1280,720);scene.get_node("CameraBase").set_view(world.to_global(Vector3(5,1,10)),45,-60,18,true)
  await process_frame;await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/fetch-access.png")==OK,"native frame records actual fetch and held stock contact")
 scene.free()
 print("%s: changed fetch contact (%d checks,%d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
