extends "res://tests/save_slot_details_render_test.gd"
func select_with_mouse(row:Node,index:int) -> void:
 row.get_parent().get_parent().ensure_control_visible(row)
 for frame in range(4):await process_frame
 var point:Vector2 = row.slot_option.get_global_rect().get_center()
 var move := InputEventMouseMotion.new()
 move.position = point
 root.push_input(move,true)
 var press := InputEventMouseButton.new()
 press.position = point
 press.button_index = MOUSE_BUTTON_LEFT
 press.pressed = true
 root.push_input(press,true)
 for frame in range(2):await process_frame
 var popup:PopupMenu = row.slot_option.get_popup()
 check(popup.visible,"actual press opens dropdown before choosing a target item")
 if not popup.visible:
  press.pressed = false
  root.push_input(press,true)
  return
 var picked := [-1]
 popup.id_pressed.connect(func(id:int):picked[0] = id,CONNECT_ONE_SHOT)
 point = Vector2(popup.position)+Vector2(popup.size.x*0.5,popup.size.y*(float(index)+0.5)/popup.item_count)
 move = InputEventMouseMotion.new()
 move.position = point
 root.push_input(move,true)
 await process_frame
 var release := InputEventMouseButton.new()
 release.position = point
 release.button_index = MOUSE_BUTTON_LEFT
 root.push_input(release,true)
 for frame in range(4):await process_frame
 check(picked[0] == index and not popup.visible,"actual drag selects the intended menu item and closes dropdown")
func exercise_preferences(row:Node,manager:Node,status:Label) -> void:
 row.slot_option.select(manager.active_slot)
 var reports := [0]
 manager.status_changed.connect(func(_message:String):reports[0] += 1)
 for scale_value in [0.75,1.0,1.25,1.5]:
  var settings := root.get_node("SettingsManager")
  var values:Dictionary = settings.get_settings()
  values.ui_scale = scale_value
  check(settings.apply_settings(values,false) == OK,"apply supported UI scale for real error controls")
  for frame in range(4):await process_frame
  manager._autosave_elapsed = 37.0
  row.get_parent().get_parent().ensure_control_visible(row)
  for frame in range(4):await process_frame
  var before_reports:int = reports[0]
  await ui_click(row.autosave_toggle,root)
  check(reports[0] == before_reports+1,"actual checkbox gesture attempts exactly one preference transaction")
  check(manager.autosave_enabled and row.autosave_toggle.button_pressed and manager._autosave_elapsed == 37.0,"real checkbox failure restores visible state and running interval")
  check(status.visible and status.text.contains("Nie udało") and not status.text.is_empty(),"real failure exposes actionable error in current menu")
  var card:ScrollContainer = row.get_parent().get_parent()
  var client := card.get_global_rect()
  var panel := card.get_theme_stylebox("panel") as StyleBoxFlat
  client.position += Vector2(panel.content_margin_left,panel.content_margin_top)
  client.size -= Vector2(panel.content_margin_left+panel.content_margin_right,panel.content_margin_top+panel.content_margin_bottom)
  check(root.get_visible_rect().encloses(status.get_global_rect()) and client.encloses(status.get_global_rect()),"actual preference error is fully inside padded visible client at scale "+str(scale_value)+" client="+str(client)+" notice="+str(status.get_global_rect()))
  before_reports = reports[0]
  await select_with_mouse(row,2)
  check(reports[0] == before_reports+1,"actual slot gesture attempts exactly one preference transaction")
  check(manager.active_slot == 1 and row.slot_option.selected == 1,"actual popup drag selection rolls back to persisted target")
  check(status.visible and status.text.contains("slot"),"slot selection failure is visible rather than silently accepted")
  check(root.get_visible_rect().encloses(row.get_global_rect()),"error handling leaves controls within actual viewport")
func run() -> void:
 var settings := root.get_node("SettingsManager")
 var values:Dictionary = settings.get_settings()
 values.resolution = Vector2i(1280,720)
 values.window_mode = 2
 values.ui_scale = 1.0
 check(settings.apply_settings(values,false) == OK,"create native window for actual pointer input")
 var scene := Fixture.create(self)
 current_scene = scene
 for frame in range(4):await process_frame
 var world := scene.get_node("VoxelWorldManager")
 var flow := scene.get_node("GameFlowManager")
 var manager := root.get_node("SaveManager")
 check(manager.select_slot(1) and manager.set_autosave(true) == OK and manager.save_game(world) == OK,"real world checkpoint and persisted original preferences")
 var checkpoint := FileAccess.get_file_as_bytes(manager.save_path)
 var preferences:String = manager.PREFERENCES
 var guard := preferences+".guard"
 var original := FileAccess.get_file_as_bytes(preferences)
 check(DirAccess.rename_absolute(preferences,guard) == OK and DirAccess.make_dir_absolute(preferences) == OK,"actual blocked preferences destination")
 flow.pause_game()
 for frame in range(4):await process_frame
 await exercise_preferences(flow.save_options,manager,flow.get_node("PauseMenu/Center/Card/Content/Error"))
 check(paused and FileAccess.get_file_as_bytes(manager.save_path) == checkpoint,"failed UI choices preserve pause and world checkpoint bytes")
 if DisplayServer.get_name() != "headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/save-preferences-pause.png") == OK,"native pause error screenshot captured")
 paused = false
 current_scene = null
 scene.free()
 await change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(4):await process_frame
 var menu := current_scene
 await exercise_preferences(menu.save_options,manager,menu.get_node("Center/Card/Content/Status"))
 check(FileAccess.get_file_as_bytes(guard) == original and FileAccess.get_file_as_bytes(manager.save_path) == checkpoint,"menu failures preserve original preferences and save bytes")
 check(DirAccess.remove_absolute(preferences) == OK and DirAccess.rename_absolute(guard,preferences) == OK,"recover preferences destination without replacing original bytes")
 await ui_click(menu.save_options.autosave_toggle,root)
 check(not manager.autosave_enabled and not menu.save_options.autosave_toggle.button_pressed,"real retry succeeds after storage recovers")
 check(not menu.get_node("Center/Card/Content/Status").visible,"successful retry clears the prior preference error")
 await select_with_mouse(menu.save_options,2)
 check(manager.active_slot == 2 and menu.save_options.slot_option.selected == 2,"real slot retry succeeds after storage recovers")
 if DisplayServer.get_name() != "headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/save-preferences-title.png") == OK,"native title screenshot captured")
 print("%s: save preferences input (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
 quit(0 if failures == 0 else 1)
