extends "res://tests/fiber_production_physics_test.gd"
const SHOP := Vector3i(8,1,8)
func progress_sum(snapshot:Dictionary) -> int:
 var total := 0
 for intent:Dictionary in snapshot.task_intents:
  if str(intent.get("recipe_key","")).begins_with("laboratory."):total += int(intent.get("work_units",0))
 return total
func queue_kit(scene:Node3D) -> void:
 if DisplayServer.get_name() == "headless":
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,SHOP,{"batches":1,"bundle_key":"laboratory.alchemist_kit"})).accepted == 2,"kit command queues two ordinary paid jobs")
  return
 root.size = Vector2i(1280,720)
 world.enable_controls = true
 var controller := scene.get_node("PlayerController") as PlayerController
 controller.set_physics_process(true)
 controller.set_mode(PlayerController.Mode.CRAFT)
 var settings := root.get_node("SettingsManager")
 var original:Dictionary = settings.get_settings()
 var panel:Control = scene.get_node("MainHUD").station_recipe_panel
 for scale_value in [0.75,1.0,1.25,1.5]:
  var values := original.duplicate(true)
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK and panel.open_for(world,SHOP,1,0),"normal laboratory selector opens at each scale")
  for frame in range(3):await process_frame
  check(panel.recipe_buttons.size() == 2 and panel.bundle_buttons.size() == 1,"two real products and one ordinary two-job bundle are visible")
  var button:Button = panel.bundle_buttons["laboratory.alchemist_kit"]
  var scroll := panel.rows.get_parent() as ScrollContainer
  scroll.ensure_control_visible(button)
  for frame in range(3):await process_frame
  check(root.get_visible_rect().encloses(panel.get_global_rect()) and scroll.get_global_rect().encloses(button.get_global_rect()),"actual kit control remains reachable at every scale")
  if scale_value == 1.5:await click(button.get_global_rect().get_center())
  else:await click(panel.cancel_button.get_global_rect().get_center())
 settings.apply_settings(original,false)
 world.enable_controls = false
 controller.set_physics_process(false)
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 for z in range(1,22):
  for x in range(1,22):Fixture.set_cell(world,Vector3i(x,0,z),C.BlockType.DIRT)
 for z in [4,11,13]:
  for x in [2,4,6,8,10,12,14,16,18]:world._register_block(Vector3i(x,0,z),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 for z in [17,18]:
  for x in range(2,17):Fixture.set_cell(world,Vector3i(x,1,z),C.BlockType.ORANGE_CRYSTAL)
 Fixture.sync(world)
 for index in range(3):check(Fixture.extra_worker(world,Vector3i(4+index,0,3),true) != null,"real additional civilian joins paid production")
 freeze_workers(true)
 for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
 var starting_ids:Array[int] = []
 # Existing processed fabric and glass are explicit fixture inputs, not claimed raw-chain measurements.
 for pair:Array in [[2,4],[216,4],[210,3]]:
  for index in range(pair[1]):
   var body := world.deposit_resource(pair[0] as C.BlockType)
   check(body != null,"actual stone glass or fabric fixture input is physically stored")
   if body != null:starting_ids.append(body.resource_id)
 check(starting_ids.size() == 11 and stocked(225) == 0 and stocked(226) == 0 and stocked(227) == 0,"no ready orange crystal or product is injected into inventory")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,SHOP,{"block":206,"rotation":0})).accepted == 1,"normal blueprint plans paid Laboratory")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(SHOP) == 206,120.0)
 check(built,"workers actually pay four stones and one glass ingot to construct new Laboratory")
 if not built:scene.free();quit(1);return
 freeze_workers(true)
 check(world.get_block_state(SHOP).materials == [2,2,2,2,216] and stocked(2) == 0 and stocked(216) == 3,"station construction uses its receipt once")
 world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,SHOP,{"mode":0,"limit":1,"active":false}))
 var marker := Fixture.marker(world,Vector3i(2,1,17),Vector3i(15,1,2))
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_STAFFING,[],Vector3i.ZERO,world.get_entity_id(marker),marker.revision,{"count":4,"priority":5})).accepted == 1,"normal staffing command recruits four miners for thirty actual natural voxels")
 freeze_workers(false)
 var mined := await until(func():return stocked(225) == 30 and world.get_task_markers().is_empty(),240.0)
 check(mined,"native Jolt miners extract and physically store all thirty orange crystals")
 if not mined:printerr("LAB MINING TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var supplied := world.serialize()
 var paid_ids:Array[int] = []
 for row:Dictionary in supplied.debris:
  if row.material_id in [225,210,216]:paid_ids.append(row.resource_id)
 check(paid_ids.size() == 36 and Validator.validate(supplied) == OK and world.deserialize(supplied) == OK,"thirty mined crystals and six real processed inputs preserve thirty-six distinct identities")
 await queue_kit(scene)
 var intents:Array = world.serialize().task_intents.filter(func(row:Dictionary):return str(row.get("recipe_key","")).begins_with("laboratory."))
 check(intents.size() == 2,"actual selector queues only two separate paid jobs")
 var backpack_id: int = 0
 for row:Dictionary in intents:
  if row.recipe_key == "laboratory.backpack":backpack_id = row.id
 freeze_workers(false)
 var partial := await until(func():return world.get_task_manager().find_intent(backpack_id).get("delivered",[]).size() >= 17 and world.get_task_manager().find_intent(backpack_id).get("delivered",[]).size() < 35,240.0)
 check(partial,"real worker has delivered beyond sixteen inputs into a still-incomplete paid backpack batch")
 if not partial:printerr("LAB ESCROW TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var mid := world.serialize()
 var held:Array[int] = []
 for row:Dictionary in mid.debris:
  if row.resource_id in paid_ids:held.append(row.resource_id)
 for actor:Dictionary in mid.workers:
  if actor.get("carried_resource_id",0) in paid_ids:held.append(actor.carried_resource_id)
 check(held.size() == 36 and paid_ids.all(func(id:int):return held.count(id) == 1),"every original ingredient exists exactly once across storage escrow and carried cargo")
 var delivered: int = world.get_task_manager().find_intent(backpack_id).delivered.size()
 var valid_mid := Validator.validate(mid) == OK
 var load_code := world.deserialize(mid)
 check(valid_mid and load_code == OK,"normal Load accepts partial paid thirty-five-input batch before teardown")
 # Existing durable-intent contract returns unfinished escrow as physical
 # drops on Load; workers collect the SAME IDs again. Runtime delivered
 # counters are deliberately rebuilt instead of serialized as reservations.
 var replay := world.serialize()
 var replay_ids:Array[int] = []
 for row:Dictionary in replay.debris:
  if row.resource_id in paid_ids:replay_ids.append(row.resource_id)
 for actor:Dictionary in replay.workers:
  if actor.get("carried_resource_id",0) in paid_ids:replay_ids.append(actor.carried_resource_id)
 var restored_task:Dictionary = world.get_task_manager().find_intent(backpack_id)
 check(replay_ids.size() == 36 and paid_ids.all(func(id:int):return replay_ids.count(id) == 1) and restored_task.get("recipe_key","") == "laboratory.backpack" and restored_task.get("requirements",[]).size() == 35,"Load preserves all36 original paid IDs and same35-input intent while rebuilding transient escrow counters")
 var trace := FileAccess.open("res://output/laboratory-escrow-checkpoint-%s.json" % ("cpu" if DisplayServer.get_name() == "headless" else "gpu"),FileAccess.WRITE)
 if trace:trace.store_string(JSON.stringify({"delivered_before_load":delivered,"delivered_after_load":restored_task.get("delivered",[]).size(),"same_original_ids_once":replay_ids.size() == 36 and paid_ids.all(func(id:int):return replay_ids.count(id) == 1),"same_recipe_and_full_requirements":restored_task.get("recipe_key","") == "laboratory.backpack" and restored_task.get("requirements",[]).size() == 35,"load_code":load_code,"existing_escrow_contract":"Unconsumed escrow becomes physical refunds with original IDs; ordinary workers recollect after Load."},"\t"))
 freeze_workers(false)
 check(await until(func():return progress_sum(world.serialize()) > 0,180.0),"paid input delivery reaches earned discrete work")
 freeze_workers(true)
 var work := world.serialize()
 var units := progress_sum(work)
 check(units > 0 and Validator.validate(work) == OK and world.deserialize(work) == OK and progress_sum(world.serialize()) == units,"partial work units survive another actual checkpoint")
 freeze_workers(false)
 var ready := await until(func():return stocked(226) == 1 and stocked(227) == 1,480.0)
 check(ready,"ordinary production and delivery finish one backpack and one bonnet")
 if not ready:
  var diagnostic := FileAccess.open("res://output/laboratory-failure-snapshot.json",FileAccess.WRITE)
  if diagnostic:diagnostic.store_string(JSON.stringify(world.serialize(),"\t"))
  var traffic:Array = []
  for actor:WorkerAI in world.get_workers():
   traffic.append({"id":world.get_entity_id(actor),"state":actor.state,"position":str(actor.position)})
  var actors := FileAccess.open("res://output/laboratory-failure-actors.json",FileAccess.WRITE)
  if actors:actors.store_string(JSON.stringify(traffic,"\t"))
  printerr("LAB OUTPUT TRACE ",world.get_task_manager().tasks)
  scene.free();quit(1);return
 freeze_workers(true)
 var completed := world.serialize()
 var product_ids:Array[int] = []
 for row:Dictionary in completed.debris:
  if row.material_id in [226,227]:product_ids.append(row.resource_id)
 check(product_ids.size() == 2 and product_ids.all(func(id:int):return id not in paid_ids),"both manufactured outputs receive their own new physical IDs")
 check(stocked(225) == 0 and stocked(210) == 0 and stocked(216) == 0 and completed.debris.all(func(row:Dictionary):return row.resource_id not in paid_ids),"all thirty-six recipe inputs are consumed without leftovers or resurrected IDs")
 check(world.get_workers().all(func(worker:WorkerAI):return worker.role == WorkerAI.Role.CIVILIAN),"backpack and bonnet do not grant a free unimplemented combat class")
 check(Validator.validate(completed) == OK and world.deserialize(completed) == OK,"completed laboratory output state loads normally")
 if DisplayServer.get_name() != "headless":
  var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
  scene.get_node("CameraBase").set_process(false)
  var focus := world.to_global(Vector3(8,1,9))
  camera.global_position = focus+Vector3(4,5,7)
  camera.look_at(focus)
  for frame in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/laboratory-production.png") == OK,"GPU captures original paid laboratory and real separate outputs")
 freeze_workers(false)
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.DECONSTRUCT,SHOP)).accepted == 1,"normal civilian deconstruction uses the paid station receipt")
 check(await until(func():return world.get_voxel_material(SHOP) == 0 and stocked(2) == 4 and stocked(216) == 1,120.0),"salvage returns exactly four stones and one glass ingot")
 freeze_workers(true)
 var final := world.serialize()
 check(Validator.validate(final) == OK and world.deserialize(final) == OK and stocked(226) == 1 and stocked(227) == 1,"salvage checkpoint preserves both paid outputs")
 check(product_ids.all(func(id:int):return world.serialize().debris.filter(func(row:Dictionary):return row.resource_id == id).size() == 1),"each original output ID remains present exactly once")
 scene.free()
 print("%s: normal laboratory production (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
