extends SceneTree
const Native=preload("res://tests/native_window_input.gd")
const F=preload("res://tests/task_marker_fixture.gd")
const L=preload("res://scripts/system/blueprint_library.gd")
const X=preload("res://scripts/system/blueprint_exchange.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:int=0
var failures:int=0
var tool:Node
var _saved_cursor:Vector2i
func _initialize()->void:call_deferred("_run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+message)
func _click(control:Control)->void:
 if tool!=null and tool.scroll.is_ancestor_of(control):tool.scroll.ensure_control_visible(control)
 await process_frame;await process_frame
 root.grab_focus();control.get_window().grab_focus();await process_frame;await process_frame
 var view:Viewport=control.get_viewport();var point:Vector2=control.get_global_rect().get_center();var target:Dictionary=Native.route(view,point)
 Native.warp(target);await process_frame;await process_frame;Native.motion(target);await process_frame
 if control is Button and control.get_window()==tool.exchange_dialog:print("PICKER_HOVER ",control.is_hovered())
 for pressed:bool in [true,false]:
  Native.button(target,pressed);await process_frame;await physics_frame;await process_frame
func _key(view:Viewport,key:Key,ctrl:bool=false,unicode:int=0)->void:
 var target:Dictionary=Native.route(view)
 for pressed:bool in [true,false]:
  Native.key(target,key,pressed,ctrl,unicode);await process_frame
func _filename(value:String)->void:
 var line:LineEdit=tool.exchange_dialog.get_line_edit();await _click(line)
 await _key(line.get_viewport(),KEY_A,true)
 for letter:String in value:await _key(line.get_viewport(),letter.to_upper().unicode_at(0) as Key,false,letter.unicode_at(0))
 check(line.text==value,"real file-picker keyboard input replaces the filename exactly")
func _choose(value:String)->void:
 await _filename(value)
 if tool.exchange_dialog.file_mode==FileDialog.FILE_MODE_OPEN_FILE:
  await _key(tool.exchange_dialog.get_line_edit().get_viewport(),KEY_ENTER)
 else:await _click(tool.exchange_dialog.get_ok_button())
 var deadline:int=Time.get_ticks_msec()+30000
 while tool.exchange_dialog.visible and Time.get_ticks_msec()<deadline:await process_frame
 check(not tool.exchange_dialog.visible,"real file-picker confirmation closes modal")
func _visible_confirmation(node:Node)->ConfirmationDialog:
 for child:Node in node.get_children(true):
  if child is ConfirmationDialog and child!=tool.exchange_dialog and child.visible:return child
  var nested:ConfirmationDialog=_visible_confirmation(child)
  if nested!=null:return nested
 return null
func _run()->void:
 _saved_cursor=DisplayServer.mouse_get_position()
 root.size=Vector2i(1280,720)
 var seed:Dictionary={"name":"Łuk z bramą","entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.STONE),"rotation":0}]}
 var second:Dictionary=seed.duplicate(true);second.name="Pozostały projekt"
 check(L.write_file([seed,second])==OK,"independent private library has two preserved designs")
 var scene:Node3D=F.create(self);current_scene=scene
 var world:VoxelWorldManager=scene.get_node("VoxelWorldManager");world.enable_controls=true
 var player:PlayerController=scene.get_node("PlayerController");player.set_physics_process(true)
 tool=player.get_node("BlueprintLibraryTool")
 var flow:GameFlowManager=scene.get_node("GameFlowManager")
 var settings=root.get_node("SettingsManager");var old_settings:Dictionary=settings.get_settings()
 # Fixture camera smoothing is unrelated to file operations; retain exact whole-world assertions.
 scene.get_node("CameraBase").set_process(false);scene.get_node("CameraBase").set_physics_process(false)
 var initial_world:Dictionary=world.serialize()
 var before:PackedByteArray=var_to_bytes(initial_world);var next_id:int=world._entity_registry.next_id
 var directory:String=ProjectSettings.globalize_path("res://output")
 tool.exchange_dialog.current_dir=directory
 await process_frame;await process_frame
 await _click(tool.toggle)
 check(tool.panel.visible and not tool.import_button.disabled and not tool.export_button.disabled,"real library exposes both exchange actions")
 var last_filename:String=""
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=settings.get_settings();values.ui_scale=factor;values.resolution=Vector2i(1280,720)
  check(settings.apply_settings(values,false)==OK,"supported interface scale applied without writing user preferences")
  await process_frame;await process_frame
  tool.names.select(0)
  var library_before:PackedByteArray=FileAccess.get_file_as_bytes(L.PATH)
  var filename:String="sharedR-%d-%d.json" % [OS.get_process_id(),int(factor*100)]
  last_filename=filename
  var path:String=directory.path_join(filename)
  await _click(tool.export_button)
  check(tool.exchange_dialog.visible and tool.exchange_dialog.exclusive and tool.exchange_dialog.file_mode==FileDialog.FILE_MODE_SAVE_FILE,"real Export opens exclusive file picker at supported scale")
  check(tool.exchange_dialog.size.x<=root.size.x and tool.exchange_dialog.size.y<=root.size.y,"file-picker fits current window")
  if tool.exchange_dialog.is_embedded():check(root.get_visible_rect().encloses(Rect2(Vector2(tool.exchange_dialog.position),Vector2(tool.exchange_dialog.size))),"embedded file-picker fits scaled canvas without clipping")
  await RenderingServer.frame_post_draw
  tool.exchange_dialog.get_texture().get_image().save_png("res://output/blueprint-exchange-picker-%d.png" % int(factor*100))
  await _choose(filename)
  check(X.read_file(path).get("design")==seed,"actual Export writes selected project only, not unrelated library")
  check(FileAccess.get_file_as_bytes(L.PATH)==library_before,"export preserves exact user-library bytes")
  var prior_count:int=tool.designs.size()
  await _click(tool.import_button)
  check(tool.exchange_dialog.visible and tool.exchange_dialog.file_mode==FileDialog.FILE_MODE_OPEN_FILE,"real Import opens a file picker")
  await _choose(filename)
  check(tool.designs.size()==prior_count+1 and tool.designs[0]==seed and tool.designs[1]==second,"actual import appends without overwriting either existing design")
  check(tool.names.selected==tool.designs.size()-1 and tool.designs[-1].name==seed.name+" ("+str(prior_count)+")","colliding name is uniquely suffixed and new design selected")
  check(L.read_file().get("designs")==tool.designs,"import is persisted before reporting success")
  if var_to_bytes(world.serialize())!=before:
   var probe=FileAccess.open("res://output/world-after-picker-%d.var" % int(factor*100),FileAccess.WRITE);probe.store_var(world.serialize());probe.close()
   probe=FileAccess.open("res://output/world-before-picker.var",FileAccess.WRITE);probe.store_var(initial_world);probe.close()
  check(var_to_bytes(world.serialize())==before and world._entity_registry.next_id==next_id,"file-picker typing including R and confirmation never sends world orders or allocates IDs")
  check(root.get_visible_rect().encloses(tool.panel.get_global_rect()) and not tool.panel.get_global_rect().intersects(player._hud.task_list_panel.get_global_rect()),"scrollable library still fits above task cards at supported scale")
 var values:Dictionary=settings.get_settings();values.ui_scale=1.0;settings.apply_settings(values,false);await process_frame;await process_frame
 tool.names.select(0)
 await _click(tool.export_button)
 var unicode_filename:String=tool.exchange_dialog.current_file
 check(unicode_filename.contains("Łuk") and unicode_filename.ends_with(".json"),"default export name preserves readable Unicode caption")
 await _click(tool.exchange_dialog.get_ok_button());await process_frame;await process_frame
 check(not tool.exchange_dialog.visible and X.read_file(directory.path_join(unicode_filename)).get("design")==seed,"actual default Unicode filename exports without manual ASCII replacement")
 var export_before:PackedByteArray=FileAccess.get_file_as_bytes(directory.path_join(last_filename))
 tool.names.select(1)
 await _click(tool.export_button);await _filename(last_filename);await _click(tool.exchange_dialog.get_ok_button())
 await process_frame;await process_frame
 var overwrite:ConfirmationDialog=_visible_confirmation(tool.exchange_dialog)
 check(overwrite!=null,"existing export requires a real overwrite confirmation")
 if overwrite!=null:
  await RenderingServer.frame_post_draw;overwrite.get_texture().get_image().save_png("res://output/blueprint-exchange-overwrite.png")
  await _click(overwrite.get_cancel_button())
 check(FileAccess.get_file_as_bytes(directory.path_join(last_filename))==export_before,"canceling overwrite preserves exact previous exported design")
 await _click(tool.exchange_dialog.get_cancel_button())
 check(not tool.exchange_dialog.visible,"cancel exits pending export after overwrite refusal")
 var preserved:PackedByteArray=FileAccess.get_file_as_bytes(L.PATH);var count:int=tool.designs.size()
 await _click(tool.import_button);await _click(tool.exchange_dialog.get_cancel_button())
 check(not tool.exchange_dialog.visible and FileAccess.get_file_as_bytes(L.PATH)==preserved and tool.designs.size()==count,"real Cancel preserves memory and disk library")
 tool._exchange_file_selected(directory.path_join("unused.json"))
 check(FileAccess.get_file_as_bytes(L.PATH)==preserved,"stale callback after canceled picker is inert")
 var invalid_path:String=directory.path_join("bad-project.json");var file=FileAccess.open(invalid_path,FileAccess.WRITE);file.store_string("{broken");file.close()
 await _click(tool.import_button);await _choose("bad-project.json")
 check(tool.designs.size()==count and FileAccess.get_file_as_bytes(L.PATH)==preserved and tool.details.text.contains("Nie można odczytać"),"malformed selected file reports concrete failure and preserves complete library")
 await RenderingServer.frame_post_draw;root.get_texture().get_image().save_png("res://output/blueprint-exchange-invalid.png")
 await _click(tool.import_button);check(flow.pause_game(),"ordinary Pause can interrupt open picker")
 check(not tool.exchange_dialog.visible and FileAccess.get_file_as_bytes(L.PATH)==preserved,"Pause closes picker without importing or losing data")
 flow.resume_game();await process_frame;await process_frame
 var external:Dictionary=seed.duplicate(true);external.name="Projekt dodany w innym oknie"
 var disk_designs:Array=tool.designs.duplicate(true);disk_designs.append(external)
 await _click(tool.import_button)
 check(L.write_file(disk_designs)==OK,"fixture simulates valid external library edit while picker remains open")
 await _choose(last_filename)
 check(tool.designs.size()==disk_designs.size()+1 and tool.designs[-2]==external and L.read_file().get("designs")==tool.designs,"import merges with fresh disk library and preserves external project")
 await _click(tool.import_button)
 file=FileAccess.open(L.PATH,FileAccess.WRITE);file.store_string("{preserved broken library");file.close()
 await _choose(last_filename)
 check(tool.load_error!=OK and tool.import_button.disabled and tool.export_button.disabled and FileAccess.get_file_as_string(L.PATH)=="{preserved broken library","library corrupted while picker open is preserved and all further writes locked")
 settings.apply_settings(old_settings,false)
 tool._cancel_exchange();scene.queue_free();await process_frame;await process_frame;tool=null
 file=FileAccess.open(L.PATH,FileAccess.WRITE);file.store_string("{preserved broken library");file.close()
 scene=F.create(self);current_scene=scene;world=scene.get_node("VoxelWorldManager");world.enable_controls=true;tool=scene.get_node("PlayerController/BlueprintLibraryTool")
 await process_frame;await process_frame;await _click(tool.toggle)
 check(tool.import_button.disabled and tool.export_button.disabled,"existing broken library disables exchange instead of replacing it")
 await _click(tool.import_button)
 check(not tool.exchange_dialog.visible and FileAccess.get_file_as_string(L.PATH)=="{preserved broken library","clicking disabled Import leaves exact corrupt bytes recoverable")
 tool._cancel_exchange();scene.queue_free();await process_frame;await process_frame;tool=null
 check(L.write_file([seed])==OK,"private fixture restores valid library before scene-transition probe")
 scene=F.create(self);current_scene=scene;world=scene.get_node("VoxelWorldManager");world.enable_controls=true;tool=scene.get_node("PlayerController/BlueprintLibraryTool");flow=scene.get_node("GameFlowManager")
 await process_frame;await process_frame;await _click(tool.toggle);await _click(tool.export_button)
 check(tool.exchange_dialog.visible,"picker is open before ordinary return to menu")
 var old_scene:WeakRef=weakref(scene)
 flow.return_to_menu()
 var deadline:int=Time.get_ticks_msec()+30000
 while is_instance_valid(scene) and Time.get_ticks_msec()<deadline:await process_frame
 check(old_scene.get_ref()==null and current_scene!=null and current_scene.scene_file_path=="res://scenes/main_menu.tscn","ordinary scene transition releases open picker and original world")
 check(L.read_file().get("designs")==[seed],"scene transition with picker open preserves independent library")
 tool=null
 DisplayServer.warp_mouse(_saved_cursor)
 print("%s: blueprint exchange input (%d checks,%d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(0 if failures==0 else 1)
