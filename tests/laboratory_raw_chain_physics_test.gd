extends "res://tests/fiber_production_physics_test.gd"
const LOOM := Vector3i(11,1,8)
const FURNACE := Vector3i(14,1,8)
const LAB := Vector3i(8,1,8)
func stop_failure(scene:Node, label:String) -> void:
 printerr("RAW CHAIN TRACE ",label," tasks=",world.get_task_manager().tasks," state=",world.serialize())
 scene.free()
 quit(1)
func disable_policy(cell:Vector3i) -> void:
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,cell,{"mode":0,"limit":1,"active":false})).accepted == 1,"station policy is manual; only real downstream demand requests inputs")
func partial_heat() -> Dictionary:
 for row:Dictionary in world.get_task_manager().tasks:
  if row.has("heat_state") and row.heat_state.burning_fuel_id > 0 and row.heat_state.burn_elapsed > 0.1:return row
 return {}
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 for z in range(1,25):
  for x in range(1,25):Fixture.set_cell(world,Vector3i(x,0,z),C.BlockType.DIRT)
 for z in [4,6,12,14,16]:
  for x in range(2,23,2):world._register_block(Vector3i(x,0,z),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 for index in range(3):check(Fixture.extra_worker(world,Vector3i(4+index,0,3),true) != null,"one of four real civilians joins upstream production")
 freeze_workers(true)
 for actor:WorkerAI in world.get_workers():actor.move_speed = 9.0
 var raw_ids:Array[int] = []
 # Explicit stored raw-material fixture, no manufactured glass/fabric or final products.
 for pair:Array in [[2,48],[214,20],[208,30],[6,2],[225,30]]:
  for index in range(pair[1]):
   var body := world.deposit_resource(pair[0] as C.BlockType)
   check(body != null,"actual raw input stored without fabricating a processed product")
   if body != null:raw_ids.append(body.resource_id)
 check(raw_ids.size() == 130 and stocked(210) == 0 and stocked(216) == 0 and stocked(226) == 0 and stocked(227) == 0,"130 distinct raw IDs and zero prebuilt intermediate or final products")
 for pair:Array in [[LOOM,200],[FURNACE,202]]:
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,pair[0],{"block":pair[1],"rotation":0})).accepted == 1,"ordinary command plans upstream paid station")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(LOOM) == 200 and world.get_voxel_material(FURNACE) == 202,180.0)
 check(built,"four real workers pay for and build Loom plus Furnace")
 if not built:stop_failure(scene,"upstream construction");return
 freeze_workers(true)
 disable_policy(LOOM)
 disable_policy(FURNACE)
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,LAB,{"block":206,"rotation":0})).accepted == 1,"Laboratory blueprint requests its own real glass dependency")
 freeze_workers(false)
 var heating := await until(func():return not partial_heat().is_empty(),180.0)
 check(heating,"missing construction glass starts an automatic paid furnace batch")
 if not heating:stop_failure(scene,"automatic construction heat");return
 freeze_workers(true)
 var receipt:Dictionary = partial_heat().heat_state.duplicate(true)
 var snapshot := world.serialize()
 check(snapshot.task_intents.any(func(row:Dictionary):return row.get("heat_state",{}) == receipt and row.has("heat_dependency")),"automatic construction heat has a durable demand owner")
 check(Validator.validate(snapshot) == OK and world.deserialize(snapshot) == OK,"partial automatic heat loads before Laboratory construction completes")
 # Test acceleration is not persistent gameplay data: ordinary Load recreates
 # actors with authored default1.5, so restore this fixture speed consistently.
 for actor:WorkerAI in world.get_workers():actor.move_speed = 9.0
 check(world.serialize().task_intents.any(func(row:Dictionary):return row.get("heat_state",{}) == receipt),"same spent fuel and earned heat survive checkpoint")
 freeze_workers(false)
 built = await until(func():return world.get_voxel_material(LAB) == 206,240.0)
 check(built,"no injected glass: upstream furnace enables real Laboratory construction")
 if not built:stop_failure(scene,"laboratory construction");return
 freeze_workers(true)
 disable_policy(LAB)
 check(world.get_block_state(LOOM).materials == [6,6] and world.get_block_state(FURNACE).materials == [2,2,2,2] and world.get_block_state(LAB).materials == [2,2,2,2,216],"all three stations retain separate exact paid construction receipts")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,LAB,{"batches":1,"bundle_key":"laboratory.alchemist_kit"})).accepted == 2,"one normal kit command drives both complete upstream chains")
 freeze_workers(false)
 var finished := await until(func():return stocked(226) == 1 and stocked(227) == 1,480.0)
 check(finished,"automatic Loom and Furnace dependencies deliver fabric and glass into both paid Laboratory products")
 if not finished:stop_failure(scene,"two-product completion");return
 freeze_workers(true)
 var final := world.serialize()
 check([2,6,208,210,214,216,225].all(func(material:int):return stocked(material) == 0),"exact raw bill consumed:48 stone,2 planks,30 fiber,20 fuel and30 orange")
 check(final.debris.size() == 2 and final.debris.all(func(row:Dictionary):return row.resource_id not in raw_ids and row.material_id in [226,227]),"only two new final IDs remain, no revived raw or intermediate IDs")
 check(final.workers.all(func(row:Dictionary):return row.get("carried_resource_id",0) == 0) and final.task_intents.is_empty(),"no leftover cargo, paid demand or reservation intent")
 check(Validator.validate(final) == OK and world.deserialize(final) == OK and stocked(226) == 1 and stocked(227) == 1,"complete multistation chain and both outputs survive final Load")
 if DisplayServer.get_name() != "headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(11,1,9)),40,-55,30,true)
  for frame in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/laboratory-raw-chain.png") == OK,"GPU captures three paid normal stations and separate final products")
 scene.free()
 print("%s: laboratory raw multistation chain (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
