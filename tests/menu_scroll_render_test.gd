extends "res://tests/fiber_production_physics_test.gd"
func escape() -> void:
 for pressed in [true,false]:
  var key := InputEventKey.new()
  key.keycode = KEY_ESCAPE
  key.pressed = pressed
  root.push_input(key,true)
  await process_frame
 for frame in range(3):await process_frame
func wheel_bottom(card:ScrollContainer) -> void:
 var point := card.get_global_rect().end-Vector2(8,card.size.y*0.5)
 var move := InputEventMouseMotion.new()
 move.position = point
 root.push_input(move,true)
 for index in range(36):
  for pressed in [true,false]:
   var event := InputEventMouseButton.new()
   event.position = point
   event.button_index = MOUSE_BUTTON_WHEEL_DOWN
   event.pressed = pressed
   root.push_input(event,true)
  await process_frame
 for frame in range(3):await process_frame
func configure(resolution:Vector2i, scale_value:float) -> void:
 var settings := root.get_node("SettingsManager")
 var values:Dictionary = settings.get_settings()
 values.resolution = resolution
 values.window_mode = 2
 values.ui_scale = scale_value
 check(settings.apply_settings(values,false) == OK,"actual resolution and UI scale apply")
 # Also exercise the supported minimum via ordinary window resizing.
 if resolution == Vector2i(640,480) or DisplayServer.get_name() == "headless":root.size = resolution
 for frame in range(4):await process_frame
func run() -> void:
 await configure(Vector2i(640,480),1.5)
 await change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(4):await process_frame
 var menu := current_scene
 var card:Control = menu.get_node("Center/Card")
 check(root.get_visible_rect().encloses(card.get_global_rect()),"title card fits supported minimum at150 percent view="+str(root.get_visible_rect())+" card="+str(card.get_global_rect()))
 check(card is ScrollContainer,"long menu exposes a real scroll container instead of clipping actions")
 if not card is ScrollContainer:
  check(root.get_visible_rect().encloses(menu.get_node("Center/Card/Content/Quit").get_global_rect()),"exit action is reachable at supported scale")
  if DisplayServer.get_name() != "headless":
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("res://output/menu-scroll-before.png")
  print("FAIL: menu scrolling (%d checks, %d failures)." % [checks,failures])
  quit(1);return
 var layout_rows:Array = []
 for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(640,480)]:
  for scale_value in [0.75,1.0,1.25,1.5]:
   await configure(resolution,scale_value)
   await change_scene_to_file("res://scenes/main_menu.tscn")
   for frame in range(4):await process_frame
   menu = current_scene
   card = menu.get_node("Center/Card")
   check(root.get_visible_rect().encloses(card.get_global_rect()),"menu card fits each actual resolution and scale")
   var content := menu.get_node("Center/Card/Content")
   var quit_button:Button = content.get_node("Quit")
   await wheel_bottom(card as ScrollContainer)
   check(card.get_global_rect().encloses(quit_button.get_global_rect()) and root.get_visible_rect().encloses(quit_button.get_global_rect()),"real mouse wheel makes last Exit action fully reachable")
   layout_rows.append({"requested_resolution":str(resolution),"actual_window_size":str(root.size),"ui_scale":scale_value,"visible_rect":str(root.get_visible_rect()),"card_rect":str(card.get_global_rect()),"quit_rect":str(quit_button.get_global_rect()),"scroll_vertical":(card as ScrollContainer).scroll_vertical})
   var options:Button = content.get_node("Options")
   check(card.get_global_rect().encloses(options.get_global_rect()),"Settings remains inside scrolled menu")
   await click(options.get_global_rect().get_center())
   check(menu.get_node("SettingsMenu").visible and not menu.get_node("Center").visible,"real Settings click works after scrolling")
   await escape()
   check(menu.get_node("Center").visible and not menu.get_node("SettingsMenu").visible,"Escape returns from Settings without losing menu")
   quit_button.grab_focus()
   for frame in range(3):await process_frame
   check(card.get_global_rect().encloses(quit_button.get_global_rect()),"keyboard focus also reveals final action")
 # The pause menu uses the same bounded-scroll contract and node paths.
 for resolution in [Vector2i(1280,720),Vector2i(640,480)]:
  await configure(resolution,1.5)
  current_scene.queue_free()
  current_scene = null
  await process_frame
  var scene := Fixture.create(self)
  current_scene = scene
  world = scene.get_node("VoxelWorldManager")
  var flow := scene.get_node("GameFlowManager")
  check(flow.pause_game(),"ordinary pause opens menu at large scale")
  for frame in range(4):await process_frame
  card = flow.get_node("PauseMenu/Center/Card")
  check(card is ScrollContainer and root.get_visible_rect().encloses(card.get_global_rect()),"pause card fits actual viewport")
  var exit_button:Button = card.get_node("Content/MainMenu")
  await wheel_bottom(card as ScrollContainer)
  check(card.get_global_rect().encloses(exit_button.get_global_rect()) and root.get_visible_rect().encloses(exit_button.get_global_rect()),"real wheel reveals pause menu return action")
  await click(exit_button.get_global_rect().get_center())
  for frame in range(4):await process_frame
  check(not paused and current_scene.scene_file_path == "res://scenes/main_menu.tscn","real return-to-menu click remains functional and clears pause")
 if DisplayServer.get_name() != "headless":
  await configure(Vector2i(1280,720),1.5)
  for frame in range(4):await process_frame
  card = current_scene.get_node("Center/Card")
  await wheel_bottom(card as ScrollContainer)
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/menu-scroll.png") == OK,"GPU captures reachable menu actions and actual scrollbar")
 var metrics := FileAccess.open("res://output/menu-scroll-metrics.json",FileAccess.WRITE)
 if metrics:metrics.store_string(JSON.stringify({"cases":layout_rows,"all_assertions_passed":failures == 0},"\t"))
 print("%s: menu scrolling (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
