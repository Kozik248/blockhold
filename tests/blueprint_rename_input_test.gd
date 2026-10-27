extends SceneTree
const Native=preload("res://tests/native_window_input.gd")
const F=preload("res://tests/task_marker_fixture.gd")
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
var checks:=0
var failures:=0
var tool:Node
var rename:Node
var saved_cursor:Vector2i
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func design(caption:String,rotation:int=0)->Dictionary:
 return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.STONE),"rotation":rotation}]}
func _initialize()->void:call_deferred("_run")
func _click(control:Control)->void:
 if tool!=null and tool.scroll.is_ancestor_of(control):tool.scroll.ensure_control_visible(control)
 await process_frame;await process_frame
 root.grab_focus();control.get_window().grab_focus();await process_frame;await process_frame
 var view:=control.get_viewport();var point:=control.get_global_rect().get_center();var target:Dictionary=Native.route(view,point)
 Native.warp(target);await process_frame;await process_frame;Native.motion(target);await process_frame
 for pressed:bool in [true,false]:
  Native.button(target,pressed);await process_frame;await physics_frame;await process_frame
func _key(view:Viewport,key:Key,ctrl:bool=false,unicode:int=0)->void:
 var target:Dictionary=Native.route(view)
 for pressed:bool in [true,false]:
  Native.key(target,key,pressed,ctrl,unicode);await process_frame
func _type(value:String)->void:
 await _click(rename.editor);await _key(rename.editor.get_viewport(),KEY_A,true);await _key(rename.editor.get_viewport(),KEY_BACKSPACE)
 for letter:String in value:await _key(rename.editor.get_viewport(),letter.to_upper().unicode_at(0) as Key,false,letter.unicode_at(0))
func _capture(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/"+name+".png")==OK,"native rename image captured")
func _run()->void:
 saved_cursor=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var a:=design("Mur");var b:=design("Brama");var c:=design("Most")
 check(L.write_file([a,b])==OK,"independent library has selected and unrelated project")
 var scene:=F.create(self);current_scene=scene
 var world:=scene.get_node("VoxelWorldManager") as VoxelWorldManager;world.enable_controls=true
 var player:=scene.get_node("PlayerController") as PlayerController;player.set_physics_process(true);player.set_mode(PlayerController.Mode.BUILD)
 scene.get_node("CameraBase").set_process(false);scene.get_node("CameraBase").set_physics_process(false)
 tool=player.get_node("BlueprintLibraryTool");rename=tool.get_node("BlueprintRenameTool")
 tool.exchange_dialog.current_dir=ProjectSettings.globalize_path("res://output")
 var flow:=scene.get_node("GameFlowManager") as GameFlowManager
 var settings:=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 await process_frame;await process_frame;await _click(tool.toggle)
 check(tool.panel.visible and not tool.rename_button.disabled and not rename.dialog.visible,"rename starts hidden and real library offers action")
 tool.captured=c.entries.duplicate(true);tool._refresh()
 var before:=var_to_bytes(world.serialize());var next_id:=world._entity_registry.next_id;var rotation:int=player.block_rotation
 var selected:Dictionary=a.duplicate(true)
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=settings.get_settings();values.ui_scale=factor;values.resolution=Vector2i(1280,720)
  check(settings.apply_settings(values,false)==OK,"supported scale applied without saving user settings")
  await process_frame;await process_frame
  tool.names.select(0 if factor==0.75 else 1)
  await _click(tool.rename_button)
  check(rename.dialog.visible and rename.dialog.exclusive and rename.editor.text==selected.name,"real Rename opens prefilled exclusive draft")
  if rename.dialog.is_embedded():check(root.get_visible_rect().encloses(Rect2(Vector2(rename.dialog.position),Vector2(rename.dialog.size))),"rename popup fits scaled parent canvas")
  var caption:String="Wieża R"+str(int(factor*100))
  await _type(caption)
  check(rename.editor.text==caption,"real Unicode keyboard input includes world rotation key without leaking")
  if factor==0.75:check(L.write_file([b,selected,c])==OK,"external insertion and reorder occur while draft is open")
  await _capture("blueprint-rename-"+str(int(factor*100)))
  if factor in [0.75,1.25]:await _click(rename.dialog.get_ok_button())
  else:await _key(rename.editor.get_viewport(),KEY_ENTER)
  selected.name=caption
  check(not rename.dialog.visible and L.read_file().get("designs")==[b,selected,c] and tool.names.selected==1,"actual confirmation preserves disk additions and selects renamed project")
  check(tool.captured==c.entries and player.mode==PlayerController.Mode.BUILD and player.block_rotation==rotation,"rename preserves separate capture and previous player mode")
  check(var_to_bytes(world.serialize())==before and world._entity_registry.next_id==next_id,"rename typing and mouse input preserve exact world and IDs")
 await _click(tool.export_button)
 check(tool.exchange_dialog.visible and tool.exchange_dialog.current_file.contains(selected.name),"ordinary Export immediately uses renamed caption")
 await _key(tool.exchange_dialog.get_line_edit().get_viewport(),KEY_ESCAPE)
 check(not tool.exchange_dialog.visible,"real Escape cancels export after rename")
 var bytes:=FileAccess.get_file_as_bytes(L.PATH)
 await _click(tool.rename_button);await _type(b.name);await _click(rename.dialog.get_ok_button())
 check(rename.dialog.visible and rename.editor.text==b.name and rename.notice.text.contains("już istnieje") and FileAccess.get_file_as_bytes(L.PATH)==bytes,"duplicate name keeps editable draft and exact file")
 await _capture("blueprint-rename-duplicate")
 await _key(rename.editor.get_viewport(),KEY_ESCAPE)
 check(not rename.dialog.visible and rename.selected.is_empty() and FileAccess.get_file_as_bytes(L.PATH)==bytes,"real Escape cancels draft without opening pause or writing")
 check(flow.state==GameFlowManager.State.RUNNING,"dialog Escape does not pause the underlying game")
 await _click(tool.rename_button);await _type("");await _click(rename.dialog.get_ok_button())
 check(rename.dialog.visible and rename.editor.text.is_empty() and FileAccess.get_file_as_bytes(L.PATH)==bytes,"empty name is rejected through actual confirmation")
 await _capture("blueprint-rename-invalid");await _click(rename.dialog.get_cancel_button())
 check(not rename.dialog.visible and FileAccess.get_file_as_bytes(L.PATH)==bytes,"real Cancel preserves original caption")
 await _click(tool.rename_button);await _type("Ż".repeat(65))
 check(rename.editor.text=="Ż".repeat(64),"editor enforces existing64-character Unicode limit")
 await _click(rename.dialog.get_cancel_button())
 await _click(tool.rename_button);await _type("Ocalały projekt")
 var file:=FileAccess.open(L.PATH+".tmp",FileAccess.WRITE);file.store_string("test-owned rename recovery");file.close()
 await _click(rename.dialog.get_ok_button())
 check(rename.dialog.visible and rename.editor.text=="Ocalały projekt" and FileAccess.get_file_as_bytes(L.PATH)==bytes,"failed write keeps name draft and original library")
 check(FileAccess.get_file_as_string(L.PATH+".tmp")=="test-owned rename recovery","rename write failure preserves recovery bytes")
 await _capture("blueprint-rename-write-failed")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH+".tmp"));await _click(rename.dialog.get_ok_button());selected.name="Ocalały projekt"
 check(not rename.dialog.visible and L.read_file().get("designs")==[b,selected,c],"actual retry after explicit test-owned recovery cleanup persists new caption")
 await _click(tool.rename_button)
 var replacement:=selected.duplicate(true);replacement.entries[0].rotation=1
 check(L.write_file([b,replacement,c])==OK,"external replacement occurs during open name draft")
 bytes=FileAccess.get_file_as_bytes(L.PATH);await _type("Nie nadpisuj");await _click(rename.dialog.get_ok_button())
 check(not rename.dialog.visible and tool.designs==[b,replacement,c] and FileAccess.get_file_as_bytes(L.PATH)==bytes,"actual stale-target confirmation preserves replacement and refreshes list")
 tool.scroll.ensure_control_visible(tool.details);await process_frame;await process_frame;await _capture("blueprint-rename-conflict")
 await _click(tool.rename_button)
 check(rename.dialog.visible and flow.pause_game(),"ordinary pause request occurs with open draft")
 check(not rename.dialog.visible and rename.selected.is_empty() and FileAccess.get_file_as_bytes(L.PATH)==bytes,"pause cancels draft and pending write")
 check(flow.resume_game(),"ordinary resume returns to gameplay")
 check(var_to_bytes(world.serialize())==before and world._entity_registry.next_id==next_id,"all rename failures and retries preserve exact world and IDs")
 await _click(tool.rename_button)
 check(world.deserialize(world.serialize())==OK,"ordinary world Save/Load is accepted while rename is open")
 check(not rename.dialog.visible and rename.selected.is_empty() and FileAccess.get_file_as_bytes(L.PATH)==bytes,"world reset cancels rename without touching library")
 await _click(tool.rename_button);await _type("Nie nadpisuj")
 file=FileAccess.open(L.PATH,FileAccess.WRITE);file.store_string("{preserved external corrupt library");file.close();var corrupt:=FileAccess.get_file_as_bytes(L.PATH)
 await _click(rename.dialog.get_ok_button())
 check(not rename.dialog.visible and tool.load_error!=OK and tool.rename_button.disabled and FileAccess.get_file_as_bytes(L.PATH)==corrupt,"corruption during rename is preserved and further writes disabled")
 tool.scroll.ensure_control_visible(tool.details);await process_frame;await process_frame;await _capture("blueprint-rename-corrupt")
 settings.apply_settings(previous,false);scene.queue_free();await process_frame;await process_frame;tool=null;rename=null
 check(L.write_file([b,replacement,c])==OK,"private fixture restores library before normal scene transition")
 scene=F.create(self);current_scene=scene;world=scene.get_node("VoxelWorldManager");world.enable_controls=true;tool=scene.get_node("PlayerController/BlueprintLibraryTool");rename=tool.get_node("BlueprintRenameTool");flow=scene.get_node("GameFlowManager")
 await process_frame;await process_frame;await _click(tool.toggle);await _click(tool.rename_button)
 check(rename.dialog.visible,"name draft is open before return to menu")
 var reference:WeakRef=weakref(scene);flow.return_to_menu();var deadline:=Time.get_ticks_msec()+30000
 while is_instance_valid(scene) and Time.get_ticks_msec()<deadline:await process_frame
 check(reference.get_ref()==null and current_scene!=null and current_scene.scene_file_path=="res://scenes/main_menu.tscn","normal scene transition releases rename dialog and original world")
 check(L.read_file().get("designs")==[b,replacement,c],"scene transition preserves independent renamed library")
 DisplayServer.warp_mouse(saved_cursor)
 print("%s: blueprint rename input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
