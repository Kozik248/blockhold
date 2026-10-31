extends "res://tests/map_sculpt_input_test.gd"
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var preview:Node=editor.get_node("MapPreview");var data:Dictionary=fixture()
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false);await frames()
  editor.draft.configure(data.raw,data.metadata);editor.draft.set_title("Historia do zachowania");editor.draft.undo();editor.refresh();var revision:int=editor.draft.revision
  await click(preview.open_button);await wait_preview(preview);await pick(preview.sculpt_mode,5);preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera();await frames(2)
  await native_sculpt(preview,Vector3(52.5,22,52.5));check(editor.selected_material==1 and preview.material_selector.selected==0 and editor.material_buttons[1].button_pressed,"native material picker selects displayed dirt in both palettes")
  preview.center=Vector3(75.5,20,75.5);preview.distance=8;preview._update_camera();await frames(2);await native_sculpt(preview,Vector3(75.5,21,75.5))
  check(editor.selected_material==3 and preview.material_selector.selected==2 and preview.sculpt_mode.selected==5,"native picker can sample a separate ore cell without changing tool")
  check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata and editor.draft.revision==revision and editor.draft.can_redo(),"native material sampling preserves exact project and existing Redo")
  check(not preview.volume_brush.visible and not preview.objects.visible and root.get_visible_rect().encloses(preview.sculpt_mode.get_global_rect()),"material picker fits each scale and exposes terrain without volume/object obstruction")
  preview.center=Vector3(52.5,21,52.5);preview.distance=17;preview._update_camera();await frames(2);await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/map-material-sampler-"+str(int(factor*100))+".png")==OK,"actual sampled-material editor image saved")
  await pick(preview.sculpt_mode,3);await native_sculpt(preview,Vector3(52.5,22,52.5));check(editor.draft.material_at(Vector3i(52,21,52))==3,"sampled ore drives the next actual paint gesture")
  await history(preview,false);check(editor.draft.snapshot()==data.raw,"paint after sampling remains one ordinary shared Undo")
  await pick(preview.sculpt_mode,5);var held:Dictionary=route_surface(preview,Vector3(52.5,22,52.5));Native.warp(held);Native.motion(held);await process_frame;Native.button(held,true);await frames(2)
  check(preview._stroke_active and editor.selected_material==3,"held native sample does not select before release")
  for pressed:bool in [true,false]:Native.key(Native.route(root),KEY_ESCAPE,pressed);await frames(2)
  Native.button(held,false);await frames(2)
  check(not preview.visible and editor.visible and editor.selected_material==3 and editor.draft.snapshot()==data.raw,"native Escape and late release cancel sampling without editing or changing selection")
 settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor);finish()
