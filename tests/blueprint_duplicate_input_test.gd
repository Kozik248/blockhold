extends SceneTree
const F=preload("res://tests/task_marker_fixture.gd")
const L=preload("res://scripts/system/blueprint_library.gd")
const C=preload("res://scripts/economy/block_catalog.gd")
const Native=preload("res://tests/native_window_input.gd")
var checks:=0
var failures:=0
var tool:Node
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: "+label)
func design(caption:String,rotation:int=0)->Dictionary:return {"name":caption,"entries":[{"cell":Vector3i.ZERO,"block":int(C.BlockType.STONE),"rotation":rotation}]}
func _initialize()->void:call_deferred("_run")
func _click(control:Control)->void:
 if tool!=null and tool.scroll.is_ancestor_of(control):tool.scroll.ensure_control_visible(control)
 await process_frame;await process_frame
 root.grab_focus();control.get_window().grab_focus();await process_frame;await process_frame
 var target:Dictionary=Native.route(control.get_viewport(),control.get_global_rect().get_center())
 Native.warp(target);await process_frame;await process_frame;Native.motion(target);await process_frame
 for pressed:bool in [true,false]:
  Native.button(target,pressed);await process_frame;await physics_frame;await process_frame
func _key(view:Viewport,key:Key,ctrl:bool=false,unicode:int=0)->void:
 var target:Dictionary=Native.route(view)
 for pressed:bool in [true,false]:Native.key(target,key,pressed,ctrl,unicode);await process_frame
func _capture(name:String)->void:
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png("res://output/"+name+".png")==OK,"native duplicate image captured")
func _run()->void:
 var cursor:Vector2i=DisplayServer.mouse_get_position();root.size=Vector2i(1280,720)
 var a:=design("Mur");var b:=design("Brama");var c:=design("Most")
 check(L.write_file([a,b])==OK,"private library prepared")
 var scene:=F.create(self);current_scene=scene
 var world:=scene.get_node("VoxelWorldManager") as VoxelWorldManager;world.enable_controls=true
 var player:=scene.get_node("PlayerController") as PlayerController;player.set_physics_process(true);player.set_mode(PlayerController.Mode.BUILD)
 scene.get_node("CameraBase").set_process(false);scene.get_node("CameraBase").set_physics_process(false)
 tool=player.get_node("BlueprintLibraryTool")
 var settings:Node=root.get_node("SettingsManager");var previous:Dictionary=settings.get_settings()
 var flow:=scene.get_node("GameFlowManager") as GameFlowManager
 await process_frame;await process_frame;await _click(tool.toggle)
 check(tool.panel.visible and not tool.duplicate_button.disabled,"real Projects exposes enabled Duplicate")
 tool.captured=c.entries.duplicate(true);tool._refresh()
 var before:PackedByteArray=var_to_bytes(world.serialize());var next_id:int=world._entity_registry.next_id;var rotation:int=player.block_rotation
 var expected:Array=[b,a,c]
 for factor:float in [0.75,1.0,1.25,1.5]:
  var values:Dictionary=settings.get_settings();values.ui_scale=factor;values.resolution=Vector2i(1280,720)
  check(settings.apply_settings(values,false)==OK,"supported scale applies without writing preferences")
  await process_frame;await process_frame;tool.names.select(0 if factor==0.75 else 1)
  if factor==0.75:check(L.write_file(expected)==OK,"external addition and reorder occur after UI loaded")
  await _click(tool.duplicate_button)
  var caption:String="Mur ("+str(expected.size()-1)+")";expected.append(design(caption))
  check(L.read_file().get("designs")==expected and tool.designs==expected and tool.names.selected==expected.size()-1,"actual Duplicate preserves latest disk and selects unique appended copy")
  check(tool.names.get_item_text(tool.names.selected)==caption,"copied caption is visible in selector")
  check(tool.scroll.get_global_rect().encloses(tool.rename_button.get_global_rect()) and tool.scroll.get_global_rect().encloses(tool.duplicate_button.get_global_rect()) and not tool.rename_button.get_global_rect().intersects(tool.duplicate_button.get_global_rect()),"rename and duplicate fit one visible row without overlap")
  check(tool.captured==c.entries and player.mode==PlayerController.Mode.BUILD and player.block_rotation==rotation,"copy preserves separate capture, build mode and rotation")
  check(var_to_bytes(world.serialize())==before and world._entity_registry.next_id==next_id,"copy is library data only, no world or inventory authority")
  await _capture("blueprint-copy-"+str(int(factor*100)))
 var standard:Dictionary=settings.get_settings();standard.ui_scale=1.0;settings.apply_settings(standard,false);await process_frame;await process_frame
 await _click(tool.rename_button)
 var rename:Node=tool.rename_tool
 await _click(rename.editor);await _key(rename.editor.get_viewport(),KEY_A,true);await _key(rename.editor.get_viewport(),KEY_BACKSPACE)
 for letter:String in "Wariant R":await _key(rename.editor.get_viewport(),letter.to_upper().unicode_at(0) as Key,false,letter.unicode_at(0))
 await _key(rename.editor.get_viewport(),KEY_ENTER)
 var renamed:Dictionary=design("Wariant R");expected[-1]=renamed
 check(not rename.dialog.visible and L.read_file().get("designs")==expected and expected[1]==a,"real Rename edits copied caption without changing original project")
 tool.names.select(1);var bytes:PackedByteArray=FileAccess.get_file_as_bytes(L.PATH)
 var file:=FileAccess.open(L.PATH+".tmp",FileAccess.WRITE);file.store_string("test-owned copy recovery");file.close()
 await _click(tool.duplicate_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and FileAccess.get_file_as_string(L.PATH+".tmp")=="test-owned copy recovery" and tool.designs==expected,"failed actual copy preserves file, recovery and memory")
 await _capture("blueprint-copy-write-failed")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(L.PATH+".tmp"));await _click(tool.duplicate_button);expected.append(design("Mur (5)"))
 check(L.read_file().get("designs")==expected and tool.names.selected==expected.size()-1,"retry creates one copy and can reuse name freed by rename")
 tool.names.select(1);var replacement:Array=expected.duplicate(true);replacement[1].entries[0].rotation=1
 check(L.write_file(replacement)==OK,"external replacement fixture")
 bytes=FileAccess.get_file_as_bytes(L.PATH);await _click(tool.duplicate_button)
 check(tool.designs==replacement and FileAccess.get_file_as_bytes(L.PATH)==bytes,"stale selected content is not duplicated")
 tool.scroll.ensure_control_visible(tool.details);await process_frame;await process_frame;await _capture("blueprint-copy-conflict")
 replacement.remove_at(1);check(L.write_file(replacement)==OK,"external removal fixture")
 bytes=FileAccess.get_file_as_bytes(L.PATH);await _click(tool.duplicate_button)
 check(tool.designs==replacement and FileAccess.get_file_as_bytes(L.PATH)==bytes,"externally removed source cannot copy a different stale index")
 await _key(root,KEY_ESCAPE)
 check(flow.state==GameFlowManager.State.PAUSED,"real Escape pauses game without an open dialog")
 await _click(tool.duplicate_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes,"pause overlay blocks copy action")
 await _key(root,KEY_ESCAPE);check(flow.state==GameFlowManager.State.RUNNING,"real Escape resumes after paused copy attempt")
 var remembered:Dictionary=tool.designs[0].duplicate(true);var full:Array=[remembered]
 for index:int in range(L.MAX_DESIGNS-1):full.append(design("Projekt "+str(index)))
 tool.names.select(0);check(L.write_file(full)==OK,"external library fills capacity")
 bytes=FileAccess.get_file_as_bytes(L.PATH);await _click(tool.duplicate_button)
 check(tool.designs==full and tool.duplicate_button.disabled and FileAccess.get_file_as_bytes(L.PATH)==bytes,"full disk collection disables copy without overwriting projects")
 tool.scroll.ensure_control_visible(tool.details);await process_frame;await process_frame;await _capture("blueprint-copy-full")
 await _click(tool.duplicate_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes,"disabled Copy leaves exact bytes")
 await _click(tool.delete_button)
 check(L.read_file().get("designs",[]).size()==L.MAX_DESIGNS-1 and not tool.duplicate_button.disabled,"ordinary Delete reopens one library slot")
 check(var_to_bytes(world.serialize())==before and world._entity_registry.next_id==next_id and player.block_rotation==rotation,"copy, rename, errors and Delete preserve exact world and IDs")
 bytes=FileAccess.get_file_as_bytes(L.PATH);check(world.deserialize(world.serialize())==OK,"ordinary world Save/Load succeeds")
 if not tool.panel.visible:await _click(tool.toggle)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes and not tool.duplicate_button.disabled,"library is independent of world reset and copy remains usable")
 await _click(tool.duplicate_button)
 check(L.read_file().get("designs",[]).size()==L.MAX_DESIGNS and tool.duplicate_button.disabled,"actual copy works after Load and fills last slot once")
 await _click(tool.delete_button)
 file=FileAccess.open(L.PATH,FileAccess.WRITE);file.store_string("{preserved external corrupt library");file.close();bytes=FileAccess.get_file_as_bytes(L.PATH)
 await _click(tool.duplicate_button)
 check(tool.load_error!=OK and tool.duplicate_button.disabled and FileAccess.get_file_as_bytes(L.PATH)==bytes,"corruption while library open disables copy without replacing bytes")
 tool.scroll.ensure_control_visible(tool.details);await process_frame;await process_frame;await _capture("blueprint-copy-corrupt")
 settings.apply_settings(previous,false);scene.queue_free();await process_frame;await process_frame;tool=null
 check(L.write_file([])==OK,"private fixture starts fresh empty library")
 scene=F.create(self);current_scene=scene;world=scene.get_node("VoxelWorldManager");world.enable_controls=true;tool=scene.get_node("PlayerController/BlueprintLibraryTool")
 await process_frame;await process_frame;await _click(tool.toggle)
 check(tool.duplicate_button.disabled and tool.rename_button.disabled,"empty library disables edits that require a project")
 bytes=FileAccess.get_file_as_bytes(L.PATH);await _click(tool.duplicate_button)
 check(FileAccess.get_file_as_bytes(L.PATH)==bytes,"disabled empty Copy cannot create authority or a project")
 scene.queue_free();await process_frame;await process_frame;DisplayServer.warp_mouse(cursor)
 print("%s: duplicate saved project input (%d checks, %d failures)." % ["PASS" if failures==0 else "FAIL",checks,failures]);quit(1 if failures else 0)
