extends "res://tests/furnace_production_physics_test.gd"
func intent_active(id:int,value:bool) -> Dictionary:
 return world.execute_game_command(world.make_game_command(Cmd.Kind.SET_INTENT_ACTIVE,[],Vector3i.ZERO,id,0,{"active":value}))
func products() -> Array:
 return world.serialize().debris.filter(func(row:Dictionary):return row.material_id == C.BlockType.IRON_INGOT)
func run() -> void:
 for mode:String in ["pause","death","station","capacity"]:
  var scene := Fixture.create(self,true)
  current_scene = scene
  world = scene.get_node("VoxelWorldManager")
  world._register_block(STATION,C.BlockType.FURNACE,0,C.BlockType.STONE)
  for x in [2,4,6,8,10,12]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
  Fixture.sync(world)
  freeze_workers(true)
  for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
  var raw_ids:Array[int] = []
  for material:int in [3,3,3,3,3,3,3,3,3,3,214,214]:
   var body := world.deposit_resource(material as C.BlockType)
   check(body != null,"actual lifecycle raw input exists "+mode)
   if body != null:raw_ids.append(body.resource_id)
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"recipe_key":"furnace.iron_ingot"})).accepted == 1,"normal furnace lifecycle order queues "+mode)
  freeze_workers(false)
  var started := await until(func():return not active_heat().is_empty(),100.0)
  check(started,"native deliveries reach paid partial heat "+mode)
  if not started:scene.free();quit(1);return
  freeze_workers(true)
  var task := active_heat()
  var intent:int = task.intent_id
  var heat:Dictionary = task.heat_state.duplicate(true)
  var spent:Array = heat.spent_fuel_ids.duplicate()
  var operator:WorkerAI
  for worker:WorkerAI in world.get_workers():
   if worker.current_task.get("id",-1) == task.id:operator = worker
  check(operator != null and spent.size() >= 1 and task.delivered_resource_ids.all(func(id:int):return id not in spent),"paid fuel has one durable owner "+mode)
  if mode == "pause":
   check(intent_active(intent,false).accepted == 1,"normal pause interrupts operator and refunds only unburned escrow")
   var paused_save := world.serialize()
   check(Validator.validate(paused_save) == OK and paused_save.task_intents[0].heat_state == heat and not paused_save.task_intents[0].active,"paused heat retains its exact timer and paid receipt")
   check(world.deserialize(paused_save) == OK,"paused heat restores before resume")
   for frame in range(10):await process_frame
   check(world.serialize().task_intents[0].heat_state == heat,"paused frames charge no fuel and advance no heat")
   check(intent_active(intent,true).accepted == 1,"normal resume reuses paid heat")
  elif mode == "death":
   operator.take_damage(100000.0)
   check(not operator.is_alive() and world.get_task_manager().find_intent(intent).heat_state == heat,"real operator death leaves exact paid progress on pending intent")
   check(Fixture.extra_worker(world,Vector3i(5,0,3),true) != null,"new real civilian can take over pending heat")
   freeze_workers(true)
   var after_death := world.serialize()
   check(Validator.validate(after_death) == OK and after_death.debris.all(func(row:Dictionary):return row.resource_id not in spent),"death never refunds spent fuel")
   check(world.deserialize(after_death) == OK,"operator death checkpoint restores")
  elif mode == "station":
   var helper := Fixture.extra_worker(world,Vector3i(5,0,3),true)
   check(helper != null and world.execute_game_command(world.make_world_command(Cmd.Kind.DECONSTRUCT,STATION)).accepted == 1,"ordinary demolition can remove the occupied furnace")
   helper.move_speed = 9.0
   var removed := await until(func():return world.get_voxel_material(STATION) == C.BlockType.AIR,100.0)
   check(removed,"native helper dismantles furnace while original operator is stopped")
   freeze_workers(false)
   var remaining := 2-spent.size()
   var recovered := await until(func():return stocked(3) == 10 and stocked(214) == remaining,100.0)
   check(recovered and products().is_empty(),"station removal returns every cold input and only unburned fuel")
   var removed_save := world.serialize()
   check(Validator.validate(removed_save) == OK and removed_save.task_intents.all(func(row:Dictionary):return row.id != intent) and removed_save.debris.all(func(row:Dictionary):return row.resource_id not in spent),"removed station cannot retain or duplicate paid heat intent")
   check(world.deserialize(removed_save) == OK and products().is_empty(),"removed-station replay creates no product or fuel")
   scene.free()
   continue
  else:
   var warehouse := world.get_warehouse()
   var count := 0
   while warehouse.get_stockpile_cells().any(func(cell:Vector3i):return warehouse.can_accept(cell,C.BlockType.WOOD_LOG)) and count < 25:
    var body := world.deposit_resource(C.BlockType.WOOD_LOG)
    if body == null:break
    count += 1
   check(count == 24 and warehouse.get_stockpile_cells().all(func(cell:Vector3i):return not warehouse.can_accept(cell,C.BlockType.IRON_INGOT)),"every actual pallet is filled after raw inputs enter escrow")
   freeze_workers(false)
   var produced := await until(func():return products().size() == 1,60.0)
   check(produced and not products()[0].stored and stocked(215) == 0,"full warehouse leaves exactly one real loose ingot")
   freeze_workers(true)
   var blocked_save := world.serialize()
   check(Validator.validate(blocked_save) == OK and blocked_save.task_intents.is_empty() and blocked_save.debris.all(func(row:Dictionary):return row.resource_id not in raw_ids),"full stock never repeats completed production or refunds consumed inputs")
   var product_id:int = products()[0].resource_id
   check(world.deserialize(blocked_save) == OK and products().size() == 1 and products()[0].resource_id == product_id,"full-warehouse Load replaces the same product once")
   warehouse = world.get_warehouse()
   var fillers:Array[int] = [5,5,5,5]
   var tokens := warehouse.reserve_batch(800000,fillers)
   check(tokens.size() == 4,"normal reservation selects four filler logs to free one pallet")
   for token:int in tokens:check(warehouse.take_reserved(token,C.BlockType.WOOD_LOG) == C.BlockType.WOOD_LOG,"actual reserved filler leaves storage")
  freeze_workers(false)
  for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
  var done := await until(func():return stocked(215) == 1,100.0)
  check(done and stocked(3) == 0 and stocked(214) == 0,"pending heat or loose product recovers exactly once "+mode)
  freeze_workers(true)
  var final := world.serialize()
  check(Validator.validate(final) == OK and products().size() == 1 and final.debris.all(func(row:Dictionary):return row.resource_id not in raw_ids),"no original cold or fuel identity survives finished heat "+mode)
  check(world.deserialize(final) == OK and products().size() == 1 and stocked(215) == 1,"final lifecycle checkpoint replays exactly once "+mode)
  scene.free()
 print("%s: furnace interruptions and capacity (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
