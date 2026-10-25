extends "res://tests/furnace_production_physics_test.gd"
const Dependency = preload("res://scripts/economy/heat_dependency.gd")
const ROOT := Vector3i(10,1,8)
const TABLE := Vector3i(6,1,8)
func install_widget() -> bool:
 var data:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
 data.resources.append({"key":"test_heat_widget","name":"testowy wyrób żelazny","legacy_id":32,"aliases":[32],"stack_group":data.resources.size(),"kind":"equipment","collider_size":[0.3,0.2,0.3]})
 data.recipes.append({"key":"test.heat_widget","version":2,"station_block":201,"station_scene":"res://scenes/blocks/workbench.tscn","inputs":[{"resource":"iron_ingot","quantity":1}],"outputs":[{"resource":"test_heat_widget","quantity":1}],"work_units":1})
 if not E.load_data(data) or not C.reload_defaults():return false
 var root:Node3D = load("res://scenes/blocks/small_block.tscn").instantiate()
 root.block_id = 230 as C.BlockType
 root.block_name = "Testowy blok żelazny"
 root.build_cost = {}
 root.build_resource_cost = {"iron_ingot":1}
 var packed := PackedScene.new()
 var ok := packed.pack(root) == OK
 root.free()
 return ok and C.register_scene(packed)
func run() -> void:
 for mode:String in ["intent","policy","blueprint","cancel"]:
  var scene := Fixture.create(self,true)
  current_scene = scene
  world = scene.get_node("VoxelWorldManager")
  check(install_widget(),"test-only one-ingot downstream demand registers "+mode)
  world._register_block(STATION,C.BlockType.FURNACE,0,C.BlockType.STONE)
  world._register_block(TABLE,C.BlockType.WORKBENCH,0,C.BlockType.WOOD_PLANK)
  for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
  Fixture.sync(world)
  freeze_workers(true)
  for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
  var raw_ids:Array[int] = []
  for material:int in [3,3,3,3,3,3,3,3,3,3,214,214]:
   var body := world.deposit_resource(material as C.BlockType)
   check(body != null,"actual upstream raw resource exists "+mode)
   if body != null:raw_ids.append(body.resource_id)
  if mode in ["intent","cancel"]:check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,TABLE,{"batches":1,"recipe_key":"test.heat_widget"})).accepted == 1,"ordinary downstream intent queues")
  elif mode == "policy":check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,TABLE,{"mode":2,"limit":1,"active":true,"recipe_key":"test.heat_widget"})).accepted == 1,"ordinary downstream target policy queues")
  else:check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,ROOT,{"block":230,"rotation":0})).accepted == 1,"ordinary downstream construction queues")
  freeze_workers(false)
  var started := await until(func():return not active_heat().is_empty(),100.0)
  check(started,"automatic dependency reaches a real paid partial burn "+mode)
  if not started:printerr("AUTO HEAT START TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
  freeze_workers(true)
  var heat_task := active_heat()
  var receipt:Dictionary = heat_task.heat_state.duplicate(true)
  var dependency:Dictionary = heat_task.get("heat_dependency",{}).duplicate(true)
  var saved := world.serialize()
  var records:Array = saved.task_intents.filter(func(row:Dictionary):return row.get("version") == 5)
  check(records.size() == 1 and records[0].heat_state == receipt and records[0].heat_dependency == dependency,"version5 owns exact automatic burn and stable demand relation "+mode)
  check(Dependency.valid(dependency) and dependency.kind == [Dependency.INTENT,Dependency.POLICY,Dependency.BLUEPRINT,Dependency.INTENT][["intent","policy","blueprint","cancel"].find(mode)] and Validator.validate(saved) == OK,"automatic receipt points to validated durable demand "+mode)
  if records.size() != 1:scene.free();quit(1);return
  var idx:int = saved.task_intents.find(records[0])
  var actor_id:int = world.existing_entity_id(world.get_workers()[0])
  var bad := saved.duplicate(true)
  bad.task_intents[idx].heat_dependency.id = true
  check(world.deserialize(bad) != OK and world.existing_entity_id(world.get_workers()[0]) == actor_id,"malformed dependency rejects before teardown "+mode)
  bad = saved.duplicate(true)
  bad.task_intents[idx].heat_dependency.id += 10000
  check(world.deserialize(bad) != OK and world.existing_entity_id(world.get_workers()[0]) == actor_id,"missing demand owner rejects before teardown "+mode)
  if mode == "cancel":
   var cancel := world.make_game_command(Cmd.Kind.CANCEL_INTENT,[],Vector3i.ZERO,dependency.id)
   check(world.execute_game_command(cancel).accepted == 1,"normal parent cancellation retires its automatic paid child")
   freeze_workers(false)
   var remaining:int = 2-receipt.spent_fuel_ids.size()
   check(await until(func():return stocked(3) == 10 and stocked(214) == remaining),"parent cancellation recovers all cold inputs and only unburned fuel")
   freeze_workers(true)
   var cancelled := world.serialize()
   check(Validator.validate(cancelled) == OK and cancelled.task_intents.is_empty() and cancelled.debris.all(func(row:Dictionary):return row.resource_id not in receipt.spent_fuel_ids) and stocked(32) == 0,"cancelled parent leaves no dangling receipt, spent ID or product")
   check(world.execute_game_command(cancel).accepted == 0 and world.deserialize(cancelled) == OK and stocked(3) == 10 and stocked(214) == remaining,"cancel replay and Load preserve exact refunded quantities")
   scene.free()
   continue
  if mode != "blueprint":
   if mode == "intent":check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_INTENT_ACTIVE,[],Vector3i.ZERO,dependency.id,0,{"active":false})).accepted == 1,"normal parent pause preserves paid child")
   else:check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,TABLE,{"mode":2,"limit":1,"active":false,"recipe_key":"test.heat_widget"})).accepted == 1,"normal policy pause preserves paid child")
   saved = world.serialize()
   records = saved.task_intents.filter(func(row:Dictionary):return row.version == 5)
   check(records.size() == 1 and not records[0].active and records[0].heat_state == receipt and Validator.validate(saved) == OK,"paused root keeps one inactive paid receipt "+mode)
   freeze_workers(false)
   for frame in range(20):
    await physics_frame
    await process_frame
   freeze_workers(true)
   var still_paused:Array = world.serialize().task_intents.filter(func(row:Dictionary):return row.version == 5)
   check(still_paused.size() == 1 and still_paused[0].heat_state == receipt,"live autonomous workers cannot advance a paused parent burn "+mode)
  check(world.deserialize(saved) == OK,"normal Load restores automatic fuel receipt "+mode)
  var restored:Array = world.serialize().task_intents.filter(func(row:Dictionary):return row.version == 5)
  check(restored.size() == 1 and restored[0].heat_state == receipt and restored[0].heat_dependency == dependency,"Load preserves automatic partial timer and exact paid ID "+mode)
  if mode == "intent":check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_INTENT_ACTIVE,[],Vector3i.ZERO,dependency.id,0,{"active":true})).accepted == 1,"ordinary downstream intent resumes")
  elif mode == "policy":check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,TABLE,{"mode":2,"limit":1,"active":true,"recipe_key":"test.heat_widget"})).accepted == 1,"ordinary downstream policy resumes")
  freeze_workers(false)
  var done := await until(func():return world.get_voxel_material(ROOT) == 230 if mode == "blueprint" else stocked(32) == 1,120.0)
  check(done,"restored automatic heat completes downstream demand with only original remaining fuel "+mode)
  if not done:printerr("AUTO HEAT FINISH TRACE ",mode," tasks=",world.get_task_manager().tasks," resources=",world.serialize().debris)
  freeze_workers(true)
  var final := world.serialize()
  check(Validator.validate(final) == OK and final.task_intents.all(func(row:Dictionary):return row.version != 5) and final.debris.all(func(row:Dictionary):return row.resource_id not in raw_ids),"all upstream inputs are paid once and receipt retires "+mode)
  check(stocked(3) == 0 and stocked(214) == 0 and stocked(215) == 0,"no cold input, fuel or intermediate ingot is fabricated "+mode)
  if mode == "blueprint":check(world.get_block_state(ROOT).materials == [215],"downstream building owns actual smelted iron payment")
  check(world.deserialize(final) == OK and (world.get_voxel_material(ROOT) == 230 if mode == "blueprint" else stocked(32) == 1),"completed demand replays exactly once "+mode)
  scene.free()
 E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
 C.reload_defaults()
 print("%s: durable automatic heat dependencies (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
