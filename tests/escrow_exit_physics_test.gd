extends "res://tests/fiber_production_physics_test.gd"
# Real reserved/withdrawn/escrow identity; no production methods replaced.
func run() -> void:
 for mode:String in ["worker_exit","scene_remove","scene_free"]:
  var scene:Node3D=Fixture.create(self,false)
  current_scene=scene
  world=scene.get_node("VoxelWorldManager")
  world._register_block(STATION,C.BlockType.CHOPPING_BLOCK,0,C.BlockType.STONE)
  world._register_block(Vector3i(3,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
  Fixture.sync(world)
  freeze_workers(true)
  var raw:Node3D=world.deposit_resource(C.BlockType.WOOD_LOG)
  check(raw!=null,"real stock log exists "+mode)
  if raw==null:scene.free();quit(1);return
  var id:int=raw.resource_id
  var tm:TaskManager=world.get_task_manager()
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION)).accepted==1,"normal paid recipe queued "+mode)
  var worker:WorkerAI=world.get_workers()[0]
  var task:Dictionary=tm.get_next_task(worker.current_cell,worker.get_instance_id())
  check(not task.is_empty(),"actual reservation assigned "+mode)
  if task.is_empty():scene.free();quit(1);return
  worker.current_task=task
  check(tm.get_build_resource(task.id)!=null,"reserved original log reachable "+mode)
  var material:int=tm.take_build_resource(task.id,worker.get_instance_id())
  check(material==C.BlockType.WOOD_LOG and tm.deliver_task_resource(task.id,worker.get_instance_id(),material,Vector3(8.5,1.2,8.5),id),"real stock withdrawal enters unconsumed escrow "+mode)
  check(task.delivered_resource_ids==[id],"escrow retains positive exact log ID "+mode)
  var pool:DebrisPool=world._debris_pool
  var activations:int=pool._activations
  var saved:Dictionary=world.serialize()
  check(Validator.validate(saved)==OK,"escrow snapshot is valid before exit "+mode)
  if mode=="worker_exit":
   worker.free()
   check(pool._activations==activations+1,"individual worker exit in live world refunds one physical log")
   var rows:Array=world.serialize().debris.filter(func(row:Dictionary):return row.resource_id==id)
   check(rows.size()==1 and rows[0].material_id==C.BlockType.WOOD_LOG,"live world retains original refund identity exactly once")
   check(task.delivered.is_empty(),"live exit consumes escrow receipt once")
   if DisplayServer.get_name()!="headless":
    root.size=Vector2i(1280,720)
    scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,1,8)),45,-60,24,true)
    await process_frame
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png("res://output/escrow-live-refund.png")==OK,"native renderer captures actual live refund world")
   scene.free()
  elif mode=="scene_remove":
   root.remove_child(scene)
   check(not world.is_inside_tree() and not world.get_node("Debris").is_inside_tree(),"whole scene actually left tree")
   check(pool._activations==activations,"scene exit never activates orphan refund into departed Debris root")
   check(task.delivered_resource_ids==[id],"detached retained scene preserves original escrow until it can safely resume")
   root.add_child(scene)
   check(world.is_inside_tree() and world.get_node("Debris").is_inside_tree(),"retained original scene can reenter tree")
   worker.free()
   var rows:Array=world.serialize().debris.filter(func(row:Dictionary):return row.resource_id==id)
   check(rows.size()==1 and rows[0].material_id==C.BlockType.WOOD_LOG,"resumed live scene refunds original escrow exactly once on individual worker exit")
   scene.free()
  else:
   scene.free()
   check(not is_instance_valid(scene),"synchronous whole-scene free completes with reserved escrow")
  await process_frame
 print("%s: escrow exit lifecycle (%d checks,%d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
