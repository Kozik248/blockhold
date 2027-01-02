extends "res://tests/save_slot_details_render_test.gd"
const L=preload("res://scripts/world/world_map_layout.gd")
const Natural=preload("res://tests/natural_start_fixture.gd")
func select_layout(option:OptionButton,index:int) -> void:
 option.get_parent().get_parent().ensure_control_visible(option)
 for frame in range(4):await process_frame
 var point:Vector2 = option.get_global_rect().get_center()
 var move := InputEventMouseMotion.new()
 move.position = point
 root.push_input(move,true)
 var press := InputEventMouseButton.new()
 press.position = point
 press.button_index = MOUSE_BUTTON_LEFT
 press.pressed = true
 root.push_input(press,true)
 for frame in range(2):await process_frame
 var popup:PopupMenu = option.get_popup()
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
func run() -> void:
 var settings:Node=root.get_node("SettingsManager")
 var values:Dictionary=settings.get_settings();values.window_mode=2;values.resolution=Vector2i(1280,800);values.ui_scale=1.0
 check(settings.apply_settings(values,false)==OK,"native archipelago menu window applies")
 check(change_scene_to_file("res://scenes/main_menu.tscn")==OK,"normal title opens")
 for frame:int in range(5):await process_frame
 var menu:Node=current_scene
 var option:OptionButton=menu.get_node("Center/Card/Content/MapLayout")
 for scale_value:float in [0.75,1.0,1.25,1.5]:
  values=settings.get_settings();values.ui_scale=scale_value
  check(settings.apply_settings(values,false)==OK,"supported map selector UI scale applies")
  for frame:int in range(5):await process_frame
  await select_layout(option,1)
  check(option.get_item_metadata(option.selected)==L.ARCHIPELAGO,"actual mouse gesture selects archipelago at scale "+str(scale_value))
  check(root.get_visible_rect().encloses(option.get_global_rect()),"map selector fits viewport after focus scroll")
  await select_layout(option,0)
  check(option.get_item_metadata(option.selected)==L.SINGLE,"actual mouse gesture can restore legacy island")
 await select_layout(option,1)
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/map-layout-menu.png")==OK,"actual selected map menu captured")
 values=settings.get_settings();values.ui_scale=1.0;settings.apply_settings(values,false)
 menu.get_node("Center/Card/Content/Spacer/WorldSeed/Input").text="2"
 var start:Button=menu.get_node("Center/Card/Content/Start")
 menu.get_node("Center/Card").ensure_control_visible(start)
 for frame:int in range(4):await process_frame
 await ui_click(start,root)
 for frame:int in range(4):await process_frame
 var world:VoxelWorldManager=current_scene.get_node("VoxelWorldManager")
 var deadline:int=Time.get_ticks_msec()+1200000
 while (world.is_world_generating() or not world.game_session.active) and Time.get_ticks_msec()<deadline:await process_frame
 check(world.map_layout==L.ARCHIPELAGO and world.last_island_seed==2 and world.get_workers().size()==4 and world.island_anchors.size()==20,"real selected five-island world starts through actual Start click")
 var rig:RTSCameraController=current_scene.get_node("CameraBase")
 rig.set_view(world.to_global(Vector3(64,30,64)),0,-55,170,true)
 var map:Control=current_scene.get_node("MainHUD").minimap
 var map_deadline:int=Time.get_ticks_msec()+1200000
 while map.refresh_pending() and Time.get_ticks_msec()<map_deadline:await process_frame
 check(map.is_visible_in_tree() and not map.refresh_pending(),"normal visible minimap completes incremental refresh before capture")
 for cell:Vector2i in [Vector2i(24,24),Vector2i(104,24),Vector2i(64,64),Vector2i(24,104),Vector2i(104,104)]:
  check(not map._image.get_pixelv(cell).is_equal_approx(map.VOID),"normal minimap reads actual island at "+str(cell))
 if DisplayServer.get_name()!="headless":
  for frame:int in range(5):await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/map-layout-archipelago.png")==OK,"native five-island overview and minimap captured")
 var hud:MainHUD=current_scene.get_node("MainHUD")
 var info:Control=current_scene.get_node("HUD/Panel")
 var detail:Button=info.get_node("Text/StatusDetails")
 var title:Label=info.get_node("Text/Title")
 var worker_status:Label=info.get_node("Text/WorkerStatus")
 var original_status:String=worker_status.text
 for scale_value:float in [0.75,1.0,1.25,1.5]:
  values=settings.get_settings();values.ui_scale=scale_value;settings.apply_settings(values,false)
  for frame:int in range(6):await process_frame
  check(not title.visible and worker_status.text==original_status,"normal summary reduces chrome while preserving complete status at scale "+str(scale_value))
  if scale_value<=1.0:
   check(info.get_node("Text/TaskCounts").max_lines_visible==-1 and info.get_node("Text/ThreatStatus").max_lines_visible==-1,"essential live material totals and crystal/threat counts remain fully visible in wide summary")
   check(detail.is_visible_in_tree() and hud.is_pointer_over_ui(detail.get_global_rect().get_center()),"actual information toggle is visible and reserves its world click")
   var collapsed_height:float=info.size.y
   await ui_click(detail,root)
   for frame:int in range(4):await process_frame
   check(title.visible and info.get_node("Text/Controls").visible and info.size.y>collapsed_height,"actual click expands full status and camera help")
   await ui_click(detail,root)
   for frame:int in range(4):await process_frame
   check(not title.visible and info.size.y<=collapsed_height+2.0 and world.blueprint_states.is_empty(),"second actual click restores compact summary without creating a world blueprint")
  else:
   check(not detail.visible and worker_status.max_lines_visible==2,"existing narrow-layout tooltip policy remains authoritative at larger UI scales")
  check(root.get_visible_rect().encloses(info.get_global_rect()),"normal information panel stays inside supported scaled viewport")
 values=settings.get_settings();values.ui_scale=1.0;settings.apply_settings(values,false)
 for frame:int in range(5):await process_frame
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/map-layout-compact-info.png")==OK,"native normal summary preserves more actual map area")
 await Natural.close(self)
 print("%s: native map layouts (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures])
 quit(0 if failures==0 else 1)
