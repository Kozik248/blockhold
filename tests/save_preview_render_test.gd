extends "res://tests/save_slot_details_render_test.gd"
func run() -> void:
 var scene := Fixture.create(self)
 current_scene = scene
 world = scene.get_node("VoxelWorldManager")
 var manager := root.get_node("SaveManager")
 manager.select_slot(2)
 var layer := CanvasLayer.new()
 layer.layer = 1000
 scene.add_child(layer)
 var shade := ColorRect.new()
 shade.color = Color.MAGENTA
 shade.size = root.get_visible_rect().size
 layer.add_child(shade)
 for frame in range(3):await process_frame
 await RenderingServer.frame_post_draw
 var root_image := root.get_texture().get_image()
 var color := root_image.get_pixelv(root_image.get_size()/2)
 check(color.r > 0.8 and color.b > 0.8 and color.g < 0.2,"opaque UI fixture actually covers gameplay camera in main viewport")
 var before:Dictionary = world.serialize()
 var busy_guard := [false]
 RenderingServer.frame_pre_draw.connect(func():busy_guard[0] = manager._busy and not manager.select_slot(3) and manager.load_game(world) == ERR_BUSY,CONNECT_ONE_SHOT)
 check(await manager.save_with_preview(world) == OK,"paused render transaction writes actual compressed checkpoint with preview")
 check(busy_guard[0] and not manager._busy and not paused and manager.active_slot == 2,"capture blocks slot/load races and restores initial running state")
 var data:Dictionary = manager.read_save().data
 var image:Image = manager.Preview.decode(data.get("preview_png"))
 check(image != null and image.get_size() == Vector2i(320,180) and data.world == before,"saved world and bounded320x180 preview represent same frozen checkpoint")
 if image == null:scene.free();quit(1);return
 var colors:Dictionary = {}
 var pink := 0
 var samples := 0
 for y in range(0,180,9):
  for x in range(0,320,16):
   var pixel := image.get_pixel(x,y)
   colors[pixel.to_html()] = true
   samples += 1
   if pixel.r > 0.8 and pixel.b > 0.8 and pixel.g < 0.2:pink += 1
 check(colors.size() > 8 and pink < samples/20,"thumbnail renders real world geometry and excludes opaque UI overlay")
 check(image.save_png("res://output/save-world-preview-image.png") == OK,"actual offscreen world-camera result exported for visual review")
 var original_bytes := FileAccess.get_file_as_bytes(manager.save_path)
 RenderingServer.frame_pre_draw.connect(func():world.deserialize(before),CONNECT_ONE_SHOT)
 check(await manager.save_with_preview(world) == ERR_BUSY and FileAccess.get_file_as_bytes(manager.save_path) == original_bytes and not paused,"changed world epoch during capture rejects stale checkpoint and preserves prior save")
 layer.queue_free()
 for frame in range(3):await process_frame
 manager.select_slot(3)
 var flow := scene.get_node("GameFlowManager")
 check(flow.pause_game(),"ordinary pause opens actual manual Save control")
 for frame in range(3):await process_frame
 var content := flow.get_node("PauseMenu/Center/Card/Content")
 await ui_click(content.get_node("Save"),root)
 var deadline := Time.get_ticks_msec()+1200000
 while manager._busy and Time.get_ticks_msec() < deadline:await process_frame
 check(paused and manager.slot_summary(3).preview_png.size() > 0,"real manual Save click stores world preview while preserving pause")
 var saved_bytes := FileAccess.get_file_as_bytes(manager.save_path)
 var row:Node = flow.save_options
 var settings := root.get_node("SettingsManager")
 for scale_value in [0.75,1.0,1.25,1.5]:
  var values:Dictionary = settings.get_settings()
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK,"preview UI applies each supported scale")
  for frame in range(3):await process_frame
  await ui_click(row.details_button,root)
  check(row.details_dialog.visible and row.preview_image.visible and row.preview_image.texture.get_size() == Vector2(320,180),"real Details click displays exact saved miniature")
  check(root.get_visible_rect().encloses(row.details_dialog.get_global_rect()),"complete preview dialog fits visible viewport with readable actions at scale"+str(scale_value))
  await ui_click(row.details_confirm,root)
 check(FileAccess.get_file_as_bytes(manager.save_path) == saved_bytes,"preview browsing and name confirmation never rewrite checkpoint bytes")
 paused = false
 current_scene = null
 scene.free()
 await change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(3):await process_frame
 row = current_scene.save_options
 await ui_click(row.details_button,root)
 check(row.preview_image.visible and root.get_visible_rect().encloses(row.details_dialog.get_global_rect()),"saved miniature loads in title screen after original world has been freed")
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/save-world-preview.png") == OK,"GPU captures actual title-screen preview and save details")
 print("%s: save preview UI (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
