extends "res://tests/fiber_production_physics_test.gd"
const Thermal = preload("res://tests/heat_recipe_fixture.gd")
const Heat = preload("res://scripts/economy/heat_process.gd")
const Policy = preload("res://scripts/economy/production_policy.gd")
var manual_strokes := 0
func stroke() -> void: manual_strokes += 1
func install_stroke_counter() -> void:
 for worker: WorkerAI in world.get_workers():
  if not worker._feedback.work_stroke.is_connected(stroke):worker._feedback.work_stroke.connect(stroke)
func heat_started() -> bool:
 for worker: WorkerAI in world.get_workers():
  if worker.state == WorkerAI.State.WORKING and worker.current_task.has("heat_state"):
   var value: Dictionary = worker.current_task.heat_state
   if value.burning_fuel_id > 0 and value.burn_elapsed > 0.05:return true
 return false
func heat_task() -> Dictionary:
 for task: Dictionary in world.get_task_manager().tasks:
  if task.has("heat_state") and task.heat_state.burning_fuel_id > 0:return task
 return {}
func place_inputs(material: int,count: int,_plates: Array) -> Array[int]:
 var result: Array[int] = []
 for index in range(count):
  var body := world.deposit_resource(material as C.BlockType)
  check(body != null,"real heat ingredient stored "+str(material))
  if body != null:result.append(body.resource_id)
 return result
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 check(Thermal.install(),"explicit test furnace installs without changing shipped economy")
 world._register_block(STATION,Thermal.STATION,0,C.BlockType.WOOD_PLANK)
 for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 freeze_workers(true)
 for worker: WorkerAI in world.get_workers():worker.move_speed = 9.0
 install_stroke_counter()
 var original_ids := place_inputs(3,10,[Vector3i(2,0,12),Vector3i(4,0,12),Vector3i(6,0,12)])
 original_ids.append_array(place_inputs(32,2,[Vector3i(8,0,12)]))
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"recipe_key":"test.heat_iron"})).accepted == 1,"ordinary command queues one fuel-consuming recipe")
 freeze_workers(false)
 var started := await until(heat_started)
 check(started,"native deliveries start one paid partial fuel unit")
 if not started:printerr("HEAT TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var task := heat_task()
 var spent: int = task.heat_state.burning_fuel_id
 check(task.delivered.size() == 11 and task.requirements.size() == 11 and task.delivered_resource_ids.size() == 11 and spent not in task.delivered_resource_ids,"started fuel leaves exact refundable escrow arrays once")
 check(world.get_workers().all(func(w:WorkerAI):return not w._feedback._working),"passive heat never requests hammer work animation")
 var saved := world.serialize()
 check(Validator.validate(saved) == OK and saved.task_intents.size() == 1 and saved.task_intents[0].version == 4,"partial paid heat uses validated version4 durable intent")
 check(saved.debris.all(func(row:Dictionary):return row.resource_id != spent),"spent fuel is absent from live/refundable snapshot resources")
 var actor_id := world.existing_entity_id(world.get_workers()[0])
 var bad := saved.duplicate(true)
 var other: int = saved.debris[0].resource_id
 bad.task_intents[0].heat_state.spent_fuel_ids[0] = other
 bad.task_intents[0].heat_state.burning_fuel_id = other
 check(world.deserialize(bad) != OK and world.existing_entity_id(world.get_workers()[0]) == actor_id,"fuel duplicated into live inventory rejects before teardown")
 bad = saved.duplicate(true)
 bad.task_intents[0].heat_state.burn_elapsed = NAN
 check(world.deserialize(bad) != OK and world.existing_entity_id(world.get_workers()[0]) == actor_id,"nonfinite processing rejects before teardown")
 check(world.deserialize(saved) == OK and world.serialize().task_intents[0].heat_state == saved.task_intents[0].heat_state,"Load preserves paid active fuel and exact partial timer")
 install_stroke_counter()
 freeze_workers(false)
 var done := await until(func():return stocked(33) == 1)
 check(done and stocked(3) == 0 and stocked(32) == 0,"ten ore and two physical fuel become one stored ingot")
 if not done:printerr("HEAT FINISH TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var final := world.serialize()
 check(Validator.validate(final) == OK and final.task_intents.is_empty() and final.debris.all(func(row:Dictionary):return row.resource_id not in original_ids),"finished ingot has no duplicated cold or spent fuel identities")
 check(manual_strokes == 0,"entire heat process completed without a manual contact stroke")
 # A second recipe cannot begin or charge fuel when the complete batch is short.
 var cold := place_inputs(2,10,[Vector3i(4,0,12),Vector3i(6,0,12),Vector3i(8,0,12)])
 var fuel := place_inputs(32,4,[Vector3i(10,0,12)])
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"recipe_key":"test.heat_glass"})).accepted == 1,"glass queue accepts intent while waiting for its fifth fuel")
 freeze_workers(false)
 for frame in range(30):await physics_frame
 freeze_workers(true)
 check(heat_task().is_empty() and stocked(32) == 4 and stocked(2) == 10,"missing fuel never starts burning or consumes a partial batch")
 fuel.append_array(place_inputs(32,1,[Vector3i(12,0,12)]))
 freeze_workers(false)
 started = await until(heat_started)
 check(started,"new fifth fuel enables ordinary delivery and burn")
 if not started:scene.free();quit(1);return
 freeze_workers(true)
 task = heat_task()
 var cancelled_fuel_ids: Array = task.heat_state.spent_fuel_ids.duplicate()
 var unburned := Heat.remaining_fuel(task.heat_state)
 print("HEAT_CANCEL_BEFORE spent=",cancelled_fuel_ids," unburned=",unburned," delivered=",task.delivered.size())
 check(unburned >= 0 and unburned < 5,"cancellation observes exact already-paid heat progress")
 var cancel := world.make_game_command(Cmd.Kind.CANCEL_INTENT,[],Vector3i.ZERO,int(task.intent_id))
 check(world.execute_game_command(cancel).accepted == 1,"normal cancellation stops active heat recipe")
 freeze_workers(false)
 var refunded := await until(func():return stocked(2) == 10 and stocked(32) == unburned)
 check(refunded and stocked(34) == 0,"cancellation refunds all cold inputs and exactly the remaining unburned fuel")
 if not refunded:
  print("HEAT_CANCEL_AFTER stone=",stocked(2)," fuel=",stocked(32)," expected=",unburned," tasks=",world.get_task_manager().tasks," debris=",world.serialize().debris)
  scene.free();quit(1);return
 freeze_workers(true)
 check(world.execute_game_command(cancel).accepted == 0 and world.serialize().debris.all(func(row:Dictionary):return row.resource_id not in cancelled_fuel_ids),"replayed cancellation cannot recreate a spent fuel identity")
 # Target policy checkpoint exercises the other durable progress representation.
 fuel.append_array(place_inputs(32,5-unburned,[Vector3i(12,0,12)]))
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,STATION,{"mode":2,"limit":1,"active":true,"recipe_key":"test.heat_glass"})).accepted == 1,"ordinary target policy starts heat recipe")
 freeze_workers(false)
 started = await until(heat_started)
 check(started,"target policy physically reaches paid heat")
 if not started:scene.free();quit(1);return
 freeze_workers(true)
 saved = world.serialize()
 check(saved.task_intents.is_empty() and saved.production_policies.size() == 1 and saved.production_policies[0].version == 4 and Validator.validate(saved) == OK,"policy alone owns exact spent fuel receipts without duplicate manual intent")
 check(world.deserialize(saved) == OK and world.serialize().production_policies[0].heat_state == saved.production_policies[0].heat_state,"policy Load preserves its in-flight heat timer and paid fuel")
 install_stroke_counter()
 freeze_workers(false)
 done = await until(func():return stocked(34) == 1)
 check(done and stocked(2) == 0 and stocked(32) == 0 and stocked(33) == 1,"target policy consumes ten stone and five separate fuel into one glass")
 freeze_workers(true)
 final = world.serialize()
 check(Validator.validate(final) == OK and final.task_intents.is_empty() and manual_strokes == 0,"final policy state and physical inventory validate without hammer work")
 check(world.deserialize(final) == OK and stocked(33) == 1 and stocked(34) == 1,"completed passive heat products restore exactly once")
 if DisplayServer.get_name() != "headless":
  world.enable_controls = true
  var controller := scene.get_node("PlayerController") as PlayerController
  controller.set_physics_process(true)
  controller.set_mode(PlayerController.Mode.CRAFT)
  var panel: Control = scene.get_node("MainHUD").station_recipe_panel
  check(panel.open_for(world,STATION,1,0),"real heat chooser opens beside existing recipes")
  for frame in range(4):await process_frame
  check(panel.recipe_buttons.size() == 2 and panel.recipe_buttons["test.heat_iron"].text.contains("Ciepło: 2"),"native products distinguish heat from manual strokes")
  await click(panel.cancel_button.get_global_rect().get_center())
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/heat-processing.png") == OK,"native passive heat fixture captures physical products")
 scene.free()
 Thermal.E.load_data(JSON.parse_string(FileAccess.get_file_as_string(Thermal.E.SOURCE)))
 C.reload_defaults()
 print("%s: physical heat processing (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
