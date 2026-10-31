extends "res://tests/map_sculpt_input_test.gd"
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var preview:Node=editor.get_node("MapPreview");var data:Dictionary=fixture()
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;settings.apply_settings(values,false);await frames()
  editor.draft.configure(data.raw,data.metadata);editor.refresh();await click(preview.open_button);await wait_preview(preview)
  preview.center=Vector3(52.5,21,52.5);preview.distance=14;preview._update_camera();await pick(preview.sculpt_mode,1);await pick(preview.volume_brush,2)
  var feedback:Node=preview.feedback;var target:Dictionary=route_surface(preview,Vector3(52.5,22,52.5));Native.warp(target);Native.motion(target);await frames(2)
  check(feedback.instance_count==6 and editor.draft.snapshot()==data.raw and preview._pending.is_empty(),"native hover displays exact sphere candidates without changing draft")
  Native.button(target,true);await frames(2);check(feedback.instance_count==6 and editor.draft.snapshot()==data.raw,"native held sphere shows pending changes before release")
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png("res://output/map-brush-feedback-held-"+str(int(factor*100))+".png")==OK,"actual native staged sphere feedback image saved")
  Native.button(target,false);await frames();await wait_stroke(preview)
  check(feedback.instance_count==0 and editor.draft.snapshot().count(2)==data.raw.count(2)+6,"native release clears feedback and commits exact shown cells")
  await history(preview,false);check(editor.draft.snapshot()==data.raw,"native Undo reverses displayed stroke")
  Native.warp(target);Native.motion(target);await frames(2);Native.button(target,true);await frames(2)
  for pressed:bool in [true,false]:Native.key(Native.route(root),KEY_ESCAPE,pressed);await process_frame
  Native.button(target,false);await frames();check(not preview.visible and feedback.instance_count==0 and editor.draft.snapshot()==data.raw,"native Escape cancels feedback and pending edits together")
 settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor);finish()
