extends "res://tests/save_slot_details_render_test.gd"
func wait_world() -> Node:
 for frame in range(3):await process_frame
 var world := current_scene.get_node("VoxelWorldManager")
 var deadline := Time.get_ticks_msec()+1200000
 while (world.is_world_generating() or world.is_world_loading() or not world.game_session.active) and Time.get_ticks_msec() < deadline:await process_frame
 check(world.game_session.active and not world.is_world_generating(),"real menu Start finishes chosen island generation")
 return world
func run() -> void:
 var settings := root.get_node("SettingsManager")
 var values:Dictionary = settings.get_settings()
 values.window_mode = 2
 values.resolution = Vector2i(1280,720)
 values.ui_scale = 1.0
 check(settings.apply_settings(values,false) == OK,"native seed menu window configured")
 await change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(4):await process_frame
 var menu := current_scene
 var input:LineEdit = menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input")
 for scale_value in [0.75,1.0,1.25,1.5]:
  values = settings.get_settings()
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK,"supported seed input UI scale applies")
  for frame in range(4):await process_frame
  input.text = "2147483648"
  var start:Button = menu.get_node("Center/Card/Content/Start")
  menu.get_node("Center/Card").ensure_control_visible(start)
  for frame in range(3):await process_frame
  await ui_click(start,root)
  check(current_scene == menu and not menu._switching and menu.get_node("Center/Card/Content/Spacer/Error").visible,"actual Start click rejects out-of-range seed with visible error")
  check(root.get_visible_rect().encloses(input.get_global_rect()),"seed entry stays within actual logical viewport")
  check(input.editable and input.text == "2147483648","failed start keeps user's input editable and unchanged")
  check(root.get_visible_rect().encloses(menu.get_node("Center/Card/Content/Spacer/Error").get_global_rect()),"seed error is actually visible beside the field, including150 percent")
 if DisplayServer.get_name() != "headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/world-seed-validation.png") == OK,"seed validation image captured")
 input.text = "314159"
 menu.get_node("Center/Card").ensure_control_visible(menu.get_node("Center/Card/Content/Start"))
 for frame in range(3):await process_frame
 await ui_click(menu.get_node("Center/Card/Content/Start"),root)
 var world := await wait_world()
 check(world.island_seed == 314159 and world.last_island_seed == 314159 and world.game_session.seed_value == 314159,"actual Start click generates exactly the entered map seed")
 var flow := current_scene.get_node("GameFlowManager")
 flow.pause_game()
 var manager := root.get_node("SaveManager")
 check(manager.select_slot(2) and manager.save_game(world) == OK,"chosen map writes real manual checkpoint")
 var summary:Dictionary = manager.slot_summary(2)
 check(summary.error == OK and summary.seed == 314159,"existing save details report the same chosen seed")
 if DisplayServer.get_name() != "headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/world-seed-generated.png") == OK,"chosen island image captured")
 print("%s: world seed menu (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
