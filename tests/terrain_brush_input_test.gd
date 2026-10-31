extends "res://tests/terrain_brush_test.gd"
const Native=preload("res://tests/native_window_input.gd")
func click(control:Control)->void:
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center());Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 for i in range(3):await process_frame
func choose(editor:Node,index:int)->void:
 await click(editor.brush_selector);var popup:PopupMenu=editor.brush_selector.get_popup();check(popup.visible,"native brush selector opens")
 var target:Dictionary=Native.route(popup);var steps:int=0
 while popup.get_focused_item()!=index and steps<=popup.item_count:
  for pressed:bool in [true,false]:Native.key(target,KEY_DOWN,pressed);await process_frame
  steps+=1
 for pressed:bool in [true,false]:Native.key(target,KEY_ENTER,pressed);await process_frame
 check(editor.brush_selector.selected==index,"native brush popup selects exact footprint")
func route_cell(editor:Node,x:int,z:int)->Dictionary:
 var rect:Rect2=editor.canvas.get_global_rect();return Native.route(editor.canvas.get_viewport(),rect.position+rect.size*Vector2((x-float(editor.origin_x.value)+0.5)/32.0,(z-float(editor.origin_z.value)+0.5)/32.0))
func stroke(editor:Node,start:Vector2i,end:Vector2i)->void:
 var first:Dictionary=route_cell(editor,start.x,start.y);Native.warp(first);Native.motion(first);await process_frame;Native.button(first,true);await process_frame
 check(editor.draft.snapshot().count(2)==0,"native brush preview leaves committed draft unchanged")
 var last:Dictionary=route_cell(editor,end.x,end.y);Native.warp(last);Native.motion(last);await process_frame;Native.button(last,false)
 for i in range(4):await process_frame
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/"+name+".png")==OK,"actual brush image captured")
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var original:Dictionary=settings.get_settings();change_scene_to_file("res://scenes/main_menu.tscn")
 for i in range(6):await process_frame
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var raw:=PackedByteArray();raw.resize(Grid.VOLUME)
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=original.duplicate(true);values.ui_scale=factor;values.window_mode=2;values.resolution=Vector2i(1280,720);check(settings.apply_settings(values,false)==OK,"brush scale applies")
  for i in range(4):await process_frame
  await click(editor.material_buttons[2])
  for index:int in range(7):
   editor.draft.configure(raw);editor.refresh();await choose(editor,index);await stroke(editor,Vector2i(55,55),Vector2i(55,55))
   check(editor.draft.snapshot().count(2)==[1,9,5,25,13,49,29][index],"native brush click paints exact expected area")
   if index==6:await shot("terrain-brush-round-"+str(int(factor*100)))
   await click(editor.undo_button);check(editor.draft.snapshot()==raw,"one native Undo reverses full footprint")
   await click(editor.redo_button);check(editor.draft.snapshot().count(2)==[1,9,5,25,13,49,29][index],"one native Redo restores full footprint")
  editor.draft.configure(raw);editor.refresh();await choose(editor,1);await stroke(editor,Vector2i(55,55),Vector2i(59,55))
  check(editor.draft.snapshot().count(2)==21,"native drag interpolates overlapping square footprints without gaps or duplicates")
  await shot("terrain-brush-stroke-"+str(int(factor*100)))
  await click(editor.undo_button);check(editor.draft.snapshot()==raw,"one native Undo reverses whole multi-center drag")
 settings.apply_settings(original,false);DisplayServer.warp_mouse(cursor)
 print("%s: terrain brush native input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
