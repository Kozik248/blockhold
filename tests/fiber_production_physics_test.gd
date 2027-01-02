extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const STATION := Vector3i(8,1,9)
var checks := 0
var failures := 0
var world: VoxelWorldManager
func _initialize() -> void:
 Engine.physics_ticks_per_second = 240
 Engine.time_scale = 4.0
 call_deferred("run")
func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL: "+message)
func until(condition: Callable, seconds: float = 100.0) -> bool:
 # Physics ticks, not wall time: a busy computer gets the same budget, it only takes longer.
 var last_tick := Engine.get_physics_frames()+ceili(seconds*Engine.physics_ticks_per_second)
 while not condition.call() and Engine.get_physics_frames() < last_tick:
  await physics_frame
  await process_frame
 return bool(condition.call())
func stocked(material: int) -> int:
 # The same physical stock that a save lists as `stored`. Waits ask on every frame, so never build a whole save here.
 return world.get_warehouse().material_count(material as C.BlockType)
func live_progress(recipe_prefix: String) -> int:
 # Earned work units of running orders, the same numbers that a save writes into task_intents.
 var total := 0
 for task: Dictionary in world.get_task_manager().tasks:
  if task.has("intent_id") and not task.get("consumed",false) and str(task.get("recipe_key","")).begins_with(recipe_prefix): total += int(task.get("work_units",0))
 return total
func freeze_workers(value: bool) -> void:
 for worker: WorkerAI in world.get_workers(): worker.autonomy_enabled = not value
func click(point: Vector2) -> void:
 var motion := InputEventMouseMotion.new()
 motion.position = point
 motion.global_position = point
 root.push_input(motion,true)
 await process_frame
 for pressed in [true,false]:
  var event := InputEventMouseButton.new()
  event.button_index = MOUSE_BUTTON_LEFT
  event.position = point
  event.global_position = point
  event.pressed = pressed
  root.push_input(event,true)
  await process_frame
 for frame in range(3): await process_frame
func queue_products(scene: Node3D) -> void:
 if DisplayServer.get_name() == "headless":
  for key: String in ["loom.fabric","loom.rope"]:
   check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"recipe_key":key})).accepted == 1,"normal command orders one real product "+key)
  return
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
  check(settings.apply_settings(values,false) == OK,"native Loom UI scale applies")
  check(panel.open_for(world,STATION,1,0),"normal Loom chooser opens")
  for frame in range(3): await process_frame
  check(panel.recipe_buttons.size() == 2,"both shipped products are visible")
  for key: String in ["loom.fabric","loom.rope"]:
   var rect: Rect2 = panel.recipe_buttons[key].get_global_rect()
   check(root.get_visible_rect().encloses(rect) and rect.size.y > 0,"real product button fits viewport "+key)
  if scale_value < 1.5:
   await click(panel.cancel_button.get_global_rect().get_center())
   check(not panel.visible and world.serialize().task_intents.is_empty(),"real cancel click makes no production order")
  else:
   await click(panel.recipe_buttons["loom.fabric"].get_global_rect().get_center())
   check(not panel.visible and world.serialize().task_intents.size() == 1,"real fabric click creates one physical batch")
 check(panel.open_for(world,STATION,1,0),"chooser reopens for rope")
 for frame in range(3): await process_frame
 await click(panel.recipe_buttons["loom.rope"].get_global_rect().get_center())
 check(not panel.visible and world.serialize().task_intents.size() == 2,"real rope click creates second different batch")
 settings.apply_settings(original,false)
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 for x in [2,4,6,8,10,12,14]: world._register_block(Vector3i(x,0,12),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 for index in range(3): Fixture.extra_worker(world,Vector3i(4+index,0,3),true)
 freeze_workers(true)
 for worker: WorkerAI in world.get_workers(): worker.move_speed = 7.0
 var planks: Array[int] = []
 for index in range(2):
  var body := world.deposit_resource(C.BlockType.WOOD_PLANK,Vector3i(2,0,12))
  check(body != null,"real startup plank for paid construction")
  if body != null: planks.append(body.resource_id)
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,STATION,{"block":C.BlockType.LOOM,"rotation":0})).accepted == 1,"ordinary blueprint command plans real Loom")
 freeze_workers(false)
 var built := await until(func(): return world.get_voxel_material(STATION) == C.BlockType.LOOM)
 check(built,"native workers physically deliver two planks and build Loom")
 if not built:
  printerr("FIBER TRACE BUILD: ",world.get_task_manager().tasks)
  scene.free();quit(1);return
 freeze_workers(true)
 check(world.is_crafting_station(STATION),"completed normal Loom is actionable station")
 check(world.get_block_state(STATION).materials == [C.BlockType.WOOD_PLANK,C.BlockType.WOOD_PLANK],"Loom records both actual paid materials")
 world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,STATION,{"mode":0,"limit":1,"active":false}))
 var plant_ids: Array[int] = []
 for index in range(10):
  var plant := world.spawn_tree(Vector3i(3+(index%5)*2,0,5+(index/5)*2),"fiber_plant")
  check(plant != null and plant.harvest_count() == 2,"native two-drop plant spawns")
  if plant != null: plant_ids.append(world.existing_entity_id(plant))
 var legacy := world.spawn_tree(Vector3i(14,0,8))
 check(legacy != null and legacy.harvest_count() == 3 and not legacy.serialize().has("harvest_kind"),"legacy tree remains three-log and keeps historical record shape")
 var saved := world.serialize()
 check(Validator.validate(saved) == OK and saved.trees.filter(func(row: Dictionary): return row.get("harvest_kind","") == "fiber_plant").size() == 10,"all ten plants carry explicit saved species")
 var worker_id: int = world.existing_entity_id(world.get_workers()[0])
 for bad_kind: Variant in ["unknown",0,true,null]:
  var bad := saved.duplicate(true)
  bad.trees[0].harvest_kind = bad_kind
  check(world.deserialize(bad) != OK and world.existing_entity_id(world.get_workers()[0]) == worker_id,"bad harvest kind rejects before teardown")
 check(world.deserialize(saved) == OK,"normal Save/Load restores paid Loom and unharvested plants")
 freeze_workers(true)
 for id: int in plant_ids:
  var plant := world.resolve_entity(id) as TreeEntity
  check(plant != null and plant.harvest_kind == "fiber_plant" and world.request_chop(plant),"restored original plant accepts ordinary harvest order")
 freeze_workers(false)
 var harvested := await until(func(): return stocked(208) == 20)
 check(harvested,"native harvest, pickup and haul store exactly twenty physical fibers")
 freeze_workers(true)
 if not harvested:
  printerr("FIBER TRACE HARVEST: ",world.get_task_manager().tasks," stock=",stocked(208))
  scene.free();quit(1);return
 var inputs: Array[int] = []
 for record: Dictionary in world.serialize().debris:
  if record.material_id == 208: inputs.append(record.resource_id)
 check(inputs.size() == 20 and world.get_trees().all(func(value: TreeEntity): return value.harvest_kind == "tree"),"ten removed plants created exactly twenty distinct physical inputs")
 var unique: Dictionary = {}
 for id: int in inputs: unique[id] = true
 check(unique.size() == 20,"no duplicated fiber identities")
 await queue_products(scene)
 if world.serialize().task_intents.size() != 2:
  printerr("FIBER UI TRACE: queued controller commands=",scene.get_node("PlayerController")._clicks)
  scene.free();quit(1);return
 check(world.serialize().task_intents.size() == 2 and world.serialize().task_intents.all(func(row: Dictionary): return row.version == 3 and row.work_units == 0),"both products use durable work-unit intents")
 freeze_workers(false)
 var working := await until(func(): return world.get_workers().any(func(value: WorkerAI): return value.state == WorkerAI.State.WORKING and value.current_task.get("recipe_key","") in ["loom.fabric","loom.rope"] and value._craft_work_units >= 1 and value._craft_work_units < 10))
 check(working,"real deliveries lead to animation contact work units")
 if working:
  var progress := world.serialize()
  var units := 0
  for intent: Dictionary in progress.task_intents: units += int(intent.get("work_units",0))
  check(units > 0 and units < 20,"snapshot records actual incomplete work contacts")
  check(world.deserialize(progress) == OK,"mid-production Save/Load preserves both physical jobs")
  var restored_units := 0
  for intent: Dictionary in world.serialize().task_intents: restored_units += int(intent.get("work_units",0))
  check(restored_units == units,"load never resets or duplicates completed work units")
 freeze_workers(false)
 var completed := await until(func(): return stocked(209) == 1 and stocked(210) == 1)
 check(completed and stocked(208) == 0,"two native Loom batches consume twenty fibers into one rope and one fabric")
 var final := world.serialize()
 check(Validator.validate(final) == OK,"full normal chain validates")
 check(final.debris.all(func(row: Dictionary): return row.resource_id not in inputs),"consumed input identities never survive as duplicate products")
 var products: Array[int] = []
 for record: Dictionary in final.debris:
  if record.material_id in [209,210]: products.append(record.resource_id)
 check(products.size() == 2 and products[0] != products[1],"two products own independent real resource IDs")
 check(world.deserialize(final) == OK and stocked(209) == 1 and stocked(210) == 1,"completed products survive normal Load without refilling plants")
 if DisplayServer.get_name() != "headless":
  var view := scene.get_node("CameraBase")
  view.set_process(false)
  view.set_view(Vector3(8,1,8),40,-57.5,22,true)
  world.spawn_tree(Vector3i(6,0,8),"fiber_plant")
  world.spawn_tree(Vector3i(6,0,10),"fiber_plant")
  for frame in range(3): await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/fiber-production.png") == OK,"native Loom and original plant capture")
 if not completed: printerr("FIBER TRACE PRODUCTION: ",world.get_task_manager().tasks)
 scene.free()
 print("%s: normal fiber production physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
