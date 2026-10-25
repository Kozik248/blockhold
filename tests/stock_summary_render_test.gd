extends "res://tests/compact_unit_hud_render_test.gd"
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
func run() -> void:
 var scene := Fixture.create(self)
 current_scene = scene
 var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
 world.enable_controls = true
 var controller := scene.get_node("PlayerController") as PlayerController
 controller.set_physics_process(false)
 var worker := world.get_workers()[0] as WorkerAI
 var hud := scene.get_node("MainHUD") as MainHUD
 var info := scene.get_node("HUD/Panel") as Control
 var label := scene.get_node("HUD/Panel/Text/TaskCounts") as Label
 var settings := root.get_node("SettingsManager")
 var original: Dictionary = settings.get_settings()
 var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE))
 var long_name := "Dodatkowy bardzo długi materiał do sprawdzania pełnej podpowiedzi".left(64)
 data.resources.append({"key":"stock_probe","name":long_name,"legacy_id":32,"aliases":[32],"stack_group":data.resources.size(),"kind":"raw","collider_size":[0.2,0.2,0.2]})
 check(E.load_data(data),"dynamic registered resource installs without changing shipped data")
 var materials: Array[int] = [208,209,210,211,212,213,32]
 var stored_ids: Array[int] = []
 for index in range(materials.size()):
  var cell := Vector3i(2+index*2,0,12)
  world._register_block(cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
 Fixture.sync(world)
 for index in range(materials.size()):
  var body := world.deposit_resource(materials[index] as C.BlockType,Vector3i(2+index*2,0,12))
  check(body != null,"actual stored item for summary "+str(materials[index]))
  if body != null:stored_ids.append(body.resource_id)
 world._refresh_task_counts()
 var saved := world.serialize()
 var next_id := world._entity_registry.next_id
 check(label.text.contains("włókna roślinne: 1") and label.text.contains("łuk: 1") and label.text.contains("kołczan: 1") and label.text.contains("czapka: 1"),"normal status shows six new physical stock kinds")
 check(label.text.contains("Pozostałe rodzaje: 1") and not label.text.contains(long_name),"additional long resources cannot grow visible rows without bound")
 check(label.tooltip_text.contains(long_name+": 1"),"complete actual resource name and count remain available")
 for viewport: Vector2i in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(800,600)]:
  root.size = viewport
  for scale_value in [0.75,1.0,1.25,1.5]:
   var values := original.duplicate(true)
   values.ui_scale = scale_value
   check(settings.apply_settings(values,false) == OK,"stock summary native scale applies")
   controller.set_selected_workers([worker])
   await settle()
   check(root.get_visible_rect().encloses(info.get_global_rect()),"expanded stock status fits "+str(viewport)+"/"+str(scale_value))
   check(not info.get_global_rect().intersects(hud.unit_orders_panel.get_global_rect()),"inventory cannot cover selected unit commands")
   check(not info.get_global_rect().intersects(hud.task_list_panel.get_global_rect()),"inventory cannot cover logistics")
   check(label.mouse_filter == Control.MOUSE_FILTER_STOP,"hover can expose full stocks at every scale")
   var motion := InputEventMouseMotion.new()
   motion.position = label.get_global_rect().get_center()
   motion.global_position = motion.position
   root.push_input(motion,true)
   await settle()
   check(label.tooltip_text.contains(long_name+": 1") and label.tooltip_text.contains("kołczan: 1"),"real hover preserves untrimmed complete inventory details")
   controller.clear_selection()
   await settle()
 check(world._entity_registry.next_id == next_id and world.serialize().debris == saved.debris and world.serialize().task_intents == saved.task_intents,"display, layout and hovering never consume or allocate any resource or order")
 # Stock removal must clear the previous hover snapshot, including while hovered.
 var warehouse := world.get_warehouse()
 check(warehouse.reserve(900001,Vector3i(14,0,11),32 as C.BlockType),"native inventory reserves the extra physical stock")
 check(warehouse.take_reserved(900001,32 as C.BlockType) == 32,"native pickup removes the displayed physical stock")
 world._refresh_task_counts()
 check(not label.tooltip_text.contains(long_name),"resource count changes immediately clear stale full tooltip entries")
 settings.apply_settings(original,false)
 root.size = Vector2i(1280,720)
 await settle()
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/stock-summary.png") == OK,"native GPU captures bounded new-resource summary")
 scene.free()
 E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
 print("%s: normal stock summary (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
