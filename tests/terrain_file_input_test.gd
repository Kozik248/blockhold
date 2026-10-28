extends SceneTree
const Native=preload("res://tests/native_window_input.gd")
const Document=preload("res://scripts/system/terrain_document.gd")
const Palette=preload("res://scripts/ui/game_menu_theme.gd")
var checks:=0
var failures:=0
var menu:Node
var tool:Node
func _initialize()->void:call_deferred("_run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func click(control:Control)->void:
 if menu!=null and is_instance_valid(menu) and menu.get_node("Center/Card").is_ancestor_of(control):
  menu.get_node("Center/Card").ensure_control_visible(control)
 await process_frame;await process_frame
 root.grab_focus();control.get_window().grab_focus();await process_frame;await process_frame
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center())
 Native.warp(target);await process_frame;Native.motion(target);await process_frame
 for pressed:bool in [true,false]:Native.button(target,pressed);await process_frame;await physics_frame;await process_frame
func key(view:Viewport,code:Key,ctrl:bool=false,unicode:int=0)->void:
 var target:Dictionary=Native.route(view)
 for pressed:bool in [true,false]:Native.key(target,code,pressed,ctrl,unicode);await process_frame
func choose(filename:String)->void:
 var line:LineEdit=tool.dialog.get_line_edit();await click(line);await key(line.get_viewport(),KEY_A,true)
 for letter:String in filename:await key(line.get_viewport(),letter.to_upper().unicode_at(0) as Key,false,letter.unicode_at(0))
 check(line.text==filename,"native picker typing preserves exact filename")
 if tool.dialog.file_mode==FileDialog.FILE_MODE_OPEN_FILE:await key(line.get_viewport(),KEY_ENTER)
 else:await click(tool.dialog.get_ok_button())
 await process_frame;await process_frame
func confirmation(node:Node)->ConfirmationDialog:
 for child:Node in node.get_children(true):
  if child is ConfirmationDialog and child!=tool.dialog and child.visible:return child
  var nested:ConfirmationDialog=confirmation(child)
  if nested!=null:return nested
 return null
func capture(caption:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/"+caption+".png")==OK,"actual native terrain file picker capture")
func _run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var original:Dictionary=settings.get_settings()
 var values:Dictionary=original.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=1.0
 check(settings.apply_settings(values,false)==OK,"private window configured for native terrain file input")
 change_scene_to_file("res://scenes/main_menu.tscn")
 for frame in range(6):await process_frame
 menu=current_scene
 var editor:Node=menu.get_node("TerrainEditor");tool=editor.get_node_or_null("TerrainFileTool")
 check(tool!=null,"ordinary terrain editor has file controls")
 if tool==null:finish();return
 var folder:String=ProjectSettings.globalize_path("res://output");tool.dialog.current_dir=folder
 var cell:=Vector3i(50,20,50)
 for factor:float in [0.75,1.0,1.25,1.5]:
  values=original.duplicate(true);values.ui_scale=factor;values.window_mode=2;values.resolution=Vector2i(1280,720)
  check(settings.apply_settings(values,false)==OK,"supported native terrain file scale applies")
  await click(editor.open_button)
  for button:Button in [tool.save_button,tool.load_button,editor.close_button]:
   check(root.get_visible_rect().encloses(button.get_global_rect()),"file and close controls fit supported scale")
  editor.draft.apply_cells([{"cell":cell,"material":2}]);editor.refresh()
  var filename:String="native-terrain-"+str(int(factor*100))+".json"
  await click(tool.save_button)
  check(tool.dialog.visible and tool.active and tool.dialog.file_mode==FileDialog.FILE_MODE_SAVE_FILE,"native save click opens real terrain picker")
  check(tool.dialog.size.x<=int(root.get_visible_rect().size.x) and tool.dialog.size.y<=int(root.get_visible_rect().size.y),"terrain file picker fits logical viewport")
  await capture("terrain-file-picker-"+str(int(factor*100)))
  await choose(filename)
  var result:Dictionary=Document.read_file(folder+"/"+filename)
  check(result.error==OK and result.voxels==editor.draft.snapshot() and not tool.dialog.visible,"native typed save writes exact full terrain document")
  check(tool.feedback.visible and tool.feedback.get_theme_color("font_color")==Palette.GOLD,"successful save visibly confirms completion")
  editor.draft.apply_cells([{"cell":cell,"material":3}]);editor.refresh()
  await click(tool.load_button)
  check(tool.dialog.visible and tool.dialog.file_mode==FileDialog.FILE_MODE_OPEN_FILE,"native load click opens ordinary file picker")
  await choose(filename)
  check(editor.draft.material_at(cell)==2 and not editor.draft.can_undo() and not tool.dialog.visible,"native typed import replaces terrain and prior history")
  await click(tool.load_button);await key(tool.dialog,KEY_ESCAPE)
  for frame in range(3):await process_frame
  var revision:int=editor.draft.revision;tool.selected_file(folder+"/"+filename)
  check(not tool.active and not tool.dialog.visible and editor.draft.revision==revision,"native Escape cancels selection and rejects stale callback")
  await capture("terrain-file-loaded-"+str(int(factor*100)))
  await click(editor.close_button)
  check(menu._center.visible and not editor.visible,"native close returns to ordinary menu")
 await click(editor.open_button)
 var file:=FileAccess.open(folder+"/invalid-terrain.json",FileAccess.WRITE);file.store_string("{bad");file.close()
 editor.draft.apply_cells([{"cell":cell,"material":3}]);editor.refresh()
 var before:PackedByteArray=editor.draft.snapshot();var revision:int=editor.draft.revision
 await click(tool.load_button);await choose("invalid-terrain.json")
 check(editor.draft.snapshot()==before and editor.draft.revision==revision and editor.draft.can_undo(),"actual malformed-file import preserves draft bytes and undo history")
 check(tool.feedback.get_theme_color("font_color")==Palette.RED and tool.feedback.text.contains("zachowano"),"native import error visibly explains preserved work")
 await capture("terrain-file-invalid")
 await click(editor.undo_button)
 check(editor.draft.material_at(cell)==2,"undo remains usable after failed native import")
 await click(tool.save_button);await choose("native-terrain-100.json")
 var overwrite:ConfirmationDialog=confirmation(tool.dialog)
 check(overwrite!=null,"existing document requires ordinary overwrite confirmation")
 if overwrite!=null:await click(overwrite.get_cancel_button())
 tool.cancel()
 check(Document.read_file(folder+"/native-terrain-100.json").voxels==editor.draft.snapshot(),"cancelled overwrite preserves existing document")
 settings.apply_settings(original,false);DisplayServer.warp_mouse(cursor)
 finish()
func finish()->void:
 print("%s: terrain file native input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
