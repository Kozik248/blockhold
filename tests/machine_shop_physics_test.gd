extends "res://tests/fiber_production_physics_test.gd"
const SHOP := Vector3i(8,1,8)
const ANVIL := Vector3i(6,1,8)
const LOOM := Vector3i(4,1,8)
func progress_sum(snapshot:Dictionary) -> int:
 var total := 0
 for intent:Dictionary in snapshot.task_intents:
  if str(intent.get("recipe_key","")).begins_with("machine_shop."):total += int(intent.get("work_units",0))
 return total
func queue_kit(scene:Node3D) -> void:
 if DisplayServer.get_name() == "headless":
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,SHOP,{"batches":1,"bundle_key":"machine_shop.arbalist_kit"})).accepted == 3,"kit command queues three ordinary paid jobs")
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
  check(settings.apply_settings(values,false) == OK and panel.open_for(world,SHOP,1,0),"normal machine-shop selector opens at each scale")
  for frame in range(3):await process_frame
  check(panel.recipe_buttons.size() == 3 and panel.bundle_buttons.size() == 1,"three real products and one ordinary three-job bundle are visible")
  var button:Button = panel.bundle_buttons["machine_shop.arbalist_kit"]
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
 # Existing Loom and Anvil are explicit fixture infrastructure already accepted separately.
 world._register_block(ANVIL,C.BlockType.ANVIL,0,C.BlockType.STONE)
 world._register_block(LOOM,C.BlockType.LOOM,0,C.BlockType.WOOD_PLANK)
 for z in [4,12,14]:
  for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,z),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 for index in range(3):check(Fixture.extra_worker(world,Vector3i(4+index,0,3),true) != null,"additional real civilian joins production")
 freeze_workers(true)
 for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
 for cell:Vector3i in [ANVIL,LOOM]:world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,cell,{"mode":0,"limit":1,"active":false}))
 var raw_ids:Array[int] = []
 for pair:Array in [[6,2],[215,6],[208,20]]:
  for index in range(pair[1]):
   var body := world.deposit_resource(pair[0] as C.BlockType)
   check(body != null,"actual physical starting plank, ingot or plant fiber is stored")
   if body != null:raw_ids.append(body.resource_id)
 check(raw_ids.size() == 28 and stocked(221) == 0 and stocked(209) == 0 and stocked(210) == 0,"no ready Cog, rope, fabric or product is injected")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,SHOP,{"block":204,"rotation":0})).accepted == 1,"ordinary blueprint plans paid machine shop")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(SHOP) == 204,120.0)
 check(built,"workers deliver two actual planks and two actual ingots to build new station")
 if not built:printerr("MACHINE BUILD TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 check(world.get_block_state(SHOP).materials == [6,6,215,215] and stocked(6) == 0 and stocked(215) == 4,"station receipt pays the authored cost once")
 world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,SHOP,{"mode":0,"limit":1,"active":false}))
 var constructed := world.serialize()
 check(Validator.validate(constructed) == OK and world.deserialize(constructed) == OK,"paid new station and raw inputs survive normal Load")
 await queue_kit(scene)
 check(world.serialize().task_intents.filter(func(row:Dictionary):return str(row.get("recipe_key","")).begins_with("machine_shop.")).size() == 3,"selector creates independent work10 orders")
 freeze_workers(false)
 var partial := await until(func():return progress_sum(world.serialize()) > 0,180.0)
 check(partial,"normal workers first create actual missing Cogs, rope and fabric, then start machine work")
 if not partial:printerr("MACHINE PRODUCTION TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var mid := world.serialize()
 var units := progress_sum(mid)
 check(units > 0 and Validator.validate(mid) == OK and world.deserialize(mid) == OK,"partial paid machine work is valid before teardown")
 check(progress_sum(world.serialize()) == units,"Load preserves partial work units instead of restarting paid work")
 freeze_workers(false)
 var ready := await until(func():return stocked(222) == 1 and stocked(223) == 1 and stocked(224) == 1,180.0)
 check(ready,"ordinary dependency planner and delivery finish all three different products")
 if not ready:printerr("MACHINE SUPPLY TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var completed := world.serialize()
 var product_ids:Array[int] = []
 for row:Dictionary in completed.debris:
  if row.material_id in [222,223,224]:product_ids.append(row.resource_id)
 check(product_ids.size() == 3 and product_ids.all(func(id:int):return id not in raw_ids),"each output has its own physical persistent identity")
 check(stocked(6) == 0 and stocked(215) == 0 and stocked(208) == 0 and stocked(221) == 0 and stocked(209) == 0 and stocked(210) == 0,"28 starting resources fund only the new station and three paid products, with no free intermediate stock")
 check(world.get_workers().all(func(worker:WorkerAI):return worker.role == WorkerAI.Role.CIVILIAN),"products alone grant no unimplemented or unpaid combat class")
 check(Validator.validate(completed) == OK and world.deserialize(completed) == OK,"all three products keep their identities through completed Load")
 var loaded := world.serialize()
 check(product_ids.all(func(id:int):return loaded.debris.filter(func(row:Dictionary):return row.resource_id == id).size() == 1),"all original product IDs are present exactly once")
 if DisplayServer.get_name() != "headless":
  var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
  scene.get_node("CameraBase").set_process(false)
  var focus := world.to_global(Vector3(7,1,9))
  camera.global_position = focus+Vector3(4,5,7)
  camera.look_at(focus)
  for frame in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/machine-shop-production.png") == OK,"native GPU captures original paid station and three separately stored products")
 freeze_workers(false)
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.DECONSTRUCT,SHOP)).accepted == 1,"ordinary deconstruction orders work rather than free debug deletion")
 var salvaged := await until(func():return world.get_voxel_material(SHOP) == 0 and stocked(6) == 2 and stocked(215) == 2,120.0)
 check(salvaged,"native salvage recovers exactly the two planks and two iron from new station receipt")
 freeze_workers(true)
 var final := world.serialize()
 check(Validator.validate(final) == OK and world.deserialize(final) == OK and stocked(222) == 1 and stocked(223) == 1 and stocked(224) == 1,"salvage and checkpoint preserve all three products without duplicate resources")
 scene.free()
 print("%s: normal machine shop production (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
