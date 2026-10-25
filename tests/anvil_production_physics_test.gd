extends "res://tests/fiber_production_physics_test.gd"
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Heat = preload("res://scripts/economy/heat_process.gd")
const OVEN := Vector3i(6,1,8)
const TABLE := Vector3i(8,1,8)
const RACK := Vector3i(10,1,8)
const KEY := "knight.complete"
# A ready station may already have triggered the rack's first sword delivery.
# Count real unconsumed IDs, including cargo and delivered input escrow; a
# warehouse reservation token or ordered output is never an existing material.
func unconsumed_material_count(material:int) -> int:
 var saved:Dictionary=world.serialize()
 var ids:Dictionary={}
 for row:Dictionary in saved.debris:
  if int(row.material_id)==material:ids[int(row.resource_id)]=true
 for row:Dictionary in saved.workers:
  if int(row.get("carried_material",0))==material and int(row.get("carried_resource_id",0))>0:ids[int(row.carried_resource_id)]=true
 for task:Dictionary in world.get_task_manager().tasks:
  if task.get("consumed",false):continue
  var delivered:Array=task.get("delivered",[])
  var delivered_ids:Array=task.get("delivered_resource_ids",[])
  for index:int in range(mini(delivered.size(),delivered_ids.size())):
   if int(delivered[index])==material and int(delivered_ids[index])>0:ids[int(delivered_ids[index])]=true
 return ids.size()

func partial_heat() -> Dictionary:
 for task:Dictionary in world.get_task_manager().tasks:
  if task.get("recipe_key","") == "furnace.iron_ingot" and task.has("heat_state") and task.heat_state.burning_fuel_id > 0 and task.heat_state.burn_elapsed > 0.1:return task
 return {}
func queue_kit(scene:Node3D) -> void:
 if DisplayServer.get_name() == "headless":
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,TABLE,{"batches":1,"bundle_key":"anvil.knight_kit"})).accepted == 3,"normal kit command queues three real gear jobs")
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
  check(settings.apply_settings(values,false) == OK and panel.open_for(world,TABLE,1,0),"normal gear chooser opens at each scale")
  for frame in range(3):await process_frame
  check(panel.recipe_buttons.size() == 4 and panel.bundle_buttons.size() == 1,"anvil exposes four paid products and one ordinary kit")
  var button:Button = panel.bundle_buttons["anvil.knight_kit"]
  var scroll := panel.rows.get_parent() as ScrollContainer
  scroll.ensure_control_visible(button)
  for frame in range(3):await process_frame
  check(root.get_visible_rect().encloses(panel.get_global_rect()) and scroll.get_global_rect().encloses(button.get_global_rect()),"new kit remains reachable in viewport")
  if scale_value == 1.5:await click(button.get_global_rect().get_center())
  else:await click(panel.cancel_button.get_global_rect().get_center())
 settings.apply_settings(original,false)
 world.enable_controls = false
 controller.set_physics_process(false)
func select_rack(scene:Node3D,rack:WeaponRack) -> void:
 if DisplayServer.get_name() == "headless":
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),world.get_command_target_revision(RACK),{"key":KEY})).accepted == 1,"ordinary built-rack command pins actual revision")
  return
 var player := scene.get_node("PlayerController") as PlayerController
 world.enable_controls = true
 player.set_physics_process(true)
 player.set_mode(PlayerController.Mode.SELECT)
 var tool := player.get_node("RackLoadoutTool")
 var settings := root.get_node("SettingsManager")
 var original:Dictionary = settings.get_settings()
 for scale_value in [0.75,1.0,1.25,1.5]:
  var values := original.duplicate(true)
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK and tool.open_for(rack),"normal built-rack inspector opens at each scale")
  var index:int = tool._keys.find(KEY)
  check(tool.choices.item_count == 3 and index >= 0,"real default menu offers knight and new paid melee class")
  tool.choices.select(index)
  tool.choices.item_selected.emit(index)
  for frame in range(3):await process_frame
  check(tool.requirements.text.to_lower().contains("tarcza") and tool.requirements.text.to_lower().contains("hełm") and not tool.apply.disabled,"real inspector shows all required products")
  check(root.get_visible_rect().encloses(tool.panel.get_global_rect()),"scaled rack panel fits viewport")
  if scale_value == 1.5:
   await click(tool.apply.get_global_rect().get_center())
   await physics_frame
   await process_frame
  else:tool._cancel()
 settings.apply_settings(original,false)
 world.enable_controls = false
 player.set_physics_process(false)
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 for z in [4,6,12,14]:
  for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,z),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 for cell:Vector3i in [Vector3i(4,0,3),Vector3i(5,0,3),Vector3i(6,0,3)]:check(Fixture.extra_worker(world,cell,true) != null,"real additional civilian joins paid production")
 freeze_workers(true)
 for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
 var raw_ids:Array[int] = []
 for pair:Array in [[2,6],[6,1],[3,70],[214,14]]:
  for index in range(pair[1]):
   var body := world.deposit_resource(pair[0] as C.BlockType)
   check(body != null,"raw physical input fits an ordinary pallet")
   if body != null:raw_ids.append(body.resource_id)
 check(raw_ids.size() == 91 and stocked(215) == 0 and stocked(7) == 0 and stocked(219) == 0 and stocked(220) == 0 and stocked(221) == 0,"only91raw materials fund stations, three-item kit and Cog")
 for pair:Array in [[OVEN,202],[TABLE,203],[RACK,12]]:
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,pair[0],{"block":pair[1],"rotation":0})).accepted == 1,"ordinary blueprint plans paid station")
 freeze_workers(false)
 var heat_started := await until(func():return not partial_heat().is_empty(),180.0)
 check(heat_started,"missing anvil construction ingot creates actual furnace dependency")
 if not heat_started:printerr("ANVIL BUILD HEAT TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var blueprint_heat := world.serialize()
 check(Validator.validate(blueprint_heat) == OK and world.deserialize(blueprint_heat) == OK,"partly burned construction dependency survives Load without adding fuel")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(OVEN) == 202 and world.get_voxel_material(TABLE) == 203 and world.get_voxel_material(RACK) == 12,180.0)
 check(built,"native builders smelt and pay processed iron for actual Anvil")
 if not built:printerr("ANVIL BUILD TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 check(world.get_block_state(OVEN).materials == [2,2,2,2] and world.get_block_state(TABLE).materials == [2,2,215] and world.get_block_state(RACK).materials == [6],"actual construction receipts include one real smelted iron")
 check(unconsumed_material_count(2) == 0 and unconsumed_material_count(6) == 0 and unconsumed_material_count(3) == 60 and unconsumed_material_count(214) == 12,"remaining physical raw inputs, including actual sword-supply cargo, exactly fund six further ingots")
 for cell:Vector3i in [OVEN,TABLE]:world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,cell,{"mode":0,"limit":1,"active":false}))
 await queue_kit(scene)
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,TABLE,{"batches":1,"recipe_key":"anvil.cog"})).accepted == 1,"Cog is a separate paid work6 job")
 var rack := world.get_rack_at(RACK)
 await select_rack(scene,rack)
 check(rack.loadout_key == KEY and not rack.has_equipment(),"choosing complete knight gives no free gear")
 freeze_workers(false)
 var gear_heat := await until(func():return not partial_heat().is_empty(),180.0)
 check(gear_heat,"gear demand smelts its own raw ore and fuel")
 if not gear_heat:printerr("ANVIL GEAR HEAT TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var mid := world.serialize()
 check(Validator.validate(mid) == OK and world.deserialize(mid) == OK,"manual gear dependency preserves already paid heat through Load")
 freeze_workers(false)
 var supplied := await until(func():var value := world.get_rack_at(RACK);return value != null and value.has_equipment() and stocked(221) == 1,300.0)
 check(supplied,"seven actual smelts and four paid Anvil recipes supply full kit plus Cog")
 if not supplied:printerr("ANVIL SUPPLY TRACE ",world.get_task_manager().tasks," debris ",world.serialize().debris);scene.free();quit(1);return
 freeze_workers(true)
 rack = world.get_rack_at(RACK)
 var manifest := rack.get_equipment_loadout()
 var gear_ids:Array[int] = []
 for row:Dictionary in manifest.items:gear_ids.append(row.resource_id)
 check(manifest.key == KEY and manifest.items.map(func(row:Dictionary):return row.item) == ["sword","shield","helmet"] and gear_ids.size() == 3 and gear_ids.all(func(id:int):return id not in raw_ids),"three separately produced equipment IDs belong to complete knight rack")
 var ready := world.serialize()
 check(Validator.validate(ready) == OK and ready.debris.all(func(row:Dictionary):return row.resource_id not in raw_ids) and stocked(215) == 0 and stocked(7) == 0 and stocked(219) == 0 and stocked(220) == 0,"all91raw materials and all intermediate ingots are paid exactly once")
 check(world.deserialize(ready) == OK,"ready three-item kit survives checkpoint")
 rack = world.get_rack_at(RACK)
 var worker := world.get_workers()[0] as WorkerAI
 var actor_id := world.existing_entity_id(worker)
 var base_health := worker.max_health
 worker.autonomy_enabled = true
 check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"ordinary rearm reserves full produced kit for civilian")
 var equipped := await until(func():return worker.role == WorkerAI.Role.KNIGHT)
 check(equipped and worker.get_equipment_loadout().key == KEY and worker.get_equipment_loadout().items.map(func(row:Dictionary):return row.resource_id) == gear_ids,"actual arrival equips all three paid items")
 if not equipped:scene.free();quit(1);return
 freeze_workers(true)
 check(worker.max_health == base_health and Equipment.health_bonus_for(worker.get_equipment_loadout()) == 0,"no unmeasured HP or armor is invented")
 check(preload("res://scripts/ui/first_game_help.gd").worker_reason(worker).contains("wyposażenie"),"ordinary worker hint describes return of the complete paid kit")
 check(worker.get_node("WornHead").visible and worker.get_node("Shield").visible,"owned helmet and shield appear on ordinary knight rig")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[actor_id],worker.current_cell)).accepted == 1,"complete knight accepts ordinary defense order")
 var equipped_save := world.serialize()
 var row_index:int = equipped_save.workers.find_custom(func(row:Dictionary):return row.entity_id == actor_id)
 var bad := equipped_save.duplicate(true)
 bad.workers[row_index].equipment_loadout.items.pop_back()
 check(world.deserialize(bad) != OK and is_instance_valid(worker),"missing paid helmet rejects checkpoint before teardown")
 check(world.deserialize(equipped_save) == OK,"equipped complete knight restores exact item manifest")
 worker = world.resolve_entity(actor_id)
 worker.set_physics_process(false)
 var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
 var contact := Vector3i(-1,-1,-1)
 for direction:Vector3i in VoxelPathfinder.CARDINAL:
  if nav.can_step(worker.current_cell,worker.current_cell+direction):contact = worker.current_cell+direction;break
 check(contact.x >= 0,"paid knight has adjacent supported combat cell")
 world.get_enemy_spawner().spawn_cell = contact
 var enemy := world.get_enemy_spawner().spawn_enemy()
 enemy.set_physics_process(false)
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[actor_id],Vector3i.ZERO,world.get_entity_id(enemy))).accepted == 1,"normal attack accepts physically equipped knight")
 worker._knight_target = weakref(enemy)
 var before_hp := enemy.health
 worker._tick_knight(worker.knight_attack_seconds)
 check(enemy.health == before_hp-worker.knight_damage,"existing melee executor makes actual paid contact")
 if DisplayServer.get_name() != "headless":
  root.size = Vector2i(1280,720)
  var selected:Array[WorkerAI] = [worker]
  scene.get_node("PlayerController").set_selected_workers(selected)
  var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
  scene.get_node("CameraBase").set_process(false)
  camera.global_position = worker.global_position+Vector3(4,5,6)
  camera.look_at(worker.global_position)
  for frame in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/anvil-production.png") == OK,"captures native paid knight and Anvil chain")
 check(world.deserialize(equipped_save) == OK,"restore full paid kit for ordinary return")
 worker = world.resolve_entity(actor_id)
 world.get_debris_pool().activations_per_frame = 0
 check(worker.command_return_work() and worker.role == WorkerAI.Role.CIVILIAN,"ordinary return drops all three original equipment items")
 var returned := world.serialize()
 check(gear_ids.all(func(id:int):return returned.debris.filter(func(row:Dictionary):return row.resource_id == id).size() == 1) and stocked(221) == 1,"return preserves all original equipment IDs and stored Cog")
 check(worker.command_return_work() and world.serialize().debris.size() == returned.debris.size(),"repeated return adds no items")
 check(world.deserialize(equipped_save) == OK,"restore full kit for real death")
 worker = world.resolve_entity(actor_id)
 world.get_debris_pool().activations_per_frame = 0
 worker.take_damage(100000.0)
 var dead := world.serialize()
 check(not worker.is_alive() and gear_ids.all(func(id:int):return dead.debris.filter(func(row:Dictionary):return row.resource_id == id).size() == 1),"death queues three original gear IDs under exhausted activation budget")
 check(Validator.validate(dead) == OK and world.deserialize(dead) == OK,"death and entire paid chain replay without duplication")
 scene.free()
 print("%s: normal Anvil production (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
