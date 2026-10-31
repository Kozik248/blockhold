extends "res://tests/map_sculpt_test.gd"
const Native=preload("res://tests/native_window_input.gd")
func click(control:Control)->void:
 root.grab_focus();await frames(2)
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center());Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 await frames()
func pick(control:OptionButton,index:int)->void:
 await click(control);var popup:PopupMenu=control.get_popup();check(popup.visible,"native 3D tool menu opens")
 var target:Dictionary=Native.route(popup);var steps:int=0
 while popup.get_focused_item()!=index and steps<=popup.item_count:
  for pressed:bool in [true,false]:Native.key(target,KEY_DOWN,pressed);await process_frame
  steps+=1
 for pressed:bool in [true,false]:Native.key(target,KEY_ENTER,pressed);await process_frame
 check(control.selected==index,"native 3D tool menu chooses exact operation")
func route_surface(preview:Node,point:Vector3)->Dictionary:
 var local:Vector2=local_point(preview,point);var rect:Rect2=preview.surface.get_global_rect()
 return Native.route(root,rect.position+local*rect.size/preview.surface.size)
func native_sculpt(preview:Node,point:Vector3)->void:
 var original:PackedByteArray=preview.editor.draft.snapshot();var target:Dictionary=route_surface(preview,point)
 Native.warp(target);Native.motion(target);await process_frame;Native.button(target,true);await frames(2)
 check(preview.editor.draft.snapshot()==original,"native held 3D gesture preserves committed draft")
 Native.button(target,false);await frames();await wait_stroke(preview)
 for i in range(2):await physics_frame
func history(preview:Node,forward:bool)->void:
 await click(preview.redo_button if forward else preview.undo_button);await wait_preview(preview)
 for i in range(2):await physics_frame
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/map-sculpt-"+name+".png")==OK,"actual spatial editing image captured")
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var preview:Node=editor.get_node("MapPreview");var data:Dictionary=fixture()
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;check(settings.apply_settings(values,false)==OK,"3D sculpt UI scale applies");await frames()
  editor.draft.configure(data.raw,data.metadata);editor.refresh();await click(preview.open_button);await wait_preview(preview)
  for i in range(2):await physics_frame
  for control:Control in [preview.sculpt_mode,preview.volume_brush,preview.material_selector,preview.undo_button,preview.redo_button,preview.surface]:check(root.get_visible_rect().encloses(control.get_global_rect()),"3D sculpt controls fit supported scale")
  await pick(preview.sculpt_mode,1);await pick(preview.volume_brush,0);await pick(preview.material_selector,1)
  var pose:Vector3=preview.camera.position
  await native_sculpt(preview,Vector3(52.5,22,52.5))
  check(editor.draft.material_at(Vector3i(52,22,52))==2 and editor.draft.snapshot().count(2)==data.raw.count(2)+1,"native camera ray adds one adjacent voxel")
  check(preview.camera.position.is_equal_approx(pose),"native sculpt regeneration retains camera pose")
  await history(preview,false);check(editor.draft.snapshot()==data.raw,"native 3D Undo restores source")
  await history(preview,true);check(editor.draft.material_at(Vector3i(52,22,52))==2,"native 3D Redo restores added voxel")
  await history(preview,false);await pick(preview.volume_brush,2);await native_sculpt(preview,Vector3(52.5,22,52.5))
  check(editor.draft.snapshot().count(2)==data.raw.count(2)+6 and editor.draft.material_at(Vector3i(52,21,52))==1,"native sphere adds only air cells in three dimensions")
  await shot("sphere-"+str(int(factor*100)));await history(preview,false)
  await pick(preview.volume_brush,0);await pick(preview.sculpt_mode,3);await pick(preview.material_selector,2);await native_sculpt(preview,Vector3(52.5,22,52.5))
  check(editor.draft.material_at(Vector3i(52,21,52))==3 and editor.draft.snapshot().count(3)==data.raw.count(3)+1,"native material paint changes only hit solid cell")
  await shot("paint-"+str(int(factor*100)));await history(preview,false)
  await pick(preview.sculpt_mode,2);await native_sculpt(preview,Vector3(52.5,22,52.5))
  check(editor.draft.material_at(Vector3i(52,21,52))==0 and editor.draft.material_at(Vector3i(52,20,52))==2,"native erase carves upper cell without losing lower support")
  await shot("erase-"+str(int(factor*100)))
  for pressed:bool in [true,false]:Native.key(Native.route(root),KEY_ESCAPE,pressed);await frames()
  check(editor.visible and not preview.visible,"native Escape returns from spatial editing")
  await click(editor.undo_button);check(editor.draft.snapshot()==data.raw,"native layer Undo reverses last spatial edit")
  await click(editor.redo_button);check(editor.draft.material_at(Vector3i(52,21,52))==0,"native layer Redo reapplies spatial edit")
  await click(editor.undo_button);check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata,"terrain and markers restored through shared history")
 await click(preview.open_button);await wait_preview(preview)
 for i in range(2):await physics_frame
 await pick(preview.sculpt_mode,1);await pick(preview.volume_brush,0)
 var target:Dictionary=route_surface(preview,Vector3(52.5,22,52.5));Native.warp(target);Native.motion(target);await process_frame;Native.button(target,true);await frames(2)
 for pressed:bool in [true,false]:Native.key(Native.route(root),KEY_ESCAPE,pressed);await process_frame
 Native.button(target,false);await frames()
 check(not preview.visible and editor.draft.snapshot()==data.raw,"Escape cancels held 3D gesture without a partial edit")
 settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor);finish()
