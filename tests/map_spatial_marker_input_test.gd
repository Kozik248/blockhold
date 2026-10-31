extends "res://tests/map_sculpt_input_test.gd"
func native_marker(preview:Node,cell:Vector3i)->void:
 var original:Dictionary=preview.editor.draft.definition_snapshot();var target:Dictionary=route_surface(preview,Vector3(cell)+Vector3(0.5,1,0.5))
 Native.warp(target);Native.motion(target);await process_frame;Native.button(target,true);await frames(2)
 check(preview.editor.draft.definition_snapshot()==original,"native held marker leaves committed metadata unchanged")
 Native.button(target,false);await frames();await wait_stroke(preview)
func marker_shot(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/map-spatial-marker-"+name+".png")==OK,"actual spatial marker editor image captured")
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var preview:Node=editor.get_node("MapPreview");var data:Dictionary=fixture()
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;check(settings.apply_settings(values,false)==OK,"marker editor UI scale applies");await frames()
  editor.draft.configure(data.raw,data.metadata);editor.refresh();await click(preview.open_button);await wait_preview(preview)
  preview.center=Vector3(52.5,21,52.5);preview.distance=14;preview._update_camera();await frames()
  await pick(preview.sculpt_mode,4)
  for control:Control in [preview.sculpt_mode,preview.marker_selector,preview.undo_button,preview.redo_button,preview.surface]:check(root.get_visible_rect().encloses(control.get_global_rect()),"spatial marker controls fit supported UI scale")
  await pick(preview.marker_selector,0);await native_marker(preview,Vector3i(51,21,51));check(editor.draft.definition_snapshot().crystal==[51,21,51],"native top-face click moves crystal marker")
  for slot:int in range(4):
   await pick(preview.marker_selector,slot+1);var cell:=Vector3i(51+slot%2,21,52+slot/2);await native_marker(preview,cell)
   check(editor.draft.definition_snapshot().spawns[slot]==[cell.x,cell.y,cell.z],"native tool chooses exact civilian slot "+str(slot))
  await pick(preview.marker_selector,5);await native_marker(preview,Vector3i(53,21,53));check(editor.draft.definition_snapshot().trees.has([53,21,53]),"native tree marker added at exact surface cell")
  await marker_shot("placed-"+str(int(factor*100)))
  var before:Dictionary=editor.draft.definition_snapshot();await pick(preview.marker_selector,9);await native_marker(preview,Vector3i(53,21,53));check(not editor.draft.definition_snapshot().trees.has([53,21,53]),"native clear tool removes marker at chosen cell")
  await history(preview,false);check(editor.draft.definition_snapshot()==before,"native shared Undo restores spatial marker")
  await history(preview,true);check(not editor.draft.definition_snapshot().trees.has([53,21,53]),"native shared Redo reapplies marker deletion")
  check(editor.draft.snapshot()==data.raw,"native marker tools preserve all terrain bytes")
  await marker_shot("clear-"+str(int(factor*100)));await click(preview.close_button)
  await click(editor.undo_button);check(editor.draft.definition_snapshot()==before,"native layer Undo reverses prior spatial marker action")
  await click(editor.redo_button);check(not editor.draft.definition_snapshot().trees.has([53,21,53]),"native layer Redo reapplies spatial marker action")
 settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor);finish()
