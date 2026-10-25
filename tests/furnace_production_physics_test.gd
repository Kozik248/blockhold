extends "res://tests/fiber_production_physics_test.gd"
const Heat = preload("res://scripts/economy/heat_process.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
var manual_strokes := 0
func stroke() -> void:manual_strokes += 1
func install_counter() -> void:
 for worker:WorkerAI in world.get_workers():
  if not worker._feedback.work_stroke.is_connected(stroke):worker._feedback.work_stroke.connect(stroke)
func active_heat() -> Dictionary:
 for task:Dictionary in world.get_task_manager().tasks:
  if task.has("heat_state") and task.heat_state.burning_fuel_id > 0 and task.heat_state.burn_elapsed > 0.1:return task
 return {}
func queue_furnace(scene:Node3D,station:Vector3i) -> void:
 if DisplayServer.get_name() == "headless":
  for key:String in ["furnace.iron_ingot","furnace.glass_ingot"]:
   check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station,{"batches":1,"recipe_key":key})).accepted == 1,"normal command selects physical heat product")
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
  check(settings.apply_settings(values,false) == OK and panel.open_for(world,station,1,0),"normal furnace chooser opens at each UI scale")
  for frame in range(3):await process_frame
  check(panel.recipe_buttons.size() == 2 and panel.recipe_buttons.values().all(func(button:Button):return button.text.contains("Ciepło") and button.text.contains("s") and not button.text.contains("Praca")),"both actual furnace buttons show heat rather than manual work")
  if scale_value == 1.0:
   await click(panel.recipe_buttons["furnace.iron_ingot"].get_global_rect().get_center())
   check(panel.open_for(world,station,1,0),"second heat product chooser reopens")
   for frame in range(3):await process_frame
   await click(panel.recipe_buttons["furnace.glass_ingot"].get_global_rect().get_center())
  panel.hide()
 settings.apply_settings(original,false)
 world.enable_controls = false
 controller.set_physics_process(false)
func run() -> void:
 var scene := Fixture.create(self,true)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 for z in range(1,17):
  for x in range(1,17):
   for y in range(1,5):Fixture.set_cell(world,Vector3i(x,y,z),C.BlockType.DIRT)
 world.base_cell.y = 4
 world.get_home_crystal().cell = world.base_cell
 world.get_home_crystal().reset_crystal(true)
 for worker:WorkerAI in world.get_workers():worker.reset_to(Vector3i(3,4,3))
 for z in [12,14]:
  for x in [2,4,6,8,10,12,14]:world._register_block(Vector3i(x,4,z),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 world._spawn_fuel_outcrops()
 var fuel: Array[Vector3i] = []
 for index in range(world.voxels.size()):
  if world.voxels[index] == C.BlockType.FUEL_CRYSTAL:fuel.append(preload("res://scripts/world/structural_integrity_manager.gd").cell_of(index))
 check(fuel.size() >= 7,"normal new-world fuel generator provides mineable source")
 if fuel.size() < 7:scene.free();quit(1);return
 var raw_cells:Array[Vector3i] = []
 for z in range(5,11):
  for x in range(2,13):
   var cell := Vector3i(x,5,z)
   if raw_cells.size() >= 24 or world.get_voxel_material(cell) != C.BlockType.AIR or world.get_voxel_material(cell-Vector3i.UP) != C.BlockType.DIRT:continue
   Fixture.set_cell(world,cell,C.BlockType.STONE if raw_cells.size() < 14 else C.BlockType.ORE)
   raw_cells.append(cell)
 check(raw_cells.size() == 24,"fourteen stone and ten ore blocks exist as unmined natural sources")
 Fixture.sync(world)
 for cell:Vector3i in [Vector3i(4,4,3),Vector3i(5,4,3)]:check(Fixture.extra_worker(world,cell,true) != null,"native mining/hauling helper joins")
 freeze_workers(true)
 for worker:WorkerAI in world.get_workers():worker.move_speed = 9.0
 var untouched:int = world.voxels.count(C.BlockType.FUEL_CRYSTAL)-7
 for cell:Vector3i in raw_cells+fuel.slice(0,7):
  check(world.execute_game_command(world.make_world_command(Cmd.Kind.MINE,cell)).accepted == 1,"ordinary mining order targets a real raw voxel")
 for marker:TaskMarker3D in world.get_task_markers():
  check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_MARKER_STAFFING,[],Vector3i.ZERO,world.get_entity_id(marker),marker.revision,{"count":1,"priority":3})).accepted == 1,"ordinary Auto staffing assigns a real miner to each source flag")
 freeze_workers(false)
 var mined := await until(func():return stocked(2) == 14 and stocked(3) == 10 and stocked(214) == 7,150.0)
 check(mined,"real Jolt workers mine and haul all fourteen stones, ten ore and seven fuel crystals")
 if not mined:printerr("FURNACE MINING TRACE ",world.get_task_manager().tasks," snapshot=",world.serialize().debris," actors=",world.serialize().workers," markers=",world.get_task_markers());scene.free();quit(1);return
 freeze_workers(true)
 var inputs:Dictionary = world.serialize()
 var input_ids:Array[int] = []
 for row:Dictionary in inputs.debris:input_ids.append(row.resource_id)
 check(input_ids.size() == 31 and Validator.validate(inputs) == OK,"all thirty-one actual raw IDs are stored before construction")
 var station:Vector3i = raw_cells[0]
 check(world.execute_game_command(world.make_world_command(Cmd.Kind.BLUEPRINT,station,{"block":202,"rotation":0})).accepted == 1,"ordinary blueprint plans the new furnace")
 freeze_workers(false)
 var built := await until(func():return world.get_voxel_material(station) == C.BlockType.FURNACE)
 check(built,"native builder delivers and consumes four actual mined stones")
 if not built:scene.free();quit(1);return
 freeze_workers(true)
 check(world.get_block_state(station).materials == [2,2,2,2] and stocked(2) == 10,"furnace records exact paid construction receipt")
 world.execute_game_command(world.make_world_command(Cmd.Kind.SET_PRODUCTION_POLICY,station,{"mode":0,"limit":1,"active":false}))
 await queue_furnace(scene,station)
 var queued := world.serialize()
 check(queued.task_intents.size() == 2 and queued.task_intents.all(func(row:Dictionary):return row.version == 4 and row.work_seconds == 0.0),"both normal products use durable heat intents")
 check(world.deserialize(queued) == OK,"queued new furnace products survive ordinary Load")
 install_counter()
 freeze_workers(false)
 var started := await until(func():return not active_heat().is_empty())
 check(started,"delivered real fuel starts a paid partial heat unit")
 if not started:scene.free();quit(1);return
 freeze_workers(true)
 var task := active_heat()
 var receipt:Dictionary = task.heat_state.duplicate(true)
 var saved := world.serialize()
 check(Validator.validate(saved) == OK and saved.debris.all(func(row:Dictionary):return row.resource_id not in receipt.spent_fuel_ids),"already charged fuel never reappears in refundable snapshot")
 check(world.deserialize(saved) == OK and world.serialize().task_intents.any(func(row:Dictionary):return row.get("heat_state",{}) == receipt),"partial timer and paid fuel identities survive normal Load")
 install_counter()
 freeze_workers(false)
 var done := await until(func():return stocked(215) == 1 and stocked(216) == 1,150.0)
 check(done,"normal furnace stores exactly one iron ingot and one glass ingot")
 var final := world.serialize()
 check(done and stocked(2) == 0 and stocked(3) == 0 and stocked(214) == 0,"four building stones plus twenty cold inputs and seven fuels are paid")
 check(final.debris.size() == 2 and final.debris.all(func(row:Dictionary):return row.resource_id not in input_ids) and final.task_intents.is_empty(),"two new physical product identities replace all thirty-one original inputs")
 check(manual_strokes == 0,"heat processing never emits a manual hammer contact stroke")
 check(world.voxels.count(C.BlockType.FUEL_CRYSTAL) == untouched,"unused source fuel remains finite and unchanged across Load")
 check(Validator.validate(final) == OK and world.deserialize(final) == OK and stocked(215) == 1 and stocked(216) == 1,"completed products and paid furnace load exactly once")
 check(world.get_workers().all(func(worker:WorkerAI):return worker.role == WorkerRole.CIVILIAN) and E.material_for_key("arrow") == 0,"new ingots do not grant a class or invent ammunition")
 if DisplayServer.get_name() != "headless":
  scene.get_node("CameraBase").set_view(world.to_global(Vector3(station)),40,-55,26,true)
  for frame in range(3):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/furnace-production.png") == OK,"captures actual original furnace and stored ingots")
 if not done:printerr("FURNACE FINISH TRACE ",world.get_task_manager().tasks)
 scene.free()
 print("%s: normal furnace physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
