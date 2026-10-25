extends "res://tests/fiber_production_physics_test.gd"
const E = preload("res://scripts/economy/economy_catalog.gd")
const POINT := Vector3(8.5,1.2,8.5)
func escrow(worker: WorkerAI) -> Dictionary:
 var tasks := world.get_task_manager()
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"recipe_key":"test.refund_bulk"})).accepted == 1,"ordinary command queues legacy-format fourteen-stone recipe")
 var task := tasks.get_next_task(worker.current_cell,worker.get_instance_id())
 check(not task.is_empty() and task.get("recipe_key") == "test.refund_bulk","ordinary stock reservation assigns the selected recipe")
 if task.is_empty():return {}
 worker.current_task = task
 for index in range(14):
  var body := tasks.get_build_resource(task.id)
  if body == null:check(false,"all fourteen original bodies remain reserved");return {}
  var id := world.get_resource_id(body)
  var material := tasks.take_build_resource(task.id,worker.get_instance_id())
  check(material == C.BlockType.STONE and tasks.deliver_task_resource(task.id,worker.get_instance_id(),material,POINT,id),"real token withdrawal becomes escrow with original ID")
 check(task.delivered.size() == 14 and task.delivered_resource_ids.size() == 14,"fourteen ingredients physically leave storage into escrow")
 return task
func identities(saved: Dictionary, ids: Array[int]) -> bool:
 var all_ids: Array[int] = []
 for row: Dictionary in saved.debris:all_ids.append(row.resource_id)
 for row: Dictionary in saved.workers:
  if row.get("carried_resource_id",0) > 0:all_ids.append(row.carried_resource_id)
 return all_ids.size() == 14 and ids.all(func(id:int):return all_ids.count(id) == 1)
func run() -> void:
 var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
 data.recipes.append({"key":"test.refund_bulk","version":1,"station_block":14,"station_scene":"res://scenes/blocks/forge.tscn","inputs":[{"resource":"stone","quantity":14}],"outputs":[{"resource":"wood_plank","quantity":1}],"work_seconds":300.0})
 check(E.valid(data),"existing version-one recipe accepts fourteen normal stones")
 for mode: String in ["cancel","snapshot"]:
  var scene := Fixture.create(self,true)
  current_scene = scene
  world = scene.get_node("VoxelWorldManager")
  check(E.load_data(data) and C.reload_defaults(),"fixture initialization completed before recipe and station registration")
  world._register_block(STATION,C.BlockType.FORGE,0,C.BlockType.STONE)
  for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
  Fixture.sync(world)
  freeze_workers(true)
  var ids: Array[int] = []
  for i in range(14):
   var body := world.deposit_resource(C.BlockType.STONE)
   if body != null:ids.append(body.resource_id)
  check(ids.size() == 14,"fourteen distinct stored stone bodies start "+mode)
  var worker := world.get_workers()[0] as WorkerAI
  var task := escrow(worker)
  if task.is_empty():scene.free();quit(1);return
  var intent: int = task.intent_id
  var next_id: int = world._entity_registry.next_id
  var before: Array = task.delivered_resource_ids.duplicate()
  var first := world.serialize()
  var second := world.serialize()
  check(identities(first,ids) and identities(second,ids),"repeated Save owns every escrow ID once "+mode)
  check(world._entity_registry.next_id == next_id and task.delivered_resource_ids == before and world.get_node("Debris").get_children().all(func(body:Node3D):return body.picked_up or body.is_queued_for_deletion()),"snapshot plans positions without allocating/spawning/consuming "+mode)
  check(first.debris == second.debris,"repeated snapshot planning is deterministic "+mode)
  check(first.debris.all(func(row:Dictionary):return row.position.y < 2.0),"snapshot escrow stays on reachable low support "+mode)
  if mode == "snapshot":
   check(world.deserialize(first) == OK,"normal Save/Load restores all escrow positions")
   worker = world.get_workers()[0]
  check(world.get_task_manager().edit_intent(intent,false,true),"normal cancellation removes demand before refund "+mode)
  check(not world.get_task_manager().edit_intent(intent,false,true),"late cancellation cannot refund twice "+mode)
  var cancelled := world.serialize()
  check(identities(cancelled,ids),"cancel preserves every original ID exactly once "+mode)
  check(cancelled.debris.all(func(row:Dictionary):return row.position.y < 2.0),"refund uses connected floor instead of a tall column "+mode)
  freeze_workers(false)
  for actor: WorkerAI in world.get_workers():actor.move_speed = 9.0
  var recovered := await until(func():return world.get_warehouse().material_count(C.BlockType.STONE) == 14,35.0)
  check(recovered,"native Jolt hauling recovers all fourteen original stones "+mode)
  var final := world.serialize()
  check(identities(final,ids) and final.task_intents.is_empty() and final.workers.all(func(row:Dictionary):return row.carried_material == 0),"final identities/cargo/intents balance "+mode)
  if not recovered:printerr("REFUND TRACE ",mode," bodies=",final.debris," tasks=",world.get_task_manager().tasks)
  if DisplayServer.get_name() != "headless":
   root.size = Vector2i(1280,720)
   scene.get_node("CameraBase").set_view(Vector3(8,1,8),40,-60,28,true)
   await process_frame
   await RenderingServer.frame_post_draw
   check(root.get_texture().get_image().save_png("res://output/refund-recovery-"+mode+".png") == OK,"captures actual refund recovery "+mode)
  check(world.deserialize(final) == OK and identities(world.serialize(),ids),"final replay retains each original once "+mode)
  scene.free()
 E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
 C.reload_defaults()
 print("%s: reachable escrow refunds (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
