extends "res://tests/fiber_production_physics_test.gd"
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const Heat = preload("res://scripts/economy/heat_process.gd")
const OVEN := Vector3i(6,1,8)
const TABLE := Vector3i(8,1,8)
const RACK := Vector3i(10,1,8)
const KEY := "halberdier.poleaxe"
func partial_heat() -> Dictionary:
 for task:Dictionary in world.get_task_manager().tasks:
  if task.get("recipe_key","") == "furnace.iron_ingot" and task.has("heat_state") and task.heat_state.burning_fuel_id > 0 and task.heat_state.burn_elapsed > 0.1:return task
 return {}
func queue_kit(scene:Node3D) -> void:
 if DisplayServer.get_name() == "headless":
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,TABLE,{"batches":1,"bundle_key":"workbench.halberdier_kit"})).accepted == 2,"normal kit command queues two real gear jobs")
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
  check(panel.recipe_buttons.size() == 5 and panel.bundle_buttons.size() == 2,"old Archer products remain beside two paid melee items")
  var button:Button = panel.bundle_buttons["workbench.halberdier_kit"]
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
  check(tool.requirements.text.to_lower().contains("halabarda") and tool.requirements.text.to_lower().contains("kapalin") and not tool.apply.disabled,"real inspector shows both required products")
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
 for z in [12,14]:
  for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,0,z),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 for cell:Vector3i in [Vector3i(4,0,3),Vector3i(5,0,3)]:check(Fixture.extra_worker(world,cell,true) != null,"real helper joins production and construction")
 freeze_workers(true)
 for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
 var raw_ids:Array[int] = []
 for pair:Array in [[2,4],[6,4],[3,10],[214,2]]:
  for i in range(pair[1]):
   var body := world.deposit_resource(pair[0] as C.BlockType)
   check(body != null,"normal raw ingredient funds complete chain")
   if body != null:raw_ids.append(body.resource_id)
 check(raw_ids.size() == 20 and stocked(215) == 0 and stocked(217) == 0 and stocked(218) == 0,"no ingot or equipment is injected into the paid chain")
 for pair:Array in [[OVEN,202],[TABLE,201],[RACK,12]]:
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,pair[0],{"block":pair[1],"rotation":0})).accepted == 1,"ordinary blueprint plans required paid structure")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(OVEN) == 202 and world.get_voxel_material(TABLE) == 201 and world.get_voxel_material(RACK) == 12,120.0)
 check(built,"native builders pay for furnace, workbench and rack")
 if not built:printerr("GEAR BUILD TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 check(world.get_block_state(OVEN).materials == [2,2,2,2] and world.get_block_state(TABLE).materials == [6,6] and world.get_block_state(RACK).materials == [6],"all three actual construction receipts retain exact paid materials")
 check(stocked(2) == 0 and stocked(6) == 1 and stocked(3) == 10 and stocked(214) == 2,"only one gear plank and furnace inputs remain")
 for cell:Vector3i in [OVEN,TABLE]:world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,cell,{"mode":0,"limit":1,"active":false}))
 await queue_kit(scene)
 var rack := world.get_rack_at(RACK)
 check(rack != null,"built rack exists before loadout selection")
 await select_rack(scene,rack)
 check(rack.loadout_key == KEY,"normal rack selection pins actual two-item melee loadout")
 check(not rack.has_equipment(),"choosing a class grants no free item")
 freeze_workers(false)
 var heated := await until(func():return not partial_heat().is_empty(),120.0)
 check(heated,"ordinary dependency planner smelts raw ore and paid fuel for missing cap ingot")
 if not heated:printerr("GEAR HEAT TRACE ",world.get_task_manager().tasks);scene.free();quit(1);return
 freeze_workers(true)
 var heat:Dictionary = partial_heat().heat_state.duplicate(true)
 var mid := world.serialize()
 check(Validator.validate(mid) == OK and mid.debris.all(func(row:Dictionary):return row.resource_id not in heat.spent_fuel_ids),"entire gear chain snapshots one owner for already burnt fuel")
 check(world.deserialize(mid) == OK,"normal Load resumes intermediate physical gear dependencies")
 freeze_workers(false)
 var supplied := await until(func():var value := world.get_rack_at(RACK);return value != null and value.has_equipment(),150.0)
 check(supplied,"furnace plus two actual work10 recipes supply both physical items to paid rack")
 if not supplied:printerr("GEAR SUPPLY TRACE ",world.get_task_manager().tasks," resources=",world.serialize().debris);scene.free();quit(1);return
 freeze_workers(true)
 rack = world.get_rack_at(RACK)
 var manifest := rack.get_equipment_loadout()
 var gear_ids:Array[int] = []
 for row:Dictionary in manifest.items:gear_ids.append(row.resource_id)
 check(manifest.key == KEY and manifest.items.map(func(row:Dictionary):return row.item) == ["poleaxe","kettle_hat"] and gear_ids.size() == 2 and gear_ids[0] != gear_ids[1] and gear_ids.all(func(id:int):return id not in raw_ids),"two separately produced gear IDs belong to rack")
 var ready := world.serialize()
 check(Validator.validate(ready) == OK and ready.debris.all(func(row:Dictionary):return row.resource_id not in raw_ids) and stocked(215) == 0 and stocked(217) == 0 and stocked(218) == 0,"all twenty raw inputs and intermediate ingot are paid without extra gear")
 check(world.deserialize(ready) == OK,"ready paid kit survives checkpoint")
 rack = world.get_rack_at(RACK)
 var worker := world.get_workers()[0] as WorkerAI
 var actor_id := world.existing_entity_id(worker)
 var base_health := worker.max_health
 worker.autonomy_enabled = true
 check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"ordinary rearm reserves kit for actual civilian")
 var equipped := await until(func():return worker.role == WorkerAI.Role.HALBERDIER)
 check(equipped and worker.get_equipment_loadout().items.map(func(row:Dictionary):return row.resource_id) == gear_ids,"physical arrival transfers both produced IDs to the default melee class")
 if not equipped:scene.free();quit(1);return
 freeze_workers(true)
 check(worker.max_health == base_health and Equipment.health_bonus_for(worker.get_equipment_loadout()) == 0,"gear adds no invented reference HP or armor value")
 check(worker.get_node("WornHead").visible and not worker.get_node("Shield").visible and worker.get_node("Sword").mesh is ArrayMesh,"owned cap and authored polearm appear on existing rig")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[actor_id],worker.current_cell)).accepted == 1,"paid new class accepts shared military orders")
 var equipped_save := world.serialize()
 var index:int = equipped_save.workers.find_custom(func(row:Dictionary):return row.entity_id == actor_id)
 var bad := equipped_save.duplicate(true)
 bad.workers[index].equipment_loadout.items.pop_back()
 check(world.deserialize(bad) != OK and is_instance_valid(worker),"missing actual cap rejects before teardown")
 check(world.deserialize(equipped_save) == OK,"equipped normal class restores all item identities")
 worker = world.resolve_entity(actor_id)
 check(worker.role == WorkerAI.Role.HALBERDIER and worker.get_equipment_loadout().items.map(func(row:Dictionary):return row.resource_id) == gear_ids,"restored role retains exact produced loadout")
 worker.set_physics_process(false)
 var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
 var contact := Vector3i(-1,-1,-1)
 for direction:Vector3i in VoxelPathfinder.CARDINAL:
  if nav.can_step(worker.current_cell,worker.current_cell+direction):contact = worker.current_cell+direction;break
 check(contact.x >= 0,"paid soldier has adjacent combat support")
 world.get_enemy_spawner().spawn_cell = contact
 var enemy := world.get_enemy_spawner().spawn_enemy()
 enemy.set_physics_process(false)
 check(enemy._is_knight(worker),"ordinary hostile scan recognizes paid non-knight melee class")
 check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[actor_id],Vector3i.ZERO,world.get_entity_id(enemy))).accepted == 1,"ordinary attack order accepts produced class")
 worker._knight_target = weakref(enemy)
 var enemy_hp := enemy.health
 worker._tick_knight(worker.knight_attack_seconds)
 check(enemy.health == enemy_hp-worker.knight_damage,"existing authored melee executor makes actual contact")
 if DisplayServer.get_name() != "headless":
  root.size = Vector2i(1280,720)
  var controller := scene.get_node("PlayerController") as PlayerController
  var selected:Array[WorkerAI] = [worker]
  controller.set_selected_workers(selected)
  var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
  scene.get_node("CameraBase").set_process(false)
  camera.global_position = worker.global_position+Vector3(4,5,6)
  camera.look_at(worker.global_position)
  for frame in range(4):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/halberdier-production.png") == OK,"captures real paid gear, default class and inspector")
 check(world.deserialize(equipped_save) == OK,"restore produced class for actual return")
 worker = world.resolve_entity(actor_id)
 world.get_debris_pool().activations_per_frame = 0
 check(worker.command_return_work() and worker.role == WorkerAI.Role.CIVILIAN,"normal return releases whole produced kit")
 var returned := world.serialize()
 check(gear_ids.all(func(id:int):return returned.debris.filter(func(row:Dictionary):return row.resource_id == id).size() == 1),"return queues each original gear ID exactly once")
 check(worker.command_return_work() and world.serialize().debris.size() == returned.debris.size(),"repeated return creates no extra equipment")
 check(world.deserialize(equipped_save) == OK,"restore produced class for real death")
 worker = world.resolve_entity(actor_id)
 world.get_debris_pool().activations_per_frame = 0
 worker.take_damage(100000.0)
 var dead := world.serialize()
 check(not worker.is_alive() and gear_ids.all(func(id:int):return dead.debris.filter(func(row:Dictionary):return row.resource_id == id).size() == 1),"death releases each produced ID once under exhausted activation budget")
 check(Validator.validate(dead) == OK and world.deserialize(dead) == OK,"death and original physical equipment replay without duplication")
 scene.free()
 print("%s: normal halberdier production (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
