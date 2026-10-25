extends "res://tests/fiber_production_physics_test.gd"
const TABLE := Vector3i(6,1,8)
const OVEN := Vector3i(8,1,8)
func burning() -> Dictionary:
 for task:Dictionary in world.get_task_manager().tasks:
  if task.has("heat_dependency") and task.has("heat_state") and task.heat_state.burning_fuel_id > 0 and task.heat_state.burn_elapsed > 0.1:return task
 return {}
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 world._register_block(TABLE,C.BlockType.WORKBENCH,0,C.BlockType.WOOD_PLANK)
 world._register_block(OVEN,C.BlockType.FURNACE,0,C.BlockType.STONE)
 for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 freeze_workers(true)
 for material:int in [3,3,3,3,3,3,3,3,3,3,214,214]:check(world.deposit_resource(material as C.BlockType) != null,"actual raw fuel and ore fund dependent production")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,TABLE,{"batches":1,"recipe_key":"workbench.kettle_hat"})).accepted == 1,"normal downstream cap job creates stable owner")
 freeze_workers(false)
 var started := await until(func():return not burning().is_empty(),120.0)
 check(started,"actual automatic heat reaches a partly paid burn")
 if not started:printerr("PROGRESS TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var task := burning()
 var panel = scene.get_node("MainHUD").production_queue_panel
 panel.show()
 panel.policy_view = false
 panel.refresh(world.get_task_manager())
 var row:Control = panel._row_nodes[int(task.intent_id)]
 check(not row.get_node("Pause").visible and not row.get_node("Cancel").visible and not row.get_node("Priority").visible,"automatic heat row never offers independent controls that its owner rejects")
 check(world.get_task_manager().edit_intent(int(task.intent_id),false) == false,"existing simulation rightly refuses editing automatic child independently")
 check((row.get_node("HeatProgress") as Label).visible and (row.get_node("HeatProgress") as Label).text.contains("ciepło") and row.tooltip_text.contains("Zużyte paliwo"),"actual queued heat exposes paid progress and fuel consumption")
 var auto_id:int = task.intent_id
 var heat_before:Dictionary = task.heat_state.duplicate(true)
 var before := world.serialize()
 for iteration in range(20):panel.refresh(world.get_task_manager())
 check(world.serialize() == before,"queue refresh does not spend fuel, allocate identities or edit intents")
 check(world.deserialize(before) == OK,"partly paid queue checkpoint restores without extra fuel")
 task = world.get_task_manager().find_intent(auto_id)
 panel.refresh(world.get_task_manager())
 check(task.heat_state == heat_before and panel._row_nodes[auto_id].tooltip_text.contains("Zużyte paliwo"),"refreshed row reflects exact restored paid ledger")
 if DisplayServer.get_name() != "headless":
  root.size = Vector2i(1280,720)
  world.enable_controls = true
  var controller := scene.get_node("PlayerController") as PlayerController
  var hud := scene.get_node("MainHUD") as MainHUD
  controller.set_physics_process(true)
  controller.set_mode(PlayerController.Mode.CRAFT)
  for frame in range(4):await process_frame
  if not panel.visible:await click(hud.production_queue_button.get_global_rect().get_center())
  check(panel.visible,"ordinary queue button opens real production rows")
  var settings := root.get_node("SettingsManager")
  var original:Dictionary = settings.get_settings()
  var measurements:Array = []
  for factor:float in [0.75,1.0,1.25,1.5]:
   var values := original.duplicate(true)
   values.ui_scale = factor
   check(settings.apply_settings(values,false) == OK,"paid progress accepts supported UI scale")
   panel.refresh(world.get_task_manager())
   for frame in range(8):await process_frame
   measurements.append({"requested_window":[1280,720],"actual_window":[root.size.x,root.size.y],"logical_viewport":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"scale":factor})
   check(root.get_visible_rect().encloses(panel.get_global_rect()),"paid production queue remains in actual scaled viewport")
   row = panel._row_nodes[auto_id]
   check(not row.get_node("Pause").visible and row.tooltip_text.contains("Zużyte paliwo"),"actual paid child stays readable and cannot be edited independently")
   check(row.get_global_rect().encloses(row.get_node("HeatProgress").get_global_rect()) and row.get_node("HeatProgress").get_global_rect().size.x > 40.0,"paid heat owns visible space rather than an ellipsized title")
   var owner_id:int = task.heat_dependency.id
   var owner_row:Control = panel._row_nodes[owner_id]
   await click(owner_row.get_node("Pause").get_global_rect().get_center())
   check(not world.get_task_manager().find_intent(owner_id).intent_active and world.get_task_manager().find_intent(auto_id).heat_state == heat_before,"real owner pause preserves exact paid heat")
   await click(owner_row.get_node("Pause").get_global_rect().get_center())
   check(world.get_task_manager().find_intent(owner_id).intent_active,"real owner resume preserves stable demand")
  settings.apply_settings(original,false)
  panel.refresh(world.get_task_manager())
  for frame in range(6):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/production-paid-progress.png") == OK,"captures real paid production UI")
  var output := FileAccess.open("res://output/production-progress-window-metrics.json",FileAccess.WRITE)
  output.store_string(JSON.stringify(measurements,"  "))
  output.close()
  world.enable_controls = false
  controller.set_physics_process(false)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.CANCEL_INTENT,[],Vector3i.ZERO,int(task.heat_dependency.id))).accepted == 1,"normal owner cancellation closes the fixture without teardown refunds")
 freeze_workers(false)
 for frame in range(8):await physics_frame;await process_frame
 scene.free()
 await process_frame
 await check_policy()
 print("%s: paid production progress (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)

func policy_burning() -> Dictionary:
 for task:Dictionary in world.get_task_manager().tasks:
  if task.has("policy_cell") and task.has("heat_state") and task.heat_state.burning_fuel_id > 0 and task.heat_state.burn_elapsed > 0.1:return task
 return {}
func check_policy() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 world._register_block(OVEN,C.BlockType.FURNACE,0,C.BlockType.STONE)
 for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 freeze_workers(true)
 for material:int in [3,3,3,3,3,3,3,3,3,3,214,214]:check(world.deposit_resource(material as C.BlockType) != null,"actual policy raw ingredient exists")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,OVEN,{"mode":2,"limit":1,"active":true,"recipe_key":"furnace.iron_ingot"})).accepted == 1,"normal target policy starts paid furnace production")
 freeze_workers(false)
 var started := await until(func():return not policy_burning().is_empty(),120.0)
 check(started,"actual policy job reaches paid partial heat")
 if not started:scene.free();return
 freeze_workers(true)
 var heat:Dictionary = policy_burning().heat_state.duplicate(true)
 var manager := world.get_task_manager()
 var owner_id:int = manager.production_policies[OVEN].target_id
 var panel = scene.get_node("MainHUD").production_queue_panel
 panel.show()
 panel.policy_view = true
 panel.refresh(manager)
 var row:Control = panel._row_nodes[owner_id]
 check((row.get_node("HeatProgress") as Label).visible and (row.get_node("HeatProgress") as Label).text.contains("ciepło") and row.get_node("Pause").visible and row.get_node("Cancel").visible and not row.get_node("Priority").visible,"real automation row displays paid progress and keeps owner controls")
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,OVEN,{"mode":2,"limit":1,"active":false,"recipe_key":"furnace.iron_ingot"})).accepted == 1,"ordinary policy pause preserves paid progress")
 panel.refresh(manager)
 check(manager.production_policies[OVEN].heat_state == heat and (row.get_node("HeatProgress") as Label).visible and (row.get_node("HeatProgress") as Label).text.contains("ciepło") and row.tooltip_text.contains("Zużyte paliwo"),"paused policy keeps progress when no active derived task remains")
 var saved := world.serialize()
 check(Validator.validate(saved) == OK and world.deserialize(saved) == OK,"paused policy queue restores already consumed fuel state")
 panel.refresh(world.get_task_manager())
 check((panel._row_nodes[owner_id].get_node("HeatProgress") as Label).visible and (panel._row_nodes[owner_id].get_node("HeatProgress") as Label).text.contains("ciepło") and world.get_task_manager().production_policies[OVEN].heat_state == heat,"policy refresh after Load shows actual retained ledger")
 if DisplayServer.get_name() != "headless":
  world.enable_controls = true
  var controller := scene.get_node("PlayerController") as PlayerController
  var hud := scene.get_node("MainHUD") as MainHUD
  controller.set_physics_process(true)
  controller.set_mode(PlayerController.Mode.CRAFT)
  for frame in range(4):await process_frame
  if not panel.visible:await click(hud.production_queue_button.get_global_rect().get_center())
  await click(panel.view_option.get_global_rect().get_center())
  var popup:PopupMenu = panel.view_option.get_popup()
  check(popup.visible,"ordinary production view selector opens for paused policy")
  for index in range(popup.item_count):
   if popup.get_focused_item() == 1:break
   for pressed:bool in [true,false]:
    var event := InputEventKey.new()
    event.window_id = popup.get_window_id()
    event.keycode = KEY_DOWN
    event.pressed = pressed
    Input.parse_input_event(event)
   for frame in range(2):await process_frame
  for pressed:bool in [true,false]:
   var event := InputEventKey.new()
   event.window_id = popup.get_window_id()
   event.keycode = KEY_ENTER
   event.pressed = pressed
   Input.parse_input_event(event)
  for frame in range(6):await process_frame
  panel.refresh(world.get_task_manager())
  check(panel.visible and panel.policy_view and root.get_visible_rect().encloses(panel.get_global_rect()) and (panel._row_nodes[owner_id].get_node("HeatProgress") as Label).visible and (panel._row_nodes[owner_id].get_node("HeatProgress") as Label).text.contains("ciepło"),"paused paid policy is actually visible after Load and real view selection")
  check(panel._row_nodes[owner_id].get_global_rect().encloses(panel._row_nodes[owner_id].get_node("HeatProgress").get_global_rect()),"paused policy heat label remains visibly inside its row beside owner controls")
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/production-policy-paid-progress.png") == OK,"captures visible paused real policy with retained heat progress")
  world.enable_controls = false
  controller.set_physics_process(false)
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,OVEN,{"mode":2,"limit":1,"active":true,"recipe_key":"furnace.iron_ingot"})).accepted == 1,"same policy resumes without replacing its paid fuel")
 freeze_workers(false)
 check(await until(func():return stocked(215) == 1,120.0),"resumed policy makes its single paid product with original raw inputs")
 freeze_workers(true)
 check(Validator.validate(world.serialize()) == OK,"final ledger and product have valid unique ownership")
 scene.free()
 await process_frame
