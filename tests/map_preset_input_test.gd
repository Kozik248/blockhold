extends SceneTree
const Native=preload("res://tests/native_window_input.gd")
const Preset=preload("res://scripts/system/map_preset.gd")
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
 check(root.get_texture().get_image().save_png("res://output/"+caption+".png")==OK,"actual native map preset capture")
func _run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var settings:Node=root.get_node("SettingsManager");var original_settings:Dictionary=settings.get_settings()
 var values:Dictionary=original_settings.duplicate(true);values.window_mode=2;values.resolution=Vector2i(1280,720);values.ui_scale=1.0
 check(settings.apply_settings(values,false)==OK,"private native preset window configured")
 change_scene_to_file("res://scenes/main_menu.tscn")
 for frame:int in range(5):await process_frame
 menu=current_scene;tool=menu.get_node("MapPresetTool")
 var manager:Node=root.get_node("SaveManager");check(manager.select_slot(2),"private selected save slot prepared")
 menu._mode.select(1);menu._mode.item_selected.emit(1);menu._profile.select(1);menu._profile.item_selected.emit(1)
 var directory:String=ProjectSettings.globalize_path("res://output");tool.dialog.current_dir=directory
 var expected:Dictionary=Preset.make(12345,"siege.v1")
 check(Preset.write_file(expected,directory+"/input-map.json")==OK,"private portable map prepared")
 for factor:float in [0.75,1.0,1.25,1.5]:
  values=settings.get_settings();values.ui_scale=factor;check(settings.apply_settings(values,false)==OK,"supported menu scale applies")
  menu._seed_input.text="42";menu._layout.select(0)
  menu.get_node("Center/Card").ensure_control_visible(tool.import_button)
  await process_frame;await process_frame
  check(root.get_visible_rect().encloses(tool.import_button.get_global_rect()) and root.get_visible_rect().encloses(tool.export_button.get_global_rect()) and not tool.import_button.get_global_rect().intersects(menu._seed_input.get_global_rect()) and not tool.export_button.get_global_rect().intersects(menu._seed_input.get_global_rect()),"compact map controls and seed field remain separate inside viewport")
  await click(tool.import_button)
  check(tool.dialog.visible and tool.dialog.file_mode==FileDialog.FILE_MODE_OPEN_FILE,"real map import click opens file picker")
  check(Vector2i(tool.dialog.size).x<=int(root.get_visible_rect().size.x) and Vector2i(tool.dialog.size).y<=int(root.get_visible_rect().size.y),"map picker fits logical viewport at each scale")
  await capture("map-preset-picker-"+str(int(factor*100)))
  await choose("input-map.json")
  check(not tool.dialog.visible and menu._seed_input.text=="12345" and menu._layout.get_item_metadata(menu._layout.selected)=="siege.v1","actual import applies exact seed and registered layout")
  check(menu._mode.selected==1 and menu._profile.get_item_metadata(menu._profile.selected)=="training.v1" and manager.active_slot==2,"import preserves selected mode, Training and save slot")
  check(menu._status.get_theme_color("font_color")==Palette.GOLD,"actual completed import has ordinary confirmation accent at every scale")
  if factor==1.0:await capture("map-preset-import-success")
  await click(tool.export_button)
  check(tool.dialog.visible and tool.dialog.file_mode==FileDialog.FILE_MODE_SAVE_FILE,"real export click opens save picker")
  var filename:String="map-"+str(int(factor*100))+".json";await choose(filename)
  check(not tool.dialog.visible and Preset.read_file(directory+"/"+filename).get("preset")==expected,"native export produces exact portable map at each scale")
  check(menu._status.get_theme_color("font_color")==Palette.GOLD,"actual completed export has ordinary confirmation accent at every scale")
 values=settings.get_settings();values.ui_scale=1.0;settings.apply_settings(values,false)
 var preference_before:PackedByteArray=FileAccess.get_file_as_bytes(manager.PREFERENCES)
 var autosave_before:bool=manager.autosave_enabled
 check(DirAccess.make_dir_absolute(manager.PREFERENCES+".tmp")==OK,"private preference destination blocked for actual UI failure")
 await click(menu.save_options.autosave_toggle)
 check(menu._status.get_theme_color("font_color")==Palette.RED and menu._status.text.contains("Nie udało"),"real preference write failure after successful map import restores error accent")
 check(manager.autosave_enabled==autosave_before and FileAccess.get_file_as_bytes(manager.PREFERENCES)==preference_before,"failed preference write preserves exact bytes and autosave setting")
 await capture("menu-preference-error-after-import")
 check(DirAccess.remove_absolute(manager.PREFERENCES+".tmp")==OK,"only owned preference block removed")
 await click(tool.import_button);await choose("input-map.json")
 check(menu._status.get_theme_color("font_color")==Palette.GOLD,"successful map import after preference failure restores ordinary accent")
 await capture("map-preset-success-after-error")
 var before:Array=[menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected,manager.active_slot]
 var cases:Array=[["format","wrong","plik mapy Blockhold"],["version",2,"wersja formatu"],["generator","other.v2","generatora terenu"],["seed",0,"ziarno"],["layout","unknown","układu terenu"],["entities",[],"nieobsługiwane dane"]]
 for index:int in range(cases.size()):
  var item:Array=cases[index];var bad:Dictionary=Preset.make(12345,"siege.v1");bad[item[0]]=item[1]
  var filename:String="unsupported-"+str(index)+".json";var path:String=directory+"/"+filename
  var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(bad));file.close();var bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
  await click(tool.import_button);await choose(filename)
  check(menu._status.text.contains(item[2]) and [menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected,manager.active_slot]==before,"native rejected import explains exact incompatibility and preserves configuration")
  check(FileAccess.get_file_as_bytes(path)==bytes,"rejected native import preserves source file bytes")
  if item[0] in ["version","generator"]:await capture("map-preset-unsupported-"+str(item[0]))
 var large:=FileAccess.open(directory+"/large.json",FileAccess.WRITE);large.store_string(" ".repeat(Preset.MAX_BYTES+1));large.close()
 await click(tool.import_button);await choose("large.json")
 check(menu._status.text.contains("4096") and [menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected,manager.active_slot]==before,"native oversized input reports byte limit and preserves configuration")
 await capture("map-preset-too-large")
 var invalid:=FileAccess.open(directory+"/bad.json",FileAccess.WRITE);invalid.store_string("{broken");invalid.close()
 await click(tool.import_button);await choose("bad.json")
 check([menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected,manager.active_slot]==before and menu._status.text.contains("Poprzednie"),"bad import preserves all menu configuration and reports rejection")
 check(menu._status.text.contains("JSON") and menu._status.get_theme_color("font_color")==Palette.RED,"native malformed input reports JSON syntax rather than version incompatibility")
 await capture("map-preset-invalid")
 await click(tool.import_button);await key(tool.dialog,KEY_ESCAPE)
 check(not tool.dialog.visible and [menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected,manager.active_slot]==before,"native Escape cancels picker without configuration changes")
 menu._seed_input.text="42";menu._layout.select(0)
 tool.selected_file(directory+"/input-map.json") # Deliberate late callback, not an input claim.
 check(menu._seed_input.text=="42" and menu._layout.selected==0,"late callback after native Escape cannot import canceled map")
 menu._layout.select(2)
 menu._seed_input.text="";await click(tool.export_button)
 check(not tool.dialog.visible and menu._status.text.contains("jawnego ziarna"),"random blank seed cannot silently export a different map")
 menu._seed_input.text="12345"
 var temporary:=FileAccess.open(directory+"/blocked.json.tmp",FileAccess.WRITE);temporary.store_string("keep recovery");temporary.close()
 await click(tool.export_button);await choose("blocked.json")
 check(not FileAccess.file_exists(directory+"/blocked.json") and FileAccess.get_file_as_string(directory+"/blocked.json.tmp")=="keep recovery" and menu._status.text.contains("Nie udało"),"failed export preserves existing recovery bytes and shows retry")
 check(menu._status.text.contains(".tmp") and menu._status.get_theme_color("font_color")==Palette.RED,"native recovery refusal identifies preserved sidecar and alternate export name")
 await capture("map-preset-write-failed")
 check(DirAccess.remove_absolute(directory+"/blocked.json.tmp")==OK,"only private recovery fixture removed")
 await click(tool.export_button);await choose("blocked.json")
 check(Preset.read_file(directory+"/blocked.json").get("preset")==expected,"actual export retry succeeds after owned fixture removal")
 tool.dialog.current_dir=OS.get_user_data_dir()
 await click(tool.export_button);await choose("map-preset-denied.json")
 check(not FileAccess.file_exists("user://map-preset-denied.json") and menu._status.text.contains("zapisów i ustawień"),"native export refuses active save profile and explains safe folder choice")
 check([menu._seed_input.text,menu._layout.selected,menu._mode.selected,menu._profile.selected,manager.active_slot]==before,"protected profile refusal preserves selected configuration")
 await capture("map-preset-profile-protected")
 tool.dialog.current_dir=directory;tool.dialog.invalidate()
 var exported:PackedByteArray=FileAccess.get_file_as_bytes(directory+"/blocked.json")
 await click(tool.export_button);await choose("blocked.json")
 var overwrite:ConfirmationDialog=confirmation(tool.dialog)
 check(overwrite!=null,"overwriting an existing preset requires real confirmation")
 if overwrite!=null:await click(overwrite.get_cancel_button())
 await key(tool.dialog,KEY_ESCAPE)
 check(FileAccess.get_file_as_bytes(directory+"/blocked.json")==exported,"cancel overwrite preserves original exported bytes")
 await click(tool.import_button);await choose("input-map.json")
 var menu_id:int=menu.get_instance_id()
 await click(menu._start)
 var deadline:int=Time.get_ticks_msec()+1200000
 while (current_scene==null or current_scene.get_instance_id()==menu_id) and Time.get_ticks_msec()<deadline:await process_frame
 var world:Node=current_scene.get_node_or_null("VoxelWorldManager")
 check(world!=null,"ordinary Start launches imported map rather than loading saved session")
 if world!=null:
  while (world.is_world_generating() or world.is_world_loading() or not world.game_session.active) and Time.get_ticks_msec()<deadline:await process_frame
  check(world.last_island_seed==12345 and world.map_layout=="siege.v1" and world.island_anchors.size()==12,"actual generated world matches imported map identity")
  check(world.game_session.rule_profile=="training.v1" and world.get_workers().size()==4 and world.get_home_crystal().health==100,"new match preserves chosen Training and ordinary paid start")
  await capture("map-preset-started")
 settings.apply_settings(original_settings,false);DisplayServer.warp_mouse(cursor)
 print("%s: generated map preset native input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
