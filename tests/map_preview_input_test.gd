extends "res://tests/map_preview_test.gd"
const Native=preload("res://tests/native_window_input.gd")
func click(control:Control)->void:
 root.grab_focus();await frames(2)
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center());Native.warp(target);Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame
 await frames()
func wheel(target:Dictionary)->void:
 for pressed:bool in [true,false]:
  var event:=InputEventMouseButton.new();event.window_id=target.window_id;event.position=target.pixel;event.global_position=target.pixel;event.button_index=MOUSE_BUTTON_WHEEL_UP;event.pressed=pressed;Input.parse_input_event(event);await process_frame
 await frames()
func drag(preview:Node)->void:
 var point:Vector2=preview.surface.get_global_rect().get_center();var first:Dictionary=Native.route(root,point)
 Native.warp(first);Native.motion(first);await process_frame;Native.button(first,true);await process_frame
 var last:Dictionary=Native.route(root,point+Vector2(75,35));Native.warp(last)
 var event:=InputEventMouseMotion.new();event.window_id=last.window_id;event.position=last.pixel;event.global_position=last.pixel;event.relative=last.pixel-first.pixel;event.button_mask=MOUSE_BUTTON_MASK_LEFT;Input.parse_input_event(event);await frames()
 Native.button(last,false);await frames()
func pan(preview:Node)->void:
 var point:Vector2=preview.surface.get_global_rect().get_center();var first:Dictionary=Native.route(root,point);var last:Dictionary=Native.route(root,point+Vector2(60,-25))
 Native.warp(first);Native.motion(first);await process_frame
 var down:=InputEventMouseButton.new();down.window_id=first.window_id;down.position=first.pixel;down.global_position=first.pixel;down.button_index=MOUSE_BUTTON_MIDDLE;down.button_mask=MOUSE_BUTTON_MASK_MIDDLE;down.pressed=true;Input.parse_input_event(down);await process_frame
 Native.warp(last);var motion:=InputEventMouseMotion.new();motion.window_id=last.window_id;motion.position=last.pixel;motion.global_position=last.pixel;motion.relative=last.pixel-first.pixel;motion.button_mask=MOUSE_BUTTON_MASK_MIDDLE;Input.parse_input_event(motion);await frames()
 var up:=InputEventMouseButton.new();up.window_id=last.window_id;up.position=last.pixel;up.global_position=last.pixel;up.button_index=MOUSE_BUTTON_MIDDLE;up.pressed=false;Input.parse_input_event(up);await frames()
func shot(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/map-preview-"+name+".png")==OK,"actual 3D preview image captured")
func run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 change_scene_to_file("res://scenes/main_menu.tscn");await frames(8)
 var editor:Node=current_scene.get_node("TerrainEditor");editor.open_editor();var preview:Node=editor.get_node("MapPreview");var data:Dictionary=fixture();editor.draft.configure(data.raw,data.metadata);editor.refresh()
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=previous.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=factor;check(settings.apply_settings(values,false)==OK,"3D preview supported UI scale applies");await frames()
  check(root.get_visible_rect().encloses(preview.open_button.get_global_rect()),"3D preview entry fits authoring palette")
  await click(preview.open_button);await wait_preview(preview)
  check(preview.visible and preview.terrain.mesh.get_surface_count()==2,"native entry displays actual layered draft mesh")
  for control:Control in [preview.close_button,preview.fit_button,preview.surface,preview.status]:check(root.get_visible_rect().encloses(control.get_global_rect()),"3D preview controls fit scaled viewport")
  var origin:Vector3=preview.camera.position;var initial:float=preview.distance
  await shot("fit-"+str(int(factor*100)))
  await drag(preview);check(preview.camera.position.distance_to(origin)>1.0 and not preview.dragging,"native drag orbits camera and releases capture")
  var target:Dictionary=Native.route(root,preview.surface.get_global_rect().get_center());Native.warp(target);Native.motion(target);await process_frame;await wheel(target)
  check(preview.distance<initial,"native wheel zooms actual 3D camera")
  var old_center:Vector3=preview.center;await pan(preview)
  check(preview.center.distance_to(old_center)>0.1 and not preview.panning,"native middle drag pans camera without editing")
  await shot("orbit-"+str(int(factor*100)))
  var contained:bool=true
  await click(preview.fit_button)
  for index:int in range(8):contained=contained and Rect2(Vector2(-2,-2),Vector2(preview.viewport.size)+Vector2(4,4)).has_point(preview.camera.unproject_position(preview._fit_bounds.get_endpoint(index)))
  check(contained,"native fit includes all actual corners at supported UI scale")
  check(is_equal_approx(preview.distance,initial) and preview.camera.position.is_equal_approx(origin),"native fit resets orbit and frames whole map")
  for pressed:bool in [true,false]:Native.key(Native.route(root),KEY_ESCAPE,pressed);await frames()
  check(not preview.visible and editor.visible,"native Escape closes preview and retains authoring panel")
  check(editor.draft.snapshot()==data.raw and editor.draft.definition_snapshot()==data.metadata and not editor.draft.can_undo(),"orbit, zoom, fitting and Escape never mutate draft or history")
 var blank:=PackedByteArray();blank.resize(Grid.VOLUME);editor.draft.configure(blank);editor.refresh();await click(preview.open_button);await wait_preview(preview);await shot("empty-150");await click(preview.close_button)
 check(editor.visible and not preview.visible,"native close returns from empty preview")
 settings.apply_settings(previous,false);DisplayServer.warp_mouse(cursor);finish()
