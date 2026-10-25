extends "res://tests/fiber_production_physics_test.gd"
func initial_inputs() -> Array:
 return [[6,4,Vector3i(2,0,12)],[209,1,Vector3i(4,0,12)],[210,1,Vector3i(6,0,12)]]
func prepare_sources() -> bool:
 return true
func final_checks(_final: Dictionary) -> void:
 pass
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 for x in [2,4,6,8,10,12,14]: world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 freeze_workers(true)
 for worker: WorkerAI in world.get_workers(): worker.move_speed = 8.0
 var inputs: Array[int] = []
 for item: Array in initial_inputs():
  for index in range(item[1]):
   var body := world.deposit_resource(item[0] as C.BlockType,item[2])
   check(body != null,"paid physical input exists before station construction")
   if body != null: inputs.append(body.resource_id)
 check(await prepare_sources(),"required physical input stations are ready")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,STATION,{"block":201,"rotation":0})).accepted == 1,"ordinary blueprint plans paid original workbench")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(STATION) == 201)
 check(built,"worker delivers two planks and builds station")
 if not built: scene.free();quit(1);return
 freeze_workers(true)
 world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,STATION,{"mode":0,"limit":1,"active":false}))
 check(world.get_block_state(STATION).materials == [6,6],"constructed station records two actual paid planks")
 if DisplayServer.get_name() == "headless":
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"bundle_key":"workbench.archer_kit"})).accepted == 3,"one kit command expands to three paid physical jobs")
 else:
  root.size = Vector2i(1280,720)
  world.enable_controls = true
  var controller := scene.get_node("PlayerController") as PlayerController
  controller.set_physics_process(true)
  controller.set_mode(PlayerController.Mode.CRAFT)
  var settings := root.get_node("SettingsManager")
  var original: Dictionary = settings.get_settings()
  var panel: Control = scene.get_node("MainHUD").station_recipe_panel
  for scale_value in [0.75,1.0,1.25,1.5]:
   var values := original.duplicate(true)
   values.ui_scale = scale_value
   check(settings.apply_settings(values,false) == OK,"native workbench scale applies")
   check(panel.open_for(world,STATION,1,0),"real station chooser opens")
   for frame in range(3): await process_frame
   check(panel.recipe_buttons.size() == 5 and panel.bundle_buttons.size() == 2,"five individual products and two kits visible")
   var button: Button = panel.bundle_buttons["workbench.archer_kit"]
   var scroll := panel.rows.get_parent() as ScrollContainer
   scroll.ensure_control_visible(button)
   for frame in range(3): await process_frame
   check(root.get_visible_rect().encloses(panel.get_global_rect()) and scroll.get_global_rect().encloses(button.get_global_rect()),"scrolled kit button fits actual viewport")
   if scale_value < 1.5:
    await click(panel.cancel_button.get_global_rect().get_center())
    check(world.serialize().task_intents.is_empty(),"real cancel submits no job")
   else:
    await click(button.get_global_rect().get_center())
    check(not panel.visible and world.serialize().task_intents.size() == 3,"real kit click creates three ordinary jobs")
  settings.apply_settings(original,false)
 check(world.serialize().task_intents.size() == 3,"bundle queued exactly three component orders")
 if world.serialize().task_intents.size() != 3: scene.free();quit(1);return
 var queued := world.serialize()
 check(Validator.validate(queued) == OK and world.deserialize(queued) == OK,"queued physical bundle survives normal Save/Load")
 freeze_workers(false)
 var partial := await until(func():return world.get_workers().any(func(w:WorkerAI):return w.state == WorkerAI.State.WORKING and w.current_task.get("recipe_key","").begins_with("workbench.") and w._craft_work_units > 0 and w._craft_work_units < 10))
 check(partial,"real deliveries reach partial animation contact work")
 if partial:
  var saved := world.serialize()
  var work := 0
  for intent: Dictionary in saved.task_intents:work += int(intent.get("work_units",0))
  check(world.deserialize(saved) == OK,"in-progress kit restores ordinary component jobs")
  var restored := 0
  for intent: Dictionary in world.serialize().task_intents:restored += int(intent.get("work_units",0))
  check(work == restored and work > 0,"exact completed contact work survives load")
 freeze_workers(false)
 var done := await until(func():return stocked(211) == 1 and stocked(212) == 1 and stocked(213) == 1)
 check(done,"native worker stores one bow, one quiver, one cap")
 var final := world.serialize()
 final_checks(final)
 check(Validator.validate(final) == OK and final.task_intents.is_empty(),"completed kit has no hidden synthetic order")
 check(stocked(6) == 0 and stocked(209) == 0 and stocked(210) == 0,"all four planks, rope and fabric paid by build and products")
 var ids: Dictionary = {}
 for row: Dictionary in final.debris:
  if row.material_id in [211,212,213]:ids[row.resource_id] = true
 check(ids.size() == 3 and ids.keys().all(func(id:int):return id not in inputs),"three separate products never duplicate consumed input IDs")
 check(world.deserialize(final) == OK and stocked(211) == 1 and stocked(212) == 1 and stocked(213) == 1,"completed physical products restore exactly once")
 check(world.get_workers().all(func(w:WorkerAI):return w.role == WorkerRole.CIVILIAN),"crafting a quiver does not equip an Archer or create ammunition")
 if DisplayServer.get_name() != "headless":
  var view := scene.get_node("CameraBase")
  view.set_process(false)
  view.set_view(Vector3(8,1,8),40,-57.5,22,true)
  for frame in range(3):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/workbench-production.png") == OK,"native original workbench products capture")
 if not done:printerr("WORKBENCH TRACE: ",world.get_task_manager().tasks)
 scene.free()
 print("%s: normal workbench physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
